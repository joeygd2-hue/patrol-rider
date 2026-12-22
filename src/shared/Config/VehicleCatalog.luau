--!strict
--[[
	VehicleCatalog — the fourteen patrol vehicles (GAME_DESIGN §3).

	Each entry is a garage summary, a body (dimensions for VehicleBuilder) and
	a chassis tune. The tune is a short patch over ChassisSpec.DEFAULT (a
	full-size rear-drive patrol sedan); ChassisSpec.build expands it, places
	the wheels from the body and pre-computes the simulation constants.

	Garage-card numbers: `power` is read from the built torque curve (exact);
	`zeroToSixty` is the value measured by the offline rig at 60 FPS
	(tests/specs/vehicle/Catalog.spec.luau asserts it still matches; the
	measured table is docs/reports/vehicle-dynamics.md).

	Handling characters (GAME_DESIGN §3):
	  sentinel     soft, forgiving          dart         light, eager (FWD)
	  outrider     tall, planted (AWD)      sentinel_pi  a sharper Sentinel
	  vantage      balanced (AWD)           warden       powerful, tail-happy
	  fury         raw                      outrider_hp  stable at speed
	  stratos      precise (AWD)            kestrel      long-legged
	  warden_srx   brutal                   vantor       razor (mid-engine)
	  apex         unshakeable (AWD)        fury_interceptor  muscle at the limit
]]

local Shared = script.Parent.Parent
local ChassisSpec = require(Shared.Vehicle.ChassisSpec)
local ChassisTypes = require(Shared.Vehicle.ChassisTypes)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)

export type VehicleDef = Types.VehicleSummary & {
	power: number, -- peak horsepower, for the garage card
	drivetrain: string, -- "RWD" | "FWD" | "AWD"
	zeroToSixty: number, -- seconds, for the garage card (rig-measured)
	chassis: ChassisTypes.ChassisSpec,
	body: Types.BodySpec,
	audio: string, -- AudioManifest engine profile id
	slots: { string }, -- customization slots supported
}

local VehicleCatalog = {}

-- Every customization slot id. Each vehicle lists the subset it supports.
VehicleCatalog.ALL_SLOTS = {
	"paint",
	"finish",
	"rims",
	"tires",
	"tint",
	"livery",
	"spoiler",
	"pushbar",
	"lightbar",
	"pattern",
	"lightcolor",
	"aux",
	"siren",
	"horn",
	"interior",
	"dash",
	"seats",
	"wheel",
	"plate",
	"setup",
}

local function slotsWithout(excluded: { string }): { string }
	local list = {}
	for _, slot in VehicleCatalog.ALL_SLOTS do
		if not table.find(excluded, slot) then
			table.insert(list, slot)
		end
	end
	return list
end

-- Body templates per style (studs). Individual cars override fields.
local BODIES: { [string]: Types.BodySpec } = {
	sedan = {
		style = "sedan",
		length = 18.6,
		width = 6.8,
		height = 5.2,
		wheelbase = 10.6,
		trackFront = 5.7,
		trackRear = 5.7,
		wheelRadius = 1.2,
		wheelWidth = 0.9,
		rideHeight = 0.75,
	},
	compact = {
		style = "compact",
		length = 16.2,
		width = 6.3,
		height = 5.0,
		wheelbase = 9.5,
		trackFront = 5.3,
		trackRear = 5.25,
		wheelRadius = 1.1,
		wheelWidth = 0.8,
		rideHeight = 0.7,
	},
	suv = {
		style = "suv",
		length = 18.8,
		width = 7.0,
		height = 6.6,
		wheelbase = 10.6,
		trackFront = 5.95,
		trackRear = 5.95,
		wheelRadius = 1.4,
		wheelWidth = 1.0,
		rideHeight = 1.1,
	},
	muscle = {
		style = "muscle",
		length = 17.9,
		width = 6.9,
		height = 4.75,
		wheelbase = 10.3,
		trackFront = 5.85,
		trackRear = 5.9,
		wheelRadius = 1.25,
		wheelWidth = 1.0,
		rideHeight = 0.62,
	},
	sport = {
		style = "sport",
		length = 17.5,
		width = 6.8,
		height = 4.9,
		wheelbase = 10.3,
		trackFront = 5.8,
		trackRear = 5.8,
		wheelRadius = 1.25,
		wheelWidth = 1.0,
		rideHeight = 0.6,
	},
	gt = {
		style = "gt",
		length = 17.2,
		width = 7.0,
		height = 4.5,
		wheelbase = 10.0,
		trackFront = 6.0,
		trackRear = 6.05,
		wheelRadius = 1.3,
		wheelWidth = 1.1,
		rideHeight = 0.52,
	},
	super = {
		style = "super",
		length = 16.6,
		width = 7.2,
		height = 4.1,
		wheelbase = 9.7,
		trackFront = 6.1,
		trackRear = 6.25,
		wheelRadius = 1.3,
		wheelWidth = 1.2,
		rideHeight = 0.45,
	},
}

