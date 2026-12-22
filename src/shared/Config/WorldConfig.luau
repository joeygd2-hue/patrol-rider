--!strict
--[[
	WorldConfig — tuning for the Meridian City generator (CityPlan), the
	geometry builder (WorldBuilder), WorldService (time of day, weather) and
	EnvironmentController. Distances in studs, speeds via Units.fromMph.

	Coordinates: north is -Z, east is +X, ground top at Y = 0, road surfaces at
	`RoadY` (+ highway elevation profile).
]]

local Units = require(script.Parent.Parent.Core.Units)

local WorldConfig = {}

-- The motor pool yard where every player starts (own file: it is long).
WorldConfig.Staging = require(script.Parent.YardConfig)

WorldConfig.LaneWidth = 14
WorldConfig.RoadY = 1 -- road surface height on flat ground
WorldConfig.Bounds = { minX = -13600, maxX = 13400, minZ = -18000, maxZ = 17600 }

-- The expressway network (World/Map; its shape comes from tools/map). Built by
-- World/Build/Expressway: decks on piers, outer walls, median, tunnels, the
-- suspension bridge, ground and sea.
WorldConfig.Expressway = {
	elevatedFrom = 14, -- studs: a road higher than this stands on piers
	girder = 5, -- thickness of a raised deck, beams included
	wall = 3.5, -- height of the outer walls over the road
	wallThick = 0.9,
	pierSpacing = 130,
	pier = 11, -- width of a pier's shaft
	tunnelHeight = 22, -- clear height
	tunnelLight = 40, -- studs between two lamps that light, in each tube
	tunnelLamp = 19.6, -- their height over the road
	tunnelNames = { -- by road, in the order of travel
		inner = { "Palace Tunnel", "Market Tunnel", "Westgate Tunnel" },
		outer = { "Port Tunnel" },
		bridge = {},
	} :: { [string]: { string } },
	seaY = -1.5,
	-- Bay by night or day too bright: darken seaColor first, then less reflectance
	seaColor = Color3.fromRGB(34, 58, 72),
	seaReflectance = 0.18,
	groundColor = Color3.fromRGB(92, 92, 90),
	wallColor = Color3.fromRGB(150, 150, 146),
	pierColor = Color3.fromRGB(136, 136, 132),
	portalColor = Color3.fromRGB(128, 126, 122),
	-- The suspension bridge on the Harbor Link: stations along that road.
	bridge = {
		road = "bridge",
		anchors = { 718, 3568 },
		towers = { 1125, 3161 },
		top = 440, -- height of the towers over the ground
		leg = Vector3.new(12, 0, 18),
		sag = 10, -- lowest point of the cables over the deck
		hangers = 44,
		color = Color3.fromRGB(196, 200, 204),
		cableColor = Color3.fromRGB(170, 174, 178),
	},
}

WorldConfig.Speeds = {
	HighwayStraight = Units.fromMph(75),
	HighwayCurve = Units.fromMph(70),
	HighwayTunnel = Units.fromMph(65),
	Aux = Units.fromMph(55),
	Ramp = Units.fromMph(45),
	RestArea = Units.fromMph(25),
	Arterial = Units.fromMph(35),
	Downtown = Units.fromMph(30),
	Street = Units.fromMph(30),
	Residential = Units.fromMph(25),
	TurnConnector = Units.fromMph(18),
	TestTrack = Units.fromMph(150),
}

-- The Meridian Beltway: a rounded rectangle driven clockwise (east along the
-- north side) by the inner carriageway and counter-clockwise by the outer.
WorldConfig.Highway = {
	name = "Meridian Beltway",
	halfX = 6400,
	halfZ = 4800,
	-- Cars hold a corner up to about sqrt(98 x radius) studs/s (2.8 real g):
	-- 2,000 studs = 274 mph on the inner carriageway. The straights must keep
	-- every interchange lane (1,300 studs each way) and bridge ramp; moving a
	-- corner moves every `s` below and in CorridorConfig.
	cornerRadius = { ne = 2200, se = 2000, sw = 2100, nw = 2000 },
	lanes = 4,
	-- Measured by the local session in the owner's recording and tuned in the
	-- engine (2026-12-22): 12 studs = 3.4 m. Real motorway lanes are 11.6 to
	-- 13. City streets keep `WorldConfig.LaneWidth`.
	laneWidth = 12,
	medianHalf = 6, -- loop centre line to the inside edge of lane 1
	shoulder = 8, -- right shoulder
	curveStep = 30, -- lane sampling on curves
	elevationStep = 20, -- lane sampling where the profile changes: 60 gave a 1.5 % kink at each piece, felt above 150 mph
	straightStep = 240, -- lane sampling on flat straights
	-- Interchange cross roads leave the loop at the clockwise distance `s`.
	-- Terminals sit `terminalOffset` inside and outside the loop centre line.
	terminalOffset = 520,
	overpassHeight = 22,
	offAux = { 1300, 950 }, -- deceleration lane from s - 1300 to s - 950
	onAux = { 950, 1300 }, -- acceleration lane from s + 950 to s + 1300
	auxTaper = 150,
	mergeTaper = 200,
	-- `side` names the straight; `at` is the x (north/south) or z (east/west)
	-- coordinate where the cross road meets the loop.
	interchanges = {
		{ exit = 1, name = "Meridian Avenue", side = "north", at = -600 },
		{ exit = 2, name = "Lakeshore Avenue", side = "north", at = 2800 },
		{ exit = 3, name = "Central Boulevard", side = "east", at = 0 },
		{ exit = 4, name = "Lakeshore Avenue", side = "south", at = 2800 },
		{ exit = 5, name = "Meridian Avenue", side = "south", at = -600 },
		{ exit = 6, name = "Central Boulevard", side = "west", at = 0 },
	},
	-- Elevation features along s: plateaus (bridges) and cosine crests.
	bridges = {
		{ name = "Meridian River Bridge", s = 1200, plateau = 300, ramp = 700, height = 24 },
		{ name = "Harbor Bridge", s = 28197, plateau = 300, ramp = 700, height = 24 },
	},
	crests = {
		{ s = 12696, halfWidth = 640, height = 7.5 },
		{ s = 16706, halfWidth = 740, height = 9 },
	},
	tunnels = {
		{ name = "Eastridge Tunnel", s0 = 9828, s1 = 10828 },
		{ name = "Hollow Hill Tunnel", s0 = 18527, s1 = 19527 },
	},
	-- Rest areas: `carriageway` "cw" (inner side) or "ccw" (outer side); `u` is
	-- the start of the deceleration lane in that carriageway's own distance.
	restStops = {
		{ name = "Northwest Rest Area", carriageway = "cw", u = 37885 },
		{ name = "Southwest Rest Area", carriageway = "ccw", u = 8552 },
	},
	restOffset = 200, -- rest-area lane offset from the loop centre line
	restLength = 2800, -- total length along the highway, aux lanes included
}

WorldConfig.River = {
	name = "Meridian River",
	x = -3200,
	halfWidth = 150,
	waterY = -5,
}

-- CollectionService tags owned by the world (the shared ones live in
-- GameConfig.Tags: TrafficLight, StreetLight, GarageTerminal).
WorldConfig.Tags = {
	Window = "BuildingWindow", -- window bands lit at night
	CatsEye = "CatsEye", -- raised pavement markers, Neon at night
	Beacon = "AviationBeacon", -- red tower-top lights, blink at night
	RoadSurface = "RoadSurface", -- asphalt the client darkens with wetness
	RoadMarking = "RoadMarking", -- paint the client dulls with wetness
	-- Any lit (Neon) part with this tag streaks on wet roads in its colour:
	-- vehicle tail/brake lamps and lightbar segments can opt in (art owner).
	WetReflect = "WetReflect",
	SignFlood = "SignFlood", -- gantry / landmark flood SpotLights, on at night
	TunnelLight = "TunnelLight", -- tunnel lamps carrying a PointLight (culled nearest-first)
	Ground = "GroundTile", -- grass ground tiles the client darkens at night (NightLook.groundNight)
}

