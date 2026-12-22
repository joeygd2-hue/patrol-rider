--!strict
--[[
	CivilianVehicles — traffic body types and the civilian colour palette
	(data only; Vehicle/CivilianBuilder builds from it).

	Bodies with a mesh pack (Shared/CarMeshes/civ_<id>, made by
	assets/blender/carkit/civ.py from the finished police cars) have the size
	of that car: sedan = Taurus shape, suv = Explorer, coupe = M4, midsize =
	Impala, classic = Crown Victoria, charger = Charger, fullsize = Tahoe,
	muscle = Mustang. big.py makes the large ones from outlines and published
	sizes: van = low Transit shape, boxtruck = cab-over with an 18-foot box,
	bus = 40-foot city bus, semi = day cab with a 40-foot reefer. The
	part-built body stands in for all of them far away.

	Dimensions in studs (1 stud = 0.28 m). `class` is the word dispatch says
	and Config/Incidents matches ("sedan", "suv", "pickup", ...). Colour
	weights follow a realistic traffic mix (graphics library note 17:
	mostly white, black, grey and silver).
]]

export type BodyType = {
	id: string,
	class: string, -- dispatch / incident class word (lower case)
	kind: string, -- builder recipe: "car" | "pickup" | "van" | "truck" | "bus" | "semi"
	length: number,
	width: number,
	height: number,
	wheelbase: number,
	wheelRadius: number,
	rideHeight: number,
	belt: number, -- window line, fraction of height
	hood: number, -- nose to windscreen base, fraction of length (cars)
	deck: number, -- tail to rear glass base, fraction of length (cars)
	weight: number, -- relative spawn frequency
}

export type CivColor = { name: string, color: Color3, weight: number }

local CivilianVehicles = {}

CivilianVehicles.bodies = {
	{
		id = "sedan",
		class = "sedan",
		kind = "car",
		length = 18.4,
		width = 7.0,
		height = 5.5,
		wheelbase = 10.24,
		wheelRadius = 1.3,
		rideHeight = 0.8,
		belt = 0.66,
		hood = 0.3,
		deck = 0.14,
		weight = 14,
	},
	{
		id = "compact",
		class = "compact",
		kind = "car",
		length = 14.8,
		width = 6.1,
		height = 5.0,
		wheelbase = 9.0,
		wheelRadius = 1.0,
		rideHeight = 0.68,
		belt = 0.57,
		hood = 0.25,
		deck = 0.16,
		weight = 6,
	},
	{
		id = "hatchback",
		class = "hatchback",
		kind = "car",
		length = 14.5,
		width = 6.2,
		height = 5.3,
		wheelbase = 9.1,
		wheelRadius = 1.05,
		rideHeight = 0.7,
		belt = 0.56,
		hood = 0.22,
		deck = 0.05,
		weight = 5,
	},
	{
		id = "suv",
		class = "suv",
		kind = "car",
		length = 18.1,
		width = 7.25,
		height = 6.23,
		wheelbase = 10.8,
		wheelRadius = 1.35,
		rideHeight = 0.93,
		belt = 0.66,
		hood = 0.26,
		deck = 0.04,
		weight = 16,
	},
	{
		id = "pickup",
		class = "pickup",
		kind = "pickup",
		length = 19.5,
		width = 7.0,
		height = 6.5,
		wheelbase = 12.2,
		wheelRadius = 1.35,
		rideHeight = 1.05,
		belt = 0.6,
		hood = 0.26,
		deck = 0.36,
		weight = 8,
	},
	{
		id = "van",
		class = "van",
		kind = "van",
		length = 20.1,
		width = 7.36,
		height = 7.6,
		wheelbase = 11.79,
		wheelRadius = 1.27,
		rideHeight = 0.85,
		belt = 0.5,
		hood = 0.12,
		deck = 0.0,
		weight = 6,
	},
	{
		id = "coupe",
		class = "sports car",
		kind = "car",
		length = 17.2,
		width = 6.86,
		height = 4.95,
		wheelbase = 10.2,
		wheelRadius = 1.21,
		rideHeight = 0.57,
		belt = 0.66,
		hood = 0.31,
		deck = 0.1,
		weight = 5,
	},
	{
		id = "boxtruck",
		class = "box truck",
		kind = "truck",
		length = 26.0,
		width = 8.8,
		height = 12.0,
		wheelbase = 15.98,
		wheelRadius = 1.45,
		rideHeight = 1.3,
		belt = 0.42,
		hood = 0.0,
		deck = 0.0,
		weight = 4,
	},
	{
		id = "bus",
		class = "bus",
		kind = "bus",
		length = 44.9,
		width = 9.25,
		height = 11.8,
		wheelbase = 25.68,
		wheelRadius = 1.75,
		rideHeight = 1.1,
		belt = 0.42,
		hood = 0.0,
		deck = 0.0,
		weight = 1.5,
	},
	{
		id = "semi",
		class = "semi truck",
		kind = "semi",
		length = 59.3,
		width = 9.25,
		height = 14.7,
		wheelbase = 48.75,
		wheelRadius = 1.82,
		rideHeight = 1.3,
		belt = 0.5,
		hood = 0.1,
		deck = 0.0,
		weight = 2,
	},
	{
		id = "midsize",
		class = "sedan",
		kind = "car",
		length = 18.3,
		width = 6.75,
		height = 5.29,
		wheelbase = 10.03,
		wheelRadius = 1.21,
		rideHeight = 0.73,
		belt = 0.66,
		hood = 0.26,
		deck = 0.16,
		weight = 11,
	},
	{
		id = "classic",
		class = "sedan",
		kind = "car",
		length = 19.3,
		width = 7.0,
		height = 5.29,
		wheelbase = 10.4,
		wheelRadius = 1.23,
		rideHeight = 0.9,
		belt = 0.65,
		hood = 0.3,
		deck = 0.2,
		weight = 5,
	},
	{
		id = "charger",
		class = "sedan",
		kind = "car",
		length = 18.3,
		width = 7.0,
		height = 5.36,
		wheelbase = 10.9,
		wheelRadius = 1.3,
		rideHeight = 0.85,
		belt = 0.67,
		hood = 0.28,
		deck = 0.13,
		weight = 8,
	},
	{
		id = "fullsize",
		class = "suv",
		kind = "car",
		length = 19.1,
		width = 7.4,
		height = 6.72,
		wheelbase = 10.97,
		wheelRadius = 1.45,
		rideHeight = 1.07,
		belt = 0.67,
		hood = 0.25,
		deck = 0.03,
		weight = 10,
	},
	{
		id = "muscle",
		class = "muscle car",
		kind = "car",
		length = 17.1,
		width = 6.85,
		height = 4.99,
		wheelbase = 9.71,
		wheelRadius = 1.23,
		rideHeight = 0.6,
		belt = 0.67,
		hood = 0.32,
		deck = 0.14,
		weight = 5,
	},
} :: { BodyType }

