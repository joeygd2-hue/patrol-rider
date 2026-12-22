--!strict
--[[
	MonetizationService — game passes and developer products (Config/Monetization).

	Passes
	  Ownership is looked up live and kept only in memory, never saved: free
	  trials (Dec 2026) and refunds make ownership non-permanent
	  (research/05 §7.3). On join every configured pass (id ~= 0) is checked
	  with UserOwnsGamePassAsync, retried with back-off when the call fails;
	  a pass whose check never succeeded counts as not owned until the next
	  refresh. A purchase (PromptGamePassPurchaseFinished with
	  wasPurchased) updates the cache at once, and every cached answer is
	  refreshed every REFRESH_INTERVAL. Benefits are therefore always applied
	  at runtime from `hasPass`, and nothing permanent is granted from a pass.

	Developer products (cosmetic bundles)
	  MarketplaceService.ProcessReceipt is set here, once. A receipt is granted
	  inside the buyer's session-locked profile and its PurchaseId recorded in
	  the same profile; PurchaseGranted is returned only after DataService
	  confirms a save containing that PurchaseId. If the save cannot be made
	  durable the grant is rolled back and NotProcessedYet returned, so Roblox
	  re-delivers it later. Replays (same PurchaseId, on this server or after a
	  rejoin) answer PurchaseGranted without granting twice; two deliveries of
	  the same receipt in flight on this server are serialised.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Monetization = require(Shared.Config.Monetization)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)

local log = Log.scope("Monetization")

local Service = {
	-- (player, passKey, owned) when a cached pass answer changes.
	PassChanged = Signal.new() :: Signal.Signal<Player, string, boolean>,
	-- (player, productKey, purchaseId) after a receipt was granted and saved.
	ProductGranted = Signal.new() :: Signal.Signal<Player, string, string>,
}

local CHECK_ATTEMPTS = 4
local REFRESH_INTERVAL = 300
local PROFILE_WAIT = 60
local PERSIST_TIMEOUT = 30

type PassCache = {
	owned: { [string]: boolean }, -- pass key -> owned (only keys whose check succeeded)
	refreshedAt: number,
}

local caches: { [Player]: PassCache } = {}
local inFlight: { [string]: boolean } = {} -- PurchaseId -> being processed on this server

local function passKeyOf(key: string): string?
	local pass = Monetization.getPass(key)
	return if pass then pass.key else nil
end

local function garageSlots(owned: { [string]: boolean }): number
	local slots = Monetization.GarageSlots.base
	for key, bonus in Monetization.GarageSlots.bonus do
		if owned[key] then
			slots += bonus
		end
	end
	return slots
end

local function publish(player: Player, cache: PassCache)
	local passes: { [string]: boolean } = {}
	for key, owned in cache.owned do
		if owned then
			passes[key] = true
		end
	end
	DataService.setSessionInfo(player, { passes = passes, garageSlots = garageSlots(cache.owned) })
end

local function setOwned(player: Player, cache: PassCache, key: string, owned: boolean)
	if cache.owned[key] == owned then
		return
	end
	local before = cache.owned[key] == true
	cache.owned[key] = owned
	publish(player, cache)
	if before ~= owned then
		Service.PassChanged:Fire(player, key, owned)
	end
end

-- One ownership check with retries. Yields. nil when every attempt failed.
local function checkPass(player: Player, passId: number): boolean?
	for attempt = 1, CHECK_ATTEMPTS do
		local ok, result = pcall(function(): boolean
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return result == true
		end
		if player.Parent == nil then
			return nil
		end
		log.warn(
			"pass %d check for %s failed (%d/%d): %s",
			passId,
			player.Name,
			attempt,
			CHECK_ATTEMPTS,
			tostring(result)
		)
		if attempt < CHECK_ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return nil
end

-- Checks every configured pass for a player. Yields.
local function refresh(player: Player)
	local cache = caches[player]
	if not cache then
		return
	end
	cache.refreshedAt = os.clock()
	for _, pass in Monetization.passes do
		if pass.id == 0 then
			continue
		end
		local owned = checkPass(player, pass.id)
		if caches[player] ~= cache then
			return
		end
		if owned ~= nil then
			setOwned(player, cache, pass.key, owned)
		end
	end
	publish(player, cache)
end

--------------------------------------------------------------------------
-- Receipts
--------------------------------------------------------------------------

local function containsReceipt(profile: any, purchaseId: string): boolean
	return type(profile.receipts) == "table" and table.find(profile.receipts, purchaseId) ~= nil
end

local function toast(player: Player, title: string, body: string?)
	Net.send(player, "Notify", { kind = "success", title = title, body = body } :: Types.Toast)
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local purchaseId = tostring(receipt.PurchaseId)
	local product = Monetization.getProductById(receipt.ProductId)
	if not product then
		log.warn("receipt %s for unknown product %s left pending", purchaseId, tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- The same receipt delivered twice at once on this server: let the first finish.
	while inFlight[purchaseId] do
		task.wait(0.1)
	end
	inFlight[purchaseId] = true
	local decision = Enum.ProductPurchaseDecision.NotProcessedYet
	local ok, err = pcall(function()
		local profile = DataService.waitForProfile(player, PROFILE_WAIT)
		if not profile or player.Parent == nil then
			return
		end
		local function durable(saved: any): boolean
			return containsReceipt(saved, purchaseId)
		end
		if containsReceipt(profile, purchaseId) then
			-- Granted before (maybe on another server, or the reply got lost).
			-- Make sure that grant is durable before acknowledging it.
			if DataService.persist(player, durable, PERSIST_TIMEOUT) then
				decision = Enum.ProductPurchaseDecision.PurchaseGranted
			end
			return
		end

		local added: { string } = {}
		local applied = DataService.update(player, function(target)
			for _, itemId in product.items do
				local item = Customization.getItem(itemId)
				if item and not item.passKey and not target.items[itemId] then
					target.items[itemId] = true
					table.insert(added, itemId)
				end
			end
			target.products[product.key] = (target.products[product.key] or 0) + 1
			table.insert(target.receipts, purchaseId)
			while #target.receipts > Monetization.ReceiptHistory do
				table.remove(target.receipts, 1)
			end
		end)
		if not applied then
			return
		end
		if DataService.persist(player, durable, PERSIST_TIMEOUT) then
			decision = Enum.ProductPurchaseDecision.PurchaseGranted
			toast(player, product.name, "Added to your garage. Thank you for supporting PATROLRIDER!")
			AnalyticsService.custom(player, "ProductGranted", 1, { product = product.key })
			Service.ProductGranted:Fire(player, product.key, purchaseId)
			return
		end
		-- Could not be made durable: undo, so nothing is granted that Roblox
		-- will deliver again.
		log.warn("receipt %s for %s not saved; rolled back, Roblox will retry", purchaseId, player.Name)
		DataService.update(player, function(target)
			local index = table.find(target.receipts, purchaseId)
			if index then
				table.remove(target.receipts, index)
			end
			for _, itemId in added do
				target.items[itemId] = nil
			end
			local count = (target.products[product.key] or 1) - 1
			target.products[product.key] = if count > 0 then count else nil
		end)
	end)
	inFlight[purchaseId] = nil
	if not ok then
		log.error("ProcessReceipt %s failed: %s", purchaseId, tostring(err))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return decision
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Whether the player owns (or is trialling) the pass registered under this
-- key. False for unknown keys, unconfigured passes (id 0) and while the
-- check is pending or failing. Does not yield.
function Service.hasPass(player: Player, passKey: string): boolean
	local key = passKeyOf(passKey)
	local cache = caches[player]
	if not key or not cache then
		return false
	end
	return cache.owned[key] == true
end

-- Re-checks one pass now (yields). Use before something where a lapsed pass
-- matters; returns the fresh answer (false when it could not be checked).
function Service.checkPassAsync(player: Player, passKey: string): boolean
	local pass = Monetization.getPass(passKey)
	local cache = caches[player]
	if not pass or pass.id == 0 or not cache then
		return false
	end
	local owned = checkPass(player, pass.id)
	if owned ~= nil and caches[player] == cache then
		setOwned(player, cache, pass.key, owned)
	end
	return owned == true
end

-- Loadout preset slots for a player (base + pass bonuses).
function Service.garageSlots(player: Player): number
	local cache = caches[player]
	return garageSlots(if cache then cache.owned else {})
end

-- Opens the purchase prompt for a pass. False when the pass is not configured.
function Service.promptPass(player: Player, passKey: string): boolean
	local pass = Monetization.getPass(passKey)
	if not pass or pass.id == 0 then
		return false
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.id)
	return true
end

-- Opens the purchase prompt for a developer product. False when not configured.
function Service.promptProduct(player: Player, productKey: string): boolean
	local wanted = Monetization.normalizeKey(productKey)
	for _, product in Monetization.products do
		if Monetization.normalizeKey(product.key) == wanted and product.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.id)
			return true
		end
	end
	return false
end

-- Exposed for tests: the receipt handler installed on MarketplaceService.
Service.processReceipt = processReceipt

function Service.Init(_self: any)
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			local pass = Monetization.getPassById(passId)
			local cache = caches[player]
			if not pass or not cache or not purchased then
				return
			end
			setOwned(player, cache, pass.key, true)
			AnalyticsService.custom(player, "PassPurchased", 1, { pass = pass.key })
			toast(player, pass.name .. " unlocked", pass.description)
		end
	)
	Players.PlayerRemoving:Connect(function(player: Player)
		caches[player] = nil
	end)
	DataService.ProfileLoaded:Connect(function(player: Player)
		local cache = caches[player]
		if cache then
			publish(player, cache)
		end
	end)
end

local function onPlayerAdded(player: Player)
	if caches[player] then
		return
	end
	caches[player] = { owned = {}, refreshedAt = os.clock() }
	task.spawn(refresh, player)
end

function Service.Start(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < 10 then
			return
		end
		accumulator = 0
		local now = os.clock()
		for player, cache in caches do
			if now - cache.refreshedAt >= REFRESH_INTERVAL then
				task.spawn(refresh, player)
			end
		end
	end)
end

return Service
