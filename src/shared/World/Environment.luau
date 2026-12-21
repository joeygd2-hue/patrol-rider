--!strict
--[[
	Environment — pure time-of-day and weather logic shared by WorldService
	(authoritative, publishes Workspace attributes) and EnvironmentController
	(local visuals).

		Environment.clockAt(serverTime)       -- 0..24, same on every peer
		Environment.isNight(clock)
		local weather = Environment.Weather.new(seed)
		weather:step(dt)                      -- advances the state machine
		weather.state, weather.wetness        -- "clear" | "overcast" | "rain" | "fog", 0..1
		Environment.lookFor(state, clock)     -- fog / atmosphere targets for visuals
]]

local Rng = require(script.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Config.WorldConfig)

export type WeatherState = "clear" | "overcast" | "rain" | "fog"

export type Weather = {
	state: WeatherState,
	remaining: number, -- seconds until the next transition
	wetness: number, -- 0..1, rises while raining
	step: (self: Weather, dt: number) -> boolean, -- true when the state changed
}

export type Look = {
	density: number, -- Atmosphere.Density
	haze: number,
	brightness: number, -- ColorCorrection brightness offset
	saturation: number,
	rain: number, -- rain particle rate scale 0..1
	clouds: number, -- Clouds.Cover
}

local Environment = {}

local TIME = WorldConfig.Time
local WEATHER = WorldConfig.Weather

-- Clock time (hours, 0..24) at a server time; pure, identical on every peer.
function Environment.clockAt(serverTime: number): number
	return (TIME.StartClock + serverTime * 24 / TIME.DayLength) % 24
end

-- True between dusk and dawn (street lights and windows on).
function Environment.isNight(clock: number): boolean
	return clock >= TIME.DuskClock or clock < TIME.DawnClock
end

local Weather = {}
Weather.__index = Weather

local function durationFor(rng: Rng.Rng, state: WeatherState): number
	local mean = (WEATHER.duration :: any)[state] :: number
	return mean * rng:Range(0.6, 1.4)
end

-- A weather state machine; deterministic for a seed.
function Weather.new(seed: number, initial: WeatherState?): Weather
	local rng = Rng.new(seed)
	local state: WeatherState = initial or "clear"
	local self = setmetatable({ state = state, remaining = durationFor(rng, state), wetness = 0, _rng = rng }, Weather)
	return (self :: any) :: Weather
end

function Weather.step(self: any, dt: number): boolean
	local changed = false
	self.remaining -= dt
	if self.remaining <= 0 then
		local row = (WEATHER.transitions :: any)[self.state] :: { [string]: number }
		local options: { WeatherState } = {}
		local weights: { number } = {}
		for _, name in WEATHER.states do
			local weight = row[name] or 0
			if weight > 0 then
				table.insert(options, name :: WeatherState)
				table.insert(weights, weight)
			end
		end
		self.state = self._rng:PickWeighted(options, weights)
		self.remaining = durationFor(self._rng, self.state)
		changed = true
	end
	if self.state == "rain" then
		self.wetness = math.min(1, self.wetness + WEATHER.wetnessRate * dt)
	else
		self.wetness = math.max(0, self.wetness - WEATHER.dryRate * dt)
	end
	return changed
end

Environment.Weather = Weather

local LOOKS: { [string]: Look } = {
	clear = { density = 0.28, haze = 0.6, brightness = 0, saturation = 0.05, rain = 0, clouds = 0.35 },
	overcast = { density = 0.36, haze = 1.6, brightness = -0.03, saturation = -0.1, rain = 0, clouds = 0.85 },
	rain = { density = 0.42, haze = 2.2, brightness = -0.05, saturation = -0.15, rain = 1, clouds = 0.95 },
	fog = { density = 0.62, haze = 3.2, brightness = -0.02, saturation = -0.2, rain = 0, clouds = 0.7 },
}

-- Visual targets for a weather state (clock reserved for night tweaks).
function Environment.lookFor(state: string, _clock: number): Look
	return LOOKS[state] or LOOKS.clear
end

return Environment