CivilianVehicles.colors = {
	{ name = "white", color = Color3.fromRGB(232, 233, 235), weight = 25 },
	{ name = "black", color = Color3.fromRGB(24, 25, 28), weight = 20 },
	{ name = "grey", color = Color3.fromRGB(104, 108, 114), weight = 18 },
	{ name = "silver", color = Color3.fromRGB(176, 180, 186), weight = 15 },
	{ name = "blue", color = Color3.fromRGB(34, 62, 124), weight = 10 },
	{ name = "red", color = Color3.fromRGB(150, 26, 30), weight = 8 },
	{ name = "beige", color = Color3.fromRGB(196, 180, 150), weight = 1 },
	{ name = "green", color = Color3.fromRGB(34, 80, 52), weight = 1 },
	{ name = "maroon", color = Color3.fromRGB(96, 22, 34), weight = 0.8 },
	{ name = "brown", color = Color3.fromRGB(92, 64, 44), weight = 0.6 },
	{ name = "yellow", color = Color3.fromRGB(222, 180, 36), weight = 0.3 },
	{ name = "orange", color = Color3.fromRGB(210, 104, 30), weight = 0.3 },
} :: { CivColor }

local function weighted(list: { any }, roll: number): number
	local total = 0
	for _, entry in list do
		total += entry.weight
	end
	local target = math.clamp(roll, 0, 0.999999) * total
	for index, entry in list do
		target -= entry.weight
		if target < 0 then
			return index
		end
	end
	return #list
end

-- Colour index for a uniform roll in [0, 1) following the traffic mix. Pure.
function CivilianVehicles.pickColor(roll: number): number
	return weighted(CivilianVehicles.colors, roll)
end

-- Body index for a uniform roll in [0, 1) following the spawn weights. Pure.
function CivilianVehicles.pickBody(roll: number): number
	return weighted(CivilianVehicles.bodies, roll)
end

-- Body index by id ("sedan"), nil when unknown.
function CivilianVehicles.indexOf(id: string): number?
	for index, body in CivilianVehicles.bodies do
		if body.id == id then
			return index
		end
	end
	return nil
end

return CivilianVehicles
