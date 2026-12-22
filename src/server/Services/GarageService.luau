--!strict
--[[
	GarageService — vehicles, customization items, loadouts and plates.

	Remotes (RemoteDefs): PurchaseVehicle, SelectVehicle, PurchaseItem,
	ApplyLoadout, SetPlateText. Every handler answers (true, ...) or
	(false, errorCode) and is idempotent: buying something already owned
	answers "owned" and charges nothing. Price check, charge and delivery
	happen in one profile mutation (EconomyService.purchase), so two requests
	racing each other cannot both spend the same credits.

	Error codes
	  no_profile          the profile is not loaded (yet)
	  unknown_vehicle     not in Config/VehicleCatalog
	  unknown_item        not in Config/Customization or Config/VehicleStyle
	  owned               already owned (nothing charged)
	  coming_soon         the car has no modelled body yet (PackLibrary)
	  locked              rank below the vehicle's / item's unlockRank
	  insufficient_funds  balance below the price
	  pass_required       needs a game pass the player does not have
	  not_owned           the vehicle is not in the player's garage
	  busy                a plate request for this player is still running
	  too_short | too_long | invalid_chars   plate text rules (PlateRules)
	  filtered            Roblox's text filter changed the text: rejected
	  filter_unavailable  the filter could not be reached: nothing changed

	Plates: custom text needs the "custom_plates" pass, is limited to A–Z,
	0–9 and spaces, and is filtered on the server (TextService, PublicChat,
	broadcast string). The typed text is kept in profile.plates and filtered
	again on every join (research/05 §13.2); a vehicle without (filtered,
	pass-backed) custom text shows its generated plate. Pass benefits are
	checked live, so a lapsed pass falls back to generated plates and drops
	pass-gated loadout items without touching the saved data.
]]

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Tuning = require(Shared.Config.Tuning)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local PlateRules = require(Shared.Progression.PlateRules)
local ProfileTemplate = require(Shared.Progression.ProfileTemplate)
local RankMath = require(Shared.Progression.RankMath)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local PackLibrary = require(Shared.Vehicle.Mesh.PackLibrary)
local StyleApply = require(Shared.Vehicle.StyleApply)
local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)

local log = Log.scope("Garage")

local GarageService = {
	-- (player, vehicleId): loadout, tuning, style or plate of a car changed.
	-- TuningService re-dresses the deployed car on it.
	Changed = Signal.new() :: Signal.Signal<Player, string>,
}

local PLATE_PASS = "custom_plates"

local plateBusy: { [Player]: boolean } = {}

local function rankOf(profile: any): number
	return RankMath.rankForXp(profile.xp)
end

-- Whether the player may use an item right now (owned, or free and unlocked,
-- and pass-backed when the item needs a pass).
local function ownsItem(player: Player, profile: any, itemId: string): boolean
	local item = Customization.getItem(itemId)
	if not item then
		return false
	end
	if item.passKey and not MonetizationService.hasPass(player, item.passKey) then
		return false
	end
	if profile.items[itemId] == true then
		return true
	end
	return item.price == 0 and rankOf(profile) >= item.unlockRank
end

