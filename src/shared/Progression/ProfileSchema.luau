--!strict
--[[
	ProfileSchema — everything that stands between raw saved data and a
	profile the game can trust. Pure.

	ProfileSchema.load(raw, now) never throws and classifies what it was given:

	  "new"       nothing saved yet                    -> fresh profile
	  "ok"        current version, nothing to fix      -> validated copy
	  "migrated"  older version, upgraded step by step -> validated copy
	  "repaired"  some fields were invalid and were clamped, reset or dropped
	              (`issues` lists each); the caller keeps a copy of the raw data
	  "corrupt"   not a profile at all (wrong type, unreadable XP / credits /
	              vehicles, failed migration) -> FRESH profile; the caller must
	              quarantine the raw data before saving over it
	  "newer"     written by a newer build -> no profile; the caller must not
	              load or save (it would drop fields it does not know)

	Rules of thumb for the validation: a missing field is filled in silently
	(that is reconciliation, not damage); an unknown vehicle or item id is KEPT
	(the catalogue may have changed; the player paid for it); a present field
	of the wrong type or out of range is an issue.

	ProfileSchema.toPublic builds the snapshot a client may see (a deep copy).
]]

local Economy = require(script.Parent.Parent.Config.Economy)
local Monetization = require(script.Parent.Parent.Config.Monetization)
local Ranks = require(script.Parent.Parent.Config.Ranks)
local Tuning = require(script.Parent.Parent.Config.Tuning)
local VehicleCatalog = require(script.Parent.Parent.Config.VehicleCatalog)
local VehicleStyle = require(script.Parent.Parent.Config.VehicleStyle)
local Types = require(script.Parent.Parent.Types)
local ProfileTemplate = require(script.Parent.ProfileTemplate)
local RankMath = require(script.Parent.RankMath)
local SettingsSchema = require(script.Parent.SettingsSchema)

type Profile = ProfileTemplate.Profile

export type Status = "new" | "ok" | "migrated" | "repaired" | "corrupt" | "newer"

export type LoadResult = {
	status: Status,
	profile: Profile?, -- nil only when status == "newer"
	issues: { string },
	fromVersion: number?, -- version found in the raw data, when readable
}

export type SessionInfo = {
	passes: { [string]: boolean },
	garageSlots: number,
}

local ProfileSchema = {}

local MAX_VEHICLES = 64
local MAX_ITEMS = 2_000
local MAX_STATS = 96
local MAX_ACHIEVEMENTS = 256
local MAX_CHALLENGES = 8
local MAX_BOARDS = 64
local MAX_PLAYTIME = 1e9
local MAX_STAT = 1e15

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isId(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength and string.match(value, "^[%w_%-%.]+$") ~= nil
end

local function deepCopy(value: any, depth: number?): any
	if type(value) ~= "table" then
		return value
	end
	local level = depth or 0
	if level > 24 then
		return nil
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item, level + 1)
	end
	return copy
end

ProfileSchema.deepCopy = function(value: any): any
	return deepCopy(value, 0)
end

--------------------------------------------------------------------------
-- Migrations: migrations[n] upgrades a version-n table to version n + 1 in
-- place. They run on a copy and may assume nothing beyond "it is a table".
--------------------------------------------------------------------------

ProfileSchema.migrations = {
	-- 1 -> 2. The walking skeleton added every "top_speed" report together;
	-- from version 2 the stat is the maximum, so the old sum is meaningless and
	-- is discarded. The fields new in version 2 are filled in by validation.
	[1] = function(data: any)
		if type(data.stats) == "table" then
			data.stats.top_speed = nil
		end
		data.version = 2
	end,
	-- 2 -> 3. Garage fields per vehicle (parts, tuning, style, builds): new
	-- and empty, filled in by validation. Cars, loadouts and plates carry over.
	[2] = function(data: any)
		data.version = 3
	end,
} :: { [number]: (data: any) -> () }

--------------------------------------------------------------------------
-- Field validation
--------------------------------------------------------------------------

type Issues = { string }