local function body(style: string, patch: { [string]: number }?): Types.BodySpec
	local base = BODIES[style]
	local result = table.clone(base)
	if patch then
		for key, value in patch do
			(result :: any)[key] = value
		end
	end
	return result
end

local function axle(grip: number, extra: { [string]: number }?): { [string]: number }
	local result: { [string]: number } = { grip = grip }
	if extra then
		for key, value in extra do
			result[key] = value
		end
	end
	return result
end

type Entry = {
	id: string,
	name: string,
	tier: number,
	class: string,
	price: number,
	unlockRank: number,
	description: string,
	topMph: number,
	zeroToSixty: number,
	body: Types.BodySpec,
	audio: string,
	slots: { string },
	tune: { [string]: any },
}

local ENTRIES: { Entry } = {
	-- Tier 1 — Rookie --------------------------------------------------------
	{
		id = "sentinel",
		name = "Halberd Sentinel",
		tier = 1,
		class = "Full-size sedan",
		price = 0,
		unlockRank = 1,
		description = "Full-size rear-drive patrol sedan. Soft, forgiving, everywhere.",
		topMph = 144,
		zeroToSixty = 6.6,
		body = body("sedan"),
		audio = "v6_sedan",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1850, frontWeight = 0.55, cgHeight = 1.95 },
			suspension = {
				front = { frequency = 1.85, dampingBump = 0.5, dampingRebound = 0.75, antiRoll = 0.35 },
				rear = { frequency = 2.0, dampingBump = 0.5, dampingRebound = 0.75, antiRoll = 0.2 },
			},
			tires = { front = axle(0.4, { peakSlipAngle = 8.5 }), rear = axle(0.41, { peakSlipAngle = 8.5 }) },
			steering = { lock = 36, rate = 140, counterSteer = 0.6 },
			engine = { shape = { torque = 390, torqueRpm = 4000, powerRpm = 5600, low = 0.72 }, redline = 6300 },
			gearbox = { auto = { count = 6, launch = 13, topRpm = 5500 }, final = 3.2 },
			drivetrain = { layout = "RWD", diffLock = 0.15 },
			brakes = { force = 0.58, frontBias = 0.65 },
			aero = { dragArea = 0.78 },
		},
	},
	{
		id = "dart",
		name = "Corva Dart",
		tier = 1,
		class = "Compact sedan",
		price = 0,
		unlockRank = 1,
		description = "Compact front-drive patrol car. Light, eager, turns in on a coin.",
		topMph = 139,
		zeroToSixty = 7.0,
		body = body("compact"),
		audio = "i4_compact",
		slots = slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1350, frontWeight = 0.61, cgHeight = 1.75 },
			suspension = {
				front = { frequency = 2.2, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.25 },
				rear = { frequency = 2.45, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.55 },
			},
			tires = { front = axle(0.42, { peakSlipAngle = 7 }), rear = axle(0.41, { peakSlipAngle = 7 }) },
			steering = { lock = 37, rate = 175, returnRate = 300 },
			engine = {
				shape = { torque = 250, torqueRpm = 4400, powerRpm = 6300, low = 0.7 },
				idle = 850,
				redline = 6900,
				inertia = 0.14,
				braking = 40,
			},
			gearbox = { auto = { count = 6, launch = 15, topRpm = 6200 }, final = 3.9, shiftTime = 0.22 },
			drivetrain = { layout = "FWD", diffLock = 0.1 },
			brakes = { force = 0.6, frontBias = 0.68, handbrake = 0.55 },
			aero = { dragArea = 0.62 },
			wheels = { inertia = 1.1 },
		},
	},
	-- Tier 2 — Patrol --------------------------------------------------------
	{
		id = "outrider",
		name = "Halberd Outrider",
		tier = 2,
		class = "Utility SUV",
		price = 42000,
		unlockRank = 3,
		description = "All-wheel-drive patrol SUV. Tall, heavy and planted in any weather.",
		topMph = 153,
		zeroToSixty = 5.3,
		body = body("suv"),
		audio = "v6_turbo",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 2250, frontWeight = 0.53, cgHeight = 2.6 },
			suspension = {
				front = {
					frequency = 1.9,
					dampingBump = 0.55,
					dampingRebound = 0.8,
					antiRoll = 0.6,
					travelBump = 0.7,
					travelDroop = 0.85,
				},
				rear = {
					frequency = 2.05,
					dampingBump = 0.55,
					dampingRebound = 0.8,
					antiRoll = 0.45,
					travelBump = 0.7,
					travelDroop = 0.85,
				},
			},
			tires = { front = axle(0.41, { peakSlipAngle = 8 }), rear = axle(0.43, { peakSlipAngle = 8 }) },
			steering = { lock = 34, rate = 135 },
			engine = {
				shape = { torque = 600, torqueRpm = 3200, powerRpm = 5500, low = 0.75 },
				redline = 6100,
				inertia = 0.26,
			},
			gearbox = { auto = { count = 8, launch = 15, topRpm = 5300, progression = 0.85 }, final = 3.5 },
			drivetrain = { layout = "AWD", frontSplit = 0.4, diffLock = 0.25, centreLock = 0.5 },
			brakes = { force = 0.6, frontBias = 0.64 },
			aero = { dragArea = 0.95 },
			wheels = { inertia = 1.8 },
		},
	},
	{
		id = "sentinel_pi",
		name = "Halberd Sentinel PI",
		tier = 2,
		class = "Pursuit sedan",
		price = 55000,
		unlockRank = 3,
		description = "The Sentinel with the pursuit package: stiffer, stronger, sharper.",
		topMph = 162,
		zeroToSixty = 4.9,
		body = body("sedan", { rideHeight = 0.68, trackFront = 5.8, trackRear = 5.8 }),
		audio = "v8_sedan",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1880, frontWeight = 0.54, cgHeight = 1.85 },
			suspension = {
				front = { frequency = 2.15, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.45 },
				rear = { frequency = 2.3, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.3 },
			},
			tires = { front = axle(0.43, { peakSlipAngle = 7.5 }), rear = axle(0.43, { peakSlipAngle = 7.5 }) },
			steering = { lock = 35, rate = 155 },
			engine = { shape = { torque = 520, torqueRpm = 4300, powerRpm = 5800, low = 0.7 }, redline = 6500 },
			gearbox = { auto = { count = 6, launch = 13.5, topRpm = 5800 }, final = 3.3, shiftTime = 0.24 },
			drivetrain = { layout = "RWD", diffLock = 0.3 },
			brakes = { force = 0.64, frontBias = 0.64 },
			aero = { dragArea = 0.74 },
		},
	},
	{
		id = "vantage",
		name = "Marlow Vantage",
		tier = 2,
		class = "Mid-size sedan",
		price = 64000,
		unlockRank = 4,
		description = "Mid-size all-wheel-drive sedan. Balanced and predictable at any pace.",
		topMph = 158,
		zeroToSixty = 5.2,
		body = body(
			"sedan",
			{
				length = 17.8,
				width = 6.7,
				height = 5.0,
				wheelbase = 10.3,
				trackFront = 5.65,
				trackRear = 5.65,
				wheelRadius = 1.18,
			}
		),
		audio = "v6_turbo",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1700, frontWeight = 0.56, cgHeight = 1.8 },
			suspension = {
				front = { frequency = 2.1, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.45 },
				rear = { frequency = 2.25, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.35 },
			},
			tires = { front = axle(0.43, { peakSlipAngle = 7.5 }), rear = axle(0.44, { peakSlipAngle = 7.5 }) },
			steering = { lock = 35, rate = 155 },
			engine = { shape = { torque = 470, torqueRpm = 2800, powerRpm = 5500, low = 0.8 }, redline = 6300 },
			gearbox = {
				auto = { count = 8, launch = 15, topRpm = 5600, progression = 0.85 },
				final = 3.2,
				shiftTime = 0.2,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.4, diffLock = 0.25, centreLock = 0.4 },
			brakes = { force = 0.64, frontBias = 0.63 },
			aero = { dragArea = 0.7 },
		},
	},
	-- Tier 3 — Highway -------------------------------------------------------
	{
		id = "warden",
		name = "Brannock Warden",
		tier = 3,
		class = "V8 sedan",
		price = 125000,
		unlockRank = 6,
		description = "Rear-drive V8 highway sedan. Big torque and a tail that wants to play.",
		topMph = 180,
		zeroToSixty = 3.8,
		body = body(
			"sedan",
			{
				length = 18.4,
				height = 5.0,
				wheelbase = 10.5,
				trackFront = 5.8,
				trackRear = 5.85,
				wheelRadius = 1.25,
				rideHeight = 0.66,
			}
		),
		audio = "v8_sedan",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1900, frontWeight = 0.53, cgHeight = 1.85 },
			suspension = {
				front = { frequency = 2.2, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.55 },
				rear = { frequency = 2.3, dampingBump = 0.55, dampingRebound = 0.85, antiRoll = 0.3 },
			},
			tires = {
				front = axle(0.45, { peakSlipAngle = 7.5 }),
				rear = axle(0.455, { peakSlipAngle = 7.5, slideGrip = 0.82 }),
			},
			steering = { lock = 35, rate = 160, counterSteer = 0.4 },
			engine = {
				shape = { torque = 720, torqueRpm = 4200, powerRpm = 5900, low = 0.72 },
				redline = 6600,
				inertia = 0.28,
				braking = 75,
			},
			gearbox = { auto = { count = 6, launch = 12.5, topRpm = 5900 }, final = 3.1, shiftTime = 0.24 },
			drivetrain = { layout = "RWD", diffLock = 0.35 },
			brakes = { force = 0.68, frontBias = 0.63 },
			assists = { stabilityAngle = 8, stabilityRange = 10 },
			aero = { dragArea = 0.72, liftArea = 0.08 },
		},
	},
	{
		id = "fury",
		name = "Brannock Fury",
		tier = 3,
		class = "Muscle coupe",
		price = 138000,
		unlockRank = 6,
		description = "Two-door muscle coupe. Raw, loud and only as tidy as its driver.",
		topMph = 185,
		zeroToSixty = 3.2,
		body = body("muscle"),
		audio = "v8_muscle",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1760, frontWeight = 0.55, cgHeight = 1.7 },
			suspension = {
				front = { frequency = 2.25, dampingBump = 0.5, dampingRebound = 0.8, antiRoll = 0.6 },
				rear = { frequency = 2.25, dampingBump = 0.5, dampingRebound = 0.8, antiRoll = 0.25 },
			},
			tires = {
				front = axle(0.45, { peakSlipAngle = 7.5 }),
				rear = axle(0.46, { peakSlipAngle = 7.5, slideGrip = 0.8 }),
			},
			steering = { lock = 34, rate = 160, counterSteer = 0.35 },
			engine = {
				shape = { torque = 760, torqueRpm = 4600, powerRpm = 6100, low = 0.68 },
				redline = 6800,
				inertia = 0.3,
				braking = 80,
			},
			gearbox = { auto = { count = 6, launch = 12, topRpm = 6100 }, final = 3.2, shiftTime = 0.22 },
			drivetrain = { layout = "RWD", diffLock = 0.45 },
			brakes = { force = 0.68, frontBias = 0.62 },
			assists = { stabilityAngle = 9, stabilityRange = 12 },
			aero = { dragArea = 0.7, liftArea = 0.05 },
		},
	},
	{
		id = "outrider_hp",
		name = "Halberd Outrider HP",
		tier = 3,
		class = "Highway SUV",
		price = 118000,
		unlockRank = 7,
		description = "The Outrider lowered and turbocharged for the highway. Stable at any speed.",
		topMph = 174,
		zeroToSixty = 4.2,
		body = body(
			"suv",
			{ height = 6.3, rideHeight = 0.95, trackFront = 6.05, trackRear = 6.05, wheelRadius = 1.42 }
		),
		audio = "v6_turbo",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 2200, frontWeight = 0.52, cgHeight = 2.4 },
			suspension = {
				front = {
					frequency = 2.15,
					dampingBump = 0.6,
					dampingRebound = 0.9,
					antiRoll = 0.7,
					travelBump = 0.65,
					travelDroop = 0.75,
				},
				rear = {
					frequency = 2.3,
					dampingBump = 0.6,
					dampingRebound = 0.9,
					antiRoll = 0.55,
					travelBump = 0.65,
					travelDroop = 0.75,
				},
			},
			tires = { front = axle(0.43, { peakSlipAngle = 7.5 }), rear = axle(0.45, { peakSlipAngle = 7.5 }) },
			steering = { lock = 34, rate = 145 },
			engine = {
				shape = { torque = 760, torqueRpm = 3400, powerRpm = 5600, low = 0.78 },
				redline = 6200,
				inertia = 0.28,
			},
			gearbox = { auto = { count = 8, launch = 15, topRpm = 5600, progression = 0.85 }, final = 3.4 },
			drivetrain = { layout = "AWD", frontSplit = 0.38, diffLock = 0.3, centreLock = 0.55 },
			brakes = { force = 0.66, frontBias = 0.63 },
			aero = { dragArea = 0.98, liftArea = 0.12 },
			wheels = { inertia = 1.8 },
		},
	},
	-- Tier 4 — Specialized ---------------------------------------------------
	{
		id = "stratos",
		name = "Vireo Stratos",
		tier = 4,
		class = "AWD sport sedan",
		price = 285000,
		unlockRank = 9,
		description = "All-wheel-drive sport sedan. Precise, quick to answer, hard to upset.",
		topMph = 194,
		zeroToSixty = 3.2,
		body = body("sport"),
		audio = "v6_turbo",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1750, frontWeight = 0.54, cgHeight = 1.65 },
			suspension = {
				front = { frequency = 2.45, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.55 },
				rear = { frequency = 2.6, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.45 },
			},
			tires = { front = axle(0.47, { peakSlipAngle = 7 }), rear = axle(0.48, { peakSlipAngle = 7 }) },
			steering = { lock = 34, rate = 175, ackermann = 0.5 },
			engine = {
				shape = { torque = 740, torqueRpm = 3500, powerRpm = 6200, low = 0.75 },
				redline = 6900,
				inertia = 0.22,
			},
			gearbox = {
				auto = { count = 8, launch = 15, topRpm = 6300, progression = 0.85 },
				final = 3.3,
				shiftTime = 0.16,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.35, diffLock = 0.35, centreLock = 0.45 },
			brakes = { force = 0.72, frontBias = 0.62 },
			aero = { dragArea = 0.66, liftArea = 0.2, balance = 0.45 },
		},
	},
	{
		id = "kestrel",
		name = "Kestrel GT-R",
		tier = 4,
		class = "Grand tourer",
		price = 340000,
		unlockRank = 10,
		description = "Front-engine grand tourer. Long legs, long gears, endless top end.",
		topMph = 200,
		zeroToSixty = 3.2,
		body = body("gt"),
		audio = "v12_exotic",
		slots = slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1720, frontWeight = 0.52, cgHeight = 1.5 },
			suspension = {
				front = { frequency = 2.4, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.5 },
				rear = { frequency = 2.5, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.4 },
			},
			tires = { front = axle(0.47, { peakSlipAngle = 7 }), rear = axle(0.48, { peakSlipAngle = 7 }) },
			steering = { lock = 33, rate = 165 },
			engine = {
				shape = { torque = 720, torqueRpm = 5000, powerRpm = 6900, low = 0.65 },
				idle = 900,
				redline = 7600,
				inertia = 0.24,
			},
			gearbox = {
				auto = { count = 7, launch = 13.5, topRpm = 7000, progression = 0.8 },
				final = 3.2,
				shiftTime = 0.15,
			},
			drivetrain = { layout = "RWD", diffLock = 0.4 },
			brakes = { force = 0.72, frontBias = 0.6 },
			assists = { stabilityAngle = 7 },
			aero = { dragArea = 0.62, liftArea = 0.25, balance = 0.42 },
		},
	},
	{
		id = "warden_srx",
		name = "Brannock Warden SRX",
		tier = 4,
		class = "Supercharged sedan",
		price = 310000,
		unlockRank = 10,
		description = "Supercharged Warden. Brutal in a straight line, demanding everywhere else.",
		topMph = 197,
		zeroToSixty = 2.9,
		body = body(
			"sedan",
			{
				length = 18.4,
				height = 4.95,
				wheelbase = 10.5,
				trackFront = 5.9,
				trackRear = 6.0,
				wheelRadius = 1.28,
				wheelWidth = 1.05,
				rideHeight = 0.6,
			}
		),
		audio = "v8_muscle",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1950, frontWeight = 0.53, cgHeight = 1.8 },
			suspension = {
				front = { frequency = 2.4, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.6 },
				rear = { frequency = 2.45, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.3 },
			},
			tires = {
				front = axle(0.47, { peakSlipAngle = 7 }),
				rear = axle(0.48, { peakSlipAngle = 7, slideGrip = 0.8 }),
			},
			steering = { lock = 34, rate = 165, counterSteer = 0.4 },
			engine = {
				shape = { torque = 1000, torqueRpm = 4400, powerRpm = 6100, low = 0.7 },
				redline = 6700,
				inertia = 0.3,
				braking = 85,
			},
			gearbox = {
				auto = { count = 8, launch = 13.5, topRpm = 6000, progression = 0.85 },
				final = 3.1,
				shiftTime = 0.18,
			},
			drivetrain = { layout = "RWD", diffLock = 0.45 },
			brakes = { force = 0.74, frontBias = 0.62 },
			assists = { stabilityAngle = 9, stabilityRange = 11 },
			aero = { dragArea = 0.72, liftArea = 0.18 },
		},
	},
	-- Tier 5 — Elite ---------------------------------------------------------
	{
		id = "vantor",
		name = "Aurelia Vantor",
		tier = 5,
		class = "Mid-engine supercar",
		price = 720000,
		unlockRank = 11,
		description = "Mid-engine supercar. Razor-sharp turn-in; rewards a precise hand.",
		topMph = 218,
		zeroToSixty = 2.5,
		body = body("super"),
		audio = "v12_exotic",
		slots = slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1520, frontWeight = 0.42, cgHeight = 1.35 },
			suspension = {
				front = {
					frequency = 2.8,
					dampingBump = 0.65,
					dampingRebound = 0.95,
					antiRoll = 0.5,
					travelBump = 0.45,
					travelDroop = 0.55,
				},
				rear = {
					frequency = 2.7,
					dampingBump = 0.65,
					dampingRebound = 0.95,
					antiRoll = 0.4,
					travelBump = 0.45,
					travelDroop = 0.55,
				},
			},
			tires = {
				front = axle(0.5, { peakSlipAngle = 6.5 }),
				rear = axle(0.5, { peakSlipAngle = 6.5, slideGrip = 0.84 }),
			},
			steering = { lock = 32, rate = 200, returnRate = 320, ackermann = 0.4, counterSteer = 0.45 },
			engine = {
				shape = { torque = 800, torqueRpm = 5500, powerRpm = 7800, low = 0.62 },
				idle = 1000,
				redline = 8600,
				inertia = 0.18,
				braking = 70,
			},
			gearbox = {
				auto = { count = 7, launch = 14, topRpm = 8000, progression = 0.8 },
				final = 3.4,
				shiftTime = 0.1,
			},
			drivetrain = { layout = "RWD", diffLock = 0.45 },
			brakes = { force = 0.8, frontBias = 0.58 },
			assists = { stabilityAngle = 7, stabilityRange = 9 },
			aero = { dragArea = 0.6, liftArea = 0.45, balance = 0.42 },
			wheels = { inertia = 1.2 },
		},
	},
	{
		id = "apex",
		name = "Vireo Apex",
		tier = 5,
		class = "AWD hypercar",
		price = 890000,
		unlockRank = 12,
		description = "All-wheel-drive hybrid hypercar. Unshakeable grip, instant thrust.",
		topMph = 214,
		zeroToSixty = 2.0,
		body = body("super", { length = 16.9, height = 4.2, wheelbase = 9.9 }),
		audio = "v12_exotic",
		slots = slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1680, frontWeight = 0.45, cgHeight = 1.35 },
			suspension = {
				front = {
					frequency = 2.8,
					dampingBump = 0.65,
					dampingRebound = 0.95,
					antiRoll = 0.6,
					travelBump = 0.45,
					travelDroop = 0.55,
				},
				rear = {
					frequency = 2.8,
					dampingBump = 0.65,
					dampingRebound = 0.95,
					antiRoll = 0.5,
					travelBump = 0.45,
					travelDroop = 0.55,
				},
			},
			tires = { front = axle(0.52, { peakSlipAngle = 6.5 }), rear = axle(0.53, { peakSlipAngle = 6.5 }) },
			steering = { lock = 32, rate = 190, returnRate = 320, ackermann = 0.4 },
			engine = {
				shape = { torque = 1050, torqueRpm = 3500, powerRpm = 7000, low = 0.85 },
				idle = 900,
				redline = 8000,
				inertia = 0.18,
			},
			gearbox = {
				auto = { count = 8, launch = 15, topRpm = 7400, progression = 0.85 },
				final = 3.3,
				shiftTime = 0.08,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.4, diffLock = 0.4, centreLock = 0.6 },
			brakes = { force = 0.82, frontBias = 0.58 },
			aero = { dragArea = 0.62, liftArea = 0.55, balance = 0.44 },
			wheels = { inertia = 1.2 },
		},
	},
	{
		id = "fury_interceptor",
		name = "Brannock Fury Interceptor",
		tier = 5,
		class = "Interceptor coupe",
		price = 680000,
		unlockRank = 12,
		description = "The Fury taken to the limit: widebody, huge power, a hand on the scruff.",
		topMph = 210,
		zeroToSixty = 2.6,
		body = body(
			"muscle",
			{
				width = 7.1,
				trackFront = 6.05,
				trackRear = 6.15,
				wheelRadius = 1.3,
				wheelWidth = 1.15,
				rideHeight = 0.55,
				height = 4.65,
			}
		),
		audio = "v8_muscle",
		slots = slotsWithout({}),
		tune = {
			mass = { kg = 1820, frontWeight = 0.54, cgHeight = 1.6 },
			suspension = {
				front = { frequency = 2.6, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.6 },
				rear = { frequency = 2.6, dampingBump = 0.6, dampingRebound = 0.9, antiRoll = 0.35 },
			},
			tires = {
				front = axle(0.49, { peakSlipAngle = 7 }),
				rear = axle(0.5, { peakSlipAngle = 7, slideGrip = 0.82 }),
			},
			steering = { lock = 34, rate = 175, counterSteer = 0.4 },
			engine = {
				shape = { torque = 1150, torqueRpm = 4600, powerRpm = 6400, low = 0.7 },
				redline = 7000,
				inertia = 0.3,
				braking = 90,
			},
			gearbox = {
				auto = { count = 8, launch = 13, topRpm = 6400, progression = 0.85 },
				final = 3.1,
				shiftTime = 0.14,
			},
			drivetrain = { layout = "RWD", diffLock = 0.5 },
			brakes = { force = 0.8, frontBias = 0.6 },
			assists = { stabilityAngle = 9, stabilityRange = 11 },
			aero = { dragArea = 0.7, liftArea = 0.35 },
		},
	},
}

