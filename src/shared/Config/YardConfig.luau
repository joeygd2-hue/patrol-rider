--!strict
--[[
	YardConfig — the motor pool yard beside the Beltway: where every player
	starts, the menu films their car and the working garage bay stands. Laid
	out after the owner's recording 2 (44–59 s) and the local session's look
	target (assets/studio/DevYard.server.luau).

	Studs. `along` runs with the traffic from the middle of the yard, `deep`
	from the paved edge of the road into the yard. Built by World/Build/Staging
	and World/Build/Garage (server: floors, walls, lights, everything that
	collides) and World/Dressing/StagingYard (client: the modelled pieces).

	Tuning by eye:
	  * lot too dark / the asphalt glows  -> `wash.brightness` up / down
	  * a white car glows under the masts -> `mast.brightness` down
	  * lines bloom at night              -> darken `line`
	  * frame rate drops in the yard      -> fewer `parkedShare`, wider `wash.spacing`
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
	-- Centre, clockwise distance along the loop: the straight before Exit 1.
	-- Towers on both sides, no ramp until the yard's far end, and nothing but
	-- corridor buildings (which step aside) where it stands.
	s = 2515,
	width = 660,
	depth = 520,

	-- Strip between the road and the yard's front: cars join the traffic here.
	apron = {
		deep = 44,
		-- the road is a lane wider from `wideFrom` on (exit lane of Exit 1)
		wideFrom = -15,
		wide = 12,
		taper = { behind = 70, ahead = 75 },
		ahead = 325, -- where the strip ends before the exit ramp
	},
	gate = { half = 45, deep = 46, text = "MERIDIAN HIGHWAY PATROL  ·  MOTOR POOL", out = "BELTWAY EASTBOUND  >>" },
	wall = { deep = 46, inset = 1.5, size = Vector3.new(1.5, 3.4, 0) }, -- blocks slimmer than the kit's Barrier

	asphalt = Color3.fromRGB(58, 58, 62),
	line = Color3.fromRGB(150, 150, 144),
	concrete = Color3.fromRGB(132, 129, 122),

	-- Parking rows: kerbed islands either side of the middle aisle; `sides` =
	-- which side has stalls (-1 toward the road, 1 toward the garage). The
	-- garage side of the second row stays free so cars can swing out.
	rows = {
		{ deep = 170, sides = { -1, 1 } },
		{ deep = 280, sides = { -1 } },
	},
	row = { from = 40, modules = 8 }, -- 25-stud modules each side of the aisle
	stall = { width = 12.5, middle = 13.6 }, -- car centre from the island's middle
	parkedShare = 0.17,

	-- Start bays: one line on the forecourt, noses to the gate. The first two
	-- have a straight way out; the middle stays free as the way into the garage.
	starts = { count = 16, from = 21, spacing = 14, deep = 345 },
	-- the menu's car: nose to the road, the lit garage behind it
	show = { along = -58, deep = 345, turn = -14 },
	-- where characters appear: beside the covered cars, behind the menu camera
	home = { along = -132, deep = 345 },
	exit = { along = 70, deep = 22 }, -- the pose on the strip that stands for "out of the gate"

	-- Leaderboards on legs, on the kerbed islands either side of the way out:
	-- the first thing a driver sees from the start bays. `turn` in degrees
	-- toward the middle; `board` is a LeaderboardService id.
	boards = {
		tag = "YardBoard",
		size = Vector3.new(29, 16.5, 0.7),
		bottom = 5.6,
		deep = 280,
		list = {
			{ along = -59, turn = 0, board = "highway_combo", title = "TOP COMBOS", unit = "PASSES" },
			{ along = 59, turn = 0, board = "highway", title = "TOP HIGHWAY RUNS", unit = "POINTS" },
			{ along = -104, turn = 9, board = "arrests", title = "MOST ARRESTS", unit = "ARRESTS" },
			{ along = 104, turn = -9, board = "timeattack.beltway_sprint", title = "BELTWAY SPRINT", unit = "TIME" },
		},
	},
	-- Glowing areas: stop in one to start its mode, or to open a page of the
	-- menu (`menu`). By the gate, and in front of the showroom.
	zones = {
		tag = "ModeZone",
		size = Vector3.new(26, 5, 34),
		deep = 102,
		list = {
			{
				along = -62,
				mode = "timeattack",
				variant = "beltway_sprint",
				title = "HIGHWAY RACE",
				color = Color3.fromRGB(255, 196, 0),
			},
			{
				along = 62,
				mode = "challenge",
				variant = "rush_hour",
				title = "PURSUIT CHALLENGE",
				color = Color3.fromRGB(64, 132, 255),
			},
			{
				along = -249,
				deep = 225, -- in front of the showroom, between the parking rows
				menu = "garage",
				title = "MHP FLEET SALES",
				color = Color3.fromRGB(92, 214, 110),
			},
		} :: { ZoneSpot },
	},

	-- Tall thin masts. The light sits at the top; an engine light reaches 120
	-- studs at most, so the even glow comes from the wash sheets.
	mast = {
		height = 60.8,
		at = {
			{ -202.5, 170 },
			{ -77.5, 170 },
			{ 77.5, 170 },
			{ 202.5, 170 },
			{ -202.5, 280 },
			{ -77.5, 280 },
			{ 77.5, 280 },
			{ 202.5, 280 },
			{ -150, 366 },
			{ 150, 372 },
			{ -110, 72 },
			{ 110, 72 },
		},
	},
	-- Invisible sheets shining straight down: the even sodium light of the lot.
	wash = {
		height = 46,
		size = Vector3.new(92, 0.2, 82),
		along = { -235, -141, -47, 47, 141, 235 },
		deep = { 82, 165, 250, 335 },
	},

	-- Garage: ribbed front with three open bays. The middle one is the working
	-- outfitting bay (WorldConfig.Hub.bay is its room).
	garage = {
		deep = 380, -- the front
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
	-- Covered cars on show, beside the garage.
	plinths = { at = { { -172, 338 }, { -208, 338 }, { -244, 338 } }, turn = 24, size = Vector3.new(14, 0.8, 26) },
	-- Glass showroom on the upstream side.
	showroom = {
		front = -270,
		from = 145,
		modules = 6,
		depth = 58,
		height = 16,
		text = "MHP FLEET",
		wall = Color3.fromRGB(34, 36, 40),
		floor = Color3.fromRGB(150, 150, 147),
		light = { color = Color3.fromRGB(240, 246, 255), brightness = 1.2, range = 30, angle = 150 },
	},
	-- Open car park on the downstream side, its decks lit at night.
	carpark = {
		front = 280,
		from = 125,
		modules = 10,
		levels = 4,
		depth = 48,
		facade = 6.5, -- how deep the modelled decks are
		wall = Color3.fromRGB(40, 41, 44),
		roof = Color3.fromRGB(120, 118, 112),
	},
	-- Buildings behind and upstream of the yard, whose lot takes the place of
	-- both corridor rows: without them the sky ends in a black field.
	-- { kind, along, deep of the front }; at least 28 studs between neighbours.
	backdrop = {
		{ "tower", -392, 556 },
		{ "flats", -280, 556 },
		{ "step", -168, 556 },
		{ "tower", -56, 556 },
		{ "office", 56, 556 },
		{ "step", 168, 556 },
		{ "tower", 392, 556 }, -- (between them the car park hides what is low)
		{ "tower", -416, 190 },
		{ "step", -416, 310 },
		{ "flats", -420, 430 },
	} :: { { any } },
}

return YardConfig
