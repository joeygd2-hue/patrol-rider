--!strict
--[[
	ChassisSpec — builds complete chassis tunes.

	A vehicle is authored as a short patch over DEFAULT (a mid-size patrol
	sedan). ChassisSpec.build merges the patch, places the wheels from the
	body dimensions and pre-computes every constant the simulation needs per
	unit of body mass, so ChassisSim.step never converts units.

	Two authoring shorthands are expanded here:
	  engine.shape  = { torque, torqueRpm, powerRpm, low?, idle?, redline? }
	                  -> engine.curve (a smooth torque curve, N·m)
	  gearbox.auto  = { count, launch, topRpm, progression? }
	                  -> gearbox.ratios, spaced so top gear reaches the
	                     governed top speed at `topRpm`
]]

local ChassisTypes = require(script.Parent.ChassisTypes)
local Types = require(script.Parent.Parent.Types)

type ChassisSpec = ChassisTypes.ChassisSpec
type Geometry = ChassisTypes.Geometry

local ChassisSpec = {}

local METERS_PER_STUD = ChassisTypes.METERS_PER_STUD
local AIR_DENSITY = 1.225 -- kg/m³
local TAU = 2 * math.pi
local FLAT_OUT = 420 -- studs/s (263 mph) at which steering.gripFlatOut applies