-- Wet roads (graphics note 09): road colours scale toward dry x factor in
-- `steps` quantised wetness steps, restyled `restylePerFrame` parts at a
-- time; a pool of `streaks` reflection streaks (fewer on graphicsLow) under
-- the nearest lit lamps / WetReflect parts ahead of the camera within
-- `streakRange`, transparency 1 - strength x wetness.
-- Studio 2026-12-22 (shot 04): the road did not read wet at night ->
-- `streakStrength` 0.45 -> 0.65 (streak transparency 0.35 at full wetness).
-- Streaks too bright / glowing bars -> lower it; no reflections -> raise.
WorldConfig.Wet = {
	roadFactor = 0.58, -- dry Colors.Asphalt x 0.58 (wet asphalt is darker)
	markingFactor = 0.9, -- (176,176,170) -> (158,158,153)
	steps = 4,
	restylePerFrame = 400,
	streaks = 32,
	lowStreaks = 12,
	streakHz = 20,
	lowStreakHz = 10,
	streakRange = 250,
	streakStrength = 0.65,
	minWetness = 0.05,
	reflectorReach = 30, -- raycast depth below a WetReflect part to find the road
}

-- The road by day. Colors.Asphalt is tuned for the lamps at night; under the
-- sun it reads almost black (Studio 2026-12-22, sentinel-in-game/02: 31 of
-- 255), while the owner's daytime recording shows a light, warm grey (155, 150,
-- 143). Colours are multiplied by these at full daylight, in `steps` steps in
-- between; night stays as it is. Road too pale / too dark by day -> lower /
-- raise `road`; the road close to the car another grey than further on -> the
-- engine clamps the texture tint: raise `overlay` toward 1.
WorldConfig.RoadDay = {
	road = Vector3.new(1.95, 1.88, 1.68),
	marking = Vector3.new(1.28, 1.28, 1.28),
	overlay = 0.55, -- transparency of the asphalt texture by day (RoadGrain.asphalt.transparency at night)
	steps = 8,
}

-- Rain around the camera (note 16): two streak emitters (a dense near box
-- and a wide far box) led forward by the camera velocity, road splashes
-- scaled by wetness. Particle rates are capped by the engine at 400/s per
-- emitter (100 on phones), so density comes from small boxes close to the
-- camera, not from big rates. Studio symptoms -> values:
--   rain invisible while driving -> raise `size`, lower `transparency`, or
--     raise `lead` (the drops land behind a fast camera);
--   rain looks like dots, not streaks -> make `squash` more negative
--     (VelocityParallel particles stretch along their velocity with
--     NEGATIVE squash);
--   too thin -> raise `rate` (max 400) or shrink `nearBox`;
--   streaks glow too much at night -> lower `lightEmission`.
WorldConfig.Rain = {
	rate = 400, -- per emitter per second at full rain
	lowRate = 100, -- graphicsLow (near emitter only)
	farShare = 0.6, -- far emitter rate as a share of `rate`
	splashRate = 200,
	lead = 0.35, -- seconds of camera velocity the emitters are moved ahead
	maxLeadSpeed = 400, -- studs/s cap on the velocity used for the lead
	nearBox = Vector3.new(44, 1, 44), -- near emitter size (studs)
	nearHeight = 24, -- studs above the camera
	farBox = Vector3.new(120, 1, 120),
	farHeight = 40,
	farAhead = 70, -- studs ahead of the camera (along its flat look) for the far box
	speed = NumberRange.new(95, 115), -- fall speed (studs/s)
	lifetime = NumberRange.new(0.4, 0.55),
	size = 0.14, -- streak width (studs)
	squash = -2.6, -- negative = longer streaks along the velocity
	transparency = 0.45, -- at full visibility (fades in over the first 15 % of life)
	color = Color3.fromRGB(196, 206, 222),
	lightEmission = 0.25,
	texture = "rbxasset://textures/whiteCircle.png", -- look UNVERIFIED; fallback particles/SquareParticle.png
	splashTexture = "rbxasset://textures/particles/smoke_main.dds",
}

-- Buildings (graphics notes 08, 13, 25). Towers: podium + shaft with a
-- facade panel per face (window grid, see `Facades`), a belt band every
-- `beltFloors` floors, four corner fins, optional setback, a crown from
-- `crowns` (flat parapet + plant box, slanted wedge, stepped tiers), mast +
-- beacon above `beaconHeight`. Neighbours alternate dark glass and light
-- concrete. Palettes are desaturated by `desaturate`. Tuning by eye:
--   * skyline too uniform in height        -> widen `heightScale`
--   * too few slanted tops                 -> raise `crowns.slant`
--   * slanted tops look like ramps         -> lower `slantRise`
--   * floor rhythm too busy at distance    -> raise `beltFloors`
WorldConfig.Buildings = {
	floor = 12,
	podiumFloors = 2,
	beltFloors = 5, -- a proud band every N floors (reads at distance where the grid does not)
	beltHeight = 1.6,
	setbackChance = 0.45,
	heightScale = { 0.78, 1.0 }, -- tower height = plan height x random in this range (min 60)
	crowns = { flat = 0.35, slant = 0.4, stepped = 0.25 }, -- weights
	slantRise = 0.32, -- wedge crown rise as a share of the shorter top side
	stepFloors = 2, -- height of each stepped-crown tier, floors
	crownStripChance = 0.5, -- slanted crowns with a lit ridge strip at night
	beaconHeight = 120,
	mastHeight = 30,
	signTubes = { 2, 4 }, -- neon tubes per commercial sign
	desaturate = 0.2,
	darkGlass = Color3.fromRGB(60, 78, 96),
	lightConcrete = Color3.fromRGB(170, 166, 156),
	trimDark = Color3.fromRGB(88, 92, 98),
	trimLight = Color3.fromRGB(132, 130, 124),
	backboard = Color3.fromRGB(24, 24, 28),
}

-- Lit windows at night: fraction of windows lit by clock (hours, unwrapped
-- past midnight: 27 = 3 h), varied per building by +-`spread`/2; colour mix
-- warm / cool / TV blue. Beacons blink at `beaconHz` with duty `beaconDuty`.
WorldConfig.Windows = {
	lit = { { 18.6, 0.5 }, { 21, 0.42 }, { 24, 0.3 }, { 27, 0.15 }, { 30.2, 0.12 } },
	spread = 0.2,
	mix = { 0.7, 0.25, 0.05 },
	colors = { Color3.fromRGB(255, 214, 150), Color3.fromRGB(205, 225, 255), Color3.fromRGB(150, 170, 255) },
	refresh = 2, -- seconds between lit-subset updates at night
	beaconHz = 1,
	beaconDuty = 0.5,
	beaconOn = Color3.fromRGB(255, 40, 30),
	beaconOff = Color3.fromRGB(70, 18, 16),
}

-- Highway markings (graphics note 12): lane separators dashed `dash` on /
-- `gap` off (edge lines stay solid); cat's eyes in the middle of every
-- `catsEyeEvery / (dash + gap)`-th gap on each separator, amber ones along the
-- median edge line every `catsEyeMedianEvery`; a darker shoulder slab.
WorldConfig.Markings = {
	dash = 11,
	gap = 33,
	catsEyeEvery = 88,
	catsEyeMedianEvery = 88,
	catsEyeSize = Vector3.new(0.5, 0.12, 0.35),
	shoulderSlab = true,
}

-- Cat's-eye looks by attribute `CatsEye` ("white" / "amber"); Neon at night.
export type MarkerLook = { night: Color3, day: Color3 }
local markerLooks: { [string]: MarkerLook } = {
	white = { night = Color3.fromRGB(150, 150, 140), day = Color3.fromRGB(200, 200, 194) },
	amber = { night = Color3.fromRGB(160, 110, 30), day = Color3.fromRGB(190, 150, 70) },
}
WorldConfig.CatsEyes = markerLooks

