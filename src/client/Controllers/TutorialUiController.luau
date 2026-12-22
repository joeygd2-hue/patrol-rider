--!strict
--[[
	TutorialUiController — the guided first shift on screen:

		instruction card   under the minimap while training: STEP n / 6, pips,
		                   what to do, the key / button for it (glyph from
		                   InputController bindings; touch: the on-screen
		                   button), an extra hint after a while, SKIP
		graduation card    ACADEMY COMPLETE with the graduation bonus, shift
		                   stats and the garage hint: GARAGE / CONTINUE PATROL
		menu banner        on the main menu for a new recruit: PATROL starts
		                   the guided first shift

	The drive marker itself is drawn by ActivityUiController (gate + minimap
	diamond from the activity's target). Reads TutorialController,
	ActivityController, MenuController and InputController; text at TEXT_HZ,
	write-on-change.

		TutorialUiController.refresh(); TutorialUiController.step(dt)
		TutorialUiController.showGraduation(state, first)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local Economy = require(Shared.Config.Economy)
local TutorialScript = require(Shared.Activity.TutorialScript)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local HudLayout = require(UI.HudLayout)
local TutorialViews = require(UI.TutorialViews)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local GarageUiController = require(script.Parent.GarageUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MenuController = require(script.Parent.MenuController)
local MinimapController = require(script.Parent.MinimapController)
local RadarUiController = require(script.Parent.RadarUiController)
local TutorialController = require(script.Parent.TutorialController)
local VehicleController = require(script.Parent.VehicleController)

local TutorialUiController = { Priority = 92 }

TutorialUiController.TEXT_HZ = 10

local card: TutorialViews.Card? = nil
local graduation: TutorialViews.Graduation? = nil
local banner: TutorialViews.Banner? = nil
local textTimer = 0
local lastStep: string? = nil

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setVisible(item: GuiObject, visible: boolean)
	if item.Visible ~= visible then
		item.Visible = visible
	end
end

local function updateCard()
	local view = card
	if not view then
		return
	end
	local stepId = TutorialController.getStep()
	local show = TutorialController.isActive()
		and stepId ~= nil
		and stepId ~= "done"
		and VehicleController.getModel() ~= nil
		and MenuController.getState() == "hidden"
	setVisible(view.frame, show)
	if not show or not stepId then
		return
	end
	local index = table.find(TutorialScript.STEPS, stepId) or #TutorialScript.STEPS
	local text = TutorialController.getText(stepId)
	setText(view.counter, string.format("STEP %d / %d", index, #TutorialScript.STEPS))
	view.pips.set(index - 1)
	if text then
		setText(view.title, string.upper(text.title))
		setText(view.body, text.body)
		setText(view.hint, text.hint)
		local binding = if text.action then InputController.getBindingText(text.action) else ""
		local touch = InputController.getDevice() == "touch"
		-- touch: the speedometer owns the space under the minimap -> top centre
		local position = if touch
			then UDim2.new(0.5, 0, 0, HudLayout.TOUCH_STRIP_TOP)
			else UDim2.fromOffset(24, TutorialViews.TOP)
		local anchor = if touch then Vector2.new(0.5, 0) else Vector2.new(0, 0)
		if view.frame.Position ~= position then
			view.frame.Position = position
			view.frame.AnchorPoint = anchor
		end
		setVisible(view.keyRow, text.action ~= nil)
		setText(view.keyCaption, if touch or binding == "" then "USE THE ON-SCREEN BUTTON" else "PRESS")
		local glyph = view.key.Parent :: Frame
		setVisible(glyph, binding ~= "" and not touch)
		setText(view.key, binding)
	end
	setVisible(view.hint, TutorialController.stepAge() >= Activities.Tutorial.hintSeconds)
	if stepId ~= lastStep then
		lastStep = stepId
		if index > 1 then
			AudioController.playUi("confirm")
		end
	end
end

local function updateBanner()
	local view = banner
	if view then
		setVisible(view.frame, MenuController.getState() == "main" and TutorialController.isPending())
	end
end

local function setGameplayHidden(hidden: boolean)
	HudController.setHidden("garage", hidden)
	DispatchUiController.setHidden("garage", hidden)
	RadarUiController.setHidden("garage", hidden)
	MinimapController.setHidden("garage", hidden)
end

-- Shows the end-of-shift card (`first` = the graduation that pays).
function TutorialUiController.showGraduation(state: Types.ActivityState, first: boolean)
	local view = graduation
	if not view then
		return
	end
	setText(view.title, if first then "ACADEMY COMPLETE" else "TRAINING COMPLETE")
	setText(
		view.bonus,
		if first
			then string.format(
				"%s  %s  GRADUATION BONUS",
				Format.plusCredits(Economy.Tutorial.credits),
				Format.plusXp(Economy.Tutorial.xp)
			)
			else "REFRESHER DONE"
	)
	local stats = state.stats or {}
	for index, row in view.stats do
		local line = stats[index]
		setVisible(row.frame, line ~= nil)
		if line then
			setText(row.label, line.label)
			setText(row.value, line.value)
		end
	end
	setText(
		view.garageHint,
		if first
			then "Your first pay is in. Visit the GARAGE: the Halberd Outrider unlocks at rank 3, and cosmetics are open now."
			else "Dispatch has calls waiting. Try a mode from MODES for boards and grades."
	)
	Components.setButton(view.garage, "GARAGE", InputController.getBindingText("Respond"))
	Components.setButton(view.continue, "CONTINUE PATROL", InputController.getBindingText("Decline"))
	setVisible(view.frame, true)
	AudioController.playUi("rank")
end

local function hideGraduation()
	local view = graduation
	if view then
		setVisible(view.frame, false)
	end
end

local function openGarage()
	AudioController.playUi("confirm")
	hideGraduation()
	setGameplayHidden(true)
	GarageUiController.open(function()
		setGameplayHidden(false)
	end)
end

-- Re-reads every source and redraws (tests, device changes).
function TutorialUiController.refresh()
	updateCard()
	updateBanner()
end

-- Per-frame driver. `dt` seconds; does not yield.
function TutorialUiController.step(dt: number)
	textTimer += dt
	if textTimer >= 1 / TutorialUiController.TEXT_HZ then
		textTimer = 0
		updateCard()
		updateBanner()
	end
end

function TutorialUiController.Init(_self: any)
	local _screen, root = Components.screen("Tutorial", { order = 13 })
	card = TutorialViews.card(root, #TutorialScript.STEPS)
	graduation = TutorialViews.graduation(root)
	local _bannerScreen, bannerRoot = Components.screen("TutorialBanner", { order = 52 })
	banner = TutorialViews.banner(bannerRoot)
end

function TutorialUiController.Start(_self: any)
	local view = card :: TutorialViews.Card
	view.skip.Activated:Connect(function()
		AudioController.playUi("click")
		TutorialController.skip()
	end)
	local grad = graduation :: TutorialViews.Graduation
	grad.continue.Activated:Connect(function()
		AudioController.playUi("click")
		hideGraduation()
	end)
	grad.garage.Activated:Connect(openGarage)
	-- keyboard / gamepad: Respond = GARAGE, Decline = CONTINUE (when no dispatch offer is up)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		local view2 = graduation
		if not pressed or not view2 or not view2.frame.Visible or DispatchController.getOffer() ~= nil then
			return
		end
		if actionId == "Respond" then
			openGarage()
		elseif actionId == "Decline" then
			hideGraduation()
		end
	end)
	TutorialController.Graduated:Connect(TutorialUiController.showGraduation)
	TutorialController.StepChanged:Connect(function()
		updateCard()
	end)
	InputController.DeviceChanged:Connect(function()
		updateCard()
	end)
	RunService.PreRender:Connect(TutorialUiController.step)
end

return TutorialUiController