-- Baseline: full-size rear-drive patrol sedan.
local DEFAULT: { [string]: any } = {
	mass = { kg = 1800, frontWeight = 0.54, cgHeight = 1.9 },
	suspension = {
		front = {
			frequency = 2.1,
			dampingBump = 0.55,
			dampingRebound = 0.85,
			travelBump = 0.55,
			travelDroop = 0.7,
			bumpStop = 0.65,
			bumpStopRate = 5,
			antiRoll = 0.45,
		},
		rear = {
			frequency = 2.25,
			dampingBump = 0.55,
			dampingRebound = 0.85,
			travelBump = 0.55,
			travelDroop = 0.7,
			bumpStop = 0.65,
			bumpStopRate = 5,
			antiRoll = 0.3,
		},
		damperKnee = 7,
		damperBlowOff = 0.35,
	},
	tires = {
		front = {
			grip = 0.42,
			longGrip = 1.05,
			peakSlipAngle = 7.5,
			peakSlipRatio = 0.11,
			slideGrip = 0.86,
			loadSensitivity = 0.12,
			relaxation = 1.6,
		},
		rear = {
			grip = 0.42,
			longGrip = 1.05,
			peakSlipAngle = 7.5,
			peakSlipRatio = 0.11,
			slideGrip = 0.86,
			loadSensitivity = 0.12,
			relaxation = 1.6,
		},
	},
	steering = {
		lock = 35,
		speedSlip = 1.3,
		rate = 150,
		returnRate = 260,
		ackermann = 0.6,
		counterSteer = 0.5,
		blendFrom = 65, -- 41 mph
		blendTo = 150, -- 94 mph
		follow = 0.85,
		gripAtSpeed = 0.88,
		gripFlatOut = 0.72,
	},
	engine = {
		shape = { torque = 400, torqueRpm = 4000, powerRpm = 5400, low = 0.72 },
		idle = 800,
		redline = 6200,
		stall = 2300,
		inertia = 0.22,
		braking = 60,
	},
	gearbox = {
		auto = { count = 6, launch = 13.5, topRpm = 5300, progression = 0.8 },
		reverse = 3.3,
		final = 3.3,
		shiftTime = 0.28,
		upshift = 5900,
		efficiency = 0.9,
	},
	drivetrain = { layout = "RWD", frontSplit = 0.4, diffLock = 0.2, centreLock = 0.35 },
	brakes = { force = 0.62, frontBias = 0.64, handbrake = 0.5 },
	assists = { abs = true, tcs = true, stability = true, stabilityAngle = 6, stabilityRange = 9, yawDamping = 0.9 },
	aero = { dragArea = 0.74, liftArea = 0, balance = 0.45, rolling = 0.006 },
	wheels = { inertia = 1.4 },
	limits = { topSpeed = 220, reverseSpeed = 60 },
	boost = { gain = 0.22, duration = 4, recharge = 14 },
	gradeGravity = 9.81 / METERS_PER_STUD, -- real-world gravity along grades
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Arrays replace, records merge.
local function merge(base: { [any]: any }, patch: { [any]: any })
	for key, value in patch do
		local existing = base[key]
		if type(value) == "table" and type(existing) == "table" and #value == 0 and #existing == 0 then
			merge(existing, value)
		else
			base[key] = deepCopy(value)
		end
	end
end

-- Smooth wide-open-throttle torque curve (N·m) from a few landmarks: peak
-- torque at `torqueRpm`, peak power at `powerRpm`, `low` × peak at idle.
function ChassisSpec.engineCurve(shape: { [string]: number }, idle: number, redline: number): { { number } }
	local peak = shape.torque
	local torqueRpm = shape.torqueRpm
	local powerRpm = math.clamp(shape.powerRpm, torqueRpm + 100, redline)
	local low = shape.low or 0.7
	local span = redline - torqueRpm
	local xp = (powerRpm - torqueRpm) / span
	-- d(rpm * T)/d rpm = 0 at powerRpm
	local falloff = 1 / (xp * xp + 2 * powerRpm * xp / span)
	local points = {}
	local steps = 12
	for index = 0, steps do
		local rpm = idle + (redline - idle) * index / steps
		local factor
		if rpm <= torqueRpm then
			local x = (rpm - idle) / math.max(torqueRpm - idle, 1)
			factor = low + (1 - low) * math.sin(x * math.pi / 2)
		else
			local x = (rpm - torqueRpm) / span
			factor = 1 - falloff * x * x
		end
		table.insert(points, { rpm, peak * math.max(factor, 0.05) })
	end
	return points
end

-- Forward ratios for `count` gears: 1st gives an overall ratio of `launch`,
-- top gear reaches `topSpeed` (studs/s) at `topRpm`. progression < 1 packs
-- the upper gears closer together.
function ChassisSpec.gearRatios(
	auto: { [string]: number },
	final: number,
	topSpeed: number,
	wheelRadius: number
): { number }
	local count = math.max(2, math.floor(auto.count))
	local wheelRpm = topSpeed / wheelRadius * 60 / TAU
	local topTotal = auto.topRpm / wheelRpm
	local launch = math.max(auto.launch, topTotal * 1.5)
	local progression = auto.progression or 0.8
	local ratios = {}
	for gear = 1, count do
		local x = ((gear - 1) / (count - 1)) ^ progression
		local total = launch * (topTotal / launch) ^ x
		ratios[gear] = total / final
	end
	return ratios
end

-- Wheel positions relative to the centre of mass, from the body dimensions.
-- Mirrors the VehicleBuilder contract: the chassis part spans from the floor
-- (rideHeight) to the roof, the centre of mass is its centre, and hubs sit
-- one tyre radius above the road.
function ChassisSpec.geometryFromBody(body: Types.BodySpec): Geometry
	local comHeight = body.rideHeight + (body.height - body.rideHeight) * 0.5
	local y = body.wheelRadius - comHeight
	local front, rear = -body.wheelbase / 2, body.wheelbase / 2
	return {
		wheelX = { -body.trackFront / 2, body.trackFront / 2, -body.trackRear / 2, body.trackRear / 2 },
		wheelY = { y, y, y, y },
		wheelZ = { front, front, rear, rear },
		radius = { body.wheelRadius, body.wheelRadius, body.wheelRadius, body.wheelRadius },
		wheelbase = body.wheelbase,
		trackFront = body.trackFront,
		trackRear = body.trackRear,
		comHeight = comHeight,
		castUp = 1,
		castLength = 2,
	}
end

-- Wheel positions measured on a built model: hub positions at ride height
-- relative to the centre of mass (studs, body axes), in wheel order.
function ChassisSpec.geometryFromHubs(hubs: { { number } }, radius: number): Geometry
	local wheelX, wheelY, wheelZ = {}, {}, {}
	for index = 1, 4 do
		wheelX[index] = hubs[index][1]
		wheelY[index] = hubs[index][2]
		wheelZ[index] = hubs[index][3]
	end
	local frontZ = (wheelZ[1] + wheelZ[2]) / 2
	local rearZ = (wheelZ[3] + wheelZ[4]) / 2
	return {
		wheelX = wheelX,
		wheelY = wheelY,
		wheelZ = wheelZ,
		radius = { radius, radius, radius, radius },
		wheelbase = rearZ - frontZ,
		trackFront = wheelX[2] - wheelX[1],
		trackRear = wheelX[4] - wheelX[3],
		comHeight = radius - (wheelY[1] + wheelY[2] + wheelY[3] + wheelY[4]) / 4,
		castUp = 1,
		castLength = 2,
	}
end

local function torqueAt(rpms: { number }, torques: { number }, rpm: number): number
	local count = #rpms
	if rpm <= rpms[1] then
		return torques[1]
	end
	if rpm >= rpms[count] then
		return torques[count]
	end
	for index = 2, count do
		if rpm <= rpms[index] then
			local alpha = (rpm - rpms[index - 1]) / (rpms[index] - rpms[index - 1])
			return torques[index - 1] + (torques[index] - torques[index - 1]) * alpha
		end
	end
	return torques[count]
end

-- Pre-computes the per-unit-mass constants. Call again after changing any
-- field of a spec (specs from the catalog are frozen by convention).
function ChassisSpec.derive(spec: ChassisSpec)
	local geometry = spec.geometry
	local kg = spec.mass.kg
	-- N·m (and kg·m²) per kg -> studs² per s² (studs²) per unit mass
	local torqueScale = 1 / (kg * METERS_PER_STUD * METERS_PER_STUD)
	local frontWeight = spec.mass.frontWeight

	local d: { [string]: any } = {}

	-- Static load fraction per wheel and the effective centre of gravity.
	-- The body's real centre of mass is the chassis part's centre; the tune
	-- moves the *effective* one by taking wheel torques about this point.
	d.share = { frontWeight / 2, frontWeight / 2, (1 - frontWeight) / 2, (1 - frontWeight) / 2 }
	d.cgY = spec.mass.cgHeight - geometry.comHeight
	d.cgZ = -(frontWeight - 0.5) * geometry.wheelbase + (geometry.wheelZ[1] + geometry.wheelZ[3]) / 2

	local kSpring, cBump, cRebound, kArb = {}, {}, {}, {}
	local travelBump, travelDroop, bumpStart, bumpRate = {}, {}, {}, {}
	local mu, longGrip, invPeakX, invPeakY, slide, loadSens, relax = {}, {}, {}, {}, {}, {}, {}
	local maxBump, maxDroop = 0, 0
	for wheel = 1, 4 do
		local suspension = if wheel <= 2 then spec.suspension.front else spec.suspension.rear
		local tires = if wheel <= 2 then spec.tires.front else spec.tires.rear
		local omega = TAU * suspension.frequency
		local share = d.share[wheel]
		kSpring[wheel] = share * omega * omega
		cBump[wheel] = 2 * suspension.dampingBump * share * omega
		cRebound[wheel] = 2 * suspension.dampingRebound * share * omega
		kArb[wheel] = suspension.antiRoll * kSpring[wheel]
		travelBump[wheel] = suspension.travelBump
		travelDroop[wheel] = suspension.travelDroop
		bumpStart[wheel] = suspension.bumpStop * suspension.travelBump
		bumpRate[wheel] = suspension.bumpStopRate * kSpring[wheel]
		maxBump = math.max(maxBump, suspension.travelBump)
		maxDroop = math.max(maxDroop, suspension.travelDroop)

		mu[wheel] = tires.grip
		longGrip[wheel] = tires.longGrip
		invPeakX[wheel] = 1 / tires.peakSlipRatio
		invPeakY[wheel] = 1 / math.tan(math.rad(tires.peakSlipAngle))
		slide[wheel] = tires.slideGrip
		loadSens[wheel] = tires.loadSensitivity
		relax[wheel] = tires.relaxation
	end
	d.kSpring, d.cBump, d.cRebound, d.kArb = kSpring, cBump, cRebound, kArb
	d.travelBump, d.travelDroop, d.bumpStart, d.bumpRate = travelBump, travelDroop, bumpStart, bumpRate
	d.mu, d.longGrip, d.invPeakX, d.invPeakY = mu, longGrip, invPeakX, invPeakY
	d.slide, d.loadSens, d.relax = slide, loadSens, relax

	-- The cast must start above the highest hub position and reach the
	-- lowest one.
	geometry.castUp = maxBump * 1.3 + 0.35
	geometry.castLength = geometry.castUp + maxDroop + 0.05

	-- Engine
	local rpms, torques = {}, {}
	local peakPower, peakPowerRpm, peakTorque = 0, 0, 0
	for index, point in spec.engine.curve do
		rpms[index] = point[1]
		torques[index] = point[2] * torqueScale
		peakTorque = math.max(peakTorque, point[2])
	end
	for rpm = spec.engine.idle, spec.engine.redline, 50 do
		local watts = torqueAt(rpms, torques, rpm) / torqueScale * rpm * TAU / 60
		if watts > peakPower then
			peakPower, peakPowerRpm = watts, rpm
		end
	end
	d.curveRpm, d.curveTorque = rpms, torques
	d.powerHp = peakPower / 745.7
	d.powerRpm = peakPowerRpm
	d.torqueNm = peakTorque
	d.idle = spec.engine.idle
	d.redline = spec.engine.redline
	d.stall = spec.engine.stall
	d.engineInertia = spec.engine.inertia * torqueScale
	d.engineBraking = spec.engine.braking * torqueScale
	d.wheelInertia = spec.wheels.inertia * torqueScale

	-- Gearbox: overall ratios, and rad/s of wheel -> rpm of engine.
	local totals = {}
	for gear, ratio in spec.gearbox.ratios do
		totals[gear] = ratio * spec.gearbox.final
	end
	d.gearTotal = totals
	d.gearCount = #totals
	d.reverseTotal = spec.gearbox.reverse * spec.gearbox.final
	d.efficiency = spec.gearbox.efficiency
	d.upshift = math.min(spec.gearbox.upshift, spec.engine.redline - 50)
	d.shiftTime = spec.gearbox.shiftTime

	local layout = spec.drivetrain.layout
	d.frontDrive = if layout == "FWD" then 1 elseif layout == "AWD" then spec.drivetrain.frontSplit else 0
	d.diffLock = spec.drivetrain.diffLock
	d.centreLock = if layout == "AWD" then spec.drivetrain.centreLock else 0

	-- Brakes, as multiples of g per wheel (multiplied by g × radius at run time).
	local bias = spec.brakes.frontBias
	d.brake = {
		spec.brakes.force * bias / 2,
		spec.brakes.force * bias / 2,
		spec.brakes.force * (1 - bias) / 2,
		spec.brakes.force * (1 - bias) / 2,
	}
	d.handbrake = spec.brakes.handbrake / 2

	-- Aero: acceleration = k × v² with v in studs/s.
	d.kDrag = 0.5 * AIR_DENSITY * spec.aero.dragArea * METERS_PER_STUD / kg
	d.kLift = 0.5 * AIR_DENSITY * spec.aero.liftArea * METERS_PER_STUD / kg
	d.liftFront = spec.aero.balance
	d.rolling = spec.aero.rolling

	-- Steering
	d.lock = math.rad(spec.steering.lock)
	d.steerRate = math.rad(spec.steering.rate)
	d.returnRate = math.rad(spec.steering.returnRate)
	d.speedSlip = math.rad(spec.tires.front.peakSlipAngle) * spec.steering.speedSlip
	d.ackermann = spec.steering.ackermann
	d.counterSteer = spec.steering.counterSteer
	d.frontGrip = spec.tires.front.grip

	-- Highway steering law and yaw aid (ChassisSteer, ChassisSim).
	-- rise(rho) = rho (2 - rho) = share  ->  rho = 1 - sqrt(1 - share)
	local steering = spec.steering
	local peakFront = math.tan(math.rad(spec.tires.front.peakSlipAngle))
	local peakRear = math.tan(math.rad(spec.tires.rear.peakSlipAngle))
	local usable = math.min(spec.tires.front.grip, spec.tires.rear.grip)
	local function slipFor(share: number): number
		local ofFront = math.clamp(share * usable / spec.tires.front.grip, 0, 0.99)
		return math.atan((1 - math.sqrt(1 - ofFront)) * peakFront)
	end
	d.steerFrom = steering.blendFrom
	d.steerRange = math.max(steering.blendTo - steering.blendFrom, 1)
	d.steerFastRange = math.max(FLAT_OUT - steering.blendTo, 1)
	d.steerFollow = math.clamp(steering.follow, 0, 1)
	d.steerSlip = slipFor(steering.gripAtSpeed)
	d.steerSlipFast = slipFor(steering.gripFlatOut)
	d.steerAccel = steering.gripAtSpeed * usable
	d.steerAccelFast = steering.gripFlatOut * usable
	-- cornering stiffness of each axle at small slip, per unit of weight and radian
	d.cornerFront = 2 * spec.tires.front.grip * frontWeight / peakFront
	d.cornerRear = 2 * spec.tires.rear.grip * (1 - frontWeight) / peakRear
	d.yawDamping = spec.assists.yawDamping
	d.damperKnee = spec.suspension.damperKnee
	d.damperBlowOff = spec.suspension.damperBlowOff

	d.stabilityStart = math.rad(spec.assists.stabilityAngle)
	d.stabilityRange = math.rad(math.max(spec.assists.stabilityRange, 1))

	spec.derived = d
end

-- Complete spec for a vehicle: DEFAULT + patch, wheels placed from `body`,
-- governed at `topSpeed` (studs/s).
function ChassisSpec.build(patch: { [string]: any }, body: Types.BodySpec, topSpeed: number): ChassisSpec
	local raw = deepCopy(DEFAULT)
	merge(raw, patch)
	raw.limits.topSpeed = topSpeed

	local engine = raw.engine
	if patch.engine and patch.engine.curve then
		engine.shape = nil
	else
		engine.curve = ChassisSpec.engineCurve(engine.shape, engine.idle, engine.redline)
		engine.shape = nil
	end
	local gearbox = raw.gearbox
	if patch.gearbox and patch.gearbox.ratios then
		gearbox.auto = nil
	else
		gearbox.ratios = ChassisSpec.gearRatios(gearbox.auto, gearbox.final, topSpeed, body.wheelRadius)
		gearbox.auto = nil
	end

	raw.geometry = ChassisSpec.geometryFromBody(body)
	local spec = raw :: ChassisSpec
	ChassisSpec.derive(spec)
	return spec
end

-- Copy of a spec with different wheel geometry (a model whose wheels are
-- not exactly where the catalog dimensions put them).
function ChassisSpec.withGeometry(spec: ChassisSpec, geometry: Geometry): ChassisSpec
	local copy = deepCopy(spec) :: ChassisSpec
	copy.geometry = geometry
	ChassisSpec.derive(copy)
	return copy
end

-- Wide-open-throttle engine torque (N·m) at an rpm, for reports and tests.
function ChassisSpec.torqueNm(spec: ChassisSpec, rpm: number): number
	local d = spec.derived
	local kg = spec.mass.kg
	return torqueAt(d.curveRpm, d.curveTorque, rpm) * kg * METERS_PER_STUD * METERS_PER_STUD
end

ChassisSpec.DEFAULT = DEFAULT

return ChassisSpec
