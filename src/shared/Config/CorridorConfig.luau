--!strict
--[[
	CorridorConfig — the city that crowds the Beltway (World/Build/Corridor,
	World/Dressing/CorridorKit): rows of lit towers, old apartment blocks,
	offices and car parks along both sides, and raised roads on pillars beside
	and over the carriageways (owner recording 2: t092, t104, t113, t125).
	Client-built scenery; nothing here is replicated.

	Distances in studs. `s` runs clockwise along the loop centre line from the
	west end of the north straight; `o` is the offset from the centre line,
	positive toward the city (paved edges at +-80, +-94 beside extra lanes).
	Tuning by eye:
	  * road feels boxed in / claustrophobic -> raise `setback`
	  * road still feels empty               -> lower `gap`, raise a zone's weights
	  * phones slow beside the towers        -> lower DressingConfig.lowRadius.skyline
]]

export type Zone = {
	from: number,
	to: number,
	name: string,
	front: { [string]: number }, -- first row: weight per building kind ("none" = leave the lot open)
	back: { [string]: number }, -- second row
}

export type DeckPoint = { s: number, o: number, h: number } -- h = deck top above the ground
export type DeckDef = { name: string, points: { DeckPoint } }

export type Kind = {
	width: { number }, -- along the road
	depth: { number },
	floors: { number },
}

local CorridorConfig = {}

CorridorConfig.edge = 96 -- offset every lot starts from (clear of the widest road section)
CorridorConfig.setback = { 32, 58 } -- verge between `edge` and the first row
CorridorConfig.gap = { 14, 46 } -- between neighbours in a row
CorridorConfig.backGap = 46 -- between the first and the second row
CorridorConfig.backSpacing = { 30, 110 } -- between neighbours in the second row
CorridorConfig.backDepthFrom = 250 -- second row starts this far from the centre line

-- First- and second-row kinds. Floors are WorldConfig.Buildings.floor high.
local kinds: { [string]: Kind } = {
	tower = { width = { 62, 92 }, depth = { 54, 72 }, floors = { 17, 34 } },
	step = { width = { 74, 104 }, depth = { 60, 76 }, floors = { 22, 36 } },
	office = { width = { 90, 150 }, depth = { 50, 70 }, floors = { 7, 13 } },
	flats = { width = { 110, 190 }, depth = { 44, 56 }, floors = { 4, 7 } },
	carpark = { width = { 110, 150 }, depth = { 64, 76 }, floors = { 4, 5 } },
	back = { width = { 70, 110 }, depth = { 60, 80 }, floors = { 24, 42 } },
	backLow = { width = { 90, 160 }, depth = { 50, 70 }, floors = { 8, 14 } },
}
CorridorConfig.kinds = kinds

local TOWERS = { tower = 5, step = 3, office = 2, none = 0.4 }
local STACK = { flats = 5, office = 1, carpark = 1, none = 0.6 }
local MIXED = { office = 4, flats = 3, tower = 1.5, carpark = 1, none = 1 }
local SPARSE = { flats = 2, office = 1, none = 3 }
local BACK_TALL = { back = 4, backLow = 1, none = 1 }
local BACK_LOW = { backLow = 3, back = 1, none = 2 }
local BACK_NONE = { backLow = 1, none = 4 }