local function bar(value: number, low: number, high: number): number
	return math.clamp(math.floor(1 + 9 * (value - low) / (high - low) + 0.5), 1, 10)
end

local defs: { VehicleDef } = {}
local byId: { [string]: VehicleDef } = {}

for _, entry in ENTRIES do
	local topSpeed = Units.fromMph(entry.topMph)
	local chassis = ChassisSpec.build(entry.tune, entry.body, topSpeed)
	local d = chassis.derived
	local tires = chassis.tires
	local grip = (tires.front.grip + tires.rear.grip) * 0.5
	local def: VehicleDef = {
		id = entry.id,
		name = entry.name,
		tier = entry.tier,
		class = entry.class,
		price = entry.price,
		unlockRank = entry.unlockRank,
		description = entry.description,
		display = {
			speed = bar(entry.topMph, 130, 220),
			accel = bar(-entry.zeroToSixty, -7.6, -2.6),
			handling = bar(grip, 0.39, 0.53),
			braking = bar(math.min(chassis.brakes.force, grip * tires.front.longGrip), 0.4, 0.56),
		},
		topSpeed = topSpeed,
		power = math.floor(d.powerHp + 0.5),
		drivetrain = chassis.drivetrain.layout,
		zeroToSixty = entry.zeroToSixty,
		chassis = chassis,
		body = entry.body,
		audio = entry.audio,
		slots = entry.slots,
	}
	table.insert(defs, def)
	byId[def.id] = def
end

table.sort(defs, function(a: VehicleDef, b: VehicleDef): boolean
	if a.tier ~= b.tier then
		return a.tier < b.tier
	end
	if a.price ~= b.price then
		return a.price < b.price
	end
	return a.id < b.id
end)

VehicleCatalog.starterIds = { "sentinel", "dart" }

-- Catalog entry by id, nil when unknown. Never yields.
function VehicleCatalog.get(id: string): VehicleDef?
	return byId[id]
end

-- Every vehicle, ordered by tier, then price. Do not mutate.
function VehicleCatalog.all(): { VehicleDef }
	return defs
end

return VehicleCatalog
