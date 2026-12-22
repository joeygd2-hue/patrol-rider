--!strict
--[[
	Tier7Legend — Tier 7, Legend: there is nothing above these.
	Shapes follow a real car of the class (dimensions, weight, power, gears
	from public data sheets, 1 stud = 0.28 m); makers and names are ours.
	Tune fields: Vehicle/ChassisTypes. `launch` is fitted by
	tools/vehicle/calibrate.luau so the 0-60 time matches the data sheet.
]]

local Sheet = require(script.Parent.Sheet)

local ENTRIES: { Sheet.Entry } = {
	{
		id = "tempest",
		name = "Aurelia Tempest",
		class = "V12 flagship",
		price = 1_150_000,
		unlockRank = 12,
		description = "Twelve cylinders, no turbos, scissor doors. Every launch is an event.",
		topMph = 218,
		zeroToSixty = 2.7,
		body = Sheet.body("super", {
			length = 4797,
			width = 2030,
			height = 1136,
			wheelbase = 2700,
			trackFront = 1720,
			trackRear = 1680,
			tyre = 342,
			tyreWidth = 300,
			clearance = 115,
		}),
		audio = "v12_exotic",
		slots = Sheet.slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1740, frontWeight = 0.43, cgHeight = 1.35 },
			suspension = Sheet.springs(2.85, 2.8, 0.5, 0.4, { 0.65, 0.95 }, { 0.45, 0.55 }),
			tires = Sheet.tyres(0.545, 0.55, 6.2, 0.81),
			steering = { lock = 32, rate = 205, returnRate = 330, ackermann = 0.4, counterSteer = 0.4 },
			engine = {
				shape = { torque = 690, torqueRpm = 5500, hp = 730, powerRpm = 8400, low = 0.62 },
				idle = 1000,
				redline = 8700,
				inertia = 0.2,
				braking = 80,
				stall = 3000,
			},
			gearbox = {
				auto = { count = 7, launch = 13.8, topRpm = 8300, progression = 0.85 },
				final = 3.3,
				shiftTime = 0.1,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.25, diffLock = 0.5, centreLock = 0.4, launch = 1.37 },
			brakes = { force = 0.96, frontBias = 0.57 },
			assists = { stabilityAngle = 9, stabilityRange = 11, yawDamping = 0.8 },
			aero = { dragArea = 0.59, liftArea = 0.6, balance = 0.42 },
			wheels = { inertia = 1.3 },
		},
	},
	{
		id = "monarch",
		name = "Delacourt Monarch",
		class = "Quad-turbo hypercar",
		price = 1_700_000,
		unlockRank = 12,
		description = "Sixteen cylinders, four turbos, fifteen hundred horsepower. The chase is over.",
		topMph = 261,
		zeroToSixty = 2.4,
		body = Sheet.body("super", {
			length = 4544,
			width = 2038,
			height = 1212,
			wheelbase = 2711,
			trackFront = 1749,
			trackRear = 1661,
			tyre = 347,
			tyreWidth = 280,
			clearance = 115,
		}),
		audio = "v12_exotic",
		slots = Sheet.slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1995, frontWeight = 0.43, cgHeight = 1.4 },
			suspension = Sheet.springs(2.85, 2.85, 0.65, 0.5, { 0.65, 0.95 }, { 0.45, 0.55 }),
			tires = Sheet.tyres(0.56, 0.57, 6.2),
			steering = { lock = 32, rate = 195, returnRate = 320, ackermann = 0.4 },
			engine = {
				shape = { torque = 1600, torqueRpm = 2000, flatTo = 6000, hp = 1479, powerRpm = 6700, low = 0.62 },
				idle = 900,
				redline = 7100,
				inertia = 0.3,
				braking = 90,
				stall = 3200,
			},
			gearbox = {
				auto = { count = 7, launch = 11.6, topRpm = 6600, progression = 0.85 },
				final = 2.79,
				shiftTime = 0.08,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.4, diffLock = 0.5, centreLock = 0.65, launch = 1.37 },
			brakes = { force = 1, frontBias = 0.57 },
			aero = { dragArea = 0.64, liftArea = 0.7, balance = 0.44 },
			wheels = { inertia = 1.6 },
		},
	},
}

return ENTRIES
