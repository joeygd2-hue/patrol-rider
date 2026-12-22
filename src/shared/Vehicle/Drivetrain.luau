--!strict
--[[
	Drivetrain — engine torque, gearbox logic and torque distribution.
	Pure numbers; torques are per unit of vehicle mass (studs²/s²).

	Gear numbers: -1 reverse, 0 neutral, 1..n forward.

	Automatic: shifts on road speed (not wheel speed, so wheelspin cannot
	make it hunt). Up at `upshift` rpm at full throttle and earlier on a
	light throttle; down when the lower gear would sit clearly below that
	point, which leaves a 14 % speed band between an upshift and the
	matching downshift. Holding the brake at a standstill selects reverse;
	in reverse the two pedals swap, so "brake" keeps driving the car
	backwards and "throttle" stops it and selects first again.

	Manual: the gear only changes on a request. Down-shifts that would
	over-rev the engine are refused; reverse can only be taken at walking
	pace.
]]

local ChassisTypes = require(script.Parent.ChassisTypes)

type ChassisState = ChassisTypes.ChassisState
type ChassisInput = ChassisTypes.ChassisInput

local Drivetrain = {}

local TAU = 2 * math.pi

-- Speed (studs/s) under which the car counts as stopped for gear selection.
Drivetrain.STOP_SPEED = 1.5
-- Seconds the brake must be held at a standstill before reverse engages.
Drivetrain.REVERSE_DWELL = 0.25
-- Seconds after a shift before the automatic may shift again.
Drivetrain.SHIFT_DWELL = 0.35

local function clamp01(value: number): number
	if value ~= value then
		return 0
	end
	return math.clamp(value, 0, 1)
end

-- Wide-open-throttle torque at an rpm (linear interpolation of the curve).
-- `torques` defaults to the engine's own curve.
function Drivetrain.curveTorque(d: any, rpm: number, values: { number }?): number
	local rpms: { number } = d.curveRpm
	local torques: { number } = values or d.curveTorque
	local count = #rpms
	if rpm <= rpms[1] then
		return torques[1]
	end
	if rpm >= rpms[count] then
		return torques[count]
	end
	for index = 2, count do
		local upper = rpms[index]
		if rpm <= upper then
			local lower = rpms[index - 1]
			local alpha = (rpm - lower) / (upper - lower)
			return torques[index - 1] + (torques[index] - torques[index - 1]) * alpha
		end
	end
	return torques[count]
end

-- Overall ratio (engine turns per wheel turn) of a gear; negative in
-- reverse, 0 in neutral.
function Drivetrain.ratio(d: any, gear: number): number
	if gear > 0 then
		return d.gearTotal[gear]
	elseif gear < 0 then
		return -d.reverseTotal
	end
	return 0
end

-- Engine rpm at a road speed (studs/s) in a forward gear.
function Drivetrain.roadRpm(d: any, gear: number, speed: number, radius: number): number
	return speed / radius * d.gearTotal[gear] * 60 / TAU
end

local function beginShift(d: any, state: ChassisState, gear: number)
	state.gear = gear
	state.shiftTimer = d.shiftTime
	state.shiftCooldown = d.shiftTime + Drivetrain.SHIFT_DWELL
end

