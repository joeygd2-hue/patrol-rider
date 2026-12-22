--!strict
--[[
	SkyChoice — the sky a player picked in the settings ("sky"). Lighting is
	local to each client, so everybody can drive under their own sky; "live"
	follows the server's day and weather. Rain falls for everyone whatever
	they picked, because it changes the grip on the road.

		SkyChoice.clock(choice, liveClock)              -- hours: sun, street lights, lit windows
		SkyChoice.weather(choice, liveWeather)          -- weather state shown
		SkyChoice.into(out, choice, liveClock, liveWeather)  -- writes the lighting preset

	The looks themselves are data in EnvironmentKeys.LOOKS.
]]

local Environment = require(script.Parent.Environment)
local Keys = require(script.Parent.EnvironmentKeys)

local SkyChoice = {}

SkyChoice.ORDER = { "sunset", "sunny", "cloudy", "night", "live" }

function SkyChoice.clock(choice: string, liveClock: number): number
	local look = Keys.LOOKS[choice]
	return if look then look.clock else liveClock
end

function SkyChoice.weather(choice: string, liveWeather: string): string
	if Keys.LOOKS[choice] == nil or liveWeather == "rain" then
		return liveWeather
	end
	return "clear"
end

function SkyChoice.into(
	out: Environment.LightingPreset,
	choice: string,
	liveClock: number,
	liveWeather: string
): Environment.LightingPreset
	local look = Keys.LOOKS[choice]
	if not look then
		return Environment.lightingInto(out, liveClock, liveWeather)
	end
	Environment.blendInto(out, look.p, look.p, 0)
	return Environment.weatherInto(out, SkyChoice.weather(choice, liveWeather))
end

return SkyChoice
