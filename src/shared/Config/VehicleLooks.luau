--!strict
--[[
	VehicleLooks — every "tune by eye" value of the player's car: the seated
	driver (head room), the chase camera and the car's lights on the road.
	Data only; read by Vehicle/Parts/Geometry, Vehicle/ChaseCamera,
	Vehicle/RoadLights, Vehicle/SpillLights, CameraController and
	EmergencyLightsController.

	Nothing here can be seen offline. Each value carries the symptom the local
	session may report in Studio and which way to turn it. Offline specs
	(tests/specs/vehicle/ChaseCamera.spec.luau, tests/specs/art/
	VehicleBuilder.spec.luau "driver seat", tests/specs/art/RoadLights.spec.luau)
	print the resulting numbers and fail when a value leaves its target band,
	so after a change run `tools/check.sh test vehicle` and `... test art`.
]]

local VehicleLooks = {}

--------------------------------------------------------------------------
-- Seated driver (Geometry places the DriveSeat from these).
--------------------------------------------------------------------------

-- Distances in studs above the DriveSeat part's TOP surface, for a seated
-- R15 character at scale 1. Roblox's SeatWeld holds the character's root
-- about 2 studs above the seat (research/05 §Seat); a default R15 head top
-- sits about 2.3-2.6 above the root, hair adds about 0.3. Calibrated on
-- docs/studio/2026-12-22-main-first-boot/03-deployed-at-hq.jpg: with the
-- seat top at 1.65 the owner's hair top was 6.55 above the road (camera pose
-- known from the code, roof edges matched to 2 px), so headTop = 4.9 +- 0.2.
export type Occupant = {
	headTop: number,
	headBottom: number,
	headHalfWidth: number,
	headHalfDepth: number,
	headForward: number,
	hips: number,
	thighs: number,
	roofClearance: number,
	hipClearance: number,
	thighDip: number,
	roadClearance: number,
	cushionAboveFloor: number,
	headMargin: number,
	maxRoofLift: number,
}

VehicleLooks.Occupant = {
	-- Head or hair still pokes through the roof -> raise by the overshoot
	-- (Studio: hair handle top minus DriveSeat top). Driver sits far below the
	-- roof with lots of air above the head -> lower it. Seats drop and low
	-- roofs rise automatically to keep the head box inside.
	headTop = 4.9,
	headBottom = 3.3, -- chin: bottom of the head box
	headHalfWidth = 0.75, -- 1.5 wide with hair (measured 1.5 in the same screenshot)
	headHalfDepth = 0.75,
	headForward = 0, -- head centre ahead (-) / behind (+) the seat centre
	-- Collidable LowerTorso underside. Keep it above the chassis floor or the
	-- driver's body can scrape the road.
	hips = 1.0,
	thighs = 0.5, -- thigh underside: the visible cushion is built here
	roofClearance = 0.05, -- gap kept between the head box and the roof underside
	hipClearance = 0.1, -- LowerTorso underside stays this far above the floor (ride height)
	thighDip = 0.4, -- thighs may sit this far below the floor (hidden by the sills)
	roadClearance = 0.1, -- ...but never closer to the road than this
	cushionAboveFloor = 0.9, -- preferred cushion height when the roof has room (tall cars)
	headMargin = 0.05, -- head kept this far behind the windscreen top / ahead of the rear glass
	-- Low cars (gt, super) cannot hold an upright R15 driver under their real
	-- roof: the visual roof rises by what is missing, at most this. Driver
	-- head pokes through a supercar roof -> raise; supercar looks too tall and
	-- the head has room -> lower headTop first.
	maxRoofLift = 0.8,
} :: Occupant

--------------------------------------------------------------------------
-- Chase camera (owner recording targets, notes.md "Camera and speed").
--------------------------------------------------------------------------

export type ChaseKey = {
	mph: number, -- speed this key applies at (absolute, not a fraction of top speed)
	distance: number, -- eye behind the car centre, studs (horizontal)
	height: number, -- eye above the road, studs
	pitch: number, -- camera looks down by this many degrees
	fov: number, -- vertical field of view, degrees (Camera.FieldOfView)
}
export type ShareTarget = { mph: number, share: number, tolerance: number }

