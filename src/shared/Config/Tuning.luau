--!strict
--[[
	Tuning — performance parts (round 3 contract C2). Eight categories, five
	stages each: 0 stock, 1 street, 2 sport, 3 track, 4 pursuit spec.

		Tuning.resolve(stages) -> Effects     -- pure: what the fitted parts do
		Tuning.price(category, stage, tier)   -- credits, rises with the car's tier
		Tuning.read(model) / Tuning.write(model, stages)
		                                      -- integer attributes Tune_<category>

	Who reads it: physics takes `Effects` (ChassisSpec.applyTuning), sound
	reads the attributes and uses loudness / rasp / crackle, the garage shows
	prices and estimates. The server writes the attributes.

	Effects (stock values in brackets, Tuning.NEUTRAL):
	  power      multiplier on engine power [1]
	  torque     multiplier on engine torque [1]
	  mass       kilograms ADDED to the car (negative = lighter) [0]
	  grip       multiplier on tyre grip [1]
	  brake      multiplier on brake force [1]
	  shiftTime  multiplier on the gear-change time (smaller = quicker) [1]
	  boostLag   seconds the added turbo torque needs to build up [0]
	  loudness   decibels added to the exhaust and engine [0]
	  rasp       0..1, metallic edge of the exhaust note [0]
	  crackle    0..1, pops on lift-off and on shifts [0]

	Stages of one car stack: multipliers multiply, mass / lag / loudness add,
	rasp and crackle combine towards 1. Every part is bought with credits;
	nothing here reads a game pass or a Robux product.
]]

local Units = require(script.Parent.Parent.Core.Units)

export type Stages = { [string]: number } -- category id -> 0..4 (absent = 0)

export type Effects = {
	power: number,
	torque: number,
	mass: number,
	grip: number,
	brake: number,
	shiftTime: number,
	boostLag: number,
	loudness: number,
	rasp: number,
	crackle: number,
}

export type StageDef = {
	name: string, -- the part, e.g. "Forged internals"
	effects: { [string]: number }, -- partial Effects
}

export type CategoryDef = {
	id: string,
	name: string, -- panel title, upper case
	blurb: string,
	weight: number, -- price weight of the category
	stages: { StageDef }, -- 1..4
}

local Tuning = {}

Tuning.MAX_STAGE = 4
Tuning.STAGE_NAMES = { [0] = "STOCK", "STAGE 1", "STAGE 2", "STAGE 3", "STAGE 4" } :: { [number]: string }
Tuning.ATTRIBUTE_PREFIX = "Tune_"

-- Stage 4 is also earned: free once this car has driven so many miles
-- (its own odometer). Nobody buys stage 4 any more -> raise the miles.
Tuning.EARN_MILES = {
	tires = 40,
	brakes = 60,
	suspension = 80,
	transmission = 110,
	exhaust = 140,
	weight = 180,
	engine = 230,
	turbo = 280,
} :: { [string]: number }

-- Price of a stage in a weight-1 category on a tier-1 car (credits), and the
-- factor per vehicle tier. Income: docs/reports/economy.md. Parts feel free
-- -> raise STAGE_PRICE; a new car is always the better buy -> lower it.
Tuning.STAGE_PRICE = { 500, 1_200, 2_600, 5_200 }
Tuning.TIER_FACTOR = { 1, 1.6, 2.8, 5, 8.5, 13, 20 }

Tuning.NEUTRAL = {
	power = 1,
	torque = 1,
	mass = 0,
	grip = 1,
	brake = 1,
	shiftTime = 1,
	boostLag = 0,
	loudness = 0,
	rasp = 0,
	crackle = 0,
} :: Effects

-- How two values of one effect combine.
local COMBINE: { [string]: "multiply" | "add" | "blend" } = {
	power = "multiply",
	torque = "multiply",
	mass = "add",
	grip = "multiply",
	brake = "multiply",
	shiftTime = "multiply",
	boostLag = "add",
	loudness = "add",
	rasp = "blend",
	crackle = "blend",
}