local zones: { Zone } = {
	{ from = 0, to = 430, name = "bridge approach", front = MIXED, back = BACK_TALL },
	{ from = 1980, to = 4500, name = "north towers", front = TOWERS, back = BACK_TALL },
	{ from = 4500, to = 6600, name = "north stack", front = STACK, back = BACK_TALL },
	{ from = 6600, to = 9500, name = "north-east towers", front = TOWERS, back = BACK_LOW },
	{ from = 10900, to = 13100, name = "east hills", front = SPARSE, back = BACK_NONE },
	{ from = 13100, to = 17900, name = "eastgate", front = MIXED, back = BACK_TALL },
	{ from = 19600, to = 22260, name = "south-east towers", front = TOWERS, back = BACK_TALL },
	{ from = 22260, to = 25660, name = "south stack", front = STACK, back = BACK_LOW },
	{ from = 25660, to = 27660, name = "harbour front", front = TOWERS, back = BACK_TALL },
	{ from = 29000, to = 32600, name = "south-west blocks", front = STACK, back = BACK_NONE },
	{ from = 32600, to = 37900, name = "west side", front = MIXED, back = BACK_LOW },
	{ from = 37900, to = 41230, name = "rest area woods", front = SPARSE, back = BACK_NONE },
}
CorridorConfig.zones = zones

-- Raised roads on pillars. `run` = |o| of the stretch that follows the road:
-- the deck covers |o| 80..114, its near edge exactly over the paved edge.
local function follow(name: string, side: number, a: number, b: number, h: number): DeckDef
	return {
		name = name,
		points = {
			{ s = a - 620, o = side * 420, h = h },
			{ s = a, o = side * 97, h = h },
			{ s = b, o = side * 97, h = h },
			{ s = b + 620, o = side * 420, h = h },
		},
	}
end
-- Follows one side, crosses over both carriageways and leaves on the other.
local function cross(name: string, side: number, a: number, b: number, c: number, d: number, h: number): DeckDef
	return {
		name = name,
		points = {
			{ s = a - 620, o = side * 420, h = h },
			{ s = a, o = side * 97, h = h },
			{ s = b, o = side * 97, h = h },
			{ s = c, o = -side * 97, h = h + 12 },
			{ s = d, o = -side * 97, h = h + 12 },
			{ s = d + 620, o = -side * 420, h = h + 12 },
		},
	}
end
-- (the crossing ones ride 3 studs higher: their crossbeams pass over the median lamps)
local decks: { DeckDef } = {
	cross("North Viaduct", 1, 4725, 5475, 6225, 6325, 47),
	follow("Shore Viaduct", -1, 4600, 5250, 44),
	cross("South Viaduct", -1, 22727, 23527, 24277, 24727, 47),
	follow("Southport Viaduct", 1, 22677, 23327, 44),
	cross("West Viaduct", 1, 32560, 33160, 33860, 34160, 47),
}
CorridorConfig.decks = decks

CorridorConfig.Deck = {
	width = 34,
	thick = 5.4, -- slab with its parapets, seen from below and the side
	girderWidth = 19,
	girder = 5,
	segment = 100, -- longest straight piece; bends use `bendSegment`
	bendSegment = 50,
	bentEvery = 110, -- pillar spacing
	column = Vector3.new(8, 0, 9), -- across x along
	columnAt = 106, -- |o| of the columns beside the road
	reach = 30, -- a single column carries the deck when it stands within this of its centre
	lampEvery = 220,
	lampHeight = 22,
}

-- The block across each T junction where an exit road ends outside the loop.
CorridorConfig.RoadEnds = {
	kinds = { "office", "flats", "tower", "flats", "office" }, -- side by side, the third in line with the road
	spacing = 172, -- between their centres
	setback = 34, -- from the edge of the asphalt
	wall = Vector3.new(1.6, 3.4, 0), -- concrete barrier: thickness, height
	board = Vector3.new(16, 7, 0.4), -- yellow two-way arrow board on it
}

-- Colours
CorridorConfig.TowerWalls = {
	Color3.fromRGB(58, 60, 66),
	Color3.fromRGB(72, 72, 74),
	Color3.fromRGB(48, 54, 62),
	Color3.fromRGB(92, 90, 86),
}
CorridorConfig.FlatsWalls = {
	Color3.fromRGB(150, 143, 128),
	Color3.fromRGB(134, 126, 114),
	Color3.fromRGB(126, 104, 88),
	Color3.fromRGB(158, 152, 142),
}

return CorridorConfig
