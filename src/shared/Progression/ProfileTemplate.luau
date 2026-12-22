--!strict
--[[
	ProfileTemplate — the shape of a player's persistent profile and what a
	brand-new one contains.

	This table is what gets saved (as JSON) under the player's DataStore key,
	so it holds plain data only: numbers, strings, booleans and string-keyed
	maps or arrays of those. Never put a Vector3, Color3, EnumItem, Instance or
	NaN in it.

	Derived values are NOT stored: rank comes from `xp` (Progression/RankMath),
	game-pass ownership is looked up live (it can lapse — research/05 §7.3).

	Validation, clamping and migration of loaded data: Progression/ProfileSchema.
	Bump VERSION and add a migration there whenever a field changes meaning.
]]

local Economy = require(script.Parent.Parent.Config.Economy)
local VehicleCatalog = require(script.Parent.Parent.Config.VehicleCatalog)
local Types = require(script.Parent.Parent.Types)
local SettingsSchema = require(script.Parent.SettingsSchema)

-- One leaderboard the player has a value on. For "sum" boards `weekly` is the
-- count inside week `week` and `total` the all-time count; for "best" boards
-- they are the best result of that week and the all-time best (encoded
-- integers, see Progression/Leaderboards).
export type BoardRecord = { week: number, weekly: number, total: number }

export type Profile = {
	version: number,
	createdAt: number, -- unix time of the first session
	lastSeenAt: number, -- unix time of the last save
	playtime: number, -- seconds connected
	sessions: number, -- times the profile was loaded
	xp: number,
	credits: number,
	prestige: number, -- derived from xp, stored for convenience
	conduct: number, -- 0..100
	vehicles: { [string]: Types.OwnedVehicle },
	activeVehicle: string,
	items: { [string]: boolean }, -- purchased / granted customization items
	plates: { [string]: string }, -- custom plate text as typed (normalised, unfiltered) per vehicle id
	settings: Types.Settings,
	stats: Types.CareerStats,
	achievements: { [string]: number }, -- id -> unlock unix time
	daily: { day: number, streak: number, lastDutyDay: number, challenges: { Types.DailyChallenge } },
	tutorial: { completed: boolean, step: string },
	receipts: { string }, -- developer-product PurchaseIds already granted (most recent last)
	products: { [string]: number }, -- product key -> times granted
	boards: { [string]: BoardRecord }, -- leaderboard base id -> own values
}

local ProfileTemplate = {}

-- Schema version written to new profiles.
--   1  walking skeleton (in memory only; summed `top_speed`)
--   2  first persisted schema: plates, receipts, products, boards, sessions,
--      daily.lastDutyDay; `top_speed` is a maximum
--   3  garage: parts, tuning, style and saved builds per vehicle
ProfileTemplate.VERSION = 3

-- Saved builds a vehicle record can hold (how many a player may use:
-- MonetizationService.garageSlots).
ProfileTemplate.MAX_BUILDS = 12
ProfileTemplate.MAX_BUILD_NAME = 20

-- Default settings. Every call returns a fresh table.
function ProfileTemplate.defaultSettings(): Types.Settings
	return SettingsSchema.defaults()
end

-- An untouched vehicle record.
function ProfileTemplate.newVehicle(): Types.OwnedVehicle
	return {
		loadout = {},
		plate = "",
		odometer = 0,
		pursuits = 0,
		parts = {},
		tuning = {},
		style = {},
		builds = {},
	}
end

-- A brand-new profile owning the free starter vehicles. `now` is a unix time
-- (defaults to 0; DataService passes the real time). Every call returns fresh
-- tables.
function ProfileTemplate.new(now: number?): Profile
	local vehicles: { [string]: Types.OwnedVehicle } = {}
	for _, vehicleId in VehicleCatalog.starterIds do
		vehicles[vehicleId] = ProfileTemplate.newVehicle()
	end
	local time = now or 0
	return {
		version = ProfileTemplate.VERSION,
		createdAt = time,
		lastSeenAt = time,
		playtime = 0,
		sessions = 0,
		xp = 0,
		credits = Economy.StartingCredits,
		prestige = 0,
		conduct = Economy.StartingConduct,
		vehicles = vehicles,
		activeVehicle = VehicleCatalog.starterIds[1] or "",
		items = {},
		plates = {},
		settings = SettingsSchema.defaults(),
		stats = {},
		achievements = {},
		daily = { day = 0, streak = 0, lastDutyDay = 0, challenges = {} },
		tutorial = { completed = false, step = "" },
		receipts = {},
		products = {},
		boards = {},
	}
end

return ProfileTemplate
