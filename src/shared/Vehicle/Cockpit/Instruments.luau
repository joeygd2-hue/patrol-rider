--!strict
--[[
	Instruments — what a car's gauges show, from the simulation state.

	Pure: no instances. `new` when the driver gets in, `step` every frame;
	the cluster views draw the returned Reading. Frame-rate independent
	(closed-form springs).

	  rpm      needle with inertia; at the limiter it flutters like fuel cuts
	  startup  the needles swing to the end of the scale and back, every
	           warning lamp lights (Config/CockpitConfig.Startup)
	  odometer the `OdometerMiles` attribute plus the distance driven since it
	           was last written; it never runs backwards by a small correction
	  fuel, temperature   ambience, no gameplay effect
]]

local Shared = script.Parent.Parent.Parent
local CockpitConfig = require(Shared.Config.CockpitConfig)
local Spring = require(Shared.Core.Spring)
local Units = require(Shared.Core.Units)

export type Scale = { redline: number, rpmMax: number, speedMax: number }
export type Input = {
	speed: number, -- signed forward speed, studs/s
	rpm: number,
	gear: number, -- -1 reverse, 0 neutral, 1..n
	throttle: number,
	brake: number,
	handbrake: boolean,
	manual: boolean, -- the driver shifts
}
export type Reading = {
	rpm: number, -- needle, rpm
	rpmFraction: number, -- 0..1 of the dial
	speed: number, -- needle, mph
	speedFraction: number,
	limiter: boolean, -- at the rev limiter
	selector: string, -- "P" | "R" | "N" | "D" | "M"
	gear: string, -- "P" "R" "N" "1".."9"
	odometer: number, -- miles
	trip: number, -- miles since getting in
	fuel: number, -- 0..1
	temperature: number, -- 0..1 (0.5 = working temperature)
	lampTest: boolean, -- every warning lamp lit
	booting: boolean, -- needles still sweeping
}
export type State = {
	scale: Scale,
	age: number,
	rpm: any,
	speed: any,
	base: number, -- miles in the attribute
	since: number, -- miles driven since the attribute was written
	shown: number, -- highest odometer value shown
	trip: number,
	fuelStart: number,
	load: any,
	flutter: number,
	reading: Reading,
}

local Instruments = {}

local MILE = 1609.344 / Units.METERS_PER_STUD -- studs

-- Dial ends for a car: rpm to the next full thousand above the redline,
-- speed to the next 20 mph above the top speed. Pure.
function Instruments.scale(redline: number, topSpeed: number): Scale
	return {
		redline = redline,
		rpmMax = math.ceil((redline + 400) / 1000) * 1000,
		speedMax = math.max(math.ceil((Units.toMph(topSpeed) + 6) / 20) * 20, 120),
	}
end

-- A fresh cluster. `seed` (0..1) varies the fuel level between cars.
function Instruments.new(scale: Scale, cluster: string, odometerMiles: number, seed: number): State
	local tune = CockpitConfig.Needles.rpm[cluster] or CockpitConfig.Needles.rpm.digital
	local speedTune = CockpitConfig.Needles.speed
	return {
		scale = scale,
		age = 0,
		rpm = Spring.new(0, tune[1], tune[2]),
		speed = Spring.new(0, speedTune[1], speedTune[2]),
		base = odometerMiles,
		since = 0,
		shown = odometerMiles,
		trip = 0,
		fuelStart = 0.62 + 0.36 * math.clamp(seed, 0, 1),
		load = Spring.new(0, 0.08, 1),
		flutter = 0,
		reading = {
			rpm = 0,
			rpmFraction = 0,
			speed = 0,
			speedFraction = 0,
			limiter = false,
			selector = "P",
			gear = "P",
			odometer = odometerMiles,
			trip = 0,
			fuel = 1,
			temperature = 0,
			lampTest = true,
			booting = true,
		},
	}
end

-- The server wrote a new `OdometerMiles`.
function Instruments.setOdometer(state: State, miles: number)
	if miles ~= miles or miles < 0 then
		return
	end
	state.base = miles
	state.since = 0
	if math.abs(miles - state.shown) > 1 then
		state.shown = miles -- a different car or a real correction
	end