-- Number in [min, max]. Missing -> default silently; wrong type / NaN / out of
-- range -> clamped or defaulted with an issue.
local function numberField(
	issues: Issues,
	path: string,
	value: any,
	min: number,
	max: number,
	default: number,
	integer: boolean
): number
	if value == nil then
		return default
	end
	if not isFinite(value) then
		table.insert(issues, path .. ": not a finite number")
		return default
	end
	local number = if integer then math.floor(value) else value
	if number < min or number > max then
		table.insert(issues, path .. ": out of range")
		return math.clamp(number, min, max)
	end
	return number
end

local function loadoutField(issues: Issues, path: string, value: any): Types.Loadout
	local loadout: Types.Loadout = {}
	if value == nil then
		return loadout
	end
	if type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
		return loadout
	end
	local count = 0
	for slot, option in value do
		if isId(slot, 32) and isId(option, 48) and count < 40 then
			loadout[slot] = option
			count += 1
		else
			table.insert(issues, path .. ": invalid entry dropped")
		end
	end
	return loadout
end

-- Tuning stages: whole numbers 0..4 of known categories. Unknown categories
-- are kept out silently (a category may be renamed); bad stages are an issue.
local function stagesField(issues: Issues, path: string, value: any): Tuning.Stages
	if value ~= nil and type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
		return {}
	end
	for id, stage in value or {} do
		if not isFinite(stage) or stage < 0 or stage > Tuning.MAX_STAGE then
			table.insert(issues, path .. "." .. tostring(id) .. ": invalid stage")
		end
	end
	return Tuning.sanitize(value)
end

local function styleField(issues: Issues, path: string, value: any): { [string]: string }
	if value ~= nil and type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
	end
	return VehicleStyle.sanitize(value)
end

