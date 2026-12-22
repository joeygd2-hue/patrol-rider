--!strict
--[[
	YardConfig — the start lot beside the bay straight: a garage and a
	dealership, nothing else. Every player starts here, the menu films their
	car here and the working garage bay stands here.

	Studs. `along` runs with the traffic from the middle of the lot, `deep`
	from the lot's edge next to the road, away from it. The lot's place and
	its size come from the map (World/Map, tools/map/build_map.py `LOT`:
	width and depth must agree). Built by World/Build/Staging and Garage
	(server: floor, walls, lights, everything that collides) and
	World/Dressing/StagingYard (client: the modelled pieces).

	Tuning by eye:
	  * lot too dark / the asphalt glows  -> `wash.brightness` up / down
	  * a white car glows under the masts -> `mast.brightness` down
	  * lines bloom at night              -> darken `line`
	  * more or fewer cars standing there -> `parked`
]]

export type ZoneSpot = {
	along: number,
	deep: number?, -- `zones.deep` when absent
	mode: string?, -- Config/Activities id and variant
	variant: string?,
	menu: string?, -- MenuController.openPage id
	title: string,
	color: Color3,
}

local YardConfig = {
	name = "MHP Motor Pool",
	tag = "StartArea", -- on the lot: the client knows the place has streamed in
	width = 660,
	depth = 330,
	through = 23, -- the lane from the way in to the way out

	asphalt = Color3.fromRGB(58, 58, 62),
	line = Color3.fromRGB(150, 150, 144),
	concrete = Color3.fromRGB(132, 129, 122),

	-- Start bays: one line in front of the garage, noses to the road. The way
	-- out is ahead of them: over the through lane and to the right.
	starts = { count = 16, from = 21, spacing = 14, deep = 128 },
	-- the menu's car: nose to the road, the lit garage behind it
	show = { along = -58, deep = 138, turn = -14 },
	-- where characters appear: between the garage and the dealership
	home = { along = -150, deep = 150 },
	exit = { along = 300, deep = 23 }, -- the pose that stands for "out of the lot"
	-- Patrol cars standing on the lot: { along, deep, turn in degrees }
	parked = {
		{ 290, 214, 90 },
		{ 290, 228, 90 },
		{ 290, 256, 90 },
		{ 290, 284, 90 },
		{ 268, 306, 180 },
		{ 240, 306, 180 },
	} :: { { number } },

	-- Glowing areas: stop in one to open a page of the menu (`menu`) or to
	-- start a mode (`mode`, `variant`).
	zones = {
		tag = "ModeZone",
		size = Vector3.new(26, 5, 34),
		deep = 115,
		list = {
			{
				along = -249, -- in front of the dealership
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
			{ -200, 52 },
			{ -66, 52 },
			{ 66, 52 },
			{ 200, 52 },
			{ -150, 188 },
			{ 150, 188 },
			{ 300, 188 },
		},
	},
	-- Invisible sheets shining straight down: the even sodium light of the lot.
	wash = {
		height = 46,
		size = Vector3.new(92, 0.2, 82),
		along = { -235, -141, -47, 47, 141, 235 },
		deep = { 42, 125 },
	},

	-- Garage: ribbed front with three open bays. The middle one is the working
	-- outfitting bay (WorldConfig.Hub.bay is its room).
	garage = {
		deep = 198, -- the front
		width = 250,
		height = 36,
		sideDepth = 90,
		side = { along = 95, opening = 40, high = 22, names = { "PAINT & LIVERY", "SERVICE" } },
		band = 24, -- the ribbed band with the name starts here
		text = "MERIDIAN HIGHWAY PATROL  ·  MOTOR POOL",
		wall = Color3.fromRGB(62, 65, 72),
		inside = Color3.fromRGB(74, 77, 84),
		dark = Color3.fromRGB(30, 32, 36),
		roof = Color3.fromRGB(20, 21, 24),
		floor = Color3.fromRGB(84, 86, 92),
		light = { color = Color3.fromRGB(240, 244, 255), brightness = 1.6, range = 50, angle = 140 },
	},
	-- The dealership: a glass showroom on the upstream side, facing the lot.
	showroom = {
		front = -270,
		from = 40,
		modules = 6,
		depth = 58,
		height = 16,
		text = "MHP FLEET",
		wall = Color3.fromRGB(34, 36, 40),
		floor = Color3.fromRGB(150, 150, 147),
		light = { color = Color3.fromRGB(240, 246, 255), brightness = 1.2, range = 30, angle = 150 },
	},
}

return YardConfig