-- Filters player-written text for broadcast. Yields. Returns the filtered
-- text, or nil and "filtered" | "filter_unavailable".
function GarageService.filterText(player: Player, text: string): (string?, string?)
	local ok, result = pcall(function(): string
		local filterResult = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
		return filterResult:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		log.warn("text filter for %s failed: %s", player.Name, tostring(result))
		return nil, "filter_unavailable"
	end
	if not PlateRules.passedFilter(text, result) then
		return nil, "filtered"
	end
	return result, nil
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- True when the vehicle is in the player's garage.
function GarageService.ownsVehicle(player: Player, vehicleId: string): boolean
	local profile = DataService.getProfile(player)
	return profile ~= nil and profile.vehicles[vehicleId] ~= nil
end

-- The sanitized loadout and the plate text to show for a vehicle: custom
-- text when the pass is held and the text passed the filter, otherwise the
-- generated plate. Does not yield.
function GarageService.getLoadout(player: Player, vehicleId: string): (Types.Loadout, string)
	local def = VehicleCatalog.get(vehicleId)
	local profile = DataService.getProfile(player)
	if not def or not profile then
		return {}, ""
	end
	local generated = PlateRules.generate(player.UserId, vehicleId)
	local owned = profile.vehicles[vehicleId]
	if not owned then
		return Customization.defaultLoadout(def), generated
	end
	local loadout = Customization.sanitize(def, owned.loadout, function(itemId: string): boolean
		return ownsItem(player, profile, itemId)
	end)
	local plate = generated
	if owned.plate ~= "" and MonetizationService.hasPass(player, PLATE_PASS) then
		plate = owned.plate
	end
	return loadout, plate
end

-- Fitted tuning stages of an owned vehicle ({} otherwise). Does not yield.
function GarageService.getTuning(player: Player, vehicleId: string): Tuning.Stages
	local profile = DataService.getProfile(player)
	local owned = profile and profile.vehicles[vehicleId]
	return if owned then table.clone(owned.tuning) else {}
end

-- Style of an owned vehicle, limited to kits the player owns.
function GarageService.getStyle(player: Player, vehicleId: string): { [string]: string }
	local profile = DataService.getProfile(player)
	local owned = profile and profile.vehicles[vehicleId]
	if not profile or not owned then
		return {}
	end
	return VehicleStyle.sanitize(owned.style, function(kitId: string): boolean
		return profile.items[kitId] == true
	end)
end

-- Puts the player's style and Tune_<category> attributes on a freshly built
-- model that already wears its loadout. Does not yield.
function GarageService.dress(player: Player, vehicleId: string, model: Model)
	local def = VehicleCatalog.get(vehicleId)
	if def then
		local loadout = GarageService.getLoadout(player, vehicleId)
		StyleApply.apply(model, def, loadout, GarageService.getStyle(player, vehicleId))
		Tuning.write(model, GarageService.getTuning(player, vehicleId))
	end
end

-- Buys a vehicle with credits. Returns ok, errorCode?. Does not yield.
function GarageService.purchaseVehicle(player: Player, vehicleId: string): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return false, "unknown_vehicle"
	end
	if profile.vehicles[vehicleId] then
		return false, "owned"
	end
	if not PackLibrary.modelled(vehicleId) then
		return false, "coming_soon"
	end
	if rankOf(profile) < def.unlockRank then
		return false, "locked"
	end
	local code = EconomyService.purchase(player, def.price, "vehicle", vehicleId, function(target)
		if not target.vehicles[vehicleId] then
			target.vehicles[vehicleId] = ProfileTemplate.newVehicle()
		end
	end)
	if code then
		return false, code
	end
	AnalyticsService.custom(player, "VehiclePurchased", def.price, { vehicle = vehicleId, tier = tostring(def.tier) })
	Net.send(player, "Notify", { kind = "success", title = def.name .. " added to your garage" } :: Types.Toast)
	return true, nil
end

-- Makes an owned vehicle the active one. Returns ok, errorCode?.
function GarageService.selectVehicle(player: Player, vehicleId: string): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	if not profile.vehicles[vehicleId] or not VehicleCatalog.get(vehicleId) then
		return false, "not_owned"
	end
	DataService.update(player, function(target)
		target.activeVehicle = vehicleId
	end)
	return true, nil
end

-- Buys a customization item or a VehicleStyle kit. Returns ok, errorCode?. Does not yield.
function GarageService.purchaseItem(player: Player, itemId: string): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local item = Customization.getItem(itemId)
	local kit = VehicleStyle.getKit(itemId)
	local offer = item or kit
	if not offer then
		return false, "unknown_item"
	end
	if profile.items[itemId] then
		return false, "owned"
	end
	if item and item.passKey and not MonetizationService.hasPass(player, item.passKey) then
		return false, "pass_required"
	end
	if rankOf(profile) < offer.unlockRank then
		return false, "locked"
	end
	local code = EconomyService.purchase(player, offer.price, "item", itemId, function(target)
		target.items[itemId] = true
	end)
	if code then
		return false, code
	end
	return true, nil
end

-- Saves a loadout for an owned vehicle after Customization.sanitize (unknown
-- slots, unowned or locked items are dropped, defaults filled). Returns ok,
-- errorCode?.
function GarageService.applyLoadout(player: Player, vehicleId: string, loadout: Types.Loadout): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return false, "unknown_vehicle"
	end
	if not profile.vehicles[vehicleId] then
		return false, "not_owned"
	end
	local clean = Customization.sanitize(def, loadout, function(itemId: string): boolean
		return ownsItem(player, profile, itemId)
	end)
	DataService.update(player, function(target)
		local owned = target.vehicles[vehicleId]
		if owned then
			owned.loadout = clean
		end
	end)
	GarageService.Changed:Fire(player, vehicleId)
	return true, nil
end

-- Sets (or with "" clears) the custom plate text of an owned vehicle. Needs
-- the custom_plates pass to set text. Yields (text filter). Returns ok and
-- the filtered text, or false and an error code.
function GarageService.setPlateText(player: Player, vehicleId: string, text: string): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	if not profile.vehicles[vehicleId] then
		return false, "not_owned"
	end
	if text == "" or string.match(text, "^%s*$") then
		DataService.update(player, function(target)
			target.plates[vehicleId] = nil
			local owned = target.vehicles[vehicleId]
			if owned then
				owned.plate = ""
			end
		end)
		return true, PlateRules.generate(player.UserId, vehicleId)
	end
	if not MonetizationService.hasPass(player, PLATE_PASS) then
		return false, "pass_required"
	end
	local normalized, ruleError = PlateRules.normalize(text)
	if not normalized then
		return false, ruleError
	end
	if plateBusy[player] then
		return false, "busy"
	end
	plateBusy[player] = true
	local filtered, filterError = GarageService.filterText(player, normalized)
	plateBusy[player] = nil
	if not filtered then
		return false, filterError
	end
	-- The filter yielded: re-check that the player and the car are still there.
	local ok = DataService.update(player, function(target)
		local owned = target.vehicles[vehicleId]
		if owned then
			owned.plate = filtered
			target.plates[vehicleId] = normalized
		end
	end)
	if not ok or not GarageService.ownsVehicle(player, vehicleId) then
		return false, "not_owned"
	end
	return true, filtered
end

-- Filters the saved plate texts again (rules change over time). Yields.
local function refilterPlates(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	for vehicleId, typed in table.clone(profile.plates) do
		local filtered = GarageService.filterText(player, typed)
		if player.Parent == nil then
			return
		end
		DataService.update(player, function(target)
			local owned = target.vehicles[vehicleId]
			if owned and target.plates[vehicleId] == typed then
				owned.plate = filtered or ""
			end
		end)
	end
end

function GarageService.Init(_self: any)
	Net.handle("PurchaseVehicle", GarageService.purchaseVehicle)
	Net.handle("SelectVehicle", GarageService.selectVehicle)
	Net.handle("PurchaseItem", GarageService.purchaseItem)
	Net.handle("ApplyLoadout", GarageService.applyLoadout)
	Net.handle("SetPlateText", GarageService.setPlateText)
	DataService.ProfileLoaded:Connect(function(player: Player)
		task.spawn(refilterPlates, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		plateBusy[player] = nil
	end)
end

return GarageService
