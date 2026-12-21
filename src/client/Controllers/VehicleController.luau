--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)

local VehicleController = {
	Priority = 30,
	Entered = Signal.new() :: Signal.Signal<Model, string>,
	Exited = Signal.new() :: Signal.Signal<>,
	-- (relative speed in studs/s, world position)
	Impact = Signal.new() :: Signal.Signal<number, Vector3>,
}

-- Live state of the locally driven vehicle; nil when not driving.
function VehicleController.getState(): Types.DriveState?
	return nil
end

function VehicleController.getModel(): Model?
	return nil
end

-- Focus boost (pursuit); the chassis applies a short power increase while true.
function VehicleController.setBoost(_active: boolean) end

return VehicleController
