--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local Types = require(script.Parent.Parent.Types)

export type Profile = {
	version: number,
	createdAt: number,
	lastSeenAt: number,
	playtime: number, -- seconds on duty
	xp: number,
	credits: number,
	prestige: number,
	conduct: number, -- 0..100
	vehicles: { [string]: Types.OwnedVehicle },
	activeVehicle: string,
	items: { [string]: boolean },
	settings: Types.Settings,
	stats: Types.CareerStats,
	achievements: { [string]: number },
	daily: { day: number, streak: number, challenges: { Types.DailyChallenge } },
	tutorial: { completed: boolean, step: string },
}

local ProfileTemplate = {}

ProfileTemplate.VERSION = 1

function ProfileTemplate.defaultSettings(): Types.Settings
	return {
		transmission = "auto",
		speedUnit = "mph",
		cameraMode = "chase",
		masterVolume = 1,
		engineVolume = 0.8,
		sirenVolume = 0.7,
		radioVolume = 0.9,
		ambientVolume = 0.6,
		uiVolume = 0.8,
		radarTheme = "amber",
		radarAudio = true,
		radarThreshold = 15,
		dispatcher = "delta",
		subtitles = true,
		reducedFlashing = false,
		cameraShake = true,
		steeringAssist = true,
		graphicsLow = false,
	}
end

-- A brand-new profile. Every call returns fresh tables.
function ProfileTemplate.new(): Profile
	return {
		version = ProfileTemplate.VERSION,
		createdAt = 0,
		lastSeenAt = 0,
		playtime = 0,
		xp = 0,
		credits = 2500,
		prestige = 0,
		conduct = 70,
		vehicles = {
			sentinel = { loadout = {}, plate = "", odometer = 0, pursuits = 0 },
		},
		activeVehicle = "sentinel",
		items = {},
		settings = ProfileTemplate.defaultSettings(),
		stats = {},
		achievements = {},
		daily = { day = 0, streak = 0, challenges = {} },
		tutorial = { completed = false, step = "" },
	}
end

return ProfileTemplate
