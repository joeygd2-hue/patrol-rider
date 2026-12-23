--!strict
--[[
	Environment — pure time-of-day and weather logic shared by WorldService
	(authoritative, publishes Workspace attributes) and EnvironmentController
	(local visuals).

		Environment.clockAt(serverTime)       -- 0..24, same on every peer (warped day)
		Environment.serverTimeFor(clock)      -- inverse: a server time showing `clock`
		Environment.isNight(clock)
		local weather = Environment.Weather.new(seed)
		weather:step(dt)                      -- advances the state machine
		weather.state, weather.wetness        -- "clear" | "overcast" | "rain" | "fog", 0..1
		Environment.lightingFor(clock, state) -- full lighting preset (keyframes x weather)
		Environment.apply(preset, targets)    -- writes a preset onto Lighting objects

	Lighting keyframes follow graphics notes 02/03 (night-first): every value
	is data in `Environment.KEYS` / `Environment.WEATHER` so the local session
	can tune numbers by eye without touching structure.
]]

local RunService = game:GetService("RunService")

local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local Rng = require(script.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Config.WorldConfig)
local Keys = require(script.Parent.EnvironmentKeys)

local IS_STUDIO = RunService:IsStudio()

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

-- Every lighting value the client blends (see EnvironmentKeys).
export type LightingPreset = Keys.LightingPreset

-- Instances a preset is written to (any may be missing).
export type Targets = {
	lighting: Lighting,
	atmosphere: Atmosphere?,
	bloom: BloomEffect?,
	grade: ColorCorrectionEffect?,
	rays: SunRaysEffect?,
	clouds: Clouds?,
}

export type Key = Keys.Key
export type WeatherMod = Keys.WeatherMod

local Environment = {}

local TIME = WorldConfig.Time
local WEATHER = WorldConfig.Weather

--------------------------------------------------------------------------
-- Clock (warped day, graphics note 03)
--------------------------------------------------------------------------

local WARP: { { number } } = TIME.Warp

