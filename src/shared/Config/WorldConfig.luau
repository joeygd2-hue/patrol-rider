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

WorldConfig.LaneWidth = 14
WorldConfig.RoadY = 1 -- road surface height on flat ground
WorldConfig.Bounds = { minX = -8000, maxX = 8000, minZ = -6400, maxZ = 6400 }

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
	cornerRadius = { ne = 1800, se = 1600, sw = 1700, nw = 1600 },
	lanes = 4,
	medianHalf = 8, -- loop centre line to the inside edge of lane 1
	shoulder = 8, -- right shoulder
	curveStep = 30, -- lane sampling on curves
	elevationStep = 60, -- lane sampling where the profile changes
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
		{ name = "Meridian River Bridge", s = 1600, plateau = 300, ramp = 700, height = 24 },
		{ name = "Harbor Bridge", s = 28940, plateau = 300, ramp = 700, height = 24 },
	},
	crests = {
		{ s = 12980, halfWidth = 700, height = 8 },
		{ s = 17600, halfWidth = 800, height = 10 },
	},
	tunnels = {
		{ name = "Eastridge Tunnel", s0 = 10314, s1 = 11314 },
		{ name = "Hollow Hill Tunnel", s0 = 19184, s1 = 20184 },
	},
	-- Rest areas: `carriageway` "cw" (inner side) or "ccw" (outer side); `u` is
	-- the start of the deceleration lane in that carriageway's own distance.
	restStops = {
		{ name = "Northwest Rest Area", carriageway = "cw", u = 38800 },
		{ name = "Southwest Rest Area", carriageway = "ccw", u = 8323 },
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
}

-- Wet roads (graphics note 09): road colours scale toward dry x factor in
-- `steps` quantised wetness steps, restyled `restylePerFrame` parts at a
-- time; a pool of `streaks` reflection streaks (fewer on graphicsLow) under
-- the nearest lit lamps / WetReflect parts ahead of the camera within
-- `streakRange`, transparency 1 - strength x wetness.
WorldConfig.Wet = {
	roadFactor = 0.58, -- (52,54,58) -> (30,31,34)
	markingFactor = 0.9, -- (222,222,214) -> (200,200,193)
	steps = 4,
	restylePerFrame = 400,
	streaks = 32,
	lowStreaks = 12,
	streakHz = 20,
	lowStreakHz = 10,
	streakRange = 250,
	streakStrength = 0.45,
	minWetness = 0.05,
	reflectorReach = 30, -- raycast depth below a WetReflect part to find the road
}