-- Reading order of the PERFORMANCE page.
Tuning.categories = {
	{
		id = "engine",
		name = "ENGINE",
		blurb = "More power everywhere in the rev range.",
		weight = 1.4,
		stages = {
			{ name = "ECU remap", effects = { power = 1.06, torque = 1.05, loudness = 0.5, crackle = 0.05 } },
			{
				name = "Cams and intake",
				effects = { power = 1.13, torque = 1.10, loudness = 1, rasp = 0.05, crackle = 0.08 },
			},
			{
				name = "Forged internals",
				effects = { power = 1.21, torque = 1.17, loudness = 1.5, rasp = 0.1, crackle = 0.12 },
			},
			{
				name = "Pursuit-spec build",
				effects = { power = 1.30, torque = 1.25, loudness = 2, rasp = 0.15, crackle = 0.15 },
			},
		},
	},
	{
		id = "turbo",
		name = "TURBO",
		blurb = "A big torque hit once the boost is in.",
		weight = 1.5,
		stages = {
			{ name = "High-flow kit", effects = { power = 1.06, torque = 1.09, mass = 6, boostLag = 0.12 } },
			{
				name = "Hybrid turbo",
				effects = { power = 1.13, torque = 1.18, mass = 10, boostLag = 0.2, loudness = 0.5 },
			},
			{
				name = "Twin-scroll kit",
				effects = { power = 1.22, torque = 1.28, mass = 14, boostLag = 0.26, loudness = 1 },
			},
			{
				name = "Ball-bearing twins",
				effects = { power = 1.32, torque = 1.40, mass = 16, boostLag = 0.22, loudness = 1.5 },
			},
		},
	},
	{
		id = "exhaust",
		name = "EXHAUST",
		blurb = "Louder, raspier, pops on lift-off.",
		weight = 0.8,
		stages = {
			{
				name = "Cat-back system",
				effects = { power = 1.01, torque = 1.01, mass = -4, loudness = 2, rasp = 0.2, crackle = 0.1 },
			},
			{
				name = "Sport downpipe",
				effects = { power = 1.03, torque = 1.02, mass = -8, loudness = 4, rasp = 0.4, crackle = 0.35 },
			},
			{
				name = "Equal-length headers",
				effects = { power = 1.05, torque = 1.03, mass = -14, loudness = 6, rasp = 0.65, crackle = 0.6 },
			},
			{
				name = "Titanium straight pipe",
				effects = { power = 1.07, torque = 1.04, mass = -22, loudness = 8, rasp = 0.9, crackle = 0.9 },
			},
		},
	},
	{
		id = "transmission",
		name = "TRANSMISSION",
		blurb = "Shorter gaps between gears.",
		weight = 1,
		stages = {
			{ name = "Shift kit", effects = { shiftTime = 0.86 } },
			{ name = "Sport clutch", effects = { shiftTime = 0.72 } },
			{ name = "Close-ratio internals", effects = { shiftTime = 0.58, mass = -4 } },
			{ name = "Sequential gearbox", effects = { shiftTime = 0.42, mass = -10, loudness = 0.5, crackle = 0.1 } },
		},
	},
	{
		id = "tires",
		name = "TIRES & GRIP",
		blurb = "Corner speed, launch and braking all depend on it.",
		weight = 0.9,
		stages = {
			{ name = "Sport compound", effects = { grip = 1.04 } },
			{ name = "Pursuit compound", effects = { grip = 1.08 } },
			{ name = "Semi-slicks", effects = { grip = 1.12 } },
			{ name = "Wide semi-slicks", effects = { grip = 1.17, mass = 4 } },
		},
	},
	{
		id = "brakes",
		name = "BRAKES",
		blurb = "Shorter stops from high speed.",
		weight = 0.9,
		stages = {
			{ name = "Sport pads", effects = { brake = 1.08 } },
			{ name = "Slotted discs", effects = { brake = 1.17 } },
			{ name = "Six-piston calipers", effects = { brake = 1.27, mass = -4 } },
			{ name = "Carbon ceramics", effects = { brake = 1.38, mass = -18 } },
		},
	},
	{
		id = "weight",
		name = "WEIGHT",
		blurb = "A lighter car does everything better.",
		weight = 1.1,
		stages = {
			{ name = "Light seats", effects = { mass = -35 } },
			{ name = "Lithium battery, light glass", effects = { mass = -75 } },
			{ name = "Aluminium panels", effects = { mass = -120 } },
			{ name = "Carbon panels", effects = { mass = -175 } },
		},
	},
	{
		id = "suspension",
		name = "SUSPENSION",
		blurb = "Less roll, steadier at speed.",
		weight = 0.8,
		stages = {
			{ name = "Lowering springs", effects = { grip = 1.01 } },
			{ name = "Sport dampers", effects = { grip = 1.025 } },
			{ name = "Coilovers", effects = { grip = 1.04, mass = -5 } },
			{ name = "Adaptive coilovers", effects = { grip = 1.055, brake = 1.02, mass = -8 } },
		},
	},
} :: { CategoryDef }

