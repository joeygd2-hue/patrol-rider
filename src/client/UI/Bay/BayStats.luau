--!strict
--[[
	BayStats — the four figures of the PERFORMANCE panel for a car with parts
	fitted. Pure estimates for the screen; the driving model has its own say.

	  speed   flat-road estimate: drag grows with v², so top speed goes with
	          the cube root of power; a small part of the weight is rolling drag
	  power   horsepower at the engine
	  weight  kerb weight, lbs or kg by the speed-unit setting
	  brakes  0-100 rating of the stopping force the tyres can use
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tuning = require(Shared.Config.Tuning)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Format = require(script.Parent.Parent.Format)

export type Figure = {
	key: string,
	label: string,
	text: string,
	value: number, -- raw, for comparing
	fraction: number, -- 0..1 of the bar
	better: number, -- +1 more is better, -1 less is better
}

local BayStats = {}

BayStats.KEYS = { "speed", "power", "weight", "brakes" }
BayStats.NOTE = "Speed: flat-road estimate  ·  Brakes: 0–100 rating"

-- Full bars: figures of the fastest, strongest, heaviest built cars.
BayStats.FULL_MPH = 300
BayStats.FULL_HP = 1600
BayStats.FULL_KG = 2400
BayStats.FULL_BRAKE = 1.2 -- brake force x tyre grip multipliers, in g

local LB = 2.20462

-- Figures of `def` with `stages` fitted, by key.
function BayStats.figures(
	def: VehicleCatalog.VehicleDef,
	stages: Tuning.Stages?,
	unit: Format.SpeedUnit
): { [string]: Figure }
	local effects = Tuning.resolve(stages)
	local kg = def.chassis.mass.kg
	local mass = kg + effects.mass
	local hp = def.power * effects.power
	local mph = def.topSpeed * 0.28 * 2.2369362921 * effects.power ^ (1 / 3) * (kg / mass) ^ 0.05
	local brake = def.chassis.brakes.force * effects.brake * math.sqrt(effects.grip)
	local shown = if unit == "kph" then mph * 1.609344 else mph
	return {
		speed = {
			key = "speed",
			label = "Speed",
			text = string.format("~%d %s", math.floor(shown + 0.5), if unit == "kph" then "KPH" else "MPH"),
			value = mph,
			fraction = math.clamp(mph / BayStats.FULL_MPH, 0, 1),
			better = 1,
		},
		power = {
			key = "power",
			label = "Power",
			text = Format.thousands(math.floor(hp + 0.5)) .. " HP",
			value = hp,
			fraction = math.clamp(hp / BayStats.FULL_HP, 0, 1),
			better = 1,
		},
		weight = {
			key = "weight",
			label = "Weight",
			text = if unit == "kph"
				then Format.thousands(math.floor(mass + 0.5)) .. " kg"
				else Format.thousands(math.floor(mass * LB + 0.5)) .. " lbs",
			value = mass,
			fraction = math.clamp(mass / BayStats.FULL_KG, 0, 1),
			better = -1,
		},
		brakes = {
			key = "brakes",
			label = "Brakes",
			text = string.format("%d%%", math.floor(math.min(brake / BayStats.FULL_BRAKE, 1) * 100 + 0.5)),
			value = brake,
			fraction = math.clamp(brake / BayStats.FULL_BRAKE, 0, 1),
			better = 1,
		},
	}
end

-- -1 worse, 0 the same, +1 better: `after` against `before`.
function BayStats.verdict(before: Figure, after: Figure): number
	local delta = (after.value - before.value) * before.better
	return if math.abs(delta) < 1e-6 then 0 elseif delta > 0 then 1 else -1
end

return BayStats