-- Unwrapped clock at day progress u (0..1), before reduction mod 24.
local function warpClock(u: number): number
	for index = 1, #WARP - 1 do
		local a, b = WARP[index], WARP[index + 1]
		if u <= b[1] then
			return a[2] + (b[2] - a[2]) * (u - a[1]) / math.max(b[1] - a[1], 1e-9)
		end
	end
	return WARP[#WARP][2]
end

-- Day progress (0..1) at which the warped clock shows `clock`.
function Environment.progressFor(clock: number): number
	local first = WARP[1][2]
	local c = clock % 24
	while c < first do
		c += 24
	end
	for index = 1, #WARP - 1 do
		local a, b = WARP[index], WARP[index + 1]
		if c <= b[2] then
			return a[1] + (b[1] - a[1]) * (c - a[2]) / math.max(b[2] - a[2], 1e-9)
		end
	end
	return 0
end

local START_PROGRESS = Environment.progressFor(TIME.StartClock)

-- Clock time (hours, 0..24) at a server time; pure, identical on every peer.
-- The day is warped: night and golden hour last longer than noon.
function Environment.clockAt(serverTime: number): number
	if IS_STUDIO then
		local pinned = workspace:GetAttribute(GameConfig.DebugAttributes.Clock)
		if type(pinned) == "number" then
			return pinned % 24
		end
	end
	local u = (START_PROGRESS + serverTime / TIME.DayLength) % 1
	return warpClock(u) % 24
end

-- A server time in [0, DayLength) at which clockAt() shows `clock`.
function Environment.serverTimeFor(clock: number): number
	return ((Environment.progressFor(clock) - START_PROGRESS) % 1) * TIME.DayLength
end

-- Where the sun stands for a clock time. The engine puts it under the horizon
-- at 18:00 and before 06:00; then the painted sunset turns into one flat dark
-- red and cars into black shapes (Studio, 23 Dec). So it waits just above the
-- horizon while the sunset look is on and drops quickly after it.
local SUN = {
	{ 4.5, 4.5 },
	{ 5.2, 5.6 },
	{ 5.6, 6.2 },
	{ 6.6, 6.6 },
	{ 17.55, 17.55 },
	{ 18.75, 17.75 },
	{ 19.2, 18.6 },
	{ 19.8, 19.8 },
}
Environment.SUN_UP, Environment.SUN_DOWN = 6.05, 17.95 -- on this clock

function Environment.sunClock(clock: number): number
	for index = 2, #SUN do
		local a, b = SUN[index - 1], SUN[index]
		if clock >= a[1] and clock < b[1] then
			return a[2] + (b[2] - a[2]) * (clock - a[1]) / (b[1] - a[1])
		end
	end
	return clock
end

-- True between dusk and dawn (street lights and windows on).
function Environment.isNight(clock: number): boolean
	return clock >= TIME.DuskClock or clock < TIME.DawnClock
end

--------------------------------------------------------------------------
-- Weather state machine
--------------------------------------------------------------------------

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

-- Coarse weather targets (kept for callers that only need the weather part).
function Environment.lookFor(state: string, _clock: number): Look
	return LOOKS[state] or LOOKS.clear
end

--------------------------------------------------------------------------
-- Lighting keyframes (graphics notes 02, 03) — tune numbers, not structure
--------------------------------------------------------------------------

local preset = Keys.preset
local NIGHT = Keys.NIGHT
local KEYS = Keys.KEYS
local WEATHER_MODS = Keys.WEATHER
Environment.KEYS = KEYS
Environment.WEATHER = WEATHER_MODS

local NUMBER_FIELDS = {
	"brightness",
	"diffuse",
	"specular",
	"exposure",
	"softness",
	"atmoDensity",
	"atmoOffset",
	"atmoGlare",
	"atmoHaze",
	"atmoStart",
	"cloudCover",
	"cloudDensity",
	"bloomIntensity",
	"bloomSize",
	"bloomThreshold",
	"ccBrightness",
	"ccContrast",
	"ccSaturation",
	"sunRays",
	"sunSpread",
	"daylight",
	"stars",
	"rain",
}
local COLOR_FIELDS = { "ambient", "outdoor", "shiftTop", "atmoColor", "atmoDecay", "cloudColor", "ccTint" }
Environment.NUMBER_FIELDS = NUMBER_FIELDS
Environment.COLOR_FIELDS = COLOR_FIELDS

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Writes into `out` the blend a + (b - a) * alpha of every field.
function Environment.blendInto(out: LightingPreset, a: LightingPreset, b: LightingPreset, alpha: number): LightingPreset
	local o, pa, pb = out :: any, a :: any, b :: any
	for _, name in NUMBER_FIELDS do
		local x = pa[name] :: number
		o[name] = x + ((pb[name] :: number) - x) * alpha
	end
	for _, name in COLOR_FIELDS do
		o[name] = (pa[name] :: Color3):Lerp(pb[name] :: Color3, alpha)
	end
	out.wind = a.wind:Lerp(b.wind, alpha)
	return out
end

-- A fresh preset table (copy of the night key); for callers that blend in place.
function Environment.newPreset(): LightingPreset
	return Environment.blendInto(preset({}), NIGHT, NIGHT, 0)
end

-- The night preset (boot values; WorldService creates Lighting with these).
function Environment.nightPreset(): LightingPreset
	return Environment.newPreset()
end

-- Writes the preset for `clock` (hours) and weather `state` into `out`.
-- Pure apart from writing `out`; no allocation beyond Color3/Vector3 values.
function Environment.lightingInto(out: LightingPreset, clock: number, state: string): LightingPreset
	local c = clock % 24
	local a, b = KEYS[1], KEYS[#KEYS]
	for index = 1, #KEYS - 1 do
		if c <= KEYS[index + 1].t then
			a, b = KEYS[index], KEYS[index + 1]
			break
		end
	end
	local alpha = smooth(math.clamp((c - a.t) / math.max(b.t - a.t, 1e-6), 0, 1))
	Environment.blendInto(out, a.p, b.p, alpha)
	return Environment.weatherInto(out, state)
end

-- Applies weather `state` to a dry preset, in place.
function Environment.weatherInto(out: LightingPreset, state: string): LightingPreset
	local mod = WEATHER_MODS[state] or WEATHER_MODS.clear
	local day = out.daylight
	if mod.brightnessScale then
		out.brightness *= mod.brightnessScale
	end
	if mod.diffuseToDay then
		out.diffuse += (mod.diffuseToDay - out.diffuse) * day
	end
	out.ccSaturation += mod.saturationAdd or 0
	if mod.density then
		out.atmoDensity = mod.density
	end
	out.atmoDensity = math.clamp(out.atmoDensity + (mod.densityAdd or 0), 0, 1)
	out.atmoHaze += mod.hazeAdd or 0
	if mod.offset then
		out.atmoOffset = mod.offset
	end
	if mod.start then
		out.atmoStart = mod.start
	end
	if mod.atmoDay and mod.atmoNight then
		out.atmoColor = mod.atmoNight:Lerp(mod.atmoDay, day)
	end
	if mod.glareScale then
		out.atmoGlare *= mod.glareScale
	end
	if mod.sunRaysScale then
		out.sunRays *= mod.sunRaysScale
	end
	if mod.cloudCover then
		out.cloudCover = math.max(out.cloudCover, mod.cloudCover)
	end
	if mod.cloudDensity then
		out.cloudDensity = math.max(out.cloudDensity, mod.cloudDensity)
	end
	if mod.cloudDay and mod.cloudNight then
		out.cloudColor = mod.cloudNight:Lerp(mod.cloudDay, day)
	end
	if mod.stars then
		out.stars = mod.stars
	end
	out.rain = mod.rain
	out.wind = mod.wind
	return out
end

-- The full lighting preset for a clock time (hours) and weather state.
-- Pure: smoothstep between the surrounding keyframes, then weather modifiers.
function Environment.lightingFor(clock: number, state: string?): LightingPreset
	return Environment.lightingInto(preset({}), clock, state or "clear")
end

--------------------------------------------------------------------------
-- Lit windows and beacons (graphics notes 08, 13)
--------------------------------------------------------------------------

local WINDOWS = WorldConfig.Windows

-- (a * b) mod 2^32, exact in doubles (16-bit split keeps products < 2^53).
local function mul32(a: number, b: number): number
	local low, high = a % 65536, a // 65536
	return (low * b + ((high * b) % 65536) * 65536) % 4294967296
end

-- 32-bit integer mixer (xor-shift-multiply avalanche).
local function mix32(x: number): number
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7feb352d)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846ca68b)
	return bit32.bxor(x, bit32.rshift(x, 16))
