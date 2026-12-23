--!strict
--[[
	CityscapeConfig — what stands beside the expressway (World/Dressing/
	Cityscape and CityKit): buildings set well back from the walls, with open
	sky between them, a taller row behind, the container port and three
	landmarks. Client-built scenery; nothing here is replicated.

	The road is the picture: buildings frame it, they never crowd it.
	Tuning by eye (studs):
	  * the road feels boxed in / cluttered -> raise `setback`, `gap` or the
	    weight of `none`
	  * the city looks empty                -> the other way round
	  * phones slow in the city             -> lower DressingConfig.lowRadius.skyline
]]

export type Row = {
	setback: { number }, -- from the paved edge to the front
	gap: { number }, -- to the next building of the row
	kinds: { [string]: number }, -- weight per kind; "none" leaves the lot open
}
export type Kind = {
	width: { number }, -- along the road
	depth: { number },
	floors: { number },
	model: string?, -- a modelled tower (RoadKitConfig.looks, `<model>Mid`); the rest describes its stand-in
	mast: Vector3?, -- tip of the model's mast: the red light sits there
}

local CityscapeConfig = {}

-- Floors are WorldConfig.Buildings.floor high (car parks 11, sheds 14). The
-- road runs 32 to 54 studs over the ground, so four floors stay below it.
local kinds: { [string]: Kind } = {
	tower = { width = { 70, 110 }, depth = { 60, 80 }, floors = { 18, 36 } },
	step = { width = { 80, 120 }, depth = { 64, 84 }, floors = { 24, 40 } },
	office = { width = { 90, 150 }, depth = { 50, 76 }, floors = { 8, 15 } },
	flats = { width = { 100, 170 }, depth = { 44, 56 }, floors = { 6, 12 } },
	carpark = { width = { 110, 150 }, depth = { 64, 76 }, floors = { 5, 6 } },
	shed = { width = { 160, 280 }, depth = { 90, 140 }, floors = { 2, 4 } },
	back = { width = { 80, 130 }, depth = { 70, 90 }, floors = { 26, 48 } },
	backLow = { width = { 90, 160 }, depth = { 50, 70 }, floors = { 10, 18 } },
	-- the local session's towers, for the second row: their panes are too big up close
	glassTower = {
		width = { 88, 88 },
		depth = { 88, 88 },
		floors = { 35, 35 },
		model = "TowerA",
		mast = Vector3.new(8.4, 471, 0),
	},
	paleTower = {
		width = { 76, 76 },
		depth = { 46, 46 },
		floors = { 28, 28 },
		model = "TowerB",
		mast = Vector3.new(9.9, 375, 0),
	},
	tierTower = {
		width = { 90, 90 },
		depth = { 70, 70 },
		floors = { 24, 24 },
		model = "TowerC",
		mast = Vector3.new(6.7, 327, 0),
	},
	slab = { width = { 190, 190 }, depth = { 44, 44 }, floors = { 9, 9 }, model = "SlabA" },
}
CityscapeConfig.kinds = kinds

local CITY: { Row } = {
	{
		setback = { 34, 110 },
		gap = { 40, 150 },
		kinds = { office = 5, tower = 3, step = 1.5, flats = 3, carpark = 0.5, none = 3 },
	},
	{
		setback = { 270, 420 },
		gap = { 90, 280 },
		kinds = { back = 1.5, glassTower = 1.5, paleTower = 1, tierTower = 1.5, backLow = 2, slab = 1, none = 3 },
	},
}
local TOWN: { Row } = {
	{ setback = { 50, 170 }, gap = { 60, 220 }, kinds = { flats = 5, office = 3, carpark = 1, none = 4 } },
	{
		setback = { 320, 560 },
		gap = { 180, 480 },
		kinds = { backLow = 2, slab = 1.5, back = 0.5, paleTower = 1, none = 3 },
	},
}
local BAY: { Row } = {
	{ setback = { 160, 360 }, gap = { 160, 420 }, kinds = { shed = 4, office = 1.5, none = 4 } },
	{
		setback = { 620, 1000 },
		gap = { 120, 380 },
		kinds = { back = 1.5, glassTower = 1, paleTower = 1, tierTower = 0.5, backLow = 1, slab = 1, none = 3 },
	},
}
local PORT: { Row } = {
	{ setback = { 90, 260 }, gap = { 90, 300 }, kinds = { shed = 6, office = 1, none = 3 } },
}

-- By the names of World/Map/MapPlan's places; a place without rows stays open.
local rows: { [string]: { Row } } = {
	Westgate = CITY,
	Northbank = CITY,
	["Market Row"] = CITY,
	Southgate = CITY,
	["Canal Side"] = TOWN,
	Eastbay = TOWN,
	Bayfront = BAY,
	["Port of Meridian"] = PORT,
	Southline = TOWN,
}
CityscapeConfig.rows = rows
CityscapeConfig.clear = 26 -- free studs between a building and any paved edge

-- Set pieces: recipe (Dressing/LandmarkRecipes), middle, turn in degrees.
export type Landmark = { id: string, name: string, recipe: string, x: number, z: number, yaw: number, scale: number }
local landmarks: { Landmark } = {
	{ id = "radio_tower", name = "Meridian Radio Tower", recipe = "tower", x = -5600, z = -9200, yaw = 0, scale = 1.5 },
	{ id = "wheel", name = "Harbor Wheel", recipe = "wheel", x = 1100, z = 4150, yaw = 70, scale = 1.35 },
	{ id = "arena", name = "Meridian Arena", recipe = "arena", x = -1480, z = -9100, yaw = 20, scale = 1 },
	{ id = "ship", name = "Bay Carrier", recipe = "ship", x = 9400, z = 6400, yaw = 62, scale = 1.6 },
	{ id = "ship_harbor", name = "Harbor Carrier", recipe = "ship", x = -4150, z = 7600, yaw = 4, scale = 1.4 },
}
CityscapeConfig.landmarks = landmarks

-- The container port on the west quay of the harbour channel: cranes at the
-- water, containers behind them.
CityscapeConfig.port = {
	quay = -5190, -- x of the crane line
	cranes = { 5900, 6300, 6900, 7500, 7900 },
	yard = { x = -5700, from = 5700, to = 8300, every = 260, rows = 6 },
}

-- Colours
CityscapeConfig.ModelWalls = { -- over the towers' own colours
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(226, 232, 242),
	Color3.fromRGB(238, 230, 218),
	Color3.fromRGB(204, 208, 214),
}
CityscapeConfig.TowerWalls = {
	Color3.fromRGB(122, 126, 132),
	Color3.fromRGB(148, 146, 140),
	Color3.fromRGB(92, 98, 108),
	Color3.fromRGB(166, 164, 156),
	Color3.fromRGB(74, 80, 90),
}
CityscapeConfig.FlatsWalls = {
	Color3.fromRGB(176, 170, 156),
	Color3.fromRGB(160, 152, 140),
	Color3.fromRGB(146, 126, 110),
	Color3.fromRGB(186, 182, 172),
}
CityscapeConfig.ShedWalls = {
	Color3.fromRGB(150, 156, 160),
	Color3.fromRGB(120, 132, 142),
	Color3.fromRGB(168, 164, 154),
}
CityscapeConfig.Containers = {
	Color3.fromRGB(140, 52, 40),
	Color3.fromRGB(40, 78, 112),
	Color3.fromRGB(56, 96, 74),
	Color3.fromRGB(186, 182, 172),
	Color3.fromRGB(176, 112, 44),
	Color3.fromRGB(88, 92, 98),
}

return CityscapeConfig
