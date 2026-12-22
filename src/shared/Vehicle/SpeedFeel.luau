--!strict
--[[
	SpeedFeel — what the camera does when the car's speed CHANGES. The steady
	framing (Vehicle/ChaseCamera) already matches the owner's recording; this
	adds the jolt on top of it:

		accelerate   the car runs away from the camera, the view widens
		upshift      a short gap in the push, then a shove
		boost        a shove
		brake        the car comes back at the camera, the view narrows
		top end      a fine tremble that grows with speed

	One underdamped spring follows the forward acceleration (measured from the
	speed, smoothed); shoves are impulses on it. Springs are closed-form, so
	it feels the same at 30 and 240 FPS. Numbers: Config/VehicleLooks.Camera.feel.

		local feel = SpeedFeel.new(def.zeroToSixty)
		local kick = feel:step(speed, gear, throttle, boosting, dt)
		-- kick.distance (studs, + = further back), kick.fov (degrees)
]]

local Spring = require(script.Parent.Parent.Core.Spring)
local Units = require(script.Parent.Parent.Core.Units)
local VehicleLooks = require(script.Parent.Parent.Config.VehicleLooks)

local FEEL = VehicleLooks.Camera.feel
local SIXTY = Units.fromMph(60)

export type Kick = {
	surge: number, -- -1 (full braking) .. 1 (full launch); a shove goes a little past it
	distance: number, -- studs to add to the eye's distance
	fov: number, -- degrees to add to the field of view
}

local SpeedFeel = {}
SpeedFeel.__index = SpeedFeel

-- Acceleration that gives this car the full reaction: between the common
-- value and the car's own launch, so a slow car still kicks from a
-- standstill and a fast one kicks harder and for longer. Pure.
function SpeedFeel.fullFor(zeroToSixty: number): number
	local own = SIXTY / math.max(zeroToSixty, 1) * FEEL.launchPeak
	return FEEL.fullAcceleration * (own / FEEL.fullAcceleration) ^ FEEL.ownShare
end

-- Share of the full reaction for a forward acceleration in studs/s^2. Eases
-- in, so cruising and small throttle changes stay calm. Pure.
function SpeedFeel.target(acceleration: number, fullAcceleration: number?): number
	local full = if acceleration >= 0 then fullAcceleration or FEEL.fullAcceleration else FEEL.fullBraking
	local share = math.min(math.abs(acceleration) / full, 1)
	local eased = share * share * (3 - 2 * share)
	return if acceleration >= 0 then eased else -eased
end

-- Camera offsets for a surge value. Pure.
function SpeedFeel.kick(surge: number): Kick
	if surge >= 0 then
		return { surge = surge, distance = surge * FEEL.launchDistance, fov = surge * FEEL.launchFov }
	end
	return { surge = surge, distance = surge * FEEL.brakeDistance, fov = surge * FEEL.brakeFov }
end

-- Tremble amplitude in studs at `mph` (0 below FEEL.trembleFrom). Pure.
function SpeedFeel.tremble(mph: number): number
	local share = math.clamp((math.abs(mph) - FEEL.trembleFrom) / (FEEL.trembleFull - FEEL.trembleFrom), 0, 1)
	return FEEL.trembleStuds * share * share
end

function SpeedFeel.new(zeroToSixty: number?): any
	local self = setmetatable({}, SpeedFeel) :: any
	self.full = if zeroToSixty then SpeedFeel.fullFor(zeroToSixty) else FEEL.fullAcceleration
	self.acceleration = Spring.new(0, FEEL.senseFrequency, 1)
	self.surge = Spring.new(0, FEEL.frequency, FEEL.damping)
	self.lastSpeed = nil
	self.lastGear = 0
	self.wasBoosting = false
	return self
end

function SpeedFeel.step(self: any, speed: number, gear: number, throttle: number, boosting: boolean, dt: number): Kick
	if dt <= 0 then
		return SpeedFeel.kick(self.surge.Value)
	end
	local last: number = self.lastSpeed or speed
	self.lastSpeed = speed
	-- forwards only: rolling back out of a crash is not a launch
	local raw = (math.max(speed, 0) - math.max(last, 0)) / dt
	-- a crash or a recover is not braking: the impact shake covers that
	if math.abs(raw) > FEEL.ignoreAbove then
		raw = 0
	end
	self.acceleration.Target = raw
	self.surge.Target = SpeedFeel.target(self.acceleration:Step(dt), self.full)
	if gear > self.lastGear and self.lastGear >= 1 and throttle > 0.5 then
		self.surge:Impulse(FEEL.shiftShove)
	end
	self.lastGear = gear
	if boosting and not self.wasBoosting then
		self.surge:Impulse(FEEL.boostShove)
	end
	self.wasBoosting = boosting
	local surge = self.surge:Step(dt)
	return SpeedFeel.kick(math.clamp(surge, -FEEL.limit, FEEL.limit))
end

return SpeedFeel