end

-- Deterministic hash of a position (rounded to 0.5 studs) in [0, 1); each
-- salt gives an independent value. Pure and exact on every peer.
function Environment.hash01(position: Vector3, salt: number): number
	local x = math.floor(position.X * 2 + 0.5)
	local y = math.floor(position.Y * 2 + 0.5)
	local z = math.floor(position.Z * 2 + 0.5)
	local h = mix32((x * 73856093 + y * 19349663 + z * 83492791) % 4294967296)
	h = mix32(bit32.bxor(h, mul32(salt + 1, 0x9e3779b9)))
	return h / 4294967296
end

-- Mean fraction of windows lit at `clock` (hours); 0 by day.
function Environment.litFraction(clock: number): number
	if not Environment.isNight(clock) then
		return 0
	end
	local table_ = WINDOWS.lit
	local c = clock
	if c < table_[1][1] then
		c += 24
	end
	if c <= table_[1][1] then
		return table_[1][2]
	end
	for index = 1, #table_ - 1 do
		local a, b = table_[index], table_[index + 1]
		if c <= b[1] then
			return a[2] + (b[2] - a[2]) * (c - a[1]) / (b[1] - a[1])
		end
	end
	return table_[#table_][2]
end

-- Whether the window part at `position` is lit at `clock`, and its colour
-- index into WorldConfig.Windows.colors (warm / cool / TV). The subset is a
-- pure function of position and clock, so every client agrees.
function Environment.windowState(position: Vector3, clock: number): (boolean, number)
	local fraction = Environment.litFraction(clock)
	if fraction <= 0 then
		return false, 1
	end
	-- buildings vary around the mean: hash of the 64-stud cell the window is in
	local building = Environment.hash01(Vector3.new(math.floor(position.X / 64), 0, math.floor(position.Z / 64)), 7)
	local threshold = math.clamp(fraction + WINDOWS.spread * (building - 0.5), 0, 1)
	local lit = Environment.hash01(position, 1) < threshold
	local pick = Environment.hash01(position, 2)
	local mix = WINDOWS.mix
	local colorIndex = if pick < mix[1] then 1 elseif pick < mix[1] + mix[2] then 2 else 3
	return lit, colorIndex
end

-- Aviation beacon phase: true while the beacon is lit (blinks at beaconHz).
function Environment.beaconOn(serverTime: number): boolean
	return (serverTime * WINDOWS.beaconHz) % 1 < WINDOWS.beaconDuty
end

--------------------------------------------------------------------------
-- Wet roads (graphics note 09)
--------------------------------------------------------------------------

local WET = WorldConfig.Wet

-- Wetness (0..1) quantised to WorldConfig.Wet.steps steps (0, .25, .5, ...).
function Environment.wetStep(wetness: number): number
	local steps = WET.steps
	return math.floor(math.clamp(wetness, 0, 1) * steps + 0.5) / steps
end

-- Daylight (0..1) in RoadDay's steps, so roads are recoloured in few passes.
function Environment.dayStep(daylight: number): number
	local steps = WorldConfig.RoadDay.steps
	return math.floor(math.clamp(daylight, 0, 1) * steps + 0.5) / steps
end

-- Colour of a road or marking at a daylight step: `lift` (RoadDay) at full day.
function Environment.dayColor(base: Color3, lift: Vector3, step: number): Color3
	return Color3.new(
		math.min(base.R * (1 + (lift.X - 1) * step), 1),
		math.min(base.G * (1 + (lift.Y - 1) * step), 1),
		math.min(base.B * (1 + (lift.Z - 1) * step), 1)
	)
end

-- Colour of a surface whose dry colour is `dry` at a wetness step: blends
-- toward dry x factor.
function Environment.wetColor(dry: Color3, factor: number, step: number): Color3
	return dry:Lerp(Color3.new(dry.R * factor, dry.G * factor, dry.B * factor), step)
end

-- Where a lamp at `source` shows in a wet road at height `roadY` for an eye at
-- `eye`: rough asphalt draws its mirror image out from the lamp's foot to a
-- little short of the mirror point. Returns both ends (on the road), and the
-- width at each: as seen by the eye it stays the same, so it narrows toward
-- the camera. nil = the lamp is overhead or the eye is under the road.
function Environment.reflection(eye: Vector3, source: Vector3, roadY: number): (Vector3?, Vector3, number, number)
	local level = roadY + 0.06
	local foot = Vector3.new(source.X, level, source.Z)
	local toEye = Vector3.new(eye.X - source.X, 0, eye.Z - source.Z)
	local distance = toEye.Magnitude
	local above = eye.Y - roadY
	if distance < 4 or above < 0.5 then
		return nil, foot, 0, 0
	end
	local height = math.max(source.Y - roadY, 0.5)
	local mirror = distance * above / (above + height) -- from the eye
	local last = mirror * WET.streakPast
	local wide = math.clamp(height * WET.streakSpread, WET.streakWidth[1], WET.streakWidth[2])
	local narrow = math.max(wide * last / distance, WET.streakWidth[1] * 0.3)
	return foot, foot + toEye * ((distance - last) / distance), wide, narrow
end

-- Transparency of a reflection streak: 1 when dry, 1 - strength x wetness
-- (times the share of each of its layers).
function Environment.streakTransparency(wetness: number, strength: number): number
	if wetness < WET.minWetness then
		return 1
	end
	return 1 - WET.streakStrength * math.clamp(wetness, 0, 1) * math.clamp(strength, 0, 1)
end

-- Writes a preset onto Lighting and its effect objects (Sky stars and
-- GlobalWind are left to the caller, which changes them only on change).
-- Does not yield; touches only the instances it is given.
function Environment.apply(p: LightingPreset, targets: Targets)
	local lighting = targets.lighting
	lighting.Brightness = p.brightness
	lighting.Ambient = p.ambient
	lighting.OutdoorAmbient = p.outdoor
	lighting.ColorShift_Top = p.shiftTop
	lighting.EnvironmentDiffuseScale = p.diffuse
	lighting.EnvironmentSpecularScale = p.specular
	lighting.ExposureCompensation = p.exposure
	lighting.ShadowSoftness = p.softness
	local atmosphere = targets.atmosphere
	if atmosphere then
		atmosphere.Density = p.atmoDensity
		atmosphere.Offset = p.atmoOffset
		atmosphere.Color = p.atmoColor
		atmosphere.Decay = p.atmoDecay
		atmosphere.Glare = p.atmoGlare
		atmosphere.Haze = p.atmoHaze
		atmosphere.StartDistance = p.atmoStart
	end
	local clouds = targets.clouds
	if clouds then
		clouds.Cover = p.cloudCover
		clouds.Density = p.cloudDensity
		clouds.Color = p.cloudColor
	end
	local bloom = targets.bloom
	if bloom then
		bloom.Intensity = p.bloomIntensity
		bloom.Size = p.bloomSize
		bloom.Threshold = p.bloomThreshold
	end
	local grade = targets.grade
	if grade then
		grade.Brightness = p.ccBrightness
		grade.Contrast = p.ccContrast
		grade.Saturation = p.ccSaturation
		grade.TintColor = p.ccTint
	end
	local rays = targets.rays
	if rays then
		rays.Intensity = p.sunRays
		rays.Spread = p.sunSpread
	end
end

return Environment
