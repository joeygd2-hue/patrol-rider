--!strict
--[[
	ChassisSteer — road-wheel angles from the driver's steering input.
	Pure numbers; called once per frame by ChassisSim.

	Two laws, blended by speed (spec.steering.blendFrom .. blendTo):

	  town      the stick commands a road-wheel angle: up to full lock, cut back
	            to the angle that holds the tightest turn plus some slip margin.
	  highway   the stick commands front tyre *slip*, that is sideways force:
	            the wheels follow the direction the front axle travels
	            (`follow`, the way caster does) and the input adds a slip angle
	            on top, at most the one that gives `gripAtSpeed` of the tyre's
	            peak. Response is immediate and proportional, and the steering
	            alone can never push the front tyres past their peak.

	Why: a neutral car's steady turn needs L·a/v² of wheel angle, half a degree
	for the full grip at 200 mph. With an angle command of about 10 degrees, the
	first 5 % of the stick already asked for everything the tyres had
	(docs/reports/vehicle-dynamics.md, 2026-12-22).

	Returns the left and right front wheel angles (radians, positive = right).
]]

local ChassisTypes = require(script.Parent.ChassisTypes)

type ChassisSpec = ChassisTypes.ChassisSpec
type ChassisState = ChassisTypes.ChassisState
type ChassisInput = ChassisTypes.ChassisInput

local ChassisSteer = {}

local DRIFT_FOLLOW = 0.92
local DRIFT_STICK = 0.75 -- share of the driver's wheel angle taken out in a held slide

local abs = math.abs
local atan = math.atan
local atan2 = math.atan2
local max = math.max
local min = math.min
local clamp = math.clamp

-- Share of the highway law at a forward speed (studs/s): 0 town .. 1 highway.
function ChassisSteer.highway(d: any, forward: number): number
	local x = clamp((forward - d.steerFrom) / d.steerRange, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Front slip angle (radians) full stick asks for at a speed (studs/s).
function ChassisSteer.slipDemand(d: any, wheelbase: number, forward: number, gravity: number): number
	local fast = clamp((forward - d.steerFrom - d.steerRange) / d.steerFastRange, 0, 1)
	local front = d.steerSlip + (d.steerSlipFast - d.steerSlip) * fast
	-- the part of the turn's own geometry that following the front axle does not supply
	local accel = (d.steerAccel + (d.steerAccelFast - d.steerAccel) * fast) * gravity
	return front + (1 - d.steerFollow) * max(0, wheelbase * accel / max(forward * forward, 1) - front)
end

function ChassisSteer.update(
	spec: ChassisSpec,
	state: ChassisState,
	input: ChassisInput,
	forward: number,
	sideFront: number,
	sideRear: number,
	gravity: number,
	dt: number
): (number, number)
	local d = spec.derived
	local geometry = spec.geometry
	local speed = abs(forward)
	local lock: number = d.lock
	local available = lock
	if speed > 5 then
		-- Angle that holds the tightest turn the tyres can make at this
		-- speed, plus a margin past the peak slip angle.
		available = min(lock, atan(geometry.wheelbase * d.frontGrip * gravity / (speed * speed)) + d.speedSlip)
	end
	local assist = if input.steerAssist == nil then true else input.steerAssist
	local highway = if forward > 0 then ChassisSteer.highway(d, forward) else 0
	if highway > 0 then
		available += highway * (ChassisSteer.slipDemand(d, geometry.wheelbase, forward, gravity) - available)
	end
	local request = input.steer
	if request ~= request then
		request = 0
	end
	local target = clamp(request, -1, 1) * available

	-- the driver's part is rate limited; the self-aligning part below is not
	local current = state.steer
	local returning = abs(target) < abs(current) or target * current < 0
	local step = (if returning then d.returnRate else d.steerRate) * dt
	current += clamp(target - current, -step, step)
	state.steer = current

	if forward > 12 then
		local frontAngle = atan2(sideFront, speed)
		local follow = 0
		if assist and d.counterSteer > 0 then
			-- Lean the front wheels into a slide.
			local rearSlip = abs(atan2(sideRear, speed))
			follow = d.counterSteer * clamp((rearSlip - 0.05) / 0.1, 0, 1)
		end
		local followFast = if assist then d.steerFollow else d.steerFollow * 0.5
		follow += (max(followFast, follow) - follow) * highway
		-- held slide: the wheels point where the car goes, the stick sets its angle
		local drift = state.drift
		follow += (max(DRIFT_FOLLOW, follow) - follow) * drift
		current *= 1 - DRIFT_STICK * drift
		current = clamp(current + follow * frontAngle, -lock, lock)
	end

	local left, right = current, current
	if abs(current) > 1e-4 then
		local magnitude = abs(current)
		local radius = geometry.wheelbase / math.tan(magnitude)
		local half = geometry.trackFront / 2
		local inner = atan(geometry.wheelbase / max(radius - half, 0.5))
		local outer = atan(geometry.wheelbase / (radius + half))
		local blend: number = d.ackermann
		inner = magnitude + (inner - magnitude) * blend
		outer = magnitude + (outer - magnitude) * blend
		if current > 0 then
			left, right = outer, inner
		else
			left, right = -inner, -outer
		end
	end
	return left, right
end

return ChassisSteer
