--!strict
--[[
	GarageStats — what the garage says about a car (pure):

		GarageStats.brand(def)              maker and model from the catalog name
		GarageStats.statLine(def, key, unit) bar fraction, figure, raw number
		GarageStats.deltaText(delta)        "+3" / "-1,500" / ""
		GarageStats.kind(def)               "SEDAN", "SUV", ... for the type filter
		GarageStats.tierNames()             upper-case names, one per tier in use
		GarageStats.brands() / .kinds()     filter lists of the whole catalog

	Five stats in reading order (STATS): POWER, ACCELERATION, TOP SPEED,
	WEIGHT, HANDLING. Bars compare with the best car in the catalog.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local Format = require(script.Parent.Format)

local GarageStats = {}

local FALLBACK_TIERS = { "Cadet", "Patrol", "Highway", "Interceptor", "Elite", "Exotic", "Legend" }

-- Five stats, in reading order. `higher` = a bigger number is better (deltas
-- turn green); weight and the 0-60 time are better lower.
GarageStats.STATS = {
	{ key = "power", label = "POWER", higher = true },
	{ key = "accel", label = "ACCELERATION", higher = false },
	{ key = "speed", label = "TOP SPEED", higher = true },
	{ key = "weight", label = "WEIGHT", higher = false },
	{ key = "handling", label = "HANDLING", higher = true },
}

-- Maker and model from a catalog name ("Halberd Sentinel" -> "HALBERD", "SENTINEL").
function GarageStats.brand(def: VehicleCatalog.VehicleDef): (string, string)
	local first, rest = string.match(def.name, "^(%S+)%s+(.+)$")
	if first and rest then
		return string.upper(first), string.upper(rest)
	end
	return "MHP", string.upper(def.name)
end

-- First match wins: the last word of a class is not always the body.
local KINDS = {
	{ "suv", "SUV" },
	{ "pickup", "PICKUP" },
	{ "truck", "PICKUP" },
	{ "wagon", "WAGON" },
	{ "hypercar", "HYPERCAR" },
	{ "supercar", "SUPERCAR" },
	{ "flagship", "SUPERCAR" },
	{ "sedan", "SEDAN" },
	{ "coupe", "COUPE" },
}

-- Body type for the ALL TYPES filter, read from the class line. Pure.
function GarageStats.kind(def: VehicleCatalog.VehicleDef): string
	local class = string.lower(def.class)
	for _, entry in KINDS do
		if string.find(class, entry[1], 1, true) then
			return entry[2]
		end
	end
	return "SPORTS"
end

-- Names of the tiers the catalog uses, tier 1 first, in capitals.
function GarageStats.tierNames(): { string }
	local count = 1
	for _, def in VehicleCatalog.all() do
		count = math.max(count, def.tier)
	end
	local named = (VehicleCatalog :: any).TIER_NAMES or FALLBACK_TIERS
	local names: { string } = {}
	for tier = 1, count do
		names[tier] = string.upper(named[tier] or ("Tier " .. tier))
	end
	return names
end

local function distinct(read: (def: VehicleCatalog.VehicleDef) -> string): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, def in VehicleCatalog.all() do
		local value = read(def)
		if not seen[value] then
			seen[value] = true
			table.insert(list, value)
		end
	end
	table.sort(list)
	return list
end

-- Every maker in the catalog, A to Z.
function GarageStats.brands(): { string }
	return distinct(function(def: VehicleCatalog.VehicleDef): string
		return (GarageStats.brand(def))
	end)
end

-- Every body type in the catalog, A to Z.
function GarageStats.kinds(): { string }
	return distinct(GarageStats.kind)
end

local function massOf(def: VehicleCatalog.VehicleDef): number
	local chassis = def.chassis :: any
	return if chassis and chassis.mass and type(chassis.mass.kg) == "number" then chassis.mass.kg else 0
end

local maxima: { power: number, kg: number }? = nil
local function catalogMaxima(): { power: number, kg: number }
	local cached = maxima
	if cached then
		return cached
	end
	local power, kg = 1, 1
	for _, def in VehicleCatalog.all() do
		power = math.max(power, def.power)
		kg = math.max(kg, massOf(def))
	end
	local made = { power = power, kg = kg }
	maxima = made
	return made
end

export type StatLine = { fraction: number, text: string, raw: number }

-- One stat of a car: bar fraction (0..1, against the catalog's best), the
-- figure shown, and the same figure as a number, for the delta. Pure.
function GarageStats.statLine(def: VehicleCatalog.VehicleDef, key: string, unit: Format.SpeedUnit): StatLine
	local display = def.display
	if key == "power" then
		return {
			fraction = def.power / catalogMaxima().power,
			text = string.format("%d HP", def.power),
			raw = def.power,
		}
	elseif key == "accel" then
		return {
			fraction = display.accel / 10,
			text = string.format("%.1f S", def.zeroToSixty),
			raw = math.floor(def.zeroToSixty * 10 + 0.5) / 10,
		}
	elseif key == "speed" then
		return {
			fraction = display.speed / 10,
			text = Format.speed(def.topSpeed, unit) .. " " .. Format.unitLabel(unit),
			raw = Format.speedValue(def.topSpeed, unit),
		}
	elseif key == "weight" then
		local kg = massOf(def)
		return { fraction = kg / catalogMaxima().kg, text = Format.thousands(kg) .. " KG", raw = kg }
	end
	return {
		fraction = display.handling / 10,
		text = string.format("%d/10", display.handling),
		raw = display.handling,
	}
end

-- "+43" / "-3.2" / "" for a delta. Pure.
function GarageStats.deltaText(delta: number): string
	local tenths = math.floor(math.abs(delta) * 10 + 0.5)
	if tenths == 0 then
		return ""
	end
	local size = if tenths % 10 == 0 then Format.thousands(tenths / 10) else string.format("%.1f", tenths / 10)
	return (if delta > 0 then "+" else "-") .. size
end

return GarageStats