local byId: { [string]: CategoryDef } = {}
for _, category in Tuning.categories do
	byId[category.id] = category
end

-- Category by id, nil when unknown.
function Tuning.get(categoryId: string): CategoryDef?
	return byId[categoryId]
end

-- Attribute name on the vehicle model ("Tune_engine").
function Tuning.attribute(categoryId: string): string
	return Tuning.ATTRIBUTE_PREFIX .. categoryId
end

local function stageOf(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, Tuning.MAX_STAGE)
end

-- Any table -> known categories with whole stages 1..4 (stock is left out).
function Tuning.sanitize(stages: any): Stages
	local clean: Stages = {}
	if type(stages) == "table" then
		for id in byId do
			local stage = stageOf(stages[id])
			if stage > 0 then
				clean[id] = stage
			end
		end
	end
	return clean
end

-- What the fitted stages do together. Pure; accepts anything (unknown
-- categories and bad numbers count as stock) and returns a fresh table.
function Tuning.resolve(stages: Stages?): Effects
	local effects = table.clone(Tuning.NEUTRAL) :: any
	for _, category in Tuning.categories do
		local def = category.stages[if stages then stageOf((stages :: any)[category.id]) else 0]
		if def then
			for key, value in def.effects do
				local mode = COMBINE[key]
				if mode == "multiply" then
					effects[key] *= value
				elseif mode == "add" then
					effects[key] += value
				else
					effects[key] = 1 - (1 - effects[key]) * (1 - value)
				end
			end
		end
	end
	effects.boostLag = math.max(effects.boostLag, 0)
	return effects :: Effects
end

local function round(price: number): number
	local step = if price < 10_000 then 100 elseif price < 100_000 then 500 else 1_000
	return math.floor(price / step + 0.5) * step
end

-- Credits for one stage of a category on a car of `tier`; 0 for stock and
-- for anything unknown. A stage includes the ones below it.
function Tuning.price(categoryId: string, stage: number, tier: number): number
	local category = byId[categoryId]
	local base = Tuning.STAGE_PRICE[stageOf(stage)]
	if not category or not base then
		return 0
	end
	local factors = Tuning.TIER_FACTOR
	return round(base * category.weight * factors[math.clamp(math.floor(tier), 1, #factors)])
end

-- Odometer studs -> miles.
function Tuning.miles(odometer: number): number
	return Units.studsToMeters(odometer) / 1609.344
end

-- True when `stage` of a category is free because the car has the miles
-- (stage 4 only). `odometer` in studs, as saved in the profile.
function Tuning.earned(categoryId: string, stage: number, odometer: number): boolean
	local miles = Tuning.EARN_MILES[categoryId]
	return stage == Tuning.MAX_STAGE and miles ~= nil and Tuning.miles(odometer) >= miles
end

-- Stages fitted to a vehicle model, from its attributes.
function Tuning.read(model: Instance): Stages
	local stages: { [string]: any } = {}
	for id in byId do
		stages[id] = model:GetAttribute(Tuning.attribute(id))
	end
	return Tuning.sanitize(stages)
end

-- Writes every Tune_<category> attribute (0 = stock). Server, and local
-- preview models.
function Tuning.write(model: Instance, stages: Stages?)
	local clean = Tuning.sanitize(stages)
	for id in byId do
		model:SetAttribute(Tuning.attribute(id), clean[id] or 0)
	end
end

return Tuning
