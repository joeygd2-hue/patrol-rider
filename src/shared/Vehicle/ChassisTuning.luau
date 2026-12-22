--!strict
--[[
	ChassisTuning — the performance parts fitted to a vehicle model, as
	physics sees them (contract C2). Used by the driver's client for the
	simulation and by the server for the speed it accepts.

	The parts are the integer attributes `Tune_<category>` the server writes;
	Config/Tuning turns them into Effects. That module belongs to the garage;
	without it every car is stock.
]]

local Shared = script.Parent.Parent
local ChassisSpec = require(script.Parent.ChassisSpec)
local ChassisTypes = require(script.Parent.ChassisTypes)

type ChassisSpec = ChassisTypes.ChassisSpec

local ChassisTuning = {}

local PREFIX = "Tune_"

-- True for the attributes that change the chassis ("Tune_engine", ...).
function ChassisTuning.isAttribute(name: string): boolean
	return string.sub(name, 1, #PREFIX) == PREFIX
end

-- What the parts on `model` do, nil for a stock car.
function ChassisTuning.effects(model: Instance): ChassisSpec.Effects?
	local config = Shared.Config:FindFirstChild("Tuning")
	if not config or not config:IsA("ModuleScript") then
		return nil
	end
	local tuning = (require :: any)(config)
	local stages = tuning.read(model)
	return if next(stages) ~= nil then tuning.resolve(stages) else nil
end

-- `spec` with the parts on `model` fitted; `spec` itself for a stock car.
function ChassisTuning.apply(spec: ChassisSpec, model: Instance): ChassisSpec
	local effects = ChassisTuning.effects(model)
	return if effects then ChassisSpec.applyTuning(spec, effects) else spec
end

-- Governed top speed (studs/s) of the car as fitted.
function ChassisTuning.topSpeed(spec: ChassisSpec, model: Instance): number
	local effects = ChassisTuning.effects(model)
	return if effects then ChassisSpec.tunedTopSpeed(spec.limits.topSpeed, effects) else spec.limits.topSpeed
end

return ChassisTuning
