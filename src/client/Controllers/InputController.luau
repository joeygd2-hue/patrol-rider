--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Core.Signal)

export type DriveInput = { throttle: number, brake: number, steer: number, handbrake: boolean }

local InputController = {
	Priority = 20,
	-- (actionId, pressed) — see docs/ARCHITECTURE.md §6.2 for the action ids
	Action = Signal.new() :: Signal.Signal<string, boolean>,
	DeviceChanged = Signal.new() :: Signal.Signal<string>,
}

local drive: DriveInput = { throttle = 0, brake = 0, steer = 0, handbrake = false }

-- Current driving axes: throttle/brake 0..1, steer -1..1 (right positive).
function InputController.getDrive(): DriveInput
	return drive
end

-- Called by touch UI buttons and by tests to trigger an action.
function InputController.press(actionId: string, pressed: boolean)
	InputController.Action:Fire(actionId, pressed)
end

-- Touch UI feeds axes here; nil leaves an axis unchanged.
function InputController.setTouchDrive(throttle: number?, brake: number?, steer: number?, handbrake: boolean?)
	drive.throttle = throttle or drive.throttle
	drive.brake = brake or drive.brake
	drive.steer = steer or drive.steer
	if handbrake ~= nil then
		drive.handbrake = handbrake
	end
end

function InputController.getDevice(): "keyboard" | "gamepad" | "touch"
	return "keyboard"
end

-- Human-readable binding for the current device, "" on touch.
function InputController.getBindingText(_actionId: string): string
	return ""
end

return InputController
