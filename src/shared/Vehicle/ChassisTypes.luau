--!strict
--[[
	ChassisTypes — data contracts of the vehicle dynamics model. No runtime
	code beyond constants.

	Authoring units (ChassisSpec): real-world where that is the natural way
	to describe a car (kg, N·m, RPM, m² of drag area, degrees), studs for
	lengths on the model, and dimensionless values everywhere else: natural
	frequencies in Hz, damping ratios, grip and brake force as multiples of
	g. Nothing is expressed in Roblox mass units — the simulation works in
	accelerations and multiplies by the mass of the body it is given, so a
	vehicle behaves the same whatever density the art team gives the chassis
	part and whatever Workspace.Gravity is.

	Wheel order everywhere: 1 = front left, 2 = front right, 3 = rear left,
	4 = rear right. Body axes are Roblox part axes: +X right, +Y up, +Z back
	(forward is -Z).
]]

local ChassisTypes = {}

ChassisTypes.WHEEL_NAMES = { "FL", "FR", "RL", "RR" }
ChassisTypes.METERS_PER_STUD = 0.28

export type Layout = "RWD" | "FWD" | "AWD"

export type AxleSuspension = {
	frequency: number, -- ride natural frequency of the axle, Hz
	dampingBump: number, -- damping ratio while compressing
	dampingRebound: number, -- damping ratio while extending
	travelBump: number, -- studs of compression available from ride height
	travelDroop: number, -- studs of extension available from ride height
	bumpStop: number, -- fraction of bump travel at which the bump stop starts
	bumpStopRate: number, -- extra stiffness at full bump, multiple of the wheel rate
	antiRoll: number, -- anti-roll bar stiffness, multiple of the wheel rate
}

export type AxleTires = {
	grip: number, -- peak lateral friction, multiple of g
	longGrip: number, -- peak longitudinal / lateral friction
	peakSlipAngle: number, -- degrees of slip angle at peak lateral force
	peakSlipRatio: number, -- slip ratio at peak longitudinal force
	slideGrip: number, -- sliding friction / peak friction
	loadSensitivity: number, -- grip lost per 100 % of extra load
	relaxation: number, -- relaxation length, studs
}

export type ChassisSpec = {
	mass: {
		kg: number, -- design mass (only sets power-to-weight and drag)
		frontWeight: number, -- static weight fraction on the front axle
		cgHeight: number, -- effective centre-of-gravity height above the road, studs
	},
	suspension: {
		front: AxleSuspension,
		rear: AxleSuspension,
		damperKnee: number, -- wheel speed (studs/s) at which the dampers blow off
		damperBlowOff: number, -- damping left above the knee, fraction
	},
	tires: { front: AxleTires, rear: AxleTires },
	steering: {
		lock: number, -- maximum road-wheel angle, degrees
		speedSlip: number, -- lock available at speed, multiple of the front peak slip angle
		rate: number, -- degrees/second moving away from centre
		returnRate: number, -- degrees/second moving back to centre
		ackermann: number, -- 0 parallel steer .. 1 full Ackermann
		counterSteer: number, -- steering-assist gain (0 = off)
		-- highway law (ChassisSteer): the stick commands front tyre slip
		blendFrom: number, -- studs/s below which only the town law acts
		blendTo: number, -- studs/s above which only the highway law acts
		follow: number, -- how far the wheels follow the front axle's travel, 0..1
		gripAtSpeed: number, -- share of peak grip full stick uses at blendTo
		gripFlatOut: number, -- share of peak grip full stick uses at 420 studs/s
	},
	engine: {
		curve: { { number } }, -- { rpm, N·m } points, ascending rpm, wide-open throttle
		idle: number, -- rpm
		redline: number, -- rpm (limiter)
		stall: number, -- rpm the converter/clutch holds when launching at full throttle
		inertia: number, -- kg·m²
		braking: number, -- engine-braking torque at redline with the throttle closed, N·m
		extra: { number }?, -- tuning: N·m added at each curve point once the boost is in
		boostLag: number?, -- tuning: seconds the extra torque needs to build up
	},
	gearbox: {
		ratios: { number }, -- forward gear ratios, 1st first
		reverse: number, -- reverse gear ratio (positive)
		final: number, -- final drive
		shiftTime: number, -- seconds of torque interruption per shift
		upshift: number, -- rpm at which the automatic upshifts at full throttle
		efficiency: number, -- driveline efficiency 0..1
	},
	drivetrain: {
		layout: Layout,
		frontSplit: number, -- AWD: fraction of drive torque sent to the front axle
		diffLock: number, -- limited-slip strength of the axle differentials, 0 open .. 1 locked
		centreLock: number, -- AWD centre coupling strength, 0 open .. 1 locked
		launch: number, -- strongest pull traction control lets through, real-world g (sets the 0-60)
	},
	brakes: {
		force: number, -- deceleration all four brakes could give with unlimited grip, multiple of g
		frontBias: number, -- fraction of brake force on the front axle
		handbrake: number, -- rear-axle handbrake deceleration, multiple of g
	},
	assists: {
		abs: boolean,
		tcs: boolean,
		stability: boolean,
		stabilityAngle: number, -- rear slip angle (degrees) at which stability assist starts
		stabilityRange: number, -- degrees over which it reaches full effect
		yawDamping: number, -- damping ratio the yaw aid holds at any speed (0 = off)
	},
	aero: {
		dragArea: number, -- Cd·A, m²
		liftArea: number, -- downforce coefficient Cl·A, m² (positive = downforce)
		balance: number, -- fraction of downforce on the front axle
		rolling: number, -- rolling resistance, multiple of the wheel load
	},
	wheels: {
		inertia: number, -- kg·m² per wheel
	},
	limits: {
		topSpeed: number, -- governed top speed, studs/s
		reverseSpeed: number, -- governed reverse speed, studs/s
	},
	boost: {
		gain: number, -- extra engine torque while boosting, fraction
		duration: number, -- seconds of boost from a full charge
		recharge: number, -- seconds to recharge from empty
	},
	gradeGravity: number, -- studs/s² of gravity kept along the road surface while grounded (real world: 35.04)
	geometry: Geometry,
	derived: Derived,
}

