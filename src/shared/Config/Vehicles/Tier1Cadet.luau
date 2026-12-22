--!strict
--[[
	Tier1Cadet — Tier 1, Cadet: the cars every recruit starts in. Slow enough to learn on,
	lively enough to enjoy.
	Shapes follow a real car of the class (dimensions, weight, power, gears
	from public data sheets, 1 stud = 0.28 m); makers and names are ours.
	Tune fields: Vehicle/ChassisTypes. `launch` is fitted by
	tools/vehicle/calibrate.luau so the 0-60 time matches the data sheet.
]]

local Sheet = require(script.Parent.Sheet)

local ENTRIES: { Sheet.Entry } = {
	{
		id = "sentinel",
		name = "Halberd Sentinel",
		class = "Full-size sedan",
		price = 0,
		unlockRank = 1,
		description = "Full-size rear-drive patrol sedan with a lazy V8. Soft, forgiving, everywhere.",
		topMph = 132,
		zeroToSixty = 7.4,
		body = Sheet.body("sedan", {
			length = 5385,
			width = 1986,
			height = 1483,
			wheelbase = 2913,
			trackFront = 1610,
			trackRear = 1664,
			tyre = 345,
			tyreWidth = 235,
			clearance = 150,
		}),
		audio = "v8_sedan",
		slots = Sheet.slotsWithout({}),
		tune = {
			mass = { kg = 1885, frontWeight = 0.55, cgHeight = 2.0 },
			suspension = Sheet.springs(1.85, 2.0, 0.35, 0.2, { 0.5, 0.75 }),
			tires = Sheet.tyres(0.4, 0.41, 8.5),
			steering = { lock = 36, rate = 140, counterSteer = 0.6 },
			engine = {
				shape = { torque = 403, torqueRpm = 4000, hp = 250, powerRpm = 5000, low = 0.78 },
				idle = 700,
				redline = 5600,
				inertia = 0.26,
				braking = 65,
			},
			gearbox = {
				auto = { count = 4, launch = 10, topRpm = 4900, progression = 0.95 },
				final = 3.27,
				shiftTime = 0.34,
			},
			drivetrain = { layout = "RWD", diffLock = 0.2, launch = 1.2 },
			brakes = { force = 0.57, frontBias = 0.65 },
			aero = { dragArea = 0.66 },
		},
	},
	{
		id = "dart",
		name = "Corva Dart",
		class = "Mid-size sedan",
		price = 0,
		unlockRank = 1,
		description = "Front-drive patrol sedan with a keen V6. Light, eager, pulls itself straight.",
		topMph = 141,
		zeroToSixty = 6,
		body = Sheet.body("sedan", {
			length = 5090,
			width = 1851,
			height = 1491,
			wheelbase = 2807,
			trackFront = 1585,
			trackRear = 1560,
			tyre = 336,
			tyreWidth = 235,
			clearance = 150,
		}),
		audio = "v6_sedan",
		slots = Sheet.slotsWithout({ "pushbar" }),
		tune = {
			mass = { kg = 1655, frontWeight = 0.61, cgHeight = 1.85 },
			suspension = Sheet.springs(2.1, 2.3, 0.25, 0.55, { 0.55, 0.85 }),
			tires = Sheet.tyres(0.42, 0.41, 7.5),
			steering = { lock = 37, rate = 170, returnRate = 300 },
			engine = {
				shape = { torque = 355, torqueRpm = 5300, hp = 302, powerRpm = 6500, low = 0.72 },
				idle = 750,
				redline = 7000,
				inertia = 0.16,
				braking = 45,
			},
			gearbox = {
				auto = { count = 6, launch = 12, topRpm = 6200, progression = 0.85 },
				final = 3.29,
				shiftTime = 0.28,
			},
			drivetrain = { layout = "FWD", diffLock = 0.1, launch = 0.61 },
			brakes = { force = 0.59, frontBias = 0.67, handbrake = 0.55 },
			aero = { dragArea = 0.61 },
			wheels = { inertia = 1.2 },
		},
	},
	{
		id = "sentinel_pi",
		name = "Halberd Sentinel PI",
		class = "Pursuit sedan",
		price = 24_000,
		unlockRank = 2,
		description = "The new Sentinel: twin turbos and all-wheel drive. The quickest car in the academy.",
		topMph = 148,
		zeroToSixty = 5.7,
		body = Sheet.body("sedan", {
			length = 5156,
			width = 1936,
			height = 1544,
			wheelbase = 2868,
			trackFront = 1656,
			trackRear = 1664,
			tyre = 363,
			tyreWidth = 245,
			clearance = 145,
		}),
		audio = "v6_turbo",
		slots = Sheet.slotsWithout({}),
		tune = {
			mass = { kg = 1970, frontWeight = 0.57, cgHeight = 1.95 },
			suspension = Sheet.springs(2.1, 2.25, 0.45, 0.35),
			tires = Sheet.tyres(0.42, 0.42, 7.5),
			steering = { lock = 35, rate = 155 },
			engine = {
				shape = { torque = 475, torqueRpm = 1900, flatTo = 5200, hp = 365, powerRpm = 5500, low = 0.7 },
				idle = 750,
				redline = 6500,
				inertia = 0.22,
				braking = 60,
			},
			gearbox = {
				auto = { count = 6, launch = 14.0, topRpm = 5700, progression = 0.85 },
				final = 3.16,
				shiftTime = 0.24,
			},
			drivetrain = { layout = "AWD", frontSplit = 0.5, diffLock = 0.25, centreLock = 0.45, launch = 0.7 },
			brakes = { force = 0.61, frontBias = 0.65 },
			aero = { dragArea = 0.63 },
		},
	},
}

return ENTRIES
