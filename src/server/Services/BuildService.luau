--!strict
--[[
	BuildService — saved builds, share codes and builds of other players.

	A build is loadout + tuning + style of one car (Types.BuildData). Slots
	per car: MonetizationService.garageSlots (base 4). Names are A-Z, 0-9,
	spaces and dashes and go through the text filter, because a shared build
	shows its name to others.

	Remotes: SaveBuild, RenameBuild, LoadBuild, DeleteBuild (own slots),
	ShareBuild (stores the build under a short code, Garage/BuildCode),
	FindBuild (code -> build), ListBuilds (cars out on this server),
	ApplyBuild (puts a found build on an own car; the server uses its own copy
	of the build, never data from the client; missing parts are bought in one
	purchase when asked). Ownership of every item, stage and kit is resolved
	by Garage/Builds.plan.

	Codes live in the DataStore STORE_NAME, one key per code, written once.
	When the store cannot be reached, codes work on this server only.

	Error codes: "no_profile", "not_owned", "no_build", "slots_full",
	"bad_name", "filtered", "filter_unavailable", "busy", "bad_code",
	"not_found", "store_unavailable", "insufficient_funds".
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local BuildCode = require(Shared.Garage.BuildCode)
local Builds = require(Shared.Garage.Builds)
local ProfileTemplate = require(Shared.Progression.ProfileTemplate)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local MonetizationService = require(script.Parent.MonetizationService)
local VehicleService = require(script.Parent.VehicleService)

local log = Log.scope("Builds")

local BuildService = { Priority = 60, STORE_NAME = "BuildCodes_v1" }

BuildService.MAX_CACHE = 200

type Entry = { build: Types.BuildData, name: string, author: string }

local cache: { [string]: Entry } = {}
local cacheCount = 0
local busy: { [Player]: boolean } = {}

local function store(): GlobalDataStore?
	if RunService:IsStudio() and GameConfig.Debug.MockDataInStudio then
		return nil
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(BuildService.STORE_NAME)
	end)
	return if ok then result else nil
end

local function remember(code: string, entry: Entry)
	if cache[code] == nil then
		if cacheCount >= BuildService.MAX_CACHE then
			cache, cacheCount = {}, 0
		end
		cacheCount += 1
	end
	cache[code] = entry
end

-- One yielding request per player at a time.
local function exclusive(player: Player, run: () -> (boolean, any)): (boolean, any)
	if busy[player] then
		return false, "busy"
	end
	busy[player] = true
	local ok, accepted, detail = pcall(run)
	busy[player] = nil
	if not ok then
		log.warn("request of %s failed: %s", player.Name, tostring(accepted))
		return false, "store_unavailable"
	end
	return accepted, detail
end

local function carOf(player: Player, vehicleId: string): (any, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return nil, "no_profile"
	end
	local car = profile.vehicles[vehicleId]
	if not car or not VehicleCatalog.get(vehicleId) then
		return nil, "not_owned"
	end
	return car, nil
end

-- What the player's car wears now, as a build.
local function currentBuild(player: Player, vehicleId: string): Types.BuildData
	local loadout = GarageService.getLoadout(player, vehicleId)
	return {
		vehicleId = vehicleId,
		loadout = table.clone(loadout),
		tuning = GarageService.getTuning(player, vehicleId),
		style = GarageService.getStyle(player, vehicleId),
	}
end

-- Trimmed and filtered name, or nil and an error code. Yields.
local function checkName(player: Player, text: string): (string?, string?)
	local name = string.gsub(string.gsub(text, "^%s+", ""), "%s+$", "")
	name = string.gsub(name, "%s+", " ")
	if name == "" or #name > ProfileTemplate.MAX_BUILD_NAME or string.find(name, "[^%w %-]") then
		return nil, "bad_name"
	end
	return GarageService.filterText(player, name)
end

local function ownerOf(player: Player, vehicleId: string): Builds.Owner?
	local profile = DataService.getProfile(player)
	local car = profile and profile.vehicles[vehicleId]
	if not profile or not car then
		return nil
	end
	return {
		rank = RankMath.rankForXp(profile.xp),
		items = profile.items,
		parts = car.parts,
		odometer = car.odometer,
		hasPass = function(passKey: string): boolean
			return MonetizationService.hasPass(player, passKey)
		end,
	}
end

-- Saves the car's current setup in slot `index` (count + 1 adds a slot).
-- Yields (text filter). Returns ok and the name, or an error code.
function BuildService.save(player: Player, vehicleId: string, index: number, text: string): (boolean, string?)
	return exclusive(player, function(): (boolean, any)
		local car, code = carOf(player, vehicleId)
		if not car then
			return false, code
		end
		local limit = math.min(MonetizationService.garageSlots(player), ProfileTemplate.MAX_BUILDS)
		if index > #car.builds and (index > #car.builds + 1 or #car.builds >= limit) then
			return false, "slots_full"
		end
		local name, nameError = checkName(player, text)
		if not name then
			return false, nameError
		end
		local build = currentBuild(player, vehicleId)
		local saved = false
		DataService.update(player, function(target)
			local list = target.vehicles[vehicleId].builds
			-- the filter yielded: the list may have changed meanwhile
			if index <= #list + 1 and index <= ProfileTemplate.MAX_BUILDS then
				list[index] = {
					name = name,
					vehicleId = vehicleId,
					loadout = build.loadout,
					tuning = build.tuning,
					style = build.style,
				}
				saved = true
			end
		end)
		return saved, if saved then name else "slots_full"
	end)
end

-- Renames a slot. Yields (text filter).
function BuildService.rename(player: Player, vehicleId: string, index: number, text: string): (boolean, string?)
	return exclusive(player, function(): (boolean, any)
		local car, code = carOf(player, vehicleId)
		if not car then
			return false, code
		end
		local build = car.builds[index]
		if not build then
			return false, "no_build"
		end
		local name, nameError = checkName(player, text)
		if not name then
			return false, nameError
		end
		DataService.update(player, function()
			build.name = name
		end)
		return true, name
	end)
end

-- Deletes a slot; the ones after it move up.
function BuildService.delete(player: Player, vehicleId: string, index: number): (boolean, string?)
	local car, code = carOf(player, vehicleId)
	if not car then
		return false, code
	end
	if not car.builds[index] then
		return false, "no_build"
	end
	DataService.update(player, function(target)
		table.remove(target.vehicles[vehicleId].builds, index)
	end)
	return true, nil
end

-- Puts `build` on an own car: what the player owns, plus the missing parts
-- when `buyMissing` (one purchase, all or nothing). Does not yield.
function BuildService.applyTo(
	player: Player,
	vehicleId: string,
	build: Types.BuildData,
	buyMissing: boolean
): (boolean, string?)
	local def = VehicleCatalog.get(vehicleId)
	local owner = ownerOf(player, vehicleId)
	if not def or not owner then
		return false, "not_owned"
	end
	local plan = Builds.plan(def, build, owner, buyMissing)
	local price = if buyMissing then plan.price else 0
	local code = EconomyService.purchase(player, price, "build", vehicleId, function(target)
		local car = target.vehicles[vehicleId]
		if buyMissing then
			for _, purchase in plan.buy do
				if purchase.kind == "tuning" then
					car.parts[purchase.id] = purchase.stage
				else
					target.items[purchase.id] = true
				end
			end
		end
		car.loadout = plan.loadout
		car.tuning = plan.tuning
		car.style = plan.style
	end)
	if code then
		return false, code
	end
	GarageService.Changed:Fire(player, vehicleId)
	return true, nil
end

-- Loads an own slot onto its car.
function BuildService.load(player: Player, vehicleId: string, index: number): (boolean, string?)
	local car, code = carOf(player, vehicleId)
	if not car then
		return false, code
	end
	local build = car.builds[index]
	if not build then
		return false, "no_build"
	end
	return BuildService.applyTo(player, vehicleId, build, false)
end

-- Stores a slot under its share code. Yields. Returns ok and the code.
function BuildService.share(player: Player, vehicleId: string, index: number): (boolean, string?)
	return exclusive(player, function(): (boolean, any)
		local car, code = carOf(player, vehicleId)
		if not car then
			return false, code
		end
		local saved = car.builds[index]
		local build = saved and BuildCode.clean(saved)
		if not build then
			return false, "no_build"
		end
		local shareCode = BuildCode.encode(build)
		local entry: Entry = { build = build, name = saved.name, author = player.Name }
		if cache[shareCode] then
			return true, shareCode
		end
		local target = store()
		if target then
			local ok, err = pcall(function()
				-- the first author of a build keeps it
				target:UpdateAsync(shareCode, function(old: any): any
					return if old == nil then entry else nil
				end)
			end)
			if not ok then
				log.warn("sharing %s failed: %s", shareCode, tostring(err))
				return false, "store_unavailable"
			end
		end
		remember(shareCode, entry)
		return true, shareCode
	end)
end

local function lookUp(code: string): (Entry?, string?)
	if cache[code] then
		return cache[code], nil
	end
	local target = store()
	if not target then
		return nil, "not_found"
	end
	local ok, raw = pcall(function(): any
		return target:GetAsync(code)
	end)
	if not ok then
		return nil, "store_unavailable"
	end
	local build = if type(raw) == "table" then BuildCode.clean(raw.build) else nil
	if not build then
		return nil, "not_found"
	end
	local entry: Entry = {
		build = build,
		name = if type(raw.name) == "string" then string.sub(raw.name, 1, 20) else "Build",
		author = if type(raw.author) == "string" then string.sub(raw.author, 1, 20) else "",
	}
	remember(code, entry)
	return entry, nil
end

local function toPublic(entry: Entry, source: string): Types.PublicBuild
	return {
		vehicleId = entry.build.vehicleId,
		loadout = entry.build.loadout,
		tuning = entry.build.tuning,
		style = entry.build.style,
		name = entry.name,
		author = entry.author,
		source = source,
	}
end

-- The build behind a typed code. Yields. The stored name was filtered for
-- its author; it is filtered again for the reader's server.
function BuildService.find(player: Player, text: string): (boolean, any)
	return exclusive(player, function(): (boolean, any)
		local code = BuildCode.parse(text)
		if not code then
			return false, "bad_code"
		end
		local entry, problem = lookUp(code)
		if not entry then
			return false, problem
		end
		local public = toPublic(entry, "code:" .. code)
		public.name = GarageService.filterText(player, entry.name) or "Build"
		return true, public
	end)
end

-- The cars other players have out on this server.
function BuildService.list(player: Player): (boolean, { Types.PublicBuild })
	local list: { Types.PublicBuild } = {}
	for _, other in Players:GetPlayers() do
		local vehicleId = VehicleService.getVehicleId(other)
		if other ~= player and vehicleId and GarageService.ownsVehicle(other, vehicleId) then
			local def = VehicleCatalog.get(vehicleId)
			local entry: Entry = {
				build = currentBuild(other, vehicleId),
				name = if def then def.name else vehicleId,
				author = other.Name,
			}
			table.insert(list, toPublic(entry, "player:" .. tostring(other.UserId)))
		end
	end
	table.sort(list, function(a: Types.PublicBuild, b: Types.PublicBuild): boolean
		return a.author < b.author
	end)
	return true, list
end

-- Applies a found build ("code:..." or "player:...") to an own car. Yields
-- when the code has to be read from the store.
function BuildService.apply(player: Player, vehicleId: string, source: string, buyMissing: boolean): (boolean, string?)
	return exclusive(player, function(): (boolean, any)
		local code = string.match(source, "^code:(%w+)$")
		local userId = tonumber(string.match(source, "^player:(%d+)$"))
		local build: Types.BuildData? = nil
		if code then
			local entry, problem = lookUp(code)
			if not entry then
				return false, problem
			end
			build = entry.build
		elseif userId then
			local other = Players:GetPlayerByUserId(userId)
			local theirs = other and VehicleService.getVehicleId(other)
			if other and theirs and GarageService.ownsVehicle(other, theirs) then
				build = currentBuild(other, theirs)
			end
		end
		if not build then
			return false, "not_found"
		end
		return BuildService.applyTo(player, vehicleId, build, buyMissing)
	end)
end

function BuildService.Init(_self: any)
	Net.handle("SaveBuild", BuildService.save)
	Net.handle("RenameBuild", BuildService.rename)
	Net.handle("LoadBuild", BuildService.load)
	Net.handle("DeleteBuild", BuildService.delete)
	Net.handle("ShareBuild", BuildService.share)
	Net.handle("FindBuild", BuildService.find)
	Net.handle("ListBuilds", BuildService.list)
	Net.handle("ApplyBuild", BuildService.apply)
	Players.PlayerRemoving:Connect(function(player: Player)
		busy[player] = nil
	end)
end

return BuildService