-- What the chase camera does when the speed changes (Vehicle/SpeedFeel).
export type SpeedFeel = {
	fullAcceleration: number,
	ownShare: number,
	launchPeak: number,
	fullBraking: number,
	ignoreAbove: number,
	launchDistance: number,
	launchFov: number,
	brakeDistance: number,
	brakeFov: number,
	shiftShove: number,
	boostShove: number,
	limit: number,
	senseFrequency: number,
	frequency: number,
	damping: number,
	trembleFrom: number,
	trembleFull: number,
	trembleStuds: number,
	reducedMotion: number,
}

export type Camera = {
	feel: SpeedFeel,
	reference: { width: number, length: number, height: number, rideHeight: number },
	referenceAspect: number,
	chase: { ChaseKey },
	near: { ChaseKey },
	nearKick: number,
	targets: { ShareTarget },
	pitchRange: { number },
	horizonRange: { number },
	carBottomMax: number,
	boostFov: number,
	fovMax: number,
	speedFrequency: number,
	fovFrequency: number,
	heightFrequency: number,
	heightSnap: number,
	headingSpeedGain: number,
	driftFollow: number,
	shareHeight: number,
}

VehicleLooks.Camera = {
	-- Keys are framed for this body (the Sentinel). Other cars keep the same
	-- framing: the gap behind the rear bumper and the height above the roof
	-- scale with the car's width.
	reference = { width = 6.8, length = 18.6, height = 5.2, rideHeight = 0.75 },
	-- The owner recording's game view (1027 x 680). View shares are quoted at
	-- this aspect; a 16:9 screen shows the same car a little smaller (x 0.85).
	referenceAspect = 1027 / 680,
	-- Linear in mph between keys; held flat past the last key. The car sits
	-- with its rear bumper at ~78 % of the screen height parked and ~60 % at
	-- speed (recording 2 frames t092, t125), the road behind it filling the
	-- bottom third (where the tail-light pool lands).
	-- Car too big / too small on screen at a speed -> raise / lower `distance`
	-- there (share ~ 1 / (distance - 9.3)). Car too low on screen (plate under
	-- the radar panel) -> raise `height` or lower `pitch`. Horizon too high
	-- (sky fills the top half) -> raise `pitch`. Speed feels slow -> widen
	-- `fov` at the fast keys (keep <= 100: fish-eye past that, note 28).
	chase = {
		{ mph = 0, distance = 17.5, height = 6.8, pitch = 15, fov = 70 },
		{ mph = 30, distance = 22.4, height = 8.8, pitch = 15, fov = 73 },
		{ mph = 55, distance = 28.3, height = 10.6, pitch = 15, fov = 76 },
		{ mph = 100, distance = 31.1, height = 11.3, pitch = 15, fov = 82 },
		{ mph = 150, distance = 32.0, height = 11.8, pitch = 15, fov = 88 },
		{ mph = 220, distance = 33.7, height = 12.8, pitch = 15, fov = 90 },
		{ mph = 280, distance = 35.0, height = 13.3, pitch = 15, fov = 95 },
	},
	-- The near view (the default): low and close behind the car, which keeps
	-- its size on the screen at every speed. Owner recording of 2026-12-22,
	-- 1046 x 588: car 31 % of the picture's width parked, 28-32 % at 116-127
	-- mph, horizon just above the roof line. Same reading as above; the car
	-- hides the road ahead -> raise `height` and `pitch` together.
	near = {
		{ mph = 0, distance = 20.4, height = 6.3, pitch = 7.5, fov = 56 },
		{ mph = 55, distance = 20.4, height = 6.3, pitch = 7.5, fov = 58 },
		{ mph = 125, distance = 20.6, height = 6.4, pitch = 7.5, fov = 62 },
		{ mph = 200, distance = 21, height = 6.5, pitch = 7.5, fov = 68 },
		{ mph = 280, distance = 21.4, height = 6.6, pitch = 7.5, fov = 73 },
	},
	nearKick = 0.35, -- share of the jolt's distance in the near view (the car stays steady)
	-- Lens check on recording 2 at 187 mph (mirror width against rear width):
	-- eye 7.6 m behind the bumper, 86 degrees vertical; ours there: 6.8 m, 89.
	-- Car width as a share of the view width (reference aspect). Recording 1:
	-- 35 % parked, 14 % at 55 mph, 9-10 % at 154-163 mph; recording 2
	-- (docs/studio/2026-12-22-owner-recording-2): 9 % at 188 mph in its far
	-- chase view.
	targets = {
		{ mph = 0, share = 0.35, tolerance = 0.03 },
		{ mph = 55, share = 0.14, tolerance = 0.015 },
		{ mph = 150, share = 0.095, tolerance = 0.005 },
		{ mph = 188, share = 0.09, tolerance = 0.006 },
	},
	-- Degrees down. Recording 1 says 15-20, recording 2 says 10-15: 15 suits both.
	pitchRange = { 15, 20 },
	horizonRange = { 0.28, 0.37 }, -- horizon line, fraction of the screen height from the top
	carBottomMax = 0.84, -- rear bumper stays above this line (the radar panel starts at ~0.855)
	boostFov = 5, -- extra degrees while the Focus boost adds power
	fovMax = 108, -- never wider, with boost and a launch together (fish-eye)
	-- How fast the framing follows a speed change (Hz). Camera pumps in and
	-- out on every throttle lift -> lower. Car shrinks too late after a launch -> raise.
	speedFrequency = 0.9,
	fovFrequency = 2,
	-- The eye follows the car's height through this spring (Hz), so seams and
	-- bumps move the car on the screen, not the whole view. View still shakes
	-- on bumps -> lower; camera sinks into the road on a ramp -> raise.
	heightFrequency = 3,
	heightSnap = 6, -- studs of difference that mean "the car was moved": jump there
	-- The heading spring gets this much stiffer from 60 to 160 mph: at speed
	-- the view stays behind the car through a lane change.
	headingSpeedGain = 0.8,
	driftFollow = 0.6, -- share of the direction of travel in the chase view during a held slide
	feel = {
		-- Forward acceleration (studs/s^2) that gives the full reaction.
		-- Everything feels like a rocket -> raise.
		fullAcceleration = 34,
		-- How far each car's own launch counts instead (0 none, 1 only its
		-- own). Slow cars feel dead -> raise.
		ownShare = 0.5,
		launchPeak = 1.3, -- launch acceleration over the 0-60 average
		fullBraking = 45,
		ignoreAbove = 160, -- studs/s^2: a crash or a recover, not driving
		-- Full launch: the car runs this far away from the camera and the view
		-- opens this much. No jolt -> raise; sea-sick -> lower.
		launchDistance = 4.5,
		launchFov = 9,
		brakeDistance = 2.6,
		brakeFov = 4,
		-- Shove at an upshift under power and when the boost cuts in (units of
		-- full reaction per second).
		shiftShove = 3.2,
		boostShove = 5,
		limit = 1.35, -- a shove on top of a launch stops here
		senseFrequency = 4, -- Hz, smooths the measured acceleration (gear gaps stay visible)
		frequency = 1.5, -- Hz; slower -> heavier, faster -> snappier
		damping = 0.6, -- under 1: swings past once, that is the jolt
		-- Fine tremble at the top end (off with the cameraShake setting).
		trembleFrom = 110, -- mph
		trembleFull = 230,
		trembleStuds = 0.14,
		reducedMotion = 0.25, -- share left when the player asked for reduced motion
	},
	shareHeight = 0.4, -- point on the rear face used for the share maths, fraction of body height
} :: Camera