end

-- Start-up sweep position 0..1 at `age` seconds, nil once it is over. Pure.
function Instruments.sweep(age: number): number?
	local s = CockpitConfig.Startup
	local function ease(t: number): number
		return t * t * (3 - 2 * t)
	end
	if age < s.up then
		return ease(age / s.up)
	elseif age < s.up + s.hold then
		return 1
	elseif age < s.up + s.hold + s.down then
		return 1 - ease((age - s.up - s.hold) / s.down)
	end
	return nil
end

-- Gear text and selector position. Pure.
function Instruments.gearText(gear: number, parked: boolean, manual: boolean): (string, string)
	if parked then
		return "P", "P"
	elseif gear < 0 then
		return "R", "R"
	elseif gear == 0 then
		return "N", "N"
	end
	return tostring(gear), if manual then "M" else "D"
end

-- Advances the gauges by dt seconds and returns the (reused) Reading.
function Instruments.step(state: State, input: Input, dt: number): Reading
	local reading, scale = state.reading, state.scale
	state.age += dt
	local mph = math.abs(Units.toMph(input.speed))

	-- rev counter
	local needles = CockpitConfig.Needles
	local limiter = input.throttle > 0.5 and input.rpm >= scale.redline * 0.985
	local target = input.rpm
	if limiter then
		state.flutter = (state.flutter + dt * needles.limiterHz) % 1
		target = scale.redline - needles.limiterDrop * state.flutter
	else
		state.flutter = 0
	end
	local sweep = Instruments.sweep(state.age)
	if sweep then
		-- the sweep eases into the live value so nothing jumps when it ends
		state.rpm:Snap(math.max(sweep * scale.rpmMax, target * math.min(state.age, 1)))
		state.speed:Snap(math.max(sweep * scale.speedMax, mph * math.min(state.age, 1)))
	else
		state.rpm.Target = target
		state.rpm:Step(dt)
		state.speed.Target = mph
		state.speed:Step(dt)
	end
	reading.rpm = math.clamp(state.rpm.Value, 0, scale.rpmMax)
	reading.speed = math.clamp(state.speed.Value, 0, scale.speedMax)
	reading.rpmFraction = reading.rpm / scale.rpmMax
	reading.speedFraction = reading.speed / scale.speedMax
	reading.limiter = limiter
	reading.booting = sweep ~= nil
	reading.lampTest = state.age < CockpitConfig.Startup.lamps

	local parked = input.throttle < 0.05 and mph < 0.6 and (input.handbrake or reading.lampTest)
	reading.gear, reading.selector = Instruments.gearText(input.gear, parked, input.manual)

	-- distance
	local miles = math.abs(input.speed) * dt / MILE
	state.since += miles
	state.trip += miles
	state.shown = math.max(state.shown, state.base + state.since)
	reading.odometer = state.shown
	reading.trip = state.trip

	-- ambience
	local ambience = CockpitConfig.Ambience
	reading.fuel = math.max(state.fuelStart - state.trip / ambience.fuelFullMiles, ambience.fuelReserve)
	state.load.Target = input.throttle
	local load = state.load:Step(dt)
	local warm = 1 - math.exp(-3 * state.age / ambience.warmUp)
	reading.temperature = ambience.tempCold
		+ (ambience.tempWorking - ambience.tempCold) * warm
		+ ambience.tempLoad * math.clamp(load, 0, 1) * warm
	return reading
end

-- "012345" for the odometer. Pure.
function Instruments.odometerText(miles: number): string
	return string.format("%06d", math.floor(math.max(miles, 0)) % 1000000)
end

-- "10:42 PM" from Lighting.ClockTime (hours). Pure.
function Instruments.clockText(hours: number): string
	local minutes = math.floor((hours % 24) * 60 + 1e-6)
	local h, m = minutes // 60, minutes % 60
	return string.format("%d:%02d %s", (h + 11) % 12 + 1, m, if h < 12 then "AM" else "PM")
end

return Instruments