local function buildsField(issues: Issues, path: string, vehicleId: string, value: any): { Types.SavedBuild }
	local builds: { Types.SavedBuild } = {}
	if value == nil then
		return builds
	end
	if type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
		return builds
	end
	for index, raw in value do
		if type(index) ~= "number" or type(raw) ~= "table" or #builds >= ProfileTemplate.MAX_BUILDS then
			table.insert(issues, path .. ": invalid entry dropped")
			continue
		end
		local name = raw.name
		if type(name) ~= "string" or #name > ProfileTemplate.MAX_BUILD_NAME or string.find(name, "[^%w %-]") then
			table.insert(issues, path .. ": invalid name")
			name = "Build " .. tostring(#builds + 1)
		end
		table.insert(builds, {
			name = name,
			vehicleId = vehicleId,
			loadout = loadoutField(issues, path .. ".loadout", raw.loadout),
			tuning = stagesField(issues, path .. ".tuning", raw.tuning),
			style = styleField(issues, path .. ".style", raw.style),
		})
	end
	return builds
end

local function vehiclesField(issues: Issues, value: any): { [string]: Types.OwnedVehicle }
	local vehicles: { [string]: Types.OwnedVehicle } = {}
	local count = 0
	for vehicleId, record in value do
		if not isId(vehicleId, 48) or type(record) ~= "table" then
			table.insert(issues, "vehicles: invalid entry dropped")
			continue
		end
		if count >= MAX_VEHICLES then
			table.insert(issues, "vehicles: too many entries")
			break
		end
		count += 1
		local path = "vehicles." .. vehicleId
		local plate = record.plate
		if plate ~= nil and (type(plate) ~= "string" or #plate > 8) then
			table.insert(issues, path .. ".plate: invalid")
			plate = ""
		end
		local parts = stagesField(issues, path .. ".parts", record.parts)
		local tuning = stagesField(issues, path .. ".tuning", record.tuning)
		for id, stage in tuning do
			-- only owned stages can be fitted
			local best = math.min(stage, parts[id] or 0)
			tuning[id] = if best > 0 then best else nil
		end
		vehicles[vehicleId] = {
			loadout = loadoutField(issues, path .. ".loadout", record.loadout),
			plate = plate or "",
			odometer = numberField(issues, path .. ".odometer", record.odometer, 0, MAX_STAT, 0, false),
			pursuits = numberField(issues, path .. ".pursuits", record.pursuits, 0, MAX_STAT, 0, true),
			parts = parts,
			tuning = tuning,
			style = styleField(issues, path .. ".style", record.style),
			builds = buildsField(issues, path .. ".builds", vehicleId, record.builds),
		}
	end
	return vehicles
end

-- string -> true set (owned items).
local function flagSetField(issues: Issues, path: string, value: any, maxEntries: number): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if value == nil then
		return set
	end
	if type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
		return set
	end
	local count = 0
	for key, flag in value do
		if isId(key, 48) and flag == true and count < maxEntries then
			set[key] = true
			count += 1
		elseif flag ~= false then
			table.insert(issues, path .. ": invalid entry dropped")
		end
	end
	return set
end

-- string -> non-negative number map (stats, achievements, products).
local function numberMapField(
	issues: Issues,
	path: string,
	value: any,
	maxEntries: number,
	max: number
): { [string]: number }
	local map: { [string]: number } = {}
	if value == nil then
		return map
	end
	if type(value) ~= "table" then
		table.insert(issues, path .. ": not a table")
		return map
	end
	local count = 0
	for key, number in value do
		if isId(key, 48) and isFinite(number) and count < maxEntries then
			if number < 0 or number > max then
				table.insert(issues, path .. "." .. key .. ": out of range")
			end
			map[key] = math.clamp(number, 0, max)
			count += 1
		else
			table.insert(issues, path .. ": invalid entry dropped")
		end
	end
	return map
end

local function platesField(issues: Issues, value: any): { [string]: string }
	local plates: { [string]: string } = {}
	if value == nil then
		return plates
	end
	if type(value) ~= "table" then
		table.insert(issues, "plates: not a table")
		return plates
	end
	local count = 0
	for vehicleId, text in value do
		if
			isId(vehicleId, 48)
			and type(text) == "string"
			and #text <= 8
			and string.find(text, "[^A-Z0-9 ]") == nil
			and count < MAX_VEHICLES
		then
			plates[vehicleId] = text
			count += 1
		else
			table.insert(issues, "plates: invalid entry dropped")
		end
	end
	return plates
end

local function dailyField(
	issues: Issues,
	value: any
): { day: number, streak: number, lastDutyDay: number, challenges: { Types.DailyChallenge } }
	local daily = { day = 0, streak = 0, lastDutyDay = 0, challenges = {} :: { Types.DailyChallenge } }
	if value == nil then
		return daily
	end
	if type(value) ~= "table" then
		table.insert(issues, "daily: not a table")
		return daily
	end
	daily.day = numberField(issues, "daily.day", value.day, 0, 1e7, 0, true)
	daily.streak = numberField(issues, "daily.streak", value.streak, 0, 100_000, 0, true)
	daily.lastDutyDay = numberField(issues, "daily.lastDutyDay", value.lastDutyDay, 0, 1e7, 0, true)
	if value.challenges ~= nil then
		local valid = type(value.challenges) == "table" and #value.challenges <= MAX_CHALLENGES
		if valid then
			for index, challenge in value.challenges do
				if
					type(index) ~= "number"
					or type(challenge) ~= "table"
					or not isId(challenge.id, 32)
					or not isFinite(challenge.goal)
					or challenge.goal <= 0
					or not isFinite(challenge.progress)
					or challenge.progress < 0
					or not isFinite(challenge.rewardCredits)
					or challenge.rewardCredits < 0
					or challenge.rewardCredits > Economy.MaxGrantCredits
					or not isFinite(challenge.rewardXp)
					or challenge.rewardXp < 0
					or challenge.rewardXp > Economy.MaxGrantXp
					or type(challenge.claimed) ~= "boolean"
				then
					valid = false
					break
				end
			end
		end
		if valid then
			for _, challenge in value.challenges do
				table.insert(daily.challenges, {
					id = challenge.id,
					goal = challenge.goal,
					progress = math.min(challenge.progress, challenge.goal),
					rewardCredits = math.floor(challenge.rewardCredits),
					rewardXp = math.floor(challenge.rewardXp),
					claimed = challenge.claimed,
				})
			end
		else
			-- An unreadable set is dropped; the next refresh rolls today's set.
			table.insert(issues, "daily.challenges: invalid, reset")
			daily.day = 0
		end
	end
	return daily
end

local function receiptsField(issues: Issues, value: any): { string }
	local receipts: { string } = {}
	if value == nil then
		return receipts
	end
	if type(value) ~= "table" then
		table.insert(issues, "receipts: not a table")
		return receipts
	end
	for index, id in value do
		if type(index) == "number" and type(id) == "string" and #id > 0 and #id <= 128 then
			table.insert(receipts, id)
		else
			table.insert(issues, "receipts: invalid entry dropped")
		end
	end
	while #receipts > Monetization.ReceiptHistory do
		table.remove(receipts, 1)
	end
	return receipts
end

local function boardsField(issues: Issues, value: any): { [string]: ProfileTemplate.BoardRecord }
	local boards: { [string]: ProfileTemplate.BoardRecord } = {}
	if value == nil then
		return boards
	end
	if type(value) ~= "table" then
		table.insert(issues, "boards: not a table")
		return boards
	end
	local count = 0
	for boardId, record in value do
		if
			isId(boardId, 48)
			and type(record) == "table"
			and isFinite(record.week)
			and isFinite(record.weekly)
			and isFinite(record.total)
			and count < MAX_BOARDS
		then
			boards[boardId] = {
				week = math.floor(record.week),
				weekly = math.clamp(math.floor(record.weekly), 0, MAX_STAT),
				total = math.clamp(math.floor(record.total), 0, MAX_STAT),
			}
			count += 1
		else
			table.insert(issues, "boards: invalid entry dropped")
		end
	end
	return boards
end

local function validate(data: any, now: number): (Profile, Issues)
	local issues: Issues = {}

	local xp = numberField(issues, "xp", data.xp, 0, Ranks.MaxXp, 0, true)
	local credits = numberField(issues, "credits", data.credits, 0, Economy.MaxCredits, 0, true)

	local vehicles = vehiclesField(issues, data.vehicles)
	-- Reconcile: the free starters are always owned.
	for _, vehicleId in VehicleCatalog.starterIds do
		if vehicles[vehicleId] == nil then
			vehicles[vehicleId] = ProfileTemplate.newVehicle()
		end
	end
	local activeVehicle = data.activeVehicle
	if type(activeVehicle) ~= "string" then
		if activeVehicle ~= nil then
			table.insert(issues, "activeVehicle: not a string")
		end
		activeVehicle = ""
	end
	if vehicles[activeVehicle] == nil or VehicleCatalog.get(activeVehicle) == nil then
		-- not owned, or no longer in the catalogue: fall back to a starter
		activeVehicle = VehicleCatalog.starterIds[1] or ""
	end

	local tutorial = { completed = false, step = "" }
	if type(data.tutorial) == "table" then
		tutorial.completed = data.tutorial.completed == true
		if isId(data.tutorial.step, 32) then
			tutorial.step = data.tutorial.step
		elseif data.tutorial.step ~= nil and data.tutorial.step ~= "" then
			table.insert(issues, "tutorial.step: invalid")
		end
	elseif data.tutorial ~= nil then
		table.insert(issues, "tutorial: not a table")
	end

	local createdAt = numberField(issues, "createdAt", data.createdAt, 0, 1e11, now, false)
	if createdAt == 0 then
		createdAt = now
	end

	local profile: Profile = {
		version = ProfileTemplate.VERSION,
		createdAt = createdAt,
		lastSeenAt = numberField(issues, "lastSeenAt", data.lastSeenAt, 0, 1e11, now, false),
		playtime = numberField(issues, "playtime", data.playtime, 0, MAX_PLAYTIME, 0, false),
		sessions = numberField(issues, "sessions", data.sessions, 0, 1e9, 0, true),
		xp = xp,
		credits = credits,
		prestige = RankMath.prestigeForXp(xp),
		conduct = numberField(
			issues,
			"conduct",
			data.conduct,
			Economy.Conduct.min,
			Economy.Conduct.max,
			Economy.StartingConduct,
			false
		),
		vehicles = vehicles,
		activeVehicle = activeVehicle,
		items = flagSetField(issues, "items", data.items, MAX_ITEMS),
		plates = platesField(issues, data.plates),
		settings = SettingsSchema.sanitize(data.settings),
		stats = numberMapField(issues, "stats", data.stats, MAX_STATS, MAX_STAT),
		achievements = numberMapField(issues, "achievements", data.achievements, MAX_ACHIEVEMENTS, 1e11),
		daily = dailyField(issues, data.daily),
		tutorial = tutorial,
		receipts = receiptsField(issues, data.receipts),
		products = numberMapField(issues, "products", data.products, 256, 1e6),
		boards = boardsField(issues, data.boards),
	}
	-- A custom plate only makes sense for an owned vehicle.
	for vehicleId in profile.plates do
		if profile.vehicles[vehicleId] == nil then
			profile.plates[vehicleId] = nil
		end
	end
	return profile, issues
end

--------------------------------------------------------------------------
-- Public
--------------------------------------------------------------------------

-- Turns raw saved data into a trusted profile. Never throws, never mutates
-- `raw`. `now` is the current unix time.
function ProfileSchema.load(raw: any, now: number): LoadResult
	if raw == nil or (type(raw) == "table" and next(raw) == nil) then
		return { status = "new", profile = ProfileTemplate.new(now), issues = {} }
	end

	local function corrupt(reason: string, fromVersion: number?): LoadResult
		return { status = "corrupt", profile = ProfileTemplate.new(now), issues = { reason }, fromVersion = fromVersion }
	end

	if type(raw) ~= "table" then
		return corrupt("profile is a " .. typeof(raw) .. ", not a table")
	end

	local coreReadable = isFinite(raw.xp) and isFinite(raw.credits) and type(raw.vehicles) == "table"
	local version = raw.version
	local versionIssue: string? = nil
	if not isFinite(version) or version % 1 ~= 0 or version < 1 then
		if not coreReadable then
			return corrupt("no version and no readable xp / credits / vehicles")
		end
		-- A profile whose economy is intact but whose version field is damaged
		-- is treated as the oldest schema and upgraded from there.
		version = 1
		versionIssue = "version: missing or invalid, assumed 1"
	end
	if version > ProfileTemplate.VERSION then
		return {
			status = "newer",
			profile = nil,
			issues = {
				string.format(
					"saved by schema version %d, this build understands %d",
					version,
					ProfileTemplate.VERSION
				),
			},
			fromVersion = version,
		}
	end

	local data = deepCopy(raw, 0)
	local fromVersion = version
	local migrated = false
	while version < ProfileTemplate.VERSION do
		local migrate = ProfileSchema.migrations[version]
		if not migrate then
			return corrupt("no migration from version " .. tostring(version), fromVersion)
		end
		local ok, err = pcall(migrate, data)
		if not ok then
			return corrupt("migration " .. tostring(version) .. " failed: " .. tostring(err), fromVersion)
		end
		version += 1
		migrated = true
	end

	if not (isFinite(data.xp) and isFinite(data.credits) and type(data.vehicles) == "table") then
		return corrupt("unreadable xp / credits / vehicles", fromVersion)
	end

	local ok, profile, issues = pcall(validate, data, now)
	if not ok then
		return corrupt("validation failed: " .. tostring(profile), fromVersion)
	end
	if versionIssue then
		table.insert(issues, 1, versionIssue)
	end
	local status: Status = if #issues > 0 then "repaired" elseif migrated then "migrated" else "ok"
	return { status = status, profile = profile, issues = issues, fromVersion = fromVersion }
end

-- The snapshot of a profile its owner's client may see. Always a deep copy,
-- so later changes to the profile never leak into something already sent.
function ProfileSchema.toPublic(profile: Profile, session: SessionInfo?): Types.PublicProfile
	local progress = RankMath.progress(profile.xp)
	return {
		xp = profile.xp,
		rank = progress.rank,
		rankTitle = progress.title,
		xpIntoRank = progress.xpIntoRank,
		xpForNextRank = progress.xpForNextRank,
		credits = profile.credits,
		prestige = progress.prestige,
		conduct = profile.conduct,
		vehicles = deepCopy(profile.vehicles, 0),
		activeVehicle = profile.activeVehicle,
		items = deepCopy(profile.items, 0),
		passes = if session then deepCopy(session.passes, 0) else {},
		settings = deepCopy(profile.settings, 0),
		stats = deepCopy(profile.stats, 0),
		achievements = deepCopy(profile.achievements, 0),
		daily = {
			day = profile.daily.day,
			streak = profile.daily.streak,
			challenges = deepCopy(profile.daily.challenges, 0),
		},
		tutorial = { completed = profile.tutorial.completed, step = profile.tutorial.step },
		garageSlots = if session then session.garageSlots else Monetization.GarageSlots.base,
	}
end

return ProfileSchema
