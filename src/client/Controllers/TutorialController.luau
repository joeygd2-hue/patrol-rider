--!strict
--[[
	TutorialController — the client side of the guided first shift. No UI:
	TutorialUiController reads it.

	A new recruit (profile tutorial not completed and not skipped) goes
	straight from the menu into the first shift: PATROL deploys the car at
	headquarters and this controller starts the "training" activity once the
	car is entered (once per session). The server runs and validates every
	step; this controller only mirrors the step and sends TutorialStep hints
	when its own view thinks a step is done (the server never trusts them).

		TutorialController.isPending(): boolean        -- a first shift is still owed
		TutorialController.isActive(): boolean         -- a training run is live
		TutorialController.getStep(): string?          -- "drive" | ... | "arrest"
		TutorialController.getText(step): TutorialScript.StepText?
		TutorialController.stepAge(): number           -- seconds on the current step
		TutorialController.StepChanged: Signal<string?>
		TutorialController.Graduated: Signal<Types.ActivityState, boolean>   -- results, first time?
		TutorialController.skip(); TutorialController.replay()   -- replay yields
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local TutorialScript = require(Shared.Activity.TutorialScript)
local Types = require(Shared.Types)
local ActivityController = require(script.Parent.ActivityController)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local TutorialController = {
	Priority = 62,
	StepChanged = Signal.new() :: Signal.Signal<string?>,
	Graduated = Signal.new() :: Signal.Signal<Types.ActivityState, boolean>,
}

local step: string? = nil
local stepSince = os.clock()
local requested = false
local hinted: { [string]: boolean } = {}
local wasPending = false

-- True while the profile still owes the first shift (not completed, not skipped).
function TutorialController.isPending(): boolean
	local profile = ProfileController.get()
	if not profile then
		return false
	end
	return not profile.tutorial.completed and profile.tutorial.step ~= "skipped"
end

-- True while a training run is live.
function TutorialController.isActive(): boolean
	local state = ActivityController.getState()
	return state ~= nil and state.modeId == "training"
end

-- Current step id while training, else nil.
function TutorialController.getStep(): string?
	return step
end

-- On-screen text of a step.
function TutorialController.getText(stepId: string?): TutorialScript.StepText?
	return if stepId then TutorialScript.TEXT[stepId] else nil
end

-- Seconds spent on the current step (client clock).
function TutorialController.stepAge(): number
	return os.clock() - stepSince
end

-- Leaves the first shift (the server records the skip).
function TutorialController.skip()
	ActivityController.leave()
end

-- Starts Training again. Yields. Returns ok, errorCode.
function TutorialController.replay(): (boolean, string?)
	return ActivityController.start("training", nil)
end

local function startFirstShift()
	if requested or not TutorialController.isPending() or ActivityController.getState() ~= nil then
		return
	end
	requested = true
	task.spawn(function()
		local ok = ActivityController.start("training", nil)
		if not ok then
			requested = false
		end
	end)
end

local function onChanged()
	local state = ActivityController.getState()
	local current = if state and state.modeId == "training" then state.step else nil
	if current ~= step then
		step = current
		stepSince = os.clock()
		TutorialController.StepChanged:Fire(current)
	end
end

-- Sends a TutorialStep hint when the local view sees the current step done.
function TutorialController.update(_dt: number)
	local current = step
	if not current or hinted[current] then
		return
	end
	local model = VehicleController.getModel()
	if current == "lights" and model then
		local stage = model:GetAttribute(GameConfig.VehicleAttributes.LightStage)
		if type(stage) == "number" and stage >= 2 then
			hinted[current] = true
			Net.fire("TutorialStep", current)
		end
	end
end

function TutorialController.Init(_self: any) end

function TutorialController.Start(_self: any)
	ActivityController.Changed:Connect(onChanged)
	ActivityController.Finished:Connect(function(state: Types.ActivityState)
		if state.modeId == "training" and state.result == "completed" then
			local first = wasPending
			wasPending = false
			TutorialController.Graduated:Fire(state, first)
		end
	end)
	ProfileController.Changed:Connect(function()
		wasPending = wasPending or TutorialController.isPending()
	end)
	VehicleController.Entered:Connect(function()
		startFirstShift()
	end)
	RunService.Heartbeat:Connect(TutorialController.update)
	wasPending = TutorialController.isPending()
end

return TutorialController
