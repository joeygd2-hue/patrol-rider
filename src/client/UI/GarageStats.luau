--!strict
--[[
	GarageStats — what the garage says about a car (pure):

		GarageStats.brand(def)              maker and model from the catalog name
		GarageStats.statLine(def, key, unit) bar fraction, figure, raw number
		GarageStats.deltaText(delta)        "+3" / "-1,500" / ""

	Five stats in reading order (STATS): POWER, ACCELERATION, TOP SPEED,
	WEIGHT, HANDLING. Bars compare with the best car in the catalog.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local Format = require(script.Parent.Format)

local GarageStats = {}

-- Five stats, in reading order. `higher` = a bigger number is better (deltas
-- turn green); weight is better lower.
GarageStats.STATS = {
	{ key = "power", label = "POWER", higher = true },
	{ key = "accel", label = "ACCELERATION", higher = true },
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
-- figure shown, and the raw number deltas compare. Pure.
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
			raw = display.accel,
		}
	elseif key == "speed" then
		return {
			fraction = display.speed / 10,
			text = Format.speed(def.topSpeed, unit) .. " " .. Format.unitLabel(unit),
			raw = display.speed,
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

-- "+3" / "-1" / "" for a delta. Pure.
function GarageStats.deltaText(delta: number): string
	if delta > 0 then
		return "+" .. Format.thousands(delta)
	elseif delta < 0 then
		return "-" .. Format.thousands(-delta)
	end
	return ""
end

return GarageStats