-- Runs the gearbox logic once per frame. Returns the throttle and brake the
-- chassis should apply (they swap in reverse with the automatic).
function Drivetrain.update(
	d: any,
	state: ChassisState,
	input: ChassisInput,
	forwardSpeed: number,
	radius: number,
	dt: number
): (number, number)
	local throttle = clamp01(input.throttle)
	local brake = clamp01(input.brake)
	local gear = state.gear
	local count: number = d.gearCount
	state.shiftCooldown = math.max(0, state.shiftCooldown - dt)

	if input.manual then
		state.reverseTimer = 0
		if input.shiftUp and gear < count then
			beginShift(d, state, gear + 1)
		elseif input.shiftDown and gear > -1 then
			if gear >= 2 then
				local rpmLower = Drivetrain.roadRpm(d, gear - 1, math.abs(forwardSpeed), radius)
				if rpmLower < d.redline * 1.02 then
					beginShift(d, state, gear - 1)
				end
			elseif gear == 1 then
				beginShift(d, state, 0)
			elseif forwardSpeed < 3 then
				beginShift(d, state, -1)
			end
		end
		return throttle, brake
	end

	-- Automatic: direction selection.
	if gear == 0 then
		gear = 1
		state.gear = 1
	end
	if gear > 0 then
		if forwardSpeed < Drivetrain.STOP_SPEED and brake > 0.2 and throttle < 0.1 then
			state.reverseTimer += dt
			if state.reverseTimer >= Drivetrain.REVERSE_DWELL then
				state.reverseTimer = 0
				state.gear = -1
				state.shiftTimer = 0
				state.shiftCooldown = Drivetrain.SHIFT_DWELL
				return brake, throttle
			end
		else
			state.reverseTimer = 0
		end
	else
		state.reverseTimer = 0
		if forwardSpeed > -Drivetrain.STOP_SPEED and throttle > 0.2 and brake < 0.1 then
			state.gear = 1
			state.shiftTimer = 0
			state.shiftCooldown = Drivetrain.SHIFT_DWELL
			return throttle, brake
		end
		return brake, throttle
	end

	-- Automatic: ratio selection on road speed.
	if state.shiftCooldown <= 0 and state.shiftTimer <= 0 then
		local speed = math.max(forwardSpeed, 0)
		local upRpm = d.upshift * (0.62 + 0.38 * throttle)
		if gear < count and Drivetrain.roadRpm(d, gear, speed, radius) >= upRpm then
			beginShift(d, state, gear + 1)
		elseif gear > 1 then
			local downRpm = upRpm * (0.6 + 0.26 * throttle)
			if Drivetrain.roadRpm(d, gear - 1, speed, radius) <= downRpm then
				beginShift(d, state, gear - 1)
			end
		end
	end
	return throttle, brake
end

--[[
	Engine and clutch for one sub-step. `shaftOmega` is the speed of the
	driven wheels (rad/s, weighted by the torque split). Returns the torque
	delivered to the wheels in total (signed, per unit mass), the engine rpm,
	and the engine inertia reflected to the wheels (0 while the clutch slips
	or is open).
]]
function Drivetrain.engine(
	d: any,
	state: ChassisState,
	throttle: number,
	boostGain: number,
	shaftOmega: number,
	clutchOpen: boolean,
	h: number
): (number, number, number)
	local ratio = Drivetrain.ratio(d, state.gear)
	local idle: number = d.idle
	local redline: number = d.redline

	if ratio == 0 or clutchOpen then
		-- Free revving: the engine follows the throttle.
		local target = idle + throttle * (redline - idle)
		local rpm = state.rpm + (target - state.rpm) * (1 - math.exp(-7 * h))
		return 0, rpm, 0
	end

	local rpmWheels = shaftOmega * ratio * 60 / TAU
	local launch = idle + throttle * (d.stall - idle)
	local rpm = rpmWheels
	local slipping = false
	if rpm < launch then
		rpm = launch
		slipping = true
	end

	local torque
	if rpm >= redline then
		-- Rev limiter: fuel cut.
		torque = -d.engineBraking
		rpm = math.min(rpm, redline * 1.03)
	else
		torque = Drivetrain.curveTorque(d, rpm)
		if d.curveExtra then
			-- tuning parts: the added torque follows the throttle with the turbo's lag
			local blend = if d.spoolTime > 1e-3 then 1 - math.exp(-h / d.spoolTime) else 1
			state.spool += (throttle - state.spool) * blend
			torque += Drivetrain.curveTorque(d, rpm, d.curveExtra) * state.spool
		end
		torque *= throttle * boostGain
		if not slipping then
			local driven = math.clamp((rpmWheels - idle) / idle, 0, 1)
			torque -= (1 - throttle) * d.engineBraking * (rpm / redline) * driven
		end
	end

	local reflected = if slipping then 0 else d.engineInertia * ratio * ratio
	return torque * ratio * d.efficiency, rpm, reflected
end

return Drivetrain
