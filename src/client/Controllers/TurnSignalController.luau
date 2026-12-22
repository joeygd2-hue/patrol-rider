--!strict
--[[
	TurnSignalController — the driver's side of the turn signals.

	SignalLeft / SignalRight / Hazard toggle the signal of the own car
	(SetTurnSignal, the server keeps the state). It cancels itself when the
	wheel comes back after the corner, like a real stalk. The relay is heard with
	every flash, louder from the driver's seat. The lamps are lit by
	EmergencyLightsController for every car.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)
local TurnSignal = require(Shared.Vehicle.TurnSignal)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local VehicleController = require(script.Parent.VehicleController)

local ATTRIBUTE = GameConfig.VehicleAttributes.TurnSignal
local BUTTONS: { [string]: string } = { SignalLeft = "left", SignalRight = "right", Hazard = "hazard" }
local OUTSIDE_VOLUME = 0.35 -- relay volume outside the cockpit view

local TurnSignalController = {
	Priority = 45, -- after VehicleController and InputController
}

local cancel = TurnSignal.newCancel()
local shownMode = "off"
local since = 0
local wasLit = false
local pause = 0 -- seconds until the next request of its own: one may be on its way

local function modeOf(model: Model?): string
	local value = if model then model:GetAttribute(ATTRIBUTE) else nil
	return if TurnSignal.isMode(value) then value :: string else "off"
end

local function request(mode: string)
	pause = 1
	Net.fire("SetTurnSignal", mode)
end

-- The state of the own car's signal.
function TurnSignalController.getMode(): string
	return modeOf(VehicleController.getModel())
end

-- Presses a button of the stalk ("left" | "right" | "hazard").
function TurnSignalController.press(button: string)
	local model = VehicleController.getModel()
	if model and VehicleController.getState() then
		request(TurnSignal.press(modeOf(model), button))
	end
end

function TurnSignalController.step(dt: number)
	local model = VehicleController.getModel()
	local mode = modeOf(model)
	if mode ~= shownMode then
		shownMode, since, pause = mode, 0, 0
		cancel = TurnSignal.newCancel()
	else
		since += dt
		pause = math.max(pause - dt, 0)
	end
	local left, right = TurnSignal.lit(mode, since)
	local lit = left or right
	if lit ~= wasLit then
		wasLit = lit
		if model and mode ~= "off" then
			local volume = if CameraController.getMode() == "cockpit" then 1 else OUTSIDE_VOLUME
			AudioController.playOneShot(if lit then "signal_tick" else "signal_tock", nil, volume)
		end
	end
	local state = VehicleController.getState()
	if pause > 0 or not model or mode == "off" then
		return
	elseif not state then
		-- the driver got out: only hazard lights stay on
		if mode ~= "hazard" then
			request("off")
		end
	elseif TurnSignal.cancels(cancel, mode, state.steer, dt) then
		request("off")
	end
end

function TurnSignalController.Init(_self: any)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		local button = BUTTONS[actionId]
		if button and pressed then
			TurnSignalController.press(button)
		end
	end)
end

function TurnSignalController.Start(_self: any)
	RunService.Heartbeat:Connect(TurnSignalController.step)
end

return TurnSignalController