-- Where the wheels are, in studs, relative to the centre of mass of the
-- body with the suspension at ride height.
export type Geometry = {
	wheelX: { number }, -- +X right
	wheelY: { number }, -- hub height relative to the centre of mass (negative)
	wheelZ: { number }, -- +Z back
	radius: { number }, -- tyre radius
	wheelbase: number,
	trackFront: number,
	trackRear: number,
	comHeight: number, -- height of the centre of mass above the road at ride height
	castUp: number, -- the wheel cast starts this far above the ride-height hub position
	castLength: number, -- total cast distance (castUp + longest droop travel)
}

-- Constants pre-computed from the spec (per unit of body mass), indexed by
-- wheel where it applies. Built by ChassisSpec.derive.
export type Derived = { [string]: any }

-- Mutable simulation state: everything that must persist between steps.
export type ChassisState = {
	rpm: number,
	gear: number, -- -1 reverse, 0 neutral, 1..n
	shiftTimer: number, -- seconds of torque interruption left
	shiftCooldown: number, -- seconds until the automatic may shift again
	reverseTimer: number, -- seconds the brake has been held at standstill (automatic)
	steer: number, -- road-wheel angle, radians, positive = right
	boost: number, -- boost charge 0..1
	boosting: boolean,
	boostLockout: boolean, -- boost ran empty; locked until the button is released
	drift: number, -- 0..1, how much ChassisDrift holds a slide (traction control off)
	slide: number, -- 1 while the handbrake is pulled, fades to 0 after it (yaw aids stand back)
	spool: number, -- 0..1, how much of the tuning's extra torque is there (turbo lag)
	throttle: number, -- throttle actually applied to the engine after assists, 0..1
	wheelOmega: { number }, -- rad/s, positive = rolling forward
	wheelAngle: { number }, -- accumulated spin angle, radians (visual)
	deflectX: { number }, -- tyre carcass deflection along the wheel heading, studs
	deflectY: { number }, -- tyre carcass deflection across the wheel, studs
	capacity: { number }, -- longitudinal grip each tyre had left last sub-step (ABS / TCS)
	out: ChassisOutput,
}

-- What the driver asks for this frame.
export type ChassisInput = {
	throttle: number, -- 0..1
	brake: number, -- 0..1
	steer: number, -- -1..1, positive = right
	handbrake: boolean,
	shiftUp: boolean, -- one-frame request (manual)
	shiftDown: boolean,
	boost: boolean,
	manual: boolean, -- manual gearbox
	abs: boolean?, -- nil = use the spec default
	tcs: boolean?,
	stability: boolean?,
	steerAssist: boolean?,
}

-- Rigid-body kinematics of the vehicle body at the start of the frame.
-- Position and velocity are those of the centre of mass. `r` is the
-- rotation matrix in CFrame:GetComponents() order (r00, r01, r02, r10, ...):
-- its columns are the body's right, up and back vectors in world space.
export type BodyState = {
	px: number,
	py: number,
	pz: number,
	r00: number,
	r01: number,
	r02: number,
	r10: number,
	r11: number,
	r12: number,
	r20: number,
	r21: number,
	r22: number,
	vx: number, -- linear velocity, studs/s, world
	vy: number,
	vz: number,
	wx: number, -- angular velocity, rad/s, world
	wy: number,
	wz: number,
	mass: number, -- any unit; forces come back in the same unit × studs/s²
	gravity: number, -- studs/s², positive (acts along world -Y)
	inertiaX: number, -- principal moments about the body axes, mass × studs²
	inertiaY: number,
	inertiaZ: number,
}

-- The road under one wheel for one frame (ChassisProbe). The cast is a sphere
-- of the tyre radius that starts `geometry.castUp` above the ride-height hub
-- position and travels along the body's down axis; the normal is that of the
-- plane through the tyre's position now and at the end of the look-ahead, not
-- the raw contact normal of the cast.
export type WheelContact = {
	hit: boolean,
	distance: number, -- how far the sphere travelled before touching, studs
	nx: number, -- surface normal, world space
	ny: number,
	nz: number,
	grip: number, -- surface grip multiplier (1 = dry asphalt)
}

export type WheelOutput = {
	offset: number, -- hub position below ride height, studs (negative = compressed)
	steer: number, -- road-wheel angle, radians, positive = right
	spin: number, -- accumulated spin angle, radians
	omega: number, -- rad/s
	slip: number, -- 0 gripping .. 1 fully sliding
	load: number, -- normal load as a multiple of the static load
	grounded: boolean,
}

export type ChassisOutput = {
	-- force (world space, at the centre of mass) and torque (world space,
	-- about the centre of mass) to hold until the next step
	fx: number,
	fy: number,
	fz: number,
	tx: number,
	ty: number,
	tz: number,
	wheels: { WheelOutput },
	speed: number, -- signed forward speed, studs/s
	rpm: number,
	gear: number,
	slip: number, -- worst tyre slip 0..1
	grounded: boolean, -- at least two wheels on the ground
	groundedWheels: number,
	shifting: boolean,
	absActive: boolean,
	tcsActive: boolean,
	stabilityActive: boolean,
	drift: number, -- 0..1, how much ChassisDrift holds the slide
	boost: number, -- remaining boost charge 0..1
	boosting: boolean,
	substeps: number, -- internal prediction steps used this frame
}

return ChassisTypes
