--!strict
--[[
	YardConfig — the start lot beside the bay straight: a dealership and a
	garage, nothing else. Every player starts here, the menu films their car
	here and the working garage bay stands here.

	Studs. `along` runs with the traffic from the middle of the lot, `deep`
	from the lot's edge next to the road, away from it. The lot's place and
	its size come from the map (World/Map, tools/map/build_map.py `LOT`:
	width and depth must agree). Built by World/Build/Staging and Garage
	(server: floor, lights, everything that collides) and
	World/Dressing/StagingYard (client: the modelled buildings of pack
	`kit_spawn`, made by assets/blender/spawn).

	Tuning by eye:
	  * lot too dark / the asphalt glows  -> `wash.brightness` up / down
	  * a white car glows under the masts -> `mast.brightness` down
	  * lines bloom at night              -> darken `line`
	  * a white room blows out by day     -> that building's `light.brightness`
]]

export type Block = {
	name: string,
	size: Vector3,
	at: Vector3,
	look: string, -- DressingConfig.Looks: how it looks while the meshes are missing
}
export type Strip = { at: Vector3, size: Vector3, brightness: number, range: number }
export type Words = { text: string, at: Vector3, size: Vector2, color: Color3? }
-- A building in its own space: origin on the ground in the middle of its
-- front, +X into the building, Z along the front (upstream = +Z).
export type Building = {
	along: number, -- middle of the front, on the lot
	deep: number,
	pieces: { { name: string, look: string? } }, -- RoadKitConfig.looks
	blocks: { Block }, -- what collides
	light: Color3,
	strips: { Strip }, -- lamps under the ceiling, shining down
	words: { Words }, -- on the front
	room: { size: Vector3, at: Vector3 }, -- inside: garage reverb
}
export type ZoneSpot = {
	along: number,
	deep: number?, -- `zones.deep` when absent
	mode: string?, -- Config/Activities id and variant
	variant: string?,
	menu: string?, -- MenuController.openPage id
	title: string,
	color: Color3,
}

local WHITE = Color3.fromRGB(236, 238, 240)
local v = Vector3.new

local dealership: Building = {
	along = -100,
	deep = 158,
	pieces = { { name = "Dealership" }, { name = "DealershipGlass" }, { name = "DealershipLens" } },
	blocks = {
		{ name = "DealerFloor", size = v(72, 0.4, 150), at = v(36, 0, 0), look = "Concrete" },
		{ name = "DealerBack", size = v(1, 20, 150), at = v(71.5, 10, 0), look = "Paint" },
		{ name = "DealerSide", size = v(72, 20, 1), at = v(36, 10, 74.5), look = "Paint" },
		{ name = "DealerSide", size = v(72, 20, 1), at = v(36, 10, -74.5), look = "Paint" },
		{ name = "DealerGlass", size = v(0.6, 20, 62.5), at = v(0, 10, 43.75), look = "OfficeGlass" },
		{ name = "DealerGlass", size = v(0.6, 20, 62.5), at = v(0, 10, -43.75), look = "OfficeGlass" },
		{ name = "DealerDesk", size = v(4, 3.6, 18), at = v(63, 2, 0), look = "Paint" },
		{ name = "DealerRoof", size = v(80, 2, 152), at = v(32, 21, 0), look = "MhpNavy" },
	},
	light = Color3.fromRGB(255, 248, 236),
	strips = {
		{ at = v(8, 19.6, 0), size = v(1.2, 0.1, 136), brightness = 0.85, range = 26 },
		{ at = v(22, 19.6, 0), size = v(1.2, 0.1, 136), brightness = 0.85, range = 26 },
		{ at = v(36, 19.6, 0), size = v(1.2, 0.1, 136), brightness = 0.85, range = 26 },
		{ at = v(50, 19.6, 0), size = v(1.2, 0.1, 136), brightness = 0.85, range = 26 },
		{ at = v(63, 19.6, 0), size = v(1.2, 0.1, 136), brightness = 0.85, range = 26 },
		{ at = v(-4.3, 19.6, 0), size = v(6, 0.1, 150), brightness = 0.7, range = 24 }, -- the canopy
	},
	words = {
		{ text = "MERIDIAN HIGHWAY PATROL   ·   FLEET SALES", at = v(-8.6, 20.4, 0), size = Vector2.new(96, 3) },
	},
	room = { size = v(72, 20, 150), at = v(36, 10, 0) },
}

