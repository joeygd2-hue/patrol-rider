--!strict
--[[
	CockpitConfig — what kind of cockpit each car has and how its parts move.

	`cluster`  "classic" (round analogue dials), "digital" (modern screen with
	           a rev bar) or "exotic" (gear in a hexagon between two rev wings)
	`shifter`  "auto" (P R N D lever), "sequential" (paddles; the lever is
	           nudged fore and aft) or "manual" (H pattern)

	Cars not listed get a kit from their body style and tier, so a new catalog
	entry works without touching this file. All values here are starting
	points for tuning in Studio; the comment says what to change for which
	complaint.
]]

export type Kit = {
	cluster: string,
	shifter: string,
	wheelTurn: number, -- steering wheel degrees each way at full lock
}

local CockpitConfig = {}

-- About 450 degrees lock to lock at walking speed. The road wheels steer less
-- the faster the car goes, so the hand movement shrinks with them.
CockpitConfig.WHEEL_TURN = 225
CockpitConfig.WHEEL_TURN_FAST = 180 -- quick racks of sports and super cars

local cars: { [string]: { cluster: string?, shifter: string? } } = {
	sentinel = { cluster = "classic" },
	dart = { cluster = "classic" },
	sentinel_pi = { cluster = "classic" },
	mustero = { shifter = "manual" },
	rally_rs = { cluster = "classic", shifter = "manual" },
	fury = { cluster = "classic", shifter = "manual" },
	fury_interceptor = { shifter = "manual" },
	stratos = { shifter = "sequential" },
	vantage = { cluster = "digital" },
	ronin = { cluster = "classic", shifter = "sequential" },
	stingray = { shifter = "sequential" },
	kestrel = { cluster = "digital", shifter = "sequential" },
	argent = { cluster = "digital", shifter = "sequential" },
	colossus = { cluster = "exotic" },
	monarch = { cluster = "classic", shifter = "sequential" }, -- the real one keeps a needle speedometer
}

-- The kit of a car. Pure.
function CockpitConfig.get(id: string, style: string, tier: number): Kit
	local entry = cars[id]
	local super = style == "super"
	local sporty = super or style == "gt" or style == "sport"
	return {
		cluster = entry and entry.cluster or (if super then "exotic" elseif tier <= 1 then "classic" else "digital"),
		shifter = entry and entry.shifter or (if super or style == "gt" then "sequential" else "auto"),
		wheelTurn = if sporty then CockpitConfig.WHEEL_TURN_FAST else CockpitConfig.WHEEL_TURN,
	}
end

-- Instruments ---------------------------------------------------------------

CockpitConfig.Needles = {
	-- spring frequency (Hz) and damping: lazy needle -> raise frequency;
	-- needle overshoots too much on a throttle blip -> raise damping
	rpm = { classic = { 5, 0.7 }, digital = { 11, 1 }, exotic = { 11, 1 } } :: { [string]: { number } },
	speed = { 2.6, 0.95 },
	limiterDrop = 260, -- rpm the needle falls between fuel cuts at the limiter
	limiterHz = 11, -- cuts per second
	dialSweep = 135, -- degrees each side of straight up
}

CockpitConfig.Startup = {
	up = 0.55, -- seconds: needles swing to the end of the scale
	hold = 0.12,
	down = 0.6,
	lamps = 2.2, -- every warning lamp stays lit this long
}

-- Fuel and temperature are ambience only: they never affect the car.
CockpitConfig.Ambience = {
	fuelFullMiles = 260, -- miles from full to the reserve
	fuelReserve = 0.14, -- the gauge never goes below this
	warmUp = 95, -- seconds to working temperature
	tempCold = 0.12,
	tempWorking = 0.5,
	tempLoad = 0.1, -- extra under sustained full throttle
}

-- Moving parts ---------------------------------------------------------------

CockpitConfig.Moving = {
	wheelHz = 9, -- smoothing of the steering wheel (raise if it lags the car)
	throttleDegrees = 17,
	brakeDegrees = 13,
	pedalHz = 14,
	-- lever angles in degrees, positive = toward the driver
	auto = { P = -13, R = -5, N = 2, D = 10 } :: { [string]: number },
	autoSeconds = 0.22,
	nudgeDegrees = 9, -- sequential lever: pulled back for up, pushed for down
	nudgeSeconds = 0.2,
	gateFore = 11, -- H pattern: fore and aft throw
	gateSide = 8, -- H pattern: sideways per gate
	gateSeconds = 0.3,
}

CockpitConfig.DISTANCE = 45 -- studs: steering wheels of other cars turn closer than this

-- Driver's hands (IKControl) ---------------------------------------------------

CockpitConfig.Hands = {
	grip = 0.9, -- hand position as a share of the wheel radius
	angle = 80, -- degrees either side of the top: 90 = quarter to three
	follow = 100, -- hands turn with the rim up to this many degrees, then let it slide
	reach = 0.16, -- seconds for the hand to travel to the lever and back
	rest = 0.18, -- seconds the hand stays on the lever after a change
	smoothTime = 0.04,
}

-- Inside view: the driver's own arms and the cabin light ------------------------
-- An R15 arm is 1.04 studs (29 cm) thick and its upper part sits 1.9 studs from
-- the eye: at full size the two arms cover the lower half of the screen and the
-- dials (Studio 2026-12-22; the owner: "the arms are too thick"). The local
-- driver's arms are thinned while the cockpit view is on, nobody else sees it.
--   arms still cover the dials        -> lower armScale
--   hands look like sticks            -> raise handScale
--   wheel and dashboard black at night -> raise lightBrightness
--   cabin looks lit by a lamp         -> lower lightBrightness or lightRange
CockpitConfig.Inside = {
	armScale = 0.32, -- thickness of upper and lower arm (length stays)
	handScale = 0.45,
	lightColor = Color3.fromRGB(255, 240, 222),
	lightBrightness = 0.55,
	lightRange = 7,
}

-- Cockpit camera ---------------------------------------------------------------

CockpitConfig.Camera = {
	fov = 68, -- degrees at rest; dashboard fills too much -> raise
	fovSpeed = 15, -- extra at top speed
	fovHz = 1.6,
	pitch = -4, -- degrees: looks slightly down over the dash
	lag = 0.1, -- studs per g the head moves against the acceleration
	lagMax = 0.16,
	lagHz = 2.4,
	roll = 1.1, -- degrees of head roll per g sideways
	lookIn = 9, -- degrees the head turns into a corner at full lock
	lookHz = 2.2,
	mouse = 0.28, -- degrees per pixel while the right button is held
	stick = 115, -- degrees at full right stick
	yawMax = 135,
	pitchMax = 40,
	lookReturn = 3.2, -- Hz: back to straight ahead after letting go
	behindYaw = 158, -- LookBack: over the right shoulder
	behindShift = Vector3.new(0.35, 0.05, -0.1),
	vibration = 0.012, -- studs of road buzz at top speed
	focusAhead = 12, -- studs: keeps the default camera scripts from fading the body
	glass = 0.72, -- share by which the car's own windows are cleared
}

return CockpitConfig