-- Highway furniture (graphics note 12). Median barrier: F-shape
-- approximation (base + stem) built by the inner carriageway; W-beam
-- guardrail: a plain rail on the server, posts as client decor every
-- `postSpacing`. These blocks are slimmer than the modelled pieces that
-- cover them near the camera (RoadKitConfig); median double-arm lamp poles; gantry panels with a
-- white border and an exit tab; chevrons on the outside of the sweepers.
WorldConfig.Furniture = {
	barrierHeight = 3.5,
	barrierBaseHalf = 0.8, -- half of the foot
	barrierBaseHeight = 0.75,
	barrierStemHalf = 0.33,
	barrierBase = Color3.fromRGB(128, 126, 122), -- grime-darkened foot
	railHeight = 0.95,
	railTop = 2.6,
	railThick = 0.2,
	railOffset = 0.15, -- its centre, outward from the paved edge
	noiseWallOut = 6, -- from the paved edge to the noise wall
	noiseWallThick = 0.2,
	railColor = Color3.fromRGB(150, 156, 162),
	lipColor = Color3.fromRGB(110, 114, 118),
	postSpacing = 13.6,
	postSize = Vector3.new(0.5, 2.6, 0.5),
	medianPoleHeight = 33.5,
	medianPoleThick = 0.44,
	medianArmReach = 10.95,
	medianLens = Vector3.new(0.96, 0.3, 2.9),
	gantryPanel = Vector3.new(25, 13, 0.5),
	gantryBorder = 0.4,
	gantryHeight = 34, -- panel bottom 19 studs over the road (>= 18.6 clearance, note 12)
	gantryThick = 0.7, -- posts and beam, inside the modelled truss
	signGreen = Color3.fromRGB(0, 105, 62),
	chevronSpacing = 150,
	chevronPanel = Vector3.new(2.5, 3, 0.25),
	chevronTurn = math.rad(1.2), -- min heading change between runs that counts as a curve
	signFloodRange = 14,
}

