--!strict
--[[
	DressingConfig — every number and colour of the client-built world
	dressing (World/Dressing/*, DressingController): landmarks, district kits,
	billboards, parked cars and roadside life. Nothing here is replicated or
	built on the server; the client builds it near the camera.

	Nothing was seen in the engine when these values were chosen. Each block
	says which symptom the local session might report in Studio and which
	value to change ("too bright at night -> lower X"). Distances in studs,
	angles in degrees unless named *Rad.

	Colour rule (graphics note 25, "sodium & neon on blue"): large surfaces
	stay desaturated (S <= 0.15); only small emitters (`glow`) are saturated.
]]

export type Look = {
	color: Color3, -- day colour (and night colour when `glow` is nil)
	material: Enum.Material,
	glow: Color3?, -- night: Material Neon in this colour (small parts only)
	transparency: number?,
	reflectance: number?,
}

export type LightDef = {
	kind: "Point" | "Spot",
	color: Color3,
	range: number,
	brightness: number,
	angle: number?, -- Spot only
	face: Enum.NormalId?, -- Spot only: face of the part the cone leaves from
	drop: number?, -- studs below the part's underside, for a light that shines up at it
}

export type BlinkDef = { hz: number, duty: number, nightOnly: boolean }

export type Brand = {
	name: string, -- big line (made-up brand, no real company)
	tagline: string,
	font: string, -- built-in family name (research/05 §11.3)
	ink: Color3, -- text colour
	back: Color3, -- panel background (top of the gradient)
	back2: Color3, -- bottom of the gradient
	accent: Color3, -- stripe / shape colour
	shape: "bar" | "circle" | "chevron" | "wave",
}

local DressingConfig = {}

-- Streaming ----------------------------------------------------------------
-- Items live in `cellSize` cells and belong to a class with its own build
-- radius around the camera (graphicsLow uses `lowRadius`).
--   "small things pop in right in front of the car" -> raise radius.small
--   "frame drops when entering downtown"            -> lower radius.medium
--   "billboards appear late at highway speed"       -> raise radius.large
DressingConfig.cellSize = 256
--   "towers beside the Beltway appear late"          -> raise radius.skyline
DressingConfig.radius = { small = 280, medium = 560, large = 1150, skyline = 2400 }
DressingConfig.lowRadius = { small = 160, medium = 320, large = 700, skyline = 1150 }
DressingConfig.hysteresis = 140 -- extra distance before a built cell is released
DressingConfig.refreshInterval = 0.3 -- seconds between re-plans of the cells to build
-- Instances created per frame (a parked car counts all its parts).
--   "hitch when driving into a new area" -> lower instancesPerFrame
--   "dressing lags behind the car"       -> raise it
DressingConfig.instancesPerFrame = 140
DressingConfig.lowInstancesPerFrame = 70

-- Landmarks: their `far` pieces (silhouette and main glows) are built within
-- `landmarkFar`, the `near` detail within `landmarkNear`.
--   "landmark missing on the horizon" -> raise landmarkFar
--   "landmark looks blocky close up"  -> raise landmarkNear (costs instances)
DressingConfig.landmarkFar = 6500
DressingConfig.landmarkNear = 1500
DressingConfig.lowLandmarkFar = 3600
DressingConfig.lowLandmarkNear = 0 -- graphicsLow: silhouettes only
DressingConfig.animRadius = 2200 -- wheels, rotors and searchlights move within this distance
DressingConfig.animHz = 30 -- animation updates per second (cost: one PivotTo per moving part)

-- Budgets (held by tests/specs/world/Dressing.spec.luau at every second
-- lane point of the plan, counted with the radii above). Phones first: the
-- dressing adds at most this on top of the decor (ARCHITECTURE §9: ~800).
-- Measured offline (default seed): worst 496 cell + 180 landmark instances,
-- 12 SurfaceGuis, 10 light carriers in reach; graphicsLow 167 + 85.
--   "spec fails: too many instances near X" -> lower kits.chance / parked.occupancy
DressingConfig.budget = {
	cellInstances = 800, -- small + medium + large items around any camera on a road
	skylineInstances = 1100, -- buildings and raised roads beside the Beltway in range
	lowSkylineInstances = 700,
	landmarkInstances = 320, -- far + near pieces of every landmark in range
	lights = 16, -- lights alive at once (the pool size; nearest carriers win)
	lowLights = 4,
	guis = 24, -- SurfaceGuis around any camera
}

-- Lights: a pool of `budget.lights` light instances is moved, every
-- `lightInterval` seconds, onto the nearest items within `lightRadius` that
-- carry a light. Only at night; graphicsLow uses `budget.lowLights`.
--   "landmark floodlights flicker on and off while driving" -> raise lightInterval
--   "work-zone light tower never lights the road"           -> raise lightRadius
DressingConfig.lightRadius = 700
DressingConfig.lightInterval = 0.35

-- SurfaceGuis (billboards, signs): self-lit, brighter at night.
--   "billboard text unreadable at night (washed out)" -> lower guiBrightnessNight
--   "billboards look grey by day"                     -> raise guiBrightnessDay
DressingConfig.guiBrightnessDay = 1
DressingConfig.guiBrightnessNight = 1.6
DressingConfig.guiMaxDistance = 1200
DressingConfig.guiPixelsPerStud = 8

-- Placement ---------------------------------------------------------------
-- Exclusion grid used by every generator (World/Dressing/Clearance).
DressingConfig.clearance = {
	cell = 16,
	highwayPad = 8, -- beyond a Beltway carriageway's paved edge
	cityPad = 13, -- beyond a street's paved edge (covers the 10-stud sidewalk)
	blockPad = 6,
	riverPad = 12,
	tunnelPad = 110, -- tunnel hills (S builds an earth mass over each tunnel)
	elevatedPad = 26, -- bridge / overpass piers
	edgePad = 60, -- plan bounds
	-- The headquarters hub (S's work stream builds a drive-in bay, a showcase
	-- turntable, canopy and parked patrol cars there): nothing of ours inside
	-- the HQ block grown by `hqMargin` on every side.
	hqMargin = 140,
	-- Plan points other streams build at (S: Meridian Tower, City Hall, the
	-- port; speed-trap units on the shoulder): half size of the square kept free.
	poiPad = { Landmark = 260, SpeedTrap = 160 },
	treePad = 4, -- around each client decor tree trunk (trees never grow through dressing)
}

-- Kit selection by district kind (PlanTypes.District.kind).
DressingConfig.kitForDistrict = {
	Downtown = "downtown",
	Commercial = "commercial",
	Residential = "residential",
	Industrial = "industrial",
	Civic = "civic",
	Highway = "rural",
	Rural = "rural",
}

-- Looks -------------------------------------------------------------------
-- Every dressing part names one of these. Change a colour here to restyle
-- every piece that uses it.
local looks: { [string]: Look } = {
	-- structure
	Concrete = { color = Color3.fromRGB(150, 148, 142), material = Enum.Material.Concrete },
	ConcreteDark = { color = Color3.fromRGB(104, 104, 102), material = Enum.Material.Concrete },
	Steel = { color = Color3.fromRGB(120, 126, 134), material = Enum.Material.Metal },
	SteelDark = { color = Color3.fromRGB(58, 62, 68), material = Enum.Material.Metal },
	SteelWhite = { color = Color3.fromRGB(214, 216, 220), material = Enum.Material.Metal },
	Asphalt = { color = Color3.fromRGB(44, 46, 50), material = Enum.Material.Asphalt },
	Paint = { color = Color3.fromRGB(214, 214, 206), material = Enum.Material.SmoothPlastic },
	Grass = { color = Color3.fromRGB(62, 86, 52), material = Enum.Material.Grass },
	Hay = { color = Color3.fromRGB(176, 150, 92), material = Enum.Material.Fabric },
	Wood = { color = Color3.fromRGB(120, 92, 66), material = Enum.Material.WoodPlanks },
	Picket = { color = Color3.fromRGB(222, 220, 212), material = Enum.Material.WoodPlanks },
	ChainLink = { color = Color3.fromRGB(150, 156, 160), material = Enum.Material.DiamondPlate, transparency = 0.55 },
	Glass = { color = Color3.fromRGB(40, 52, 64), material = Enum.Material.Glass, transparency = 0.25 },
	Black = { color = Color3.fromRGB(22, 22, 25), material = Enum.Material.SmoothPlastic },
	Rubber = { color = Color3.fromRGB(28, 28, 30), material = Enum.Material.Rubber },
	Seats = { color = Color3.fromRGB(54, 66, 96), material = Enum.Material.SmoothPlastic },
	-- buildings and raised roads beside the Beltway (CorridorKit; `tint` varies the wall)
	--   "raised roads look black from below" -> lighten DeckConcrete
	--   "car parks glow too hard"            -> darken SodiumDim's glow
	DeckConcrete = { color = Color3.fromRGB(158, 154, 144), material = Enum.Material.Concrete },
	FacadePanel = { color = Color3.fromRGB(56, 66, 78), material = Enum.Material.SmoothPlastic },
	SodiumDim = {
		color = Color3.fromRGB(54, 52, 48),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(150, 104, 52),
	},
	Invisible = { color = Color3.new(0, 0, 0), material = Enum.Material.SmoothPlastic, transparency = 1 },
	-- painted equipment
	SafetyOrange = { color = Color3.fromRGB(230, 110, 30), material = Enum.Material.SmoothPlastic },
	SafetyYellow = { color = Color3.fromRGB(226, 182, 40), material = Enum.Material.SmoothPlastic },
	CallBox = { color = Color3.fromRGB(232, 172, 36), material = Enum.Material.SmoothPlastic },
	SignGreen = { color = Color3.fromRGB(0, 105, 62), material = Enum.Material.SmoothPlastic },
	SignWhite = { color = Color3.fromRGB(230, 230, 226), material = Enum.Material.SmoothPlastic },
	MhpNavy = { color = Color3.fromRGB(20, 32, 60), material = Enum.Material.SmoothPlastic },
	AviationRed = { color = Color3.fromRGB(196, 58, 46), material = Enum.Material.SmoothPlastic },
	AviationWhite = { color = Color3.fromRGB(226, 226, 222), material = Enum.Material.SmoothPlastic },
	TankWhite = { color = Color3.fromRGB(200, 202, 200), material = Enum.Material.Metal },
	TankBand = { color = Color3.fromRGB(150, 60, 48), material = Enum.Material.Metal },
	HullNavy = { color = Color3.fromRGB(30, 42, 64), material = Enum.Material.Metal },
	HullRed = { color = Color3.fromRGB(120, 38, 32), material = Enum.Material.Metal },
	-- shipping containers (desaturated, rusty mix)
	ContainerRust = { color = Color3.fromRGB(140, 66, 46), material = Enum.Material.CorrodedMetal },
	ContainerBlue = { color = Color3.fromRGB(46, 78, 120), material = Enum.Material.DiamondPlate },
	ContainerGreen = { color = Color3.fromRGB(56, 98, 70), material = Enum.Material.DiamondPlate },
	ContainerWhite = { color = Color3.fromRGB(196, 198, 196), material = Enum.Material.DiamondPlate },
	ContainerOrange = { color = Color3.fromRGB(196, 110, 46), material = Enum.Material.DiamondPlate },
	ContainerGrey = { color = Color3.fromRGB(118, 122, 126), material = Enum.Material.DiamondPlate },
	-- emitters (Neon at night; day colour = the unlit lens)
	--   "lamp heads glow too hard / bloom blob" -> darken the glow value (V of HSV)
	SodiumLamp = {
		color = Color3.fromRGB(70, 70, 72),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 176, 92),
	},
	WhiteLamp = {
		color = Color3.fromRGB(86, 88, 92),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(236, 242, 255),
	},
	FloodLamp = { -- stadium / work light banks
		color = Color3.fromRGB(96, 98, 104),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(245, 248, 255),
	},
	WarmWindow = {
		color = Color3.fromRGB(60, 70, 84),
		material = Enum.Material.Glass,
		glow = Color3.fromRGB(255, 210, 150),
	},
	CoolWindow = {
		color = Color3.fromRGB(60, 70, 84),
		material = Enum.Material.Glass,
		glow = Color3.fromRGB(200, 222, 255),
	},
	BeaconRed = { -- aviation obstruction lights (blink)
		color = Color3.fromRGB(80, 20, 18),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 40, 30),
	},
	Amber = { -- hazards, arrow boards, work beacons (glow by day too, see Blinks)
		color = Color3.fromRGB(120, 80, 20),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 160, 30),
	},
	ReflectRed = { -- warning triangles: dim red reflector at night
		color = Color3.fromRGB(170, 40, 30),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(150, 24, 18),
	},
	NeonPink = {
		color = Color3.fromRGB(110, 40, 80),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 70, 160),
	},
	NeonCyan = {
		color = Color3.fromRGB(30, 90, 110),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(60, 210, 255),
	},
	NeonViolet = {
		color = Color3.fromRGB(70, 50, 110),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(150, 110, 255),
	},
	NeonTeal = {
		color = Color3.fromRGB(40, 90, 86),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(120, 230, 220),
	},
	NeonGold = {
		color = Color3.fromRGB(120, 96, 40),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 200, 90),
	},
	NeonRed = {
		color = Color3.fromRGB(110, 30, 26),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 60, 40),
	},
	NeonGreen = {
		color = Color3.fromRGB(30, 90, 50),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(60, 255, 130),
	},
	NeonBlue = {
		color = Color3.fromRGB(30, 50, 110),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(50, 110, 255),
	},
	Flame = { -- refinery flare core
		color = Color3.fromRGB(110, 60, 30),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 140, 40),
		transparency = 0.15,
	},
	-- motor pool yard: mast lenses and the tubes in the car park
	YardLens = {
		color = Color3.fromRGB(120, 120, 116),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 226, 150),
	},
	ParkLens = {
		color = Color3.fromRGB(150, 152, 156),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(196, 206, 226),
	},
	-- outfitting bay (Workshop): lit day and night
	BayNeon = { color = Color3.fromRGB(240, 244, 255), material = Enum.Material.Neon },
	BayBlue = { color = Color3.fromRGB(50, 120, 255), material = Enum.Material.Neon },
	BayWarm = { color = Color3.fromRGB(255, 214, 150), material = Enum.Material.Neon },
	OfficeWall = { color = Color3.fromRGB(150, 124, 88), material = Enum.Material.Neon },
	OfficeGlass = { color = Color3.fromRGB(150, 170, 186), material = Enum.Material.Glass, transparency = 0.65 },
	BayLensRed = {
		color = Color3.fromRGB(120, 16, 18),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 40, 40),
	},
	BayLensBlue = {
		color = Color3.fromRGB(18, 34, 130),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(50, 90, 255),
	},
	CladdingRib = { color = Color3.fromRGB(116, 125, 141), material = Enum.Material.Metal },
	ToolRed = { color = Color3.fromRGB(168, 26, 30), material = Enum.Material.SmoothPlastic },
	Chrome = { color = Color3.fromRGB(196, 200, 206), material = Enum.Material.Metal, reflectance = 0.2 },
	FloorJoint = { color = Color3.fromRGB(70, 72, 78), material = Enum.Material.SmoothPlastic },
	-- surfaces of billboard panels (the SurfaceGui covers the face)
	Panel = { color = Color3.fromRGB(30, 32, 36), material = Enum.Material.SmoothPlastic },
}
DressingConfig.Looks = looks

-- Lights (only the nearest `budget.lights` are alive, at night).
local lights: { [string]: LightDef } = {
	-- under every piece of raised road, or its underside is a black slab over a
	-- lit street (engine-tested: range 60, brightness 0.9)
	--   "raised roads float like flat boxes" -> raise DeckUnder.brightness
	DeckUnder = {
		kind = "Point",
		color = Color3.fromRGB(255, 218, 140),
		range = 60,
		brightness = 0.9,
		drop = 11.5,
	},
	--   "stadium pitch too dark at night"     -> raise StadiumFlood.brightness
	StadiumFlood = {
		kind = "Spot",
		color = Color3.fromRGB(235, 240, 255),
		range = 60,
		brightness = 3,
		angle = 80,
		face = Enum.NormalId.Front,
	},
	--   "billboard faces are dark" -> raise BillboardWash.brightness (the gui is self-lit anyway)
	BillboardWash = {
		kind = "Spot",
		color = Color3.fromRGB(255, 236, 200),
		range = 26,
		brightness = 2,
		angle = 100,
		face = Enum.NormalId.Bottom,
	},
	--   "work zone too dark" -> raise WorkLight.range / brightness
	WorkLight = {
		kind = "Spot",
		color = Color3.fromRGB(240, 244, 255),
		range = 55,
		brightness = 2.4,
		angle = 110,
		face = Enum.NormalId.Bottom,
	},
	YardSodium = {
		kind = "Spot",
		color = Color3.fromRGB(255, 186, 110),
		range = 50,
		brightness = 1.8,
		angle = 120,
		face = Enum.NormalId.Bottom,
	},
	LotLamp = {
		kind = "Spot",
		color = Color3.fromRGB(230, 236, 255),
		range = 42,
		brightness = 1.6,
		angle = 120,
		face = Enum.NormalId.Bottom,
	},
	Flare = { kind = "Point", color = Color3.fromRGB(255, 140, 50), range = 60, brightness = 2.5 },
	TowerUplight = {
		kind = "Spot",
		color = Color3.fromRGB(220, 230, 255),
		range = 60,
		brightness = 2.2,
		angle = 50,
		face = Enum.NormalId.Top,
	},
	--   "kiosk neon throws no colour on the pavement" -> raise SignNeon.brightness
	SignNeon = { kind = "Point", color = Color3.fromRGB(255, 90, 150), range = 30, brightness = 1.4 },
	WaterfrontLamp = { kind = "Point", color = Color3.fromRGB(170, 235, 230), range = 26, brightness = 1.2 },
	ShipDeck = {
		kind = "Spot",
		color = Color3.fromRGB(255, 220, 170),
		range = 60,
		brightness = 2,
		angle = 120,
		face = Enum.NormalId.Bottom,
	},
}
DressingConfig.Lights = lights

-- Blinks: `hz` cycles per second, `duty` share of the cycle lit; `nightOnly`
-- items stay unlit by day. Items carry a `phase` (0..1) so neighbours chase.
--   "arrow board chevrons look static" -> raise Chevron.hz
local blinks: { [string]: BlinkDef } = {
	Beacon = { hz = 0.8, duty = 0.45, nightOnly = true },
	Hazard = { hz = 1.4, duty = 0.5, nightOnly = false },
	Chevron = { hz = 1.2, duty = 0.35, nightOnly = false },
	WorkBeacon = { hz = 2, duty = 0.3, nightOnly = false },
	Police = { hz = 2.6, duty = 0.5, nightOnly = false },
	Vacancy = { hz = 0.5, duty = 0.8, nightOnly = true },
	Chase = { hz = 1.6, duty = 0.5, nightOnly = true },
	Flicker = { hz = 7, duty = 0.8, nightOnly = false },
}
DressingConfig.Blinks = blinks

-- Brands (made up; no real company). Billboards, pylons, totems and shelters
-- pick from this list. Fonts are Roblox built-in families.
local brands: { Brand } = {
	{
		name = "FIZZBOLT",
		tagline = "THE LOUD SODA",
		font = "LuckiestGuy",
		ink = Color3.fromRGB(255, 255, 255),
		back = Color3.fromRGB(196, 30, 60),
		back2 = Color3.fromRGB(110, 10, 40),
		accent = Color3.fromRGB(255, 210, 60),
		shape = "chevron",
	},
	{
		name = "BYTEBURGER",
		tagline = "OPEN ALL NIGHT · EXIT 3",
		font = "FredokaOne",
		ink = Color3.fromRGB(40, 24, 10),
		back = Color3.fromRGB(255, 196, 60),
		back2 = Color3.fromRGB(230, 130, 30),
		accent = Color3.fromRGB(200, 40, 30),
		shape = "circle",
	},
	{
		name = "QUILLBY",
		tagline = "INSURANCE FOR FAST LIVES",
		font = "Montserrat",
		ink = Color3.fromRGB(255, 255, 255),
		back = Color3.fromRGB(30, 70, 140),
		back2 = Color3.fromRGB(14, 30, 70),
		accent = Color3.fromRGB(110, 200, 255),
		shape = "wave",
	},
	{
		name = "MOONBOWL RAMEN",
		tagline = "SLURP AFTER DARK",
		font = "DenkOne",
		ink = Color3.fromRGB(255, 240, 220),
		back = Color3.fromRGB(30, 20, 50),
		back2 = Color3.fromRGB(70, 30, 90),
		accent = Color3.fromRGB(255, 120, 190),
		shape = "circle",
	},
	{
		name = "WAVELINE 104.7",
		tagline = "MERIDIAN'S NIGHT DRIVE RADIO",
		font = "Michroma",
		ink = Color3.fromRGB(230, 250, 255),
		back = Color3.fromRGB(10, 40, 60),
		back2 = Color3.fromRGB(10, 90, 110),
		accent = Color3.fromRGB(80, 240, 230),
		shape = "wave",
	},
	{
		name = "TREADMOOSE",
		tagline = "TIRES THAT HOLD THE LINE",
		font = "Oswald",
		ink = Color3.fromRGB(255, 255, 255),
		back = Color3.fromRGB(40, 40, 44),
		back2 = Color3.fromRGB(16, 16, 18),
		accent = Color3.fromRGB(255, 170, 40),
		shape = "bar",
	},
	{
		name = "STARLOOP MOTOR INN",
		tagline = "VACANCY · POOL · NEXT EXIT",
		font = "Bangers",
		ink = Color3.fromRGB(255, 250, 230),
		back = Color3.fromRGB(20, 90, 100),
		back2 = Color3.fromRGB(10, 40, 60),
		accent = Color3.fromRGB(255, 90, 120),
		shape = "chevron",
	},
	{
		name = "OWLGLOW COFFEE",
		tagline = "STAY SHARP ON SHIFT",
		font = "Nunito",
		ink = Color3.fromRGB(60, 34, 20),
		back = Color3.fromRGB(240, 226, 200),
		back2 = Color3.fromRGB(210, 180, 140),
		accent = Color3.fromRGB(120, 70, 40),
		shape = "circle",
	},
	{
		name = "ZIPPLE MOBILE",
		tagline = "5 BARS ON THE BELTWAY",
		font = "Sarpanch",
		ink = Color3.fromRGB(255, 255, 255),
		back = Color3.fromRGB(90, 40, 180),
		back2 = Color3.fromRGB(40, 20, 100),
		accent = Color3.fromRGB(80, 255, 170),
		shape = "bar",
	},
	{
		name = "SKYKESTREL AIR",
		tagline = "MERIDIAN TO ANYWHERE",
		font = "TitilliumWeb",
		ink = Color3.fromRGB(20, 40, 70),
		back = Color3.fromRGB(230, 240, 250),
		back2 = Color3.fromRGB(170, 200, 230),
		accent = Color3.fromRGB(230, 90, 40),
		shape = "wave",
	},
	{
		name = "MERIDIAN HIGHWAY PATROL",
		tagline = "BUCKLE UP · DRIVE SOBER · DIAL 911",
		font = "HighwayGothic",
		ink = Color3.fromRGB(240, 242, 246),
		back = Color3.fromRGB(20, 32, 60),
		back2 = Color3.fromRGB(10, 16, 34),
		accent = Color3.fromRGB(210, 170, 70),
		shape = "bar",
	},
	{
		name = "CRUMBWELL BAKERY",
		tagline = "FRESH AT 5 AM",
		font = "PatrickHand",
		ink = Color3.fromRGB(80, 40, 20),
		back = Color3.fromRGB(255, 232, 190),
		back2 = Color3.fromRGB(240, 196, 130),
		accent = Color3.fromRGB(200, 90, 50),
		shape = "circle",
	},
}
DressingConfig.Brands = brands

-- Landmarks ---------------------------------------------------------------
-- Positions are fixed by design (the street network never changes; the seed
-- only moves buildings). `at` is the wanted centre; if that ground is taken
-- the generator searches outward up to `nudge` studs. `yaw` nil = face the
-- nearest Beltway point.
--   "landmark hidden behind the noise wall" -> move it farther from the road
--   "landmark too small on the horizon"    -> raise its scale
export type LandmarkDef = {
	id: string,
	name: string,
	recipe: string, -- World/Dressing/Landmarks* recipe name
	at: Vector2, -- X, Z
	yaw: number?, -- degrees
	scale: number,
	nudge: number,
	water: boolean?, -- sits in the river (container ship)
}
local landmarks: { LandmarkDef } = {
	{ id = "arena", name = "Meridian Arena", recipe = "arena", at = Vector2.new(1100, 5640), scale = 1, nudge = 300 },
	{
		id = "skyneedle",
		name = "Skyneedle Broadcast Tower",
		recipe = "tower",
		at = Vector2.new(7150, -1900),
		scale = 1,
		nudge = 300,
	},
	{
		id = "windfarm",
		name = "Windward Ridge Wind Farm",
		recipe = "windfarm",
		at = Vector2.new(7150, 2300),
		scale = 1,
		nudge = 300,
	},
	{
		id = "refinery",
		name = "Harborline Refinery",
		recipe = "refinery",
		at = Vector2.new(-7150, -2100),
		scale = 1,
		nudge = 300,
	},
	{
		id = "wheel",
		name = "Riverlight Wheel",
		recipe = "wheel",
		at = Vector2.new(-2910, 4120),
		yaw = 90,
		scale = 1,
		nudge = 260,
	},
	{
		id = "watertower",
		name = "Meridian Water Tower",
		recipe = "watertower",
		at = Vector2.new(1100, -5460),
		scale = 1,
		nudge = 300,
	},
	{
		id = "ship",
		name = "MV Meridian Star",
		recipe = "ship",
		at = Vector2.new(-3245, -3700),
		yaw = 0,
		scale = 1,
		nudge = 400,
		water = true,
	},
	{
		id = "motorinn",
		name = "Starloop Motor Inn sign",
		recipe = "googie",
		at = Vector2.new(-6720, 3500),
		scale = 1,
		nudge = 300,
	},
}
DressingConfig.Landmarks = landmarks

-- Recipe looks and sizes.
DressingConfig.Arena = {
	radius = 180, -- outer wall radius
	height = 62,
	segments = 18,
	rimLooks = { "NeonCyan", "NeonViolet" }, -- LED ribbon alternates
	mastHeight = 150,
	searchlights = 2, -- sky beams at night
	searchlightLength = 900,
	searchlightWidth = 14, --  "searchlight beams too strong" -> raise searchlightTransparency
	searchlightTransparency = 0.72,
	searchlightColor = Color3.fromRGB(200, 220, 255),
	searchlightRpm = 2.2,
}
DressingConfig.Tower = { height = 430, mastHeight = 90, sections = 6, podAt = 0.62, knollRadius = 170, knollRise = 46 }
DressingConfig.WindFarm = { turbines = 4, spacing = 520, height = 190, blade = 78, rpm = 11 }
DressingConfig.Refinery = { tanks = 6, columns = 3, stacks = 2, stackHeight = 165 }
DressingConfig.Wheel = { diameter = 210, segments = 20, spokes = 10, gondolas = 12, rpm = 0.8 }
DressingConfig.WaterTower = { legHeight = 110, tankRadius = 34, tankHeight = 36, word = "MERIDIAN" }
DressingConfig.Ship = { length = 270, beam = 44, containerBays = 10 }
DressingConfig.Googie = { height = 95, word = "STARLOOP", sub = "MOTOR INN" }

-- Billboards --------------------------------------------------------------
-- Along the Beltway: one every `spacing` (+- jitter) on the right of each
-- carriageway, `offset` beyond the paved edge, panel toed in `toe` degrees
-- toward approaching traffic; every `vEvery`-th board is a V (two faces).
--   "too many billboards"          -> raise billboards.spacing
--   "billboards hidden by trees"   -> raise billboards.legHeight
DressingConfig.billboards = {
	spacing = 760,
	jitter = 220,
	offset = { 34, 70 },
	panel = Vector3.new(34, 12, 0.8),
	legHeight = 34,
	toe = 22,
	vEvery = 3,
	skipChance = 0.15,
}
-- Commercial lot pylons (a lit brand sign on a pole at the lot's street corner).
--   "pylon signs hidden behind parked cars" -> raise pylons.height
DressingConfig.pylons = { height = 30, panel = Vector3.new(10, 7, 1.2), chance = 0.55 }

-- Parked cars -------------------------------------------------------------
--   "parking lots look empty" -> raise parked.occupancy
--   "too many cars, frame drops downtown" -> lower parked.occupancy or radius.medium
DressingConfig.parked = {
	bodies = { "sedan", "midsize", "charger", "suv", "coupe", "muscle", "compact", "hatchback", "van" }, -- fit a 9 x 19 stall
	stallWidth = 9.5,
	stallDepth = 19,
	occupancy = 0.55,
	driveway = 0.45, -- share of houses with a car on a pad beside them
	collide = true, -- parked cars block the player (their Body part only)
	stripPlates = true, -- drop the plate SurfaceGui (saves 2 instances per car)
	-- the nearest cars show their mesh version (about 15,000 triangles each)
	meshRadius = 260,
	meshCars = 14,
	lowMeshRadius = 110, -- with low graphics
	lowMeshCars = 4,
	detailInterval = 0.4, -- seconds between two passes
}

-- Roadside life -----------------------------------------------------------
-- Construction zones on the outer (ccw) shoulder, broken-down cars on either
-- shoulder, call boxes every `callBoxEvery` on both carriageways.
--   "cones too close to the lane line" -> raise roadside.coneInset
DressingConfig.roadside = {
	-- wanted spots (snapped to the nearest 4-lane ground section with room);
	-- all four are outside the loop on outer sections without ramps, rest
	-- areas or speed traps: NW curve, east side north and south, SE curve
	zones = { Vector2.new(-6100, -4600), Vector2.new(6900, -3500), Vector2.new(6900, 3000), Vector2.new(4900, 5200) },
	zoneLength = 420,
	coneSpacing = 18,
	coneInset = 1.6, -- cone centre beyond the lane edge (on the shoulder)
	breakdowns = {
		-- kept 300+ studs from the speed-trap points and away from ramp gores
		{ at = Vector2.new(2500, -4640), police = true },
		{ at = Vector2.new(4800, -4950), police = false },
		{ at = Vector2.new(6200, 2600), police = false },
		{ at = Vector2.new(-800, 4600), police = true },
		{ at = Vector2.new(-6250, -1700), police = false },
		{ at = Vector2.new(-4300, -4900), police = false },
	},
	callBoxEvery = 1500,
	triangleBack = 26, -- warning triangle distance behind a broken-down car
	weighStations = { Vector2.new(-6300, -2700), Vector2.new(-6500, 1900) }, -- signs before the rest areas (clear of the west speed trap)
}

-- Hub surroundings (outside S's headquarters footprint): a car transporter,
-- container stack, kiosk and boards beside the MHP fleet lot, east of the
-- headquarters hub on Meridian Ave (owner recording 2: "a car transporter,
-- containers, kiosks and boards make the hub a place"). The yard faces the
-- hub; seen across the fleet lot from the deploy spawn (~350 studs).
--   yard hidden behind the carport / too far from the spawn -> move `search`
DressingConfig.hubYard = {
	search = Vector2.new(-240, -3880), -- wanted centre (east of the fleet lot, mid-hub)
	nudge = 420,
	size = Vector2.new(150, 70),
}

-- District kits -----------------------------------------------------------
-- Free ground in each district (no road, sidewalk, block, river, POI) is
-- scanned every `scanStep` studs; with probability `chance` a spot gets one
-- of its district's lot kinds (picked by `weights`). A spot with a street
-- band within `streetReach` turns to front it; others are kept only with
-- probability `inlandShare`. Lot sizes are X along the street, Y deep.
--   "downtown feels empty between towers"   -> raise kits.chance.downtown
--   "frame drops in downtown / commercial"  -> lower kits.chance or parked.occupancy
--   "farms too regular on the horizon"      -> raise kits.rural.step
DressingConfig.kits = {
	scanStep = 150,
	streetReach = 150, -- a lot within this of a street band fronts it
	inlandShare = 0.35, -- of the spots with no street in reach, this share is still used
	chance = { downtown = 0.6, commercial = 0.3, residential = 0.12, industrial = 0.3, civic = 0.3 },
	weights = {
		downtown = { lot = 3, spectacular = 3, kiosk = 3, plaza = 1 },
		commercial = { lot = 5, kiosk = 2 },
		residential = { park = 1 },
		industrial = { containers = 3, trailers = 2 },
		civic = { plaza = 1 },
	},
	sizes = {
		lot = Vector2.new(84, 44),
		spectacular = Vector2.new(48, 18),
		kiosk = Vector2.new(30, 24),
		plaza = Vector2.new(54, 40),
		park = Vector2.new(60, 48),
		containers = Vector2.new(96, 56),
		trailers = Vector2.new(96, 50),
		farm = Vector2.new(130, 90),
	},
	-- neon accents per district (Looks names): one family per district
	--   "downtown looks like a candy shop" -> use fewer / calmer looks here
	accent = {
		downtown = { "NeonPink", "NeonCyan", "NeonViolet" },
		commercial = { "NeonGold", "NeonRed" },
		residential = { "WarmWindow" },
		industrial = { "SodiumLamp" },
		civic = { "WhiteLamp" },
		rural = { "SodiumLamp" },
	},
	spectacularHeight = 44, -- downtown roof-height boards
	rural = { step = 760, chance = 0.32, beltwayGap = 240 }, -- farmsteads outside the loop
	fenceChance = 0.55, -- residential front fences
	mailboxChance = 0.8,
	waterfrontLampEvery = 70, -- river promenade lamps (both banks, inside the loop)
	riverRailSegment = 120,
	riverInset = 4, -- rail distance from the water's edge (on land)
	flagpoles = 3,
}

return DressingConfig