--------------------------------------------------------------------------
-- Car lights on the road (client-built; RoadLights, SpillLights).
--------------------------------------------------------------------------

export type Beam = {
	angle: number, -- SpotLight.Angle, full cone, degrees (max 180)
	range: number, -- studs (the engine caps Range at 60)
	brightness: number,
	pitch: number, -- degrees below horizontal
}

export type Lights = {
	maxRange: number,
	head: {
		color: Color3,
		low: Beam,
		high: Beam,
		highFromMph: number,
		highFullMph: number,
		forward: number,
		shadows: boolean,
	},
	remoteHead: Beam,
	tail: {
		color: Color3,
		angle: number,
		reach: number,
		range: number,
		brightness: number,
		back: number,
		highLamp: number,
		highNarrow: number,
	},
	brake: { reach: number, range: number, brightness: number },
	counts: { [string]: { head: number, tail: number, shadows: boolean } },
	remoteMax: number,
	remoteDistance: number,
	rideHeight: number,
	laneHalfWidth: number,
	tailHalfWidthMax: number,
	tailReachRange: { number },
}

VehicleLooks.Lights = {
	maxRange = 60, -- Light.Range engine cap; values above are clamped by Roblox
	-- Headlights (white pool ahead of the car, owner recording 2): SpotLights
	-- on attachments just in front of HeadL/HeadR, aimed down by `pitch`.
	-- Below `highFromMph` the low beam, above `highFullMph` the high beam,
	-- blended between (an automatic high beam on the highway). Night only.
	-- No visible white pool on the road at night -> raise `brightness` first,
	-- then `pitch` (more light lands near the car). Pool too short -> raise
	-- `range` (max 60) or lower `pitch`. Pool floods the verge -> lower `angle`.
	head = {
		color = Color3.fromRGB(255, 244, 226),
		-- 5 and 6.5 disappeared under the Beltway lamps (Studio, 2026-12-22)
		low = { angle = 62, range = 48, brightness = 7, pitch = 6 },
		high = { angle = 46, range = 60, brightness = 8.5, pitch = 1.5 },
		highFromMph = 35,
		highFullMph = 65,
		forward = 0.25, -- studs in front of the lamp face (outside the bumper)
		shadows = true, -- the local car only (research/05 §11.8); off on graphicsLow
	},
	-- Other players' cars and AI police: one centred SpotLight, no shadows.
	remoteHead = { angle = 56, range = 40, brightness = 2.5, pitch = 4 },
	-- Red pool on the road behind the car (owner recording 2: the strongest
	-- colour on screen, the bottom third of the chase view, about two car
	-- lengths, brightest under the bumper, ~(150, 50, 15) in the capture).
	-- One SpotLight between the tail lamps aimed back and down; RoadLights
	-- picks the pitch so the cone's upper edge meets the road `reach` car
	-- lengths behind the lamp. Pool too faint / not the strongest colour ->
	-- raise `brightness`. Pool too short -> raise `reach` (and `range` with
	-- it: range must exceed reach x car length). Red on the next lanes ->
	-- lower `angle`. Pool too pink / too orange -> `color`.
	tail = {
		color = Color3.fromRGB(255, 46, 18),
		angle = 105,
		reach = 2, -- car lengths behind the tail lamps
		range = 44,
		brightness = 4,
		back = 0.25, -- studs behind the tail lamp face
		-- lamps of an SUV or pickup hang higher and would paint the next lanes:
		-- the cone narrows by so many degrees per stud above `highLamp`
		highLamp = 3.5,
		highNarrow = 17,
	},
	-- Braking: the same tail light, brighter and a little longer. Brake not
	-- clearly brighter than the tail glow -> raise `brightness`.
	brake = { reach = 2.3, range = 50, brightness = 9 },
	-- Lights per car. The player's own car (while driving it) gets the full
	-- set; every other car is cheaper. `graphicsLow` drops to one headlight
	-- and no shadows.
	counts = {
		["local"] = { head = 2, tail = 1, shadows = true },
		localLow = { head = 1, tail = 1, shadows = false },
		remote = { head = 1, tail = 1, shadows = false },
	},
	remoteMax = 3, -- nearest other cars that get road lights at night
	remoteDistance = 260, -- studs from the camera
	rideHeight = 0.75, -- road below the chassis when the car has no catalog id (AI police)
	-- Spec bounds (tests/specs/art/RoadLights.spec.luau), not engine values:
	laneHalfWidth = 6, -- WorldConfig.Highway.laneWidth 12
	tailHalfWidthMax = 10.5, -- red pool at most the lane, its lane lines and a quarter of the next lane each side
	tailReachRange = { 1.6, 2.6 }, -- car lengths behind the rear bumper where the pool ends
} :: Lights

-- Emergency-light spill: PointLights on the roof bar that flash red/blue on
-- nearby surfaces (the car's own body, walls, cars alongside). Range 24 at
-- Brightness 3 (until 2026-12-22) tinted the whole road and both lane lines
-- red (Studio screenshots 04/05). SpillLights sets each light's Range so it
-- reaches the road `groundRadius` studs around its host. Red/blue still
-- reaches the lane lines -> lower `groundRadius`. Flash invisible on the
-- car body -> raise `brightness`.
export type Spill = {
	groundRadius: number,
	brightness: number,
	lights: { [string]: number },
	maxLitVehicles: number,
	glowSize: number,
	maxGroundRadius: number,
}

VehicleLooks.Spill = {
	groundRadius = 6,
	brightness = 2,
	lights = { ["local"] = 2, remote = 1 }, -- PointLights per car (own car / everyone else)
	maxLitVehicles = 6, -- nearest vehicles that get spill lights at all
	glowSize = 3, -- studs, night glow sprite on each spill host
	maxGroundRadius = 7, -- spec bound: the lit road disc stays inside the lane lines
} :: Spill

return VehicleLooks