-- Tunnels (graphics note 14, owner's second recording at 2:12): one closed tube
-- per carriageway, dark green ribbed walls on both sides, a nearly black
-- ceiling and a dashed line of cream lamps along the top of each wall; lamps every `lampSpacing` (every
-- `rampSpacing` in the `rampLength` entrance zones), a PointLight on every
-- `lightEvery`-th lamp (`rampLightEvery`-th in the ramps); the client enables
-- only the `maxLights` nearest within `lightDistance` (`lowMaxLights` on
-- graphicsLow) and lifts exposure by `exposureBoost` inside (blend seconds).
WorldConfig.Tunnel = {
	lampSpacing = 9,
	lampLength = 6,
	rampLength = 50,
	rampSpacing = 6,
	rampLampLength = 4.5,
	lightEvery = 2, -- 18 studs; at 36 the walls went black in between (engine-tested)
	rampLightEvery = 2,
	lampColor = Color3.fromRGB(255, 232, 196),
	-- Engine-tested on the local session's test road: the light hangs off the
	-- wall; right on the lens it only lit the ceiling.
	lightColor = Color3.fromRGB(255, 214, 160),
	lightRange = 46,
	lightBrightness = 1.2,
	lightOff = Vector3.new(5, -3.5, 0), -- from the lens: toward the road, down
	-- Walls (their colour comes from the paint, NightLook.tunnelAmbient is neutral):
	--   walls read black             -> raise tileColor / ribColor together
	--   walls read grey, not green   -> more G/B in tileColor
	--   ribs flicker at speed        -> ribEvery up, or ribColor closer to tileColor
	--   lamps bloom / blown          -> darken lampColor
	tileColor = Color3.fromRGB(24, 92, 80),
	tileHeight = 16,
	wallColor = Color3.fromRGB(26, 44, 42),
	ceilingColor = Color3.fromRGB(26, 25, 24),
	innerWall = 3.5, -- face of the inner wall, studs from the lane 1 edge line
	ribColor = Color3.fromRGB(34, 124, 106),
	ribEvery = 2.2, -- client decor: long ribs up both walls
	ribSize = Vector2.new(0.3, 0.55), -- depth, height
	maxLights = 40,
	lowMaxLights = 10,
	lightDistance = 260,
	exposureBoost = 0.3,
	exposureBlend = 1.5,
}

-- Bridges: fascia band under the deck edge, hammerhead caps on river piers,
-- one landmark steel arch over the median of each river crossing with
-- hangers and night up-lights; Terrain water colours by daylight.
WorldConfig.Bridge = {
	fasciaColor = Color3.fromRGB(150, 150, 146),
	fasciaHeight = 3,
	capSize = Vector3.new(24, 3, 6),
	archHeight = 60,
	archSegments = 14,
	hangerEvery = 20,
	archColors = { Color3.fromRGB(60, 110, 170), Color3.fromRGB(200, 80, 40) },
}
WorldConfig.Water = {
	night = Color3.fromRGB(26, 52, 64),
	day = Color3.fromRGB(40, 78, 102),
	reflectance = 0.6,
	transparency = 0.3,
	waveSize = 0.15,
	waveSpeed = 6,
}

-- Vegetation (graphics note 15), client decor: clumps of broadleaf (4-part)
-- and conifer (3-part) trees along the Beltway's outer side of each
-- carriageway, every `clumpSpacing` studs; `denseChance` of clumps sit
-- `denseBand` studs beyond the road edge with `dense` trees, the rest are
-- sparse silhouettes `sparseBand` out. Nothing within roads, blocks, the
-- river or tunnel hills; trees at least `minGap` apart. Leaves darken and
-- turn bluer with distance (canopy colour variants near -> far).
WorldConfig.Vegetation = {
	clumpSpacing = { 50, 125 }, -- about half the clumps fall on a building and are skipped
	denseChance = 0.7,
	dense = { 4, 10 },
	sparse = { 1, 3 },
	denseBand = { 30, 150 },
	sparseBand = { 150, 600 },
	clumpRadius = 26,
	minGap = 8,
	-- at most this many trees per square: where clumps pile up, a phone draws too much
	grove = { size = 192, most = 12 },
	coniferChance = 0.35,
	height = { 20, 32 },
	-- Trees near the camera read as trees, not black blobs: a clear verge
	-- (`clearZone` studs beyond the road edge, 90 beside tunnels), canopies of a core
	-- ball plus `lobes` smaller balls (near layer only) in two tones - lighter
	-- crowns that catch the sodium wash, darker undersides.
	-- a tree fills a third of the screen beside the road -> raise clearZone;
	-- trees read as one dark mass at night -> lighten leavesTop;
	-- canopies look like stacked balls -> raise lobes (cost: near decor parts).
	clearZone = 34,
	corridorGap = 10, -- trunk to the buildings and raised roads beside the Beltway
	lobes = 4,
	trunk = Color3.fromRGB(70, 56, 44),
	leavesNear = { Color3.fromRGB(56, 82, 46), Color3.fromRGB(64, 90, 50), Color3.fromRGB(50, 76, 44) },
	leavesTop = { Color3.fromRGB(92, 114, 58), Color3.fromRGB(84, 108, 54), Color3.fromRGB(100, 118, 62) },
	leavesUnder = { Color3.fromRGB(34, 50, 34), Color3.fromRGB(38, 56, 36), Color3.fromRGB(30, 46, 32) },
	leavesFar = { Color3.fromRGB(40, 58, 46), Color3.fromRGB(36, 52, 48), Color3.fromRGB(32, 46, 48) },
	conifer = { Color3.fromRGB(38, 64, 42), Color3.fromRGB(32, 56, 44) },
	coniferTop = { Color3.fromRGB(62, 90, 54), Color3.fromRGB(56, 84, 56) },
	-- roadside dressing
	delineatorEvery = 100,
	kmEvery = 3600,
	vergeWidth = 60, -- Terrain grass band beside the Beltway (animated grass)
	grassColor = Color3.fromRGB(70, 96, 56),
	grassLength = 0.7, -- set in default.project.json (Terrain.GrassLength); scripts cannot write it
	noiseWallHeight = 10.45, -- up into the cap rail of the modelled wall
	noiseWallColors = { Color3.fromRGB(150, 146, 138), Color3.fromRGB(120, 128, 120) },
}

-- Persistent skyline (notes 13, 27): the `towers` tallest towers' massing,
-- port cranes and `hills` low hills at the map edge, always streamed in.
WorldConfig.Skyline = {
	maxParts = 300,
	towers = 60,
	towerColor = Color3.fromRGB(70, 78, 90),
	craneColor = Color3.fromRGB(200, 112, 44),
	hills = 16,
	hillRadius = { 300, 480 },
	hillRise = 0.28, -- visible cap = rise x radius
	hillColor = Color3.fromRGB(58, 72, 60),
}

-- Client-side decoration (cat's eyes, guardrail posts, trees, delineators):
-- generated from the plan on each client and built only in `cellSize` cells
-- within `radius` studs of the camera (`lowRadius` on graphicsLow), released
-- to a pool beyond radius + hysteresis, at most `partsPerFrame` parts built
-- per frame. None of it collides or exists on the server.
-- Client decor (DecorController): two layers per 256-stud cell. Far kinds
-- (tree trunks and main canopies) are built within `radius`; near kinds
-- (Decor kind `near = true`: cat's eyes, posts, glare screens, canopy
-- lobes) only within `nearRadius`, where they can be seen. Budget: about
-- 800 live parts around any Beltway camera (ARCHITECTURE §9).
-- frame-rate drops on phones -> lower lowRadius / lowNearRadius;
-- posts / glare screens pop in ahead of the car -> raise nearRadius.
WorldConfig.Decor = {
	cellSize = 256,
	radius = 720,
	lowRadius = 420,
	nearRadius = 380,
	lowNearRadius = 240,
	hysteresis = 160,
	partsPerFrame = 160,
	interval = 0.25,
}

-- Traffic-light lamp looks (EnvironmentController switches them locally).
export type LampLook = { on: Color3, off: Color3 }
local lamps: { [string]: LampLook } = {
	Red = { on = Color3.fromRGB(255, 50, 35), off = Color3.fromRGB(70, 22, 18) },
	Yellow = { on = Color3.fromRGB(255, 190, 40), off = Color3.fromRGB(72, 56, 18) },
	Green = { on = Color3.fromRGB(50, 255, 120), off = Color3.fromRGB(16, 64, 34) },
}
WorldConfig.SignalLamps = lamps

-- Fixed-time signal timing (seconds).
WorldConfig.Signal = { green = 18, yellow = 3.5, allRed = 1.5 }

-- Builder.
WorldConfig.Build = {
	partBudget = 30000, -- replicated world parts (visual-upgrade brief; client decor excluded)
	maxPartLength = 2048,
	partsPerStep = 300, -- parts created per chunk when building in steps
	streetLightSpacing = 100, -- engine-tested: no dark stretch between two lamps
	cityLightSpacing = 100, -- at 160 the side streets were black (engine-tested)
	rampLightSpacing = 130, -- ramps, overpass decks, rest areas, Proving Grounds
	pierSpacing = 120,
}

WorldConfig.Colors = {
	-- road albedo under the night wash (NightLook.outdoorAmbient): road still
	-- dark at night -> raise; road looks concrete-white by day -> lower
	-- The mean of the uploaded asphalt texture, so the road does not change
	-- shade where RoadGrain stops drawing it; engine-tested under the lamps.
	Asphalt = Color3.fromRGB(58, 58, 62),
	Shoulder = Color3.fromRGB(70, 70, 73),
	-- Road paint: brighter than this and the lamps plus bloom turn it into neon
	-- (engine-tested, docs/studio/2026-12-22-expressway).
	Marking = Color3.fromRGB(176, 176, 170),
	Yellow = Color3.fromRGB(176, 134, 24),
	Concrete = Color3.fromRGB(160, 160, 156),
	Sidewalk = Color3.fromRGB(150, 148, 142),
	Grass = Color3.fromRGB(70, 96, 56), -- desaturated (note 15); terrain grass matches
	Dirt = Color3.fromRGB(110, 96, 72),
	Rock = Color3.fromRGB(98, 92, 86),
	Water = Color3.fromRGB(40, 78, 102),
	Metal = Color3.fromRGB(120, 124, 130),
	SignGreen = Color3.fromRGB(0, 105, 62),
	Window = Color3.fromRGB(255, 214, 150),
	WindowDay = Color3.fromRGB(70, 90, 110),
	TunnelLight = Color3.fromRGB(255, 190, 110),
	StreetLight = Color3.fromRGB(255, 206, 116), -- sodium lamp lens, lit
	SodiumLight = Color3.fromRGB(255, 212, 118), -- sodium SpotLight colour
	LedLamp = Color3.fromRGB(236, 242, 255), -- LED lamp lens, lit (downtown)
	LedLight = Color3.fromRGB(225, 235, 255), -- LED SpotLight colour
	LampOff = Color3.fromRGB(70, 70, 72), -- unlit lens
	LampHousing = Color3.fromRGB(42, 44, 48), -- dark housing over every lens
}

-- Street lights (graphics notes 07, 08): every lens is Neon at night, but
-- only the `maxActive` nearest SpotLights within `maxDistance` of the camera
-- are enabled (re-evaluated every `cullInterval` seconds); none on
-- graphicsLow. `kinds` are selected by the lens attribute `Lamp`.
export type LampKind = { lens: Color3, light: Color3, range: number, brightness: number, angle: number }
local lampKinds: { [string]: LampKind } = {
	-- Double-arm lamps on the Beltway median. Values measured in Studio against
	-- the owner's recording (docs/studio/2026-12-22-reference-research): the
	-- lamps are the yellow source, their pools overlap at 100 studs spacing.
	-- road orange -> raise G; picture sickly green -> raise R:G and B.
	highway = {
		lens = WorldConfig.Colors.StreetLight,
		light = Color3.fromRGB(255, 218, 106),
		range = 118,
		brightness = 2.1,
		angle = 158,
	},
	sodium = {
		lens = WorldConfig.Colors.StreetLight,
		light = WorldConfig.Colors.SodiumLight,
		range = 98,
		brightness = 1.7,
		angle = 150,
	},
	led = {
		lens = WorldConfig.Colors.LedLamp,
		light = WorldConfig.Colors.LedLight,
		range = 94,
		brightness = 1.6,
		angle = 148,
	},
	-- white floods over the staging area: the start must read as a lit place
	-- the motor pool yard (YardConfig): its masts, and the invisible sheets
	-- that carry the even light between them (tuned in Studio: wash 0.42 left
	-- the asphalt too dark, 1.0 made a white car glow)
	mast = {
		lens = Color3.fromRGB(255, 226, 150),
		light = Color3.fromRGB(255, 222, 96),
		range = 120,
		brightness = 1,
		angle = 140,
	},
	wash = {
		lens = Color3.fromRGB(255, 226, 150),
		light = Color3.fromRGB(255, 222, 96),
		range = 110,
		brightness = 0.6,
		angle = 70,
	},
}
-- The ambient (NightLook) alone leaves the asphalt nearly black, on purpose:
-- what no lamp reaches is dark, as in the owner's recording. The lamps light the
-- road: every lamp ahead within `maxDistance`, up to `maxActive`, and only
-- `behind` studs of those behind the camera. Road dark far ahead -> raise both;
-- frame time too high beside the lamps -> lower `maxActive` first.
WorldConfig.Lights = {
	maxActive = 48,
	lowMaxActive = 8, -- graphicsLow: the lamps round the car
	maxDistance = 1200,
	behind = 130, -- a lamp's own reach
	cullInterval = 0.25,
	kinds = lampKinds,
}

-- Day/night and weather (WorldService). One in-game day lasts `DayLength`
-- real seconds; the clock is a pure function of server time.
WorldConfig.Time = {
	DayLength = 24 * 60,
	StartClock = 21, -- clock time at server time 0 (mod a day)
	DuskClock = 18.6,
	DawnClock = 6.2,
	-- Clock warp (graphics note 03): { day progress 0..1, unwrapped clock }.
	-- Night 20.5->5 h takes 45 % of the real day (10.8 min), dawn 5->7 h 7 %,
	-- day 7->16.5 h 12 %, golden hour / sunset / blue hour 16.5->20 h 28 %
	-- (6.7 min), 20->20.5 h 8 %. Must start at progress 0 and end at 1 with
	-- the clock 24 h later than it started.
	Warp = {
		{ 0.00, 20.5 },
		{ 0.45, 29.0 },
		{ 0.52, 31.0 },
		{ 0.64, 40.5 },
		{ 0.92, 44.0 },
		{ 1.00, 44.5 },
	},
	WeatherBlend = 8, -- seconds for the client to settle on a new weather look
}

WorldConfig.Weather = {
	states = { "clear", "overcast", "rain", "fog" },
	-- Mean seconds per state and transition weights (rows: from, cols: to).
	duration = { clear = 420, overcast = 240, rain = 300, fog = 180 },
	transitions = {
		clear = { clear = 0, overcast = 3, rain = 1, fog = 1 },
		overcast = { clear = 2, overcast = 0, rain = 3, fog = 1 },
		rain = { clear = 1, overcast = 3, rain = 0, fog = 1 },
		fog = { clear = 3, overcast = 1, rain = 1, fog = 0 },
	},
	wetnessRate = 1 / 60, -- per second while raining
	dryRate = 1 / 240, -- per second otherwise
}

-- Server boot (B-013: a 1.7 s server frame ~2.4 s after boot). The world is
-- built over many Heartbeats: each frame runs build jobs until `frameBudget`
-- seconds of os.clock time are spent (checked between jobs) or
-- `unitsPerFrame` work units (one per part; a Terrain job counts its
-- voxels / `voxelsPerUnit`), whichever comes first; the offline harness has
-- no real clock, so there only the units apply. Terrain fills are cut into
-- jobs of at most `terrainJobVoxels` 4-stud voxels (~10 ms each if the
-- 1.7 s frame was the ~700k voxels of river water); roads into jobs of at
-- most `roadJobLength` studs of carriageway.
-- Studio symptom -> value: MicroProfiler / Shift+F5 shows server frames over
-- ~50 ms during "world build N%" -> lower `frameBudget` or terrainJobVoxels;
-- the build takes much longer than ~5 s -> raise `frameBudget`.
WorldConfig.BootBudget = {
	frameBudget = 0.03,
	unitsPerFrame = 600,
	voxelsPerUnit = 60,
	terrainJobVoxels = 4000,
	roadJobLength = 700,
}

-- Night look, measured in Studio against the owner's recordings
-- (docs/studio/2026-12-22-reference-research, 2026-12-22-main-round3): the
-- ambient is neutral and low, the street lamps are the one yellow source. What
-- a lamp reaches is olive yellow, what none reaches is nearly black, the sky
-- is dark navy and distant things fade into it. An earlier version made the
-- ambient itself yellow: white cars glowed and nothing was ever dark.
-- Read by EnvironmentKeys (night key) and WorldService (boot lighting).
-- Targets on screen (capture colours): lit asphalt ~ (80-100, 65-86, 20),
-- overpass undersides ~ (91, 91, 57), sky ~ (10, 15, 28).
WorldConfig.NightLook = {
	-- Lighting.OutdoorAmbient: everything open to the sky. Neutral: colour
	-- belongs to the lamps. Tested between (52, 52, 60) (closest to the
	-- recording) and (84, 80, 80).
	-- black between the lamps of a side street -> raise the lamp's range first,
	-- then all three channels.
	outdoorAmbient = Color3.fromRGB(62, 61, 67),
	-- Lighting.Ambient: under roofs (overpass undersides, tunnels, building
	-- interiors). overpass undersides black -> raise; tunnels too yellow ->
	-- see tunnelAmbient.
	indoorAmbient = Color3.fromRGB(50, 49, 53),
	-- inside a tunnel (camera under a TunnelRoof) Ambient eases to this. The
	-- green belongs to the walls' paint: a green ambient turned the car and the
	-- lane lines green too.
	-- tunnel too dark between lamps -> raise Tunnel.lightBrightness, then this.
	tunnelAmbient = Color3.fromRGB(60, 60, 63),
	-- Lighting.Brightness (moonlight). hard moon shadows streak the road ->
	-- lower; buildings flat with no shape -> raise. Rain/overcast scale it 0.6.
	moonBrightness = 0.7,
	moonTint = Color3.fromRGB(160, 146, 120), -- ColorShift_Top; moonlit faces too blue -> warmer
	-- EnvironmentDiffuseScale (light from the sky). the wash turns grey-blue ->
	-- lower; shaded faces pure black -> raise a little.
	skyDiffuse = 0.12,
	-- ExposureCompensation. everything too dark -> raise; sky turns grey or
	-- the horizon glows -> lower and raise outdoorAmbient instead.
	-- White paint glows -> lower; unlit walls pure black -> raise (floor 0.3).
	exposure = 0.3,
	shadowSoftness = 0.3,
	-- Atmosphere. distant city / terrain too visible and flat -> raise
	-- hazeDensity; the road 200 studs ahead already foggy -> lower it.
	hazeDensity = 0.4,
	hazeOffset = 0.02, -- horizon line visible behind far buildings -> lower
	-- Atmosphere.Color: what far things fade into. a bright band at the
	-- horizon -> darken; far buildings fade to pure black -> lighten a little.
	hazeColor = Color3.fromRGB(24, 30, 46),
	-- Atmosphere.Decay: the night sky itself (target ~ (10, 15, 28) on
	-- screen). sky too bright / purple -> darken; sky pure black -> lighten.
	skyDecay = Color3.fromRGB(10, 15, 30),
	haze = 0.6, -- Atmosphere.Haze; a milky band at the horizon -> lower
	hazeStart = 60, -- Atmosphere.StartDistance; the car itself looks hazy -> raise
	-- Clouds: faint, dark. clouds glow white at night -> darken cloudColor.
	cloudCover = 0.5,
	cloudDensity = 0.3,
	cloudColor = Color3.fromRGB(46, 52, 70),
	stars = 2000, -- Sky.StarCount
	-- Bloom: lamps and windows bloom, the washed road never does.
	-- road / barriers glow -> raise bloomThreshold; lamps look dull -> lower it.
	bloomIntensity = 0.5,
	bloomSize = 24,
	bloomThreshold = 1.45,
	-- ColorCorrection: warm, punchy grade. picture looks grey and flat ->
	-- raise gradeContrast; sky turns olive -> make gradeTint less yellow
	-- (raise its B).
	gradeBrightness = 0,
	gradeContrast = 0.16,
	gradeSaturation = -0.04,
	gradeTint = Color3.fromRGB(255, 246, 232),
	-- Ground off the road at night (grass tiles and Terrain grass, client
	-- only): darker than the washed road so the carriageway leads the eye,
	-- never black. Kept in the albedo midtones (>= ~50 sRGB, darker than
	-- charcoal is not a real surface: Physically Based / Filament digests;
	-- the Level Design Book: let light make the dark, not dark textures).
	-- ground glows olive / brighter than the road -> darken a little;
	-- ground pure black or murky in the headlights -> lighten.
	groundNight = Color3.fromRGB(48, 56, 38),
}

-- Asphalt grain (owner target 6; reference: high-contrast speckle visible at
-- 188 mph, strongest inside the car's light). Texture overlays on the top
-- face of the RoadSurface parts nearest the camera (client only).
-- `texture` is a built-in file (look UNVERIFIED in the engine); the local
-- session may swap in an uploaded asphalt texture id (owner approved uploads).
-- Uploaded asphalt (assets/textures/road, AssetRegistry.Images keys in
-- `asphalt`): once `asphalt.dry` has an id, one overlay of that texture
-- replaces the noise layers (`asphalt.wet` from `wetFrom` wetness, the dry
-- id when no wet id exists); once the MaterialVariants of RoadMaterial exist
-- no overlay is drawn (the variant carries colour, normal and roughness).
-- Wet road, noise layers: the light speckle fades to `wetSpeckle` (water
-- fills the grain). Uploaded texture too strong / tiled -> raise
-- `asphalt.transparency` / `asphalt.studsPerTile`.
-- Studio symptoms -> values:
--   no grain visible from the chase camera -> lower layer `transparency`,
--     or raise the light layer's `color` toward white;
--   grain shimmers / looks like noise TV at speed -> raise `studsPerTile`;
--   grain pops in ahead of the car -> raise `radius` / `maxSurfaces`;
--   road looks dirty grey by day -> raise `transparency` of the light layer.
export type GrainLayer = { studsPerTile: number, color: Color3, transparency: number, offset: number }
local grainLayers: { GrainLayer } = {
	-- light aggregate speckle
	{ studsPerTile = 3, color = Color3.fromRGB(235, 230, 218), transparency = 0.62, offset = 0 },
	-- dark mottle at another scale (breaks the tiling)
	{ studsPerTile = 11, color = Color3.fromRGB(18, 18, 20), transparency = 0.55, offset = 3.7 },
}
WorldConfig.RoadGrain = {
	enabled = true,
	texture = "rbxasset://textures/noise.dds",
	layers = grainLayers,
	radius = 420, -- studs from the camera to a surface's box
	maxSurfaces = 40,
	lowMaxSurfaces = 12, -- graphicsLow, first layer only
	interval = 0.5, -- seconds between re-evaluations
	asphalt = {
		dry = "asphalt_color", -- AssetRegistry.Images key (file name without .png)
		wet = "asphalt_wet_color",
		studsPerTile = 24, -- assets/textures/NOTES.md (16 for a coarser grain)
		transparency = 0.2,
		color = Color3.fromRGB(255, 255, 255), -- Texture.Color3 multiplies
	},
	wetFrom = 0.35, -- Workspace Wetness at which the wet look starts
	wetSpeckle = 0.85, -- light speckle layer transparency on a wet road
}

-- Roadside rhythm (owner target 5: a tree, post, barrier panel or structure
-- passes the camera at least once a second at highway speed, 75 mph = 120
-- studs/s). Reference recipe: dark green anti-glare panels on top of the
-- concrete median wall, and posts on the noise walls. Client decor (near
-- layer). rhythm too busy / strobing -> raise `glareEvery`; median looks bare
-- -> lower it; panels float above the wall -> check Furniture.barrierHeight.
WorldConfig.Roadside = {
	-- (blocks: only where the modelled screens are not available)
	glareEvery = 9, -- studs between median glare-screen panels
	glareSize = Vector3.new(1.7, 2.2, 0.22), -- width, height, thickness
	glareYaw = 35, -- degrees the panel is turned from the road axis
	glareColor = Color3.fromRGB(38, 70, 48),
	noiseWallPostEvery = 20, -- studs between noise-wall posts (urban stretches)
	noiseWallPostSize = Vector3.new(0.7, 0, 0.7), -- height = wall height + 0.6
	noiseWallPostColor = Color3.fromRGB(62, 68, 66),
}

-- Rain where the light is (Studio 2026-12-22 shot 04: rain could not be
-- seen from the chase camera at night). The engine's lighting of particles
-- is not relied on: self-lit streak emitters (LightInfluence 0, Brightness)
-- sit where light falls at night, one box in the local car's headlight pool
-- (VehicleLooks.Lights.head, ~5 to ~45 studs ahead of the nose) and one
-- under each of the `lamp.count` nearest street lamps ahead of the camera,
-- sized so the streaks end at the road. Night + rain only; rates scale with
-- the rain amount, like the camera rain. Symptoms -> values:
--   no rain in the headlight pool -> raise `head.brightness` or `head.rate`,
--     lower `head.transparency`; rain patch behind / beyond the pool ->
--     `head.ahead` (studs from the car centre to the box centre);
--   pool rain looks like snow or glitter -> lower `head.brightness`, make
--     `squash` more negative (longer, thinner streaks);
--   no rain cone under the lamps -> raise `lamp.brightness` or `lamp.count`;
--   lamp rain too orange / too white -> it takes the lamp kind's light colour
--     (Lights.kinds), scaled by `lamp.brightness`.
WorldConfig.LitRain = {
	head = {
		ahead = 32, -- car centre to box centre (nose ~9 + half the ~45-stud pool)
		lead = 0.08, -- seconds of car velocity added (streaks live ~0.15 s)
		box = Vector3.new(16, 1, 36), -- width x length of the emitting box
		height = 9, -- studs above the car pivot where the streaks start
		speed = NumberRange.new(60, 70),
		rate = 400, -- per second at full rain (engine cap 400)
		lowRate = 120, -- graphicsLow
		brightness = 2.2,
		color = Color3.fromRGB(255, 244, 226), -- VehicleLooks.Lights.head.color
	},
	lamp = {
		count = 4,
		lowCount = 1, -- graphicsLow
		range = 220, -- studs from the camera
		box = Vector3.new(18, 1, 18),
		speed = NumberRange.new(55, 65),
		rate = 160,
		brightness = 1.8,
		interval = 0.25, -- seconds between choosing the lamps
	},
	size = 0.12, -- streak width (studs)
	squash = -3, -- negative = longer along the velocity (VelocityParallel)
	transparency = 0.3,
	lightEmission = 0.7,
}

-- Uploaded PBR asphalt (assets/textures/road: asphalt_* and asphalt_wet_*).
-- MaterialVariant map properties cannot be written by game scripts, so the
-- two variants are authored in default.project.json under MaterialService
-- (BaseMaterial Asphalt, StudsPerTile 24, MaterialPattern Organic, maps from
-- AssetRegistry.Images) once the textures are uploaded. When the `dry`
-- variant exists, the client overrides the Asphalt material with it
-- (MaterialService:SetBaseMaterialOverride) and switches to `wet` (glossy,
-- puddles) from `wetFrom` Workspace Wetness. Without them nothing changes
-- (plain Asphalt + RoadGrain overlays). Road not glossy when wet -> lower
-- `wetFrom` (or the wet roughness map); wet look flickers on and off at the
-- end of rain -> lower `dryBelow` (hysteresis).
WorldConfig.RoadMaterial = {
	dry = "PatrolAsphalt",
	wet = "PatrolAsphaltWet",
	wetFrom = 0.35,
	dryBelow = 0.25,
}

--------------------------------------------------------------------------
-- World structures, round 2 (owner: world structures). New sections only.
--------------------------------------------------------------------------

-- Night-Neon looks switched by EnvironmentController's existing CatsEye hook:
-- a part tagged `Tags.CatsEye` whose attribute `CatsEye` names a look here is
-- Neon in `night` at night and SmoothPlastic in `day` by day. Used for tower
-- facade glass, shop sign tubes, the gas-station canopy band and hub floor
-- lines, so nothing of ours glows by day (first-run problem 4). Tuning:
--   * facades bloom into white blobs at night  -> lower the facade* `night`
--   * towers read grey, not lit, at night      -> raise the facade* `night`
--   * daytime glass too light / too blue       -> change the facade* `day`
--   * shop signs too faint at night            -> raise the sign* `night`
local nightLooks: { [string]: MarkerLook } = {
	facadeWarm = { night = Color3.fromRGB(196, 168, 118), day = Color3.fromRGB(64, 78, 92) },
	facadeCool = { night = Color3.fromRGB(158, 176, 198), day = Color3.fromRGB(56, 70, 86) },
	facadeWhite = { night = Color3.fromRGB(184, 184, 176), day = Color3.fromRGB(72, 82, 92) },
	flatsWarm = { night = Color3.fromRGB(210, 166, 98), day = Color3.fromRGB(58, 64, 70) },
	crown = { night = Color3.fromRGB(200, 214, 235), day = Color3.fromRGB(120, 126, 134) },
	signRed = { night = Color3.fromRGB(255, 60, 90), day = Color3.fromRGB(150, 70, 80) },
	signCyan = { night = Color3.fromRGB(60, 200, 255), day = Color3.fromRGB(80, 130, 150) },
	signAmber = { night = Color3.fromRGB(255, 200, 60), day = Color3.fromRGB(160, 136, 74) },
	signGreen = { night = Color3.fromRGB(120, 255, 140), day = Color3.fromRGB(90, 140, 98) },
	canopyRed = { night = Color3.fromRGB(230, 60, 50), day = Color3.fromRGB(176, 66, 58) },
	hubBlue = { night = Color3.fromRGB(70, 150, 255), day = Color3.fromRGB(40, 70, 130) },
	hubWhite = { night = Color3.fromRGB(230, 236, 245), day = Color3.fromRGB(170, 174, 180) },
}
for name, look in nightLooks do
	WorldConfig.CatsEyes[name] = look
end
WorldConfig.NightLooks = nightLooks

-- Facade window grids (target 4; graphics notes 08, 13). Every tower face
-- carries one thin glass panel (server part, tags `Tags.CatsEye` + `tag`,
-- attributes Cols, Rows, Seed, Style, Frame). Far away the panel is a lit
-- (night) or dark-glass (day) face split by the belt bands; within
-- `overlayRadius` of the camera FacadeController lays a SurfaceGui grid over
-- it: mullions, floor spandrels and a few dark "unlit office" blocks, so most
-- of each face reads as a regular grid of lit cells. Per style: `bay` and
-- floor height in studs, `mullion` / `spandrel` as shares of a cell,
-- `dark` = share of cells unlit at night, `looks` = night looks to pick from.
-- Tuning by eye:
--   * grid too fine / shimmering at distance -> raise `bay` or lower `overlayRadius`
--   * windows look like slits                -> lower `spandrel`
--   * facades too uniformly lit              -> raise `dark`
--   * grid pops in late when driving         -> raise `overlayRadius` (costs GUI objects)
--   * far towers read as solid glowing slabs -> raise `farRadius` / `maxFar`
--   * phones slow downtown                   -> lower `maxOverlays`, `maxFar`, `lowScale`
--   * hitch while overlays build             -> lower `framesPerStep`
export type FacadeStyle = {
	bay: number,
	mullion: number,
	spandrel: number,
	dark: number,
	darkBlocks: number, -- max dark rectangles per face
	dimBlocks: number?, -- half-lit rooms per face
	looks: { string },
	darkColor: Color3,
}
local facadeStyles: { [string]: FacadeStyle } = {
	-- punched office windows in a concrete frame
	office = {
		bay = 8,
		mullion = 0.22,
		spandrel = 0.36,
		dark = 0.28,
		darkBlocks = 10,
		dimBlocks = 8,
		looks = { "facadeWarm", "facadeWhite" },
		darkColor = Color3.fromRGB(26, 30, 36),
	},
	-- horizontal ribbon glazing: thin mullions, deep spandrels
	ribbon = {
		bay = 10,
		mullion = 0.08,
		spandrel = 0.42,
		dark = 0.22,
		darkBlocks = 8,
		dimBlocks = 8,
		looks = { "facadeWhite", "facadeCool" },
		darkColor = Color3.fromRGB(22, 26, 32),
	},
	-- glass curtain wall: fine grid, more unlit floors
	curtain = {
		bay = 6,
		mullion = 0.12,
		spandrel = 0.14,
		dark = 0.34,
		darkBlocks = 12,
		dimBlocks = 8,
		looks = { "facadeCool", "facadeWhite" },
		darkColor = Color3.fromRGB(20, 24, 30),
	},
	-- office towers beside the Beltway: bright floor strips broken by dark
	-- columns (owner recording 2, 108 s and 125 s)
	strips = {
		bay = 9,
		mullion = 0.2,
		spandrel = 0.5,
		dark = 0.36,
		darkBlocks = 14,
		dimBlocks = 10,
		looks = { "facadeWhite", "facadeCool" },
		darkColor = Color3.fromRGB(20, 22, 27),
	},
	-- old apartment blocks: small punched windows, many dark
	flats = {
		bay = 11,
		mullion = 0.6,
		spandrel = 0.56,
		dark = 0.42,
		darkBlocks = 16,
		dimBlocks = 8,
		looks = { "flatsWarm" },
		darkColor = Color3.fromRGB(28, 32, 38),
	},
	-- house front windows (lit by the BuildingWindow subset, not CatsEye)
	house = {
		bay = 7,
		mullion = 0.3,
		spandrel = 0.45,
		dark = 0,
		darkBlocks = 0,
		looks = {},
		darkColor = Color3.fromRGB(26, 30, 36),
	},
}
WorldConfig.Facades = {
	tag = "BuildingFacade",
	styles = facadeStyles,
	towerStyles = { office = 0.4, ribbon = 0.3, curtain = 0.3 }, -- weights for towers
	thickness = 0.3, -- panel depth; its outer face stands 0.25 proud of the wall
	finMargin = 1.6, -- panel edge to the face corner (clear of the corner fins)
	topMargin = 2, -- panel top below the section top (parapet)
	overlayRadius = 1000, -- full grids (mullions, floors, dark offices) within this many studs
	maxOverlays = 120, -- full grids at once, nearest first
	farRadius = 2600, -- floor lines only (cheap) out to this distance
	maxFar = 240, -- floor-line overlays at once
	farLines = 14, -- most floor lines per far overlay
	hysteresis = 150,
	lowScale = 0.5, -- graphicsLow: radii and counts x this
	framesPerStep = 240, -- GUI frames created per Heartbeat at most
	interval = 0.5, -- seconds between overlay selection passes
	pixelsPerStud = 4,
	dimTransparency = 0.45, -- half-lit rooms: higher = brighter
	maxFrames = 60, -- per panel (spec-checked)
	-- Image route (assets/textures/NOTES.md): once AssetRegistry.Images has an
	-- id for a style's atlas, FacadeController draws one tiled ImageLabel in
	-- place of the grid: the day atlas (lit by the scene) by day, the
	-- `_night_cool` (cool looks) or `_night` atlas (unlit, `nightBrightness`)
	-- at night. No id = the drawn grid. `studs` = StudsPerTile (U x V).
	--   * night windows too dim / too blown out -> `nightBrightness`
	--   * texture grid too coarse               -> lower a style's `studs`
	-- `cells` = the atlas grid per tile; on a panel with Cols / Rows the tile
	-- is fitted to the panel's own bay and floor (office: exactly 64 x 144) so
	-- the image cells line up with fins and belts.
	textures = {
		office = { atlas = "facade_a", studs = Vector2.new(64, 144), cells = Vector2.new(8, 12) },
		ribbon = { atlas = "facade_a", studs = Vector2.new(64, 144), cells = Vector2.new(8, 12) },
		curtain = { atlas = "facade_a", studs = Vector2.new(32, 72), cells = Vector2.new(8, 12) },
		strips = { atlas = "facade_a", studs = Vector2.new(64, 144), cells = Vector2.new(8, 12) },
		flats = { atlas = "facade_b", studs = Vector2.new(66, 96), cells = Vector2.new(6, 8) },
		house = { atlas = "facade_b", studs = Vector2.new(48, 96), cells = Vector2.new(6, 8) },
	} :: { [string]: { atlas: string, studs: Vector2, cells: Vector2 } },
	coolLooks = { facadeCool = true, facadeWhite = true } :: { [string]: boolean },
	nightBrightness = 2,
}

-- Houses (first-run problem 3): plaster body, a gable roof of two wedges
-- pitched `roofPitch` along the longer side with `overhang`, an optional
-- front window panel (BuildingWindow subset at night, grid overlay near).
--   * roofs too tall / steep -> lower `roofPitch`;  too flat -> raise it
WorldConfig.Houses = {
	roofPitch = math.rad(30),
	overhang = 2,
	windowChance = 0.6,
	windowHeight = 5,
}

-- Meridian Highway Patrol headquarters hub (target 9; owner-recording notes
-- "structure worth matching" 4). The hub straddles Meridian Avenue just south
-- of Exit 1: the main building (west block) and the Fleet Bay (east block)
-- face the avenue; the car deploys in the northbound lane between them,
-- facing the gateway and the Exit 1 on-ramp (`maxRampDistance` studs of
-- road at most, spec-checked). Props (parked cruisers, boards, turntable car)
-- are left to client dressing through Attachments tagged `slotTag` (see
-- Hub.slots). Tuning by eye:
--   * apron too dark at night         -> raise `floodBrightness` / `floodRange`
--   * glass fronts look opaque        -> raise `glassTransparency`
--   * interiors too bright by day     -> lower the `interiorLight` value
WorldConfig.Hub = {
	avenueX = -600, -- Meridian Avenue centre line
	north = -4170, -- hub extent along the avenue (z)
	south = -3690,
	westDepth = 340, -- main block depth west of the sidewalk
	eastDepth = 250, -- Fleet Bay block depth east of the sidewalk
	curb = 40, -- avenue centre line to the block edges (road 30 + sidewalk 10): the apron meets the sidewalk
	spawnZ = { -3820, -3870, -3920 }, -- deploy rows, farthest from the gateway first
	maxRampDistance = 700, -- route from the HQ spawn to the first on-ramp lane
	gatewayZ = -4150,
	gatewayClearance = 20,
	glassTransparency = 0.35,
	glassColor = Color3.fromRGB(120, 150, 170),
	interiorLight = Color3.fromRGB(255, 244, 222),
	wall = Color3.fromRGB(206, 208, 210),
	trim = Color3.fromRGB(46, 50, 58),
	blue = Color3.fromRGB(28, 52, 104),
	floodBrightness = 2.2,
	floodRange = 70,
	floodAngle = 80,
	slotTag = "HubPropSlot",
	-- The outfitting bay: door at local `front`, ring at `ringZ` (block frame).
	--   "bay too dark by day or night" -> raise lampBrightness, then wall / floorColor
	--   "ceiling out of the picture"   -> lower gridHeight (the bay camera stays under it)
	-- closed store north of the headquarters (it held the bay until 2026-12-22)
	fleetHall = { x = -165, front = -120, back = 10, width = 130, height = 28, wall = Color3.fromRGB(96, 104, 118) },
	-- The outfitting bay's room, in the frame of its door: -Z outside, +Z in
	-- (World/Build/Garage builds it in the middle of the yard's garage).
	--   bay blown out / a white car glows -> darken floorColor and wall
	bay = {
		front = 0,
		back = 130,
		ringZ = 60,
		width = 130,
		height = 28,
		floor = 0.4,
		gridHeight = 18.5,
		lampBrightness = 1.6,
		lampRange = 44,
		lampAngle = 150,
		liftX = 44, -- lifts beside the ring, their posts `liftHalf` either side of the car
		liftHalf = 7,
		liftRaise = 4.6, -- wheels of the car on the lift over the floor
		ringColor = Color3.fromRGB(60, 220, 255),
		wall = Color3.fromRGB(44, 48, 56),
		floorColor = Color3.fromRGB(62, 64, 70),
	},
}

-- Tunnel earth cover and portals (first-run problem 6). Each tunnel run gets
-- a Terrain mound: a cap `capHeight` above the road over the whole bore plus
-- `sideWidth` beyond the outer wall, falling to the ground over `slopeRun`;
-- at each portal the side mass steps down along the road over `portalRun`
-- behind wing walls. Portals: a concrete headwall over the bore with a name
-- plate, wing walls flaring out at `wingAngle`. Terrain stays `clearance`
-- studs away from every lane corridor that is not inside the tunnel.
-- Terrain is the costly part of the server boot (~2.4 us a voxel, B-013):
-- these sizes give ~560k voxels (was ~1.05M with 56 / 60 / 170).
--   * hill looks like a lump      -> raise `slopeRun` (gentler; more voxels)
--   * hill too low over the bore  -> raise `capHeight`
--   * portals look thin           -> raise `headwallHeight` / `headwallDepth`
--   * world ready too late        -> lower `sideWidth` / `slopeRun` / `capHeight`
WorldConfig.TunnelCover = {
	capHeight = 50,
	sideWidth = 36,
	slopeRun = 100,
	portalRun = 120,
	clearance = 10,
	material = Enum.Material.Grass,
	rockMaterial = Enum.Material.Rock,
	headwallHeight = 34, -- road to headwall top
	headwallDepth = 4,
	wingLength = 60,
	wingAngle = math.rad(30),
	color = Color3.fromRGB(150, 148, 142),
	plateColor = Color3.fromRGB(28, 34, 40),
}

-- Map edge (first-run problem 1): a flat ground skirt `skirt` studs beyond
-- the plan bounds on every side (river channel kept open), a ring of
-- `hills` broad hills centred `hillDistance` beyond the bounds and a second
-- lower ring further out, all in the persistent Horizon model.
--   * edge still visible from the Beltway -> raise `skirt`
--   * horizon flat                        -> raise `hillRise` / `hills`
--   * hills look like balls               -> lower `hillRise`
WorldConfig.Horizon = {
	-- Terrain water over the river bed beyond the bounds (studs; one voxel
	-- layer). Bed showing through -> raise (more boot voxels).
	waterDepth = 4,
	skirt = 4000,
	tile = 2000,
	hills = 44,
	hillDistance = { 900, 2600 },
	hillRadius = { 600, 1000 },
	hillRise = 0.22,
	farHills = 28,
	farDistance = 3600,
	farRadius = 1000,
	farRise = 0.3,
	color = Color3.fromRGB(70, 96, 56),
	farColor = Color3.fromRGB(58, 74, 62),
	maxParts = 220,
}

-- Street fronts the player sees first (owner, studio view 2026-12-22: "long
-- blank stucco walls with one blue stripe on both sides of Patrol Drive").
-- Commercial and civic blocks within `radius` of the headquarters deploy
-- spawn, or within `reach` (beyond half the block) of a street in `streets`,
-- get storefront rows / civic complexes (World/Build/Frontage); the others
-- keep the cheaper look (shopfront + window grid on the street face).
--   too few detailed blocks around the hub -> raise radius / reach
--   world over the part budget              -> lower radius, or drop a street
--   storefronts too wide / too narrow       -> storefrontWidth (2-4 per row)
--   skyline of the row too even             -> widen upperFloors
--   rows too flat along the pavement        -> raise setback
--   shop windows too bright at night        -> NightLooks.facadeWarm night
WorldConfig.Frontage = {
	radius = 1300,
	streets = { "Patrol Drive", "Meridian Avenue" },
	reach = 150,
	storefrontWidth = 40,
	groundFloor = 14, -- shop storey height
	parapet = 2, -- above the top floor (Facades.topMargin)
	upperFloors = { 0, 2 }, -- extra 12-stud floors per storefront
	setback = 8, -- most a storefront steps back from the building line
	setbackChance = 0.35,
	shopfrontHeight = 9,
	doorWidth = 5,
	signHeight = 2.8,
	cornice = 1.2,
	shopLook = "facadeWarm", -- lit shop windows at night (CatsEye night look)
	upperStyle = "house", -- flats over the shops (Facades style)
	civicPodium = 16,
	civicInset = 8, -- main mass set back from the podium front and sides
	civicCanopy = 6, -- entrance canopy depth (reaches the block edge)
	civicPenthouseFrom = 44, -- blocks at least this tall get a set-back top storey
	civicLook = "facadeWhite",
	civicStyles = { "ribbon", "office" },
	signInk = {
		Color3.fromRGB(250, 236, 200),
		Color3.fromRGB(255, 196, 90),
		Color3.fromRGB(120, 220, 255),
		Color3.fromRGB(255, 120, 110),
		Color3.fromRGB(150, 240, 150),
	},
	shopColors = {
		{ color = Color3.fromRGB(150, 82, 64), material = Enum.Material.Brick },
		{ color = Color3.fromRGB(120, 70, 58), material = Enum.Material.Brick },
		{ color = Color3.fromRGB(196, 184, 160), material = Enum.Material.Plaster },
		{ color = Color3.fromRGB(170, 176, 180), material = Enum.Material.Concrete },
		{ color = Color3.fromRGB(206, 178, 140), material = Enum.Material.Sandstone },
		{ color = Color3.fromRGB(96, 110, 120), material = Enum.Material.Concrete },
	} :: { { color: Color3, material: Enum.Material } },
	shopNames = {
		"DONUTS",
		"AUTO PARTS",
		"LAUNDROMAT",
		"PHARMACY",
		"HARDWARE",
		"DINER",
		"PIZZA",
		"BARBER",
		"TACOS",
		"COFFEE",
		"BAIL BONDS",
		"PAWN SHOP",
		"INSURANCE",
		"TIRES",
		"BOOKS",
		"FLOWERS",
		"GYM",
		"BAKERY",
		"DRY CLEANING",
		"ELECTRONICS",
		"SUBS",
		"VIDEO GAMES",
	},
	civicNames = {
		"COUNTY COURTHOUSE",
		"PUBLIC LIBRARY",
		"CITY CLERK",
		"MOTOR VEHICLES",
		"WATER & POWER",
		"PUBLIC WORKS",
		"RECORDS OFFICE",
		"TRANSIT AUTHORITY",
		"POST OFFICE",
		"COMMUNITY CENTER",
		"TAX OFFICE",
		"HALL OF JUSTICE",
	},
}

return WorldConfig
