--!strict
--[[
	SettingsDefs — every row of the settings screen, in list order: key, control
	kind, label, section, range or values, and the explanation the side panel
	shows when the row is focused. Pure data plus two helpers:

		SettingsDefs.get(key)            the def or nil
		SettingsDefs.text(def, value)    what the row shows for `value`
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DispatchLexicon = require(Shared.Config.DispatchLexicon)

local Layout = require(script.Parent.Layout)
local RadarViews = require(script.Parent.RadarViews)

local SettingsDefs = {}

export type Def = {
	key: string,
	kind: "slider" | "choice" | "toggle",
	label: string,
	section: number,
	min: number?,
	max: number?,
	step: number?,
	values: { any }?,
	names: { string }?,
	percent: boolean?,
	prefix: string?,
	help: string, -- the side panel's explanation
}

local function voices(): ({ string }, { string })
	local ids, names = {}, {}
	for _, voice in DispatchLexicon.voices do
		table.insert(ids, voice.id)
		table.insert(names, string.upper(voice.name))
	end
	return ids, names
end
local voiceIds, voiceNames = voices()

local function volume(key: string, label: string, help: string): Def
	return {
		key = key,
		kind = "slider",
		label = label,
		section = 1,
		min = 0,
		max = 1,
		step = 0.05,
		percent = true,
		help = help,
	}
end

SettingsDefs.SECTIONS = { "AUDIO", "DRIVING", "DISPLAY", "RADAR AND RADIO" }

SettingsDefs.DEFS = {
	volume("masterVolume", "Master volume", "Overall loudness of the game. Every other volume is a share of this one."),
	volume(
		"engineVolume",
		"Engine",
		"Your engine, turbo and tyres. Turn it down if sirens and the radio get lost under the engine at speed."
	),
	volume("sirenVolume", "Sirens", "Sirens and horns from every unit on the road, yours included."),
	volume(
		"radioVolume",
		"Radio",
		"The dispatcher and radio chatter. Turn it up if you miss calls in the middle of a pursuit."
	),
	volume("ambientVolume", "Ambient", "Traffic, wind, weather and the city around you."),
	volume("musicVolume", "Music", "Music in the menus. It turns down by itself while dispatch talks."),
	volume("uiVolume", "Interface", "Menu clicks, rewards and HUD alerts."),
	{
		key = "transmission",
		kind = "choice",
		label = "Transmission",
		section = 2,
		values = { "auto", "manual" },
		names = { "AUTOMATIC", "MANUAL" },
		help = "AUTOMATIC changes gear for you. MANUAL lets you shift yourself for more control out of corners.",
	},
	{
		key = "steeringAssist",
		kind = "toggle",
		label = "Steering assist",
		section = 2,
		help = "Smooths your steering and counters slides at speed. Turn it off once you can catch a slide yourself.",
	},
	{
		key = "tractionControl",
		kind = "toggle",
		label = "Traction control",
		section = 2,
		help = "ON keeps the tyres gripping and catches the car after the handbrake. OFF lets you slide: flick with the handbrake, stay on the gas, steer the angle. Key 4 while driving.",
	},
	{
		key = "cameraMode",
		kind = "choice",
		label = "Camera",
		section = 2,
		values = { "near", "chase", "cockpit", "hood", "bumper", "wheel", "cinematic" },
		names = { "CHASE", "FAR CHASE", "COCKPIT", "HOOD", "BUMPER", "WHEEL", "CINEMATIC" },
		help = "CHASE sits low and close behind the car, FAR CHASE shows more of the road. COCKPIT is the driver's seat. BUMPER and WHEEL ride just above the road.",
	},
	{
		key = "cameraShake",
		kind = "toggle",
		label = "Camera shake",
		section = 2,
		help = "Shake on bumps, hits and at top speed. Turn it off if on-screen motion makes you uneasy.",
	},
	{
		key = "speedUnit",
		kind = "choice",
		label = "Speed unit",
		section = 3,
		values = { "mph", "kph" },
		names = { "MPH", "KM/H" },
		help = "Speedometer, speed limits and radar readings in miles or kilometres per hour.",
	},
	{
		key = "sky",
		kind = "choice",
		label = "Sky",
		section = 3,
		values = { "sunset", "sunny", "cloudy", "night", "live" },
		names = { "SUNSET", "SUNNY", "CLOUDY", "NIGHT", "LIVE DAY" },
		help = "The sky over your own game; others keep theirs. LIVE DAY moves through day and night. Rain falls for everyone.",
	},
	{
		key = "hudStyle",
		kind = "choice",
		label = "HUD style",
		section = 3,
		values = { "full", "clean" },
		names = { "FULL", "CLEAN" },
		help = "CLEAN leaves one small gauge on the road view. The score strip, map and street sign come back during a highway run, a call or a pursuit.",
	},
	{
		key = "hudScale",
		kind = "slider",
		label = "HUD scale",
		section = 3,
		min = Layout.HUD_SCALE_MIN,
		max = Layout.HUD_SCALE_MAX,
		step = 0.05,
		percent = true,
		help = "Size of the driving HUD. Smaller leaves more of the road in view; larger is easier to read on a small screen.",
	},
	{
		key = "reducedFlashing",
		kind = "toggle",
		label = "Reduced flashing",
		section = 3,
		help = "Calms lightbars, strobes and screen flashes. Recommended if flashing light bothers you.",
	},
	{
		key = "graphicsLow",
		kind = "toggle",
		label = "Low graphics",
		section = 3,
		help = "Fewer effects and a shorter view distance for a steadier frame rate on older devices.",
	},
	{
		key = "radarTheme",
		kind = "choice",
		label = "Radar theme",
		section = 4,
		values = RadarViews.THEME_ORDER,
		names = { "AMBER", "CRIMSON", "EMERALD", "ICE" },
		help = "Colour of the radar unit's digit windows. Pick the one you read fastest at a glance.",
	},
	{
		key = "radarAudio",
		kind = "toggle",
		label = "Radar tones",
		section = 4,
		help = "A tone that rises with the target's speed, and a beep when the radar locks.",
	},
	{
		key = "radarThreshold",
		kind = "slider",
		label = "Auto-lock over limit",
		section = 4,
		min = 1,
		max = 60,
		step = 1,
		prefix = "+",
		help = "How far over the limit a car must be before the radar locks on to it by itself.",
	},
	{
		key = "dispatcher",
		kind = "choice",
		label = "Dispatcher voice",
		section = 4,
		values = voiceIds,
		names = voiceNames,
		help = "Whose voice reads calls on the radio.",
	},
	{
		key = "subtitles",
		kind = "toggle",
		label = "Radio subtitles",
		section = 4,
		help = "Writes every radio line on screen as it is spoken.",
	},
} :: { Def }

function SettingsDefs.get(key: string): Def?
	for _, def in SettingsDefs.DEFS do
		if def.key == key then
			return def
		end
	end
	return nil
end

-- The row's display text for `value` ("75%", "+15", "KM/H", "ON").
function SettingsDefs.text(def: Def, value: any): string
	if def.kind == "slider" then
		local number = if type(value) == "number" then value else def.min or 0
		return if def.percent
			then string.format("%d%%", math.floor(number * 100 + 0.5))
			else (def.prefix or "") .. tostring(math.floor(number + 0.5))
	elseif def.kind == "choice" then
		local values = def.values :: { any }
		local index = table.find(values, value) or 1
		local names = def.names
		return if names then names[index] else tostring(values[index])
	end
	return if value == true then "ON" else "OFF"
end

return SettingsDefs
