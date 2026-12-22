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
	follow = 60, -- hands turn with the rim up to this many degrees, then let it slide
	-- (100 laid the outer arm straight across the hub at full lock: Studio, 2026-12-22)
	reach = 0.16, -- seconds for the hand to travel to the lever and back
	rest = 0.18, -- seconds the hand stays on the lever after a change
	smoothTime = 0.04,
}

-- Driver's arms in the cockpit view (client Cockpit/Arms), studs ----------------

CockpitConfig.Arms = {
	shoulder = Vector3.new(0.68, -0.85, 0.2), -- from the eye: aside, up, back; sleeves too close -> lower y
	bend = 0.9, -- longest reach as a share of the arm's length: elbows look locked -> lower
	elbow = Vector3.new(0.55, -1, 0.15), -- where the elbows point: aside, up, back
	rim = 0.06, -- half the thickness of a modelled wheel's rim
	priority = 90, -- mesh queue: before the other cars of the street
	sleeve = Color3.fromRGB(41, 51, 78), -- plain stand-ins while the meshes are built
	glove = Color3.fromRGB(36, 36, 40),
}

-- Light on the dashboard, wheel and sleeves in the cockpit view: without it the
-- cabin is black at night (measured in Studio, 2026-12-22). Only on the own
-- screen, and only while the view is on.
--   "cabin glows like a lamp" -> lower brightness; "wheel still black" -> raise it
CockpitConfig.CabinLight = {
	at = Vector3.new(0, 0.35, -0.2), -- from the eye: aside, up, back
	color = Color3.fromRGB(255, 240, 222),
	brightness = 0.55,
	range = 7,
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
