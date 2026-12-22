--!strict
--[[
	ChassisDrift — holds or catches a slide. Pure numbers; ChassisSim calls
	`engage` once a frame and `aid` every sub-step.

	The tyre model alone cannot be driven sideways on a keyboard: with full
	steps of steering the car either spun or snapped straight within a second
	(docs/reports/vehicle-dynamics.md, 2026-12-22 "slides"). So in a slide the
	driver commands the slide ANGLE instead of the front wheels alone.

	Traction control off, on the throttle:
	  no steering        settles at HOLD
	  into the slide     opens it, up to FULL
	  against the slide  closes it, and swings to the other side when held

	Off the throttle, or with traction control on after a pull of the
	handbrake, the angle asked for is zero: the car is caught. While the
	handbrake is held it turns freely (a full J-turn stays possible).

	Angle = nose to the right of the direction of travel, radians. The aid is a
	limited yaw torque plus a share of the speed the sideways tyres scrub off;
	it never makes the car faster than its engine does.
]]

local ChassisDrift = {}

local abs = math.abs
local atan2 = math.atan2
local clamp = math.clamp
local max = math.max
local sqrt = math.sqrt

ChassisDrift.HOLD = math.rad(27) -- angle kept without steering
ChassisDrift.OPEN = 1.6 -- a smaller slide grows to HOLD by itself; at 1 it slowly died
ChassisDrift.FULL = math.rad(43) -- angle at full steering into the slide
ChassisDrift.START = math.rad(7) -- a smaller angle is grip driving
ChassisDrift.READY = math.rad(13) -- the aid is fully in from here
ChassisDrift.LOST = math.rad(100) -- past this it is a spin
ChassisDrift.MIN_SPEED = 14 -- studs/s
ChassisDrift.FADE_FROM = 190 -- studs/s (119 mph): less help above, none at FADE_TO
ChassisDrift.FADE_TO = 270
ChassisDrift.IN_RATE = 9 -- 1/s
ChassisDrift.OUT_RATE = 3.5
ChassisDrift.ANGLE_RATE = 4.5 -- 1/s, how fast the angle goes to its target
ChassisDrift.YAW_RATE = 26 -- 1/s, how hard the yaw rate is followed
ChassisDrift.LIMIT = 1.8 -- strongest torque, share of the grip × half the wheelbase
ChassisDrift.KEEP = 0.6 -- share of the scrubbed speed given back at full throttle

-- Angle of the nose to the right of the direction of travel. Pure.
function ChassisDrift.angle(vbx: number, vbz: number): number
	return atan2(-vbx, -vbz)
end

-- The angle the driver asks for; `hold` 0 = catch the car, 1 = hold it. Pure.
function ChassisDrift.target(angle: number, steer: number, hold: number): number
	local base = clamp(angle * ChassisDrift.OPEN, -ChassisDrift.HOLD, ChassisDrift.HOLD)
	return hold * (base * (1 - abs(steer)) + steer * ChassisDrift.FULL)
end

-- How much of the slide is held at a throttle (0..1). Pure.
function ChassisDrift.hold(throttle: number): number
	return clamp(throttle / 0.3, 0, 1)
end

-- Next strength (0..1) of the aid. `angle`: slip angle of the rear axle (the
-- body's own angle is not zero in a slow, tight turn).
function ChassisDrift.engage(strength: number, on: boolean, angle: number, speed: number, dt: number): number
	local want = 0
	if on and speed > ChassisDrift.MIN_SPEED and abs(angle) < ChassisDrift.LOST then
		want = clamp((abs(angle) - ChassisDrift.START) / (ChassisDrift.READY - ChassisDrift.START), 0, 1)
		if strength > 0.5 and abs(angle) > ChassisDrift.START * 0.5 then
			want = max(want, 0.6) -- swinging from one side to the other passes zero
		end
		want *= 1 - clamp((speed - ChassisDrift.FADE_FROM) / (ChassisDrift.FADE_TO - ChassisDrift.FADE_FROM), 0, 1)
	end
	local rate = if want > strength then ChassisDrift.IN_RATE else ChassisDrift.OUT_RATE
	return strength + clamp(want - strength, -rate * dt, rate * dt)
end

--[[
	One sub-step. `fbx`, `fbz`: road force per unit mass in the body frame,
	`wby`: yaw rate (left positive), `grip`: friction × gravity,
	`half`: half the wheelbase, `inertia`: yaw inertia per unit mass.
	Returns the yaw torque and the force to add, per unit mass.
]]
function ChassisDrift.aid(
	strength: number,
	steer: number,
	hold: number,
	vbx: number,
	vbz: number,
	wby: number,
	fbx: number,
	fbz: number,
	grip: number,
	half: number,
	inertia: number
): (number, number, number)
	local square = vbx * vbx + vbz * vbz
	if square < 1 then
		return 0, 0, 0
	end
	local angle = atan2(-vbx, -vbz)
	local path = (fbx * vbz - vbx * fbz) / square -- turn rate of the direction of travel, left positive
	local wanted = path - ChassisDrift.ANGLE_RATE * (ChassisDrift.target(angle, steer, hold) - angle)
	local limit = ChassisDrift.LIMIT * grip * half
	local torque = clamp(ChassisDrift.YAW_RATE * (wanted - wby) * inertia, -limit, limit) * strength
	local speed = sqrt(square)
	local along = (fbx * vbx + fbz * vbz) / speed
	local back = 0
	if along < 0 then
		back = -along * ChassisDrift.KEEP * strength * hold / speed
	end
	return torque, back * vbx, back * vbz
end

return ChassisDrift