-- Rain around the camera (note 16): streak particles led forward by the
-- camera velocity, road splashes scaled by wetness.
WorldConfig.Rain = {
	rate = 600,
	lowRate = 150,
	splashRate = 200,
	lead = 0.35, -- seconds of camera velocity the emitter is moved ahead
	height = 45,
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
-- approximation built per carriageway half (a sloped base + stem); W-beam
-- guardrail: rail + darker lower lip on the server, posts as client decor
-- every `postSpacing`; median double-arm lamp poles; gantry panels with a
-- white border and an exit tab; chevrons on the outside of the sweepers.
WorldConfig.Furniture = {
	barrierHeight = 2.9,
	barrierBaseHalf = 1.1, -- half of the 2.2-stud foot
	barrierBaseHeight = 1.15,
	barrierStemHalf = 0.3,
	barrierBase = Color3.fromRGB(128, 126, 122), -- grime-darkened foot
	railHeight = 1.1,
	railTop = 3.0,
	railColor = Color3.fromRGB(150, 156, 162),
	lipColor = Color3.fromRGB(110, 114, 118),
	postSpacing = 13.6,
	postSize = Vector3.new(0.5, 2.6, 0.5),
	medianPoleHeight = 36,
	medianArmReach = 9,
	gantryPanel = Vector3.new(25, 13, 0.5),
	gantryBorder = 0.4,
	signGreen = Color3.fromRGB(0, 105, 62),
	chevronSpacing = 150,
	chevronPanel = Vector3.new(2.5, 3, 0.25),
	chevronTurn = math.rad(1.2), -- min heading change between runs that counts as a curve
	signFloodRange = 14,
}

-- Tunnels (graphics note 14): chamfered upper corner with a sodium lamp line,
-- a second line over the median, lamps every `lampSpacing` (every
-- `rampSpacing` in the `rampLength` entrance zones), a PointLight on every
-- `lightEvery`-th lamp (`rampLightEvery`-th in the ramps); the client enables
-- only the `maxLights` nearest within `lightDistance` (`lowMaxLights` on
-- graphicsLow) and lifts exposure by `exposureBoost` inside (blend seconds).
WorldConfig.Tunnel = {
	lampSpacing = 12,
	lampLength = 8,
	rampLength = 50,
	rampSpacing = 6,
	rampLampLength = 4.5,
	lightEvery = 5,
	rampLightEvery = 2,
	lampColor = Color3.fromRGB(255, 160, 70),
	lightColor = Color3.fromRGB(255, 170, 90),
	lightRange = 34,
	lightBrightness = 1.8,
	tileColor = Color3.fromRGB(210, 206, 196),
	tileHeight = 6,
	wallColor = Color3.fromRGB(110, 110, 108),
	ceilingColor = Color3.fromRGB(50, 50, 52),
	maxLights = 16,
	lowMaxLights = 4,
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
	clumpSpacing = { 90, 220 },
	denseChance = 0.7,
	dense = { 4, 10 },
	sparse = { 1, 3 },
	denseBand = { 30, 150 },
	sparseBand = { 150, 600 },
	clumpRadius = 26,
	minGap = 8,
	coniferChance = 0.35,
	height = { 20, 32 },
	trunk = Color3.fromRGB(70, 56, 44),
	leavesNear = { Color3.fromRGB(50, 74, 44), Color3.fromRGB(58, 82, 48), Color3.fromRGB(46, 68, 42) },
	leavesFar = { Color3.fromRGB(40, 58, 46), Color3.fromRGB(36, 52, 48), Color3.fromRGB(32, 46, 48) },
	conifer = { Color3.fromRGB(34, 58, 40), Color3.fromRGB(30, 50, 42) },
	-- roadside dressing
	delineatorEvery = 100,
	kmEvery = 3600,
	vergeWidth = 60, -- Terrain grass band beside the Beltway (animated grass)
	grassColor = Color3.fromRGB(70, 96, 56),
	grassLength = 0.7, -- set in default.project.json (Terrain.GrassLength); scripts cannot write it
	noiseWallHeight = 14,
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
WorldConfig.Decor = {
	cellSize = 256,
	radius = 720,
	lowRadius = 420,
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
	streetLightSpacing = 180,
	cityLightSpacing = 160,
	pierSpacing = 120,
}

WorldConfig.Colors = {
	Asphalt = Color3.fromRGB(52, 54, 58),
	Shoulder = Color3.fromRGB(66, 66, 68),
	Marking = Color3.fromRGB(222, 222, 214),
	Yellow = Color3.fromRGB(226, 180, 40),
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
	StreetLight = Color3.fromRGB(255, 176, 92), -- sodium lamp lens, lit
	SodiumLight = Color3.fromRGB(255, 190, 120), -- sodium SpotLight colour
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
	sodium = {
		lens = WorldConfig.Colors.StreetLight,
		light = WorldConfig.Colors.SodiumLight,
		range = 55,
		brightness = 1.6,
		angle = 110,
	},
	led = {
		lens = WorldConfig.Colors.LedLamp,
		light = WorldConfig.Colors.LedLight,
		range = 45,
		brightness = 1.4,
		angle = 110,
	},
}
WorldConfig.Lights = {
	maxActive = 48,
	maxDistance = 600,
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
		looks = { "facadeCool", "facadeWhite" },
		darkColor = Color3.fromRGB(20, 24, 30),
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
		house = { atlas = "facade_b", studs = Vector2.new(48, 96), cells = Vector2.new(6, 8) },
	} :: { [string]: { atlas: string, studs: Vector2, cells: Vector2 } },
	coolLooks = { facadeCool = true, facadeWhite = true } :: { [string]: boolean },
	nightBrightness = 1.6,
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
	curb = 44, -- avenue centre line to the block edges (road 30 + sidewalk 10 + 4)
	spawnZ = { -3820, -3870, -3920 }, -- deploy rows, nearest the exit first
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
}

-- Tunnel earth cover and portals (first-run problem 6). Each tunnel run gets
-- a Terrain mound: a cap `capHeight` above the road over the whole bore plus
-- `sideWidth` beyond the outer wall, falling to the ground over `slopeRun`;
-- at each portal the side mass steps down along the road over `portalRun`
-- behind wing walls. Portals: a concrete headwall over the bore with a name
-- plate, wing walls flaring out at `wingAngle`. Terrain stays `clearance`
-- studs away from every lane corridor that is not inside the tunnel.
--   * hill looks like a lump      -> raise `slopeRun` (gentler)
--   * hill too low over the bore  -> raise `capHeight`
--   * portals look thin           -> raise `headwallHeight` / `headwallDepth`
WorldConfig.TunnelCover = {
	capHeight = 56,
	sideWidth = 60,
	slopeRun = 170,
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

return WorldConfig