-- Three bays with doors 28 wide; the middle one is the working outfitting bay.
local workshop: Building = {
	along = 95,
	deep = 158,
	pieces = { { name = "Workshop" }, { name = "WorkshopGlass" }, { name = "WorkshopLens" } },
	blocks = {
		{ name = "ShopFloor", size = v(84, 0.4, 120), at = v(42, 0, 0), look = "Concrete" },
		{ name = "ShopBack", size = v(1, 22, 120), at = v(83.5, 11, 0), look = "Paint" },
		{ name = "ShopSide", size = v(84, 22, 1), at = v(42, 11, 59.5), look = "Paint" },
		{ name = "ShopSide", size = v(84, 22, 1), at = v(42, 11, -59.5), look = "Paint" },
		{ name = "ShopPier", size = v(1, 16, 8), at = v(0.5, 8, 56), look = "Paint" },
		{ name = "ShopPier", size = v(1, 16, 8), at = v(0.5, 8, -56), look = "Paint" },
		{ name = "ShopPier", size = v(1, 16, 10), at = v(0.5, 8, 19), look = "Paint" },
		{ name = "ShopPier", size = v(1, 16, 10), at = v(0.5, 8, -19), look = "Paint" },
		{ name = "ShopBand", size = v(1.2, 8, 120), at = v(0.5, 20, 0), look = "MhpNavy" },
		{ name = "ShopRoof", size = v(86, 2, 122), at = v(42, 23, 0), look = "MhpNavy" },
		{ name = "ShopBench", size = v(6, 3.4, 84), at = v(79.5, 1.9, 9), look = "MhpNavy" },
		{ name = "ShopOffice", size = v(18, 10, 1), at = v(75, 5.2, -34.5), look = "Paint" },
		{ name = "ShopOffice", size = v(1, 10, 25), at = v(66, 5.2, -47), look = "Paint" },
		{ name = "ShopCabinet", size = v(6.2, 4.2, 2.8), at = v(8, 2.3, 19), look = "MhpNavy" },
		{ name = "ShopCabinet", size = v(6.2, 4.2, 2.8), at = v(8, 2.3, -19), look = "MhpNavy" },
		{ name = "ShopLift", size = v(1.5, 13, 1.3), at = v(36, 6.7, 32.4), look = "SteelDark" },
		{ name = "ShopLift", size = v(1.5, 13, 1.3), at = v(36, 6.7, 43.6), look = "SteelDark" },
		{ name = "ShopLift", size = v(1.5, 13, 1.3), at = v(36, 6.7, -32.4), look = "SteelDark" },
		{ name = "ShopLift", size = v(1.5, 13, 1.3), at = v(36, 6.7, -43.6), look = "SteelDark" },
	},
	light = Color3.fromRGB(240, 246, 255),
	strips = {
		{ at = v(40, 21.6, 45), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
		{ at = v(40, 21.6, 31), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
		{ at = v(40, 21.6, 7), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
		{ at = v(40, 21.6, -7), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
		{ at = v(40, 21.6, -31), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
		{ at = v(40, 21.6, -45), size = v(66, 0.1, 1), brightness = 0.9, range = 28 },
	},
	words = {
		{ text = "MHP   ·   SERVICE AND OUTFITTING", at = v(-0.2, 20.6, 0), size = Vector2.new(60, 3) },
		{ text = "1", at = v(-0.2, 17.6, -49), size = Vector2.new(3, 2.4), color = Color3.fromRGB(226, 184, 44) },
		{ text = "2", at = v(-0.2, 17.6, -11), size = Vector2.new(3, 2.4), color = Color3.fromRGB(226, 184, 44) },
		{ text = "3", at = v(-0.2, 17.6, 27), size = Vector2.new(3, 2.4), color = Color3.fromRGB(226, 184, 44) },
	},
	room = { size = v(84, 22, 120), at = v(42, 11, 0) },
}

local YardConfig = {
	name = "Patrol Yard",
	tag = "StartArea", -- on the lot: the client knows the place has streamed in
	width = 540,
	depth = 264,
	through = 23, -- the lane from the way in to the way out

	asphalt = Color3.fromRGB(58, 58, 62),
	line = Color3.fromRGB(150, 150, 144),
	letters = WHITE,

	buildings = { dealership = dealership, workshop = workshop } :: { [string]: Building },

	-- Start bays: one line across the lot in two halves with a way through
	-- between them. Noses to the buildings: the first thing a player sees is
	-- the dealership and the garage. Behind them is the lane to the way out.
	starts = { count = 16, inner = 22, spacing = 14, deep = 62 },
	-- the menu's car: nose to the road, the lit workshop behind it
	show = { along = -16, deep = 116, turn = -14 },
	-- where characters appear: in front of the dealership, beside its entrance
	home = { along = -62, deep = 136 },
	exit = { along = 276, deep = 23 }, -- on the way out, just off the lot
	-- Patrol cars standing beside the workshop, noses to the road.
	parked = { from = 178, spacing = 14, count = 4, deep = 226 },
	-- Cars for sale, in the dealership's space: x, z, degrees.
	pads = { { 17, 56, 24 }, { 17, 30, 24 }, { 17, -30, -24 }, { 17, -56, -24 }, { 46, 44, 12 }, { 46, -44, -12 } },
	pylon = { along = -234, deep = 44, text = "MHP", sub = "FLEET SALES" },

	-- Glowing areas: stop in one to open a page of the menu (`menu`) or to
	-- start a mode (`mode`, `variant`).
	zones = {
		tag = "ModeZone",
		size = Vector3.new(24, 5, 30),
		deep = 115,
		list = {
			{
				along = -100, -- inside the dealership: drive in through the open front
				deep = 190,
				menu = "garage",
				title = "MHP FLEET SALES",
				color = Color3.fromRGB(92, 214, 110),
			},
		} :: { ZoneSpot },
	},
	-- (boards: Client/Controllers/YardController writes on any panel with this tag)
	boards = { tag = "YardBoard" },

	-- Tall thin masts. The light sits at the top; an engine light reaches 120
	-- studs at most, so the even glow comes from the wash sheets.
	mast = {
		height = 60.8,
		at = {
			{ -138, 62 },
			{ 138, 62 },
			{ -205, 132 },
			{ 5, 164 },
			{ 200, 132 },
			{ 245, 62 },
		},
	},
	-- Invisible sheets shining straight down: the even light of the lot.
	wash = {
		height = 46,
		size = Vector3.new(92, 0.2, 82),
		along = { -220, -132, -44, 44, 132, 220 },
		deep = { 42, 118 },
	},
}

return YardConfig
