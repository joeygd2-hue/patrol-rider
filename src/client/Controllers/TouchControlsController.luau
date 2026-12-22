--!strict
--[[
	TouchControlsController — on-screen driving controls for phones and tablets.

		left    steering pad: a wide strip, the thumb's horizontal position maps
		        to steer -1..1 (drag, no tilt), centred on release; knob shows it
		right   THROTTLE (tall) and BRAKE pedals, HANDBRAKE above the brake
		above   round buttons: LIGHTS, SIREN, HORN (hold), RADAR, BOOST (hold),
		        CAMERA, GADGET 1 / 2; a MENU button top left
		feeds   InputController.setTouchDrive (axes) and InputController.press
		        (actions) — the same paths keyboard and gamepad use

	Visible only while driving with touch as the preferred input; laid out
	inside the safe insets (CoreUISafeInsets) and sized for thumbs (>= 64 px at
	the reference, phone-boosted by UI/Layout). Switching to touch moves the
	HUD cluster and radar head out of the thumbs' corners.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local HudLayout = require(UI.HudLayout)
local Theme = require(UI.Theme)

local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local RadarUiController = require(script.Parent.RadarUiController)
local VehicleController = require(script.Parent.VehicleController)

local log = Log.scope("Touch")

local TouchControlsController = { Priority = 88 }

TouchControlsController.PAD_SIZE = HudLayout.TOUCH_PAD_SIZE
TouchControlsController.BUTTON = HudLayout.TOUCH_BUTTON
TouchControlsController.MARGIN = HudLayout.TOUCH_MARGIN

-- Round action buttons: id -> { label, action, hold }.
TouchControlsController.BUTTONS = {
	{ id = "Lights", text = "LIGHTS", action = "LightsUp" },
	{ id = "Siren", text = "SIREN", action = "SirenCycle" },
	{ id = "Horn", text = "HORN", action = "Horn", hold = true },
	{ id = "Radar", text = "RADAR", action = "RadarLock" },
	{ id = "Boost", text = "BOOST", action = "Boost", hold = true },
	{ id = "Camera", text = "CAM", action = "CameraCycle" },
	{ id = "Gadget1", text = "PULSE", action = "Gadget1" },
	{ id = "Gadget2", text = "DART", action = "Gadget2" },
}

local Color = Theme.Color
local make = Components.make

local gui: ScreenGui? = nil
local pad: TextButton? = nil
local knob: Frame? = nil
local steerTouch: InputObject? = nil
local steer = 0
local buttons: { [string]: TextButton } = {}
local pressedBy: { [string]: InputObject } = {}
local hiddenBy: { [string]: boolean } = {}

local function isPress(input: InputObject): boolean
	local kind = input.UserInputType
	return kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1
end

local function applyVisibility()
	local screen = gui
	if not screen then
		return
	end
	local touch = InputController.getDevice() == "touch"
	local visible = touch and VehicleController.getModel() ~= nil and next(hiddenBy) == nil
	if screen.Enabled ~= visible then
		screen.Enabled = visible
		if not visible then
			InputController.setTouchDrive(0, 0, 0, false)
			steerTouch = nil
			steer = 0
		end
	end
	HudController.setLayout(if touch then "touch" else "default")
	RadarUiController.setLayout(if touch then "touch" else "default")
end

-- Hides (or shows again) the controls for `reason` ("bay": the customisation bay).
function TouchControlsController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	applyVisibility()
end

-- Steering value for a touch at screen x over a pad spanning [left, left + width]:
-- -1 at the left edge, +1 at the right edge, with a small centre dead zone. Pure.
function TouchControlsController.steerFor(x: number, left: number, width: number): number
	if width <= 0 then
		return 0
	end
	local value = math.clamp((x - left) / width * 2 - 1, -1, 1)
	if math.abs(value) < 0.06 then
		return 0
	end
	return value
end

local function setSteer(value: number)
	steer = value
	InputController.setTouchDrive(nil, nil, value, nil)
	local k = knob
	if k then
		k.Position = UDim2.new(0.5 + value * 0.42, 0, 0.5, 0)
	end
end

local function steerFromInput(input: InputObject)
	local p = pad
	if not p then
		return
	end
	local ok, value = pcall(function(): number
		return TouchControlsController.steerFor(input.Position.X, p.AbsolutePosition.X, p.AbsoluteSize.X)
	end)
	if ok then
		setSteer(value)
	else
		log.debug("steering pad has no layout yet")
	end
end

local function holdButton(button: TextButton, onDown: () -> (), onUp: () -> ())
	button.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			pressedBy[button.Name] = input
			button.BackgroundTransparency = 0.05
			onDown()
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if isPress(input) and pressedBy[button.Name] then
			pressedBy[button.Name] = nil
			button.BackgroundTransparency = 0.35
			onUp()
		end
	end)
end

local function roundButton(
	parent: Instance,
	name: string,
	text: string,
	size: number,
	position: UDim2,
	color: Color3?
): TextButton
	local button = make("TextButton", {
		Name = name,
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = 14,
		TextColor3 = Color.Text,
		AutoButtonColor = false,
		BackgroundColor3 = color or Color.Panel,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		Selectable = false,
		AutoLocalize = false,
		Parent = parent,
	})
	Components.corner(button, size)
	Components.stroke(button, Color.Stroke, 0.7, 2)
	return button
end

local function pedal(
	parent: Instance,
	name: string,
	text: string,
	size: Vector2,
	position: UDim2,
	color: Color3
): TextButton
	local button = make("TextButton", {
		Name = name,
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = 16,
		TextColor3 = Color.Text,
		AutoButtonColor = false,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 1),
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		Selectable = false,
		AutoLocalize = false,
		Parent = parent,
	})
	Components.corner(button, Theme.Radius.l)
	Components.stroke(button, Color.Stroke, 0.7, 2)
	return button
end

-- The touch button for an id (tests).
function TouchControlsController.button(id: string): TextButton?
	return buttons[id]
end

-- Current touch steering value.
function TouchControlsController.getSteer(): number
	return steer
end

function TouchControlsController.Init(_self: any)
	local screen, root = Components.screen("TouchControls", { order = 20, enabled = false })
	gui = screen
	local m = TouchControlsController.MARGIN
	local padSize = TouchControlsController.PAD_SIZE

	-- steering pad
	local steerPad = make("TextButton", {
		Name = "SteerPad",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.Panel,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m, 1, -m),
		Size = UDim2.fromOffset(padSize.X, padSize.Y),
		Selectable = false,
		AutoLocalize = false,
		Parent = root,
	})
	Components.corner(steerPad, 75)
	Components.stroke(steerPad, Color.Stroke, 0.75, 2)
	for _, side in { { "<", 0.12 }, { ">", 0.88 } } do
		Components.label({
			Text = side[1] :: string,
			FontFace = Theme.Font.DisplayHeavy,
			TextSize = 40,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(side[2] :: number, 0.5),
			Size = UDim2.fromOffset(60, 60),
			Parent = steerPad,
		})
	end
	local steerKnob = make("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(96, 96),
		BackgroundColor3 = Color.Text,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Parent = steerPad,
	})
	Components.corner(steerKnob, 48)
	pad = steerPad
	knob = steerKnob

	-- pedals (bottom right)
	buttons.Throttle = pedal(root, "Throttle", "GAS", Vector2.new(124, 220), UDim2.new(1, -m, 1, -m), Color.Success)
	buttons.Brake =
		pedal(root, "Brake", "BRAKE", Vector2.new(124, 150), UDim2.new(1, -(m + 124 + 16), 1, -m), Color.Pursuit)
	buttons.Handbrake = pedal(
		root,
		"Handbrake",
		"E-BRAKE",
		Vector2.new(124, 62),
		UDim2.new(1, -(m + 124 + 16), 1, -(m + 150 + 12)),
		Color.Warning
	)

	-- action buttons: two columns above the pedals
	local size = TouchControlsController.BUTTON
	for index, def in TouchControlsController.BUTTONS do
		local column = (index - 1) % 2 -- 0 right, 1 left
		local rowIndex = (index - 1) // 2
		local x = -(m + 62 + column * (size + 14))
		local y = -(m + 220 + 24 + size / 2 + rowIndex * (size + 12))
		buttons[def.id] = roundButton(root, def.id, def.text, size, UDim2.new(1, x, 1, y))
	end
	-- pause menu, beside the minimap (HudLayout "MenuButton"), far from both thumbs
	local menuSize = HudLayout.TOUCH_MENU
	local menuX = HudLayout.MARGIN + HudLayout.MINIMAP_SIZE + 16
	buttons.Menu = roundButton(
		root,
		"Menu",
		"MENU",
		menuSize,
		UDim2.fromOffset(menuX + menuSize / 2, HudLayout.MARGIN + menuSize / 2)
	)
end

function TouchControlsController.Start(_self: any)
	local steerPad = pad :: TextButton
	steerPad.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			steerTouch = input
			steerFromInput(input)
		end
	end)
	UserInputService.TouchMoved:Connect(function(touch: InputObject)
		if touch == steerTouch then
			steerFromInput(touch)
		end
	end)
	UserInputService.TouchEnded:Connect(function(touch: InputObject)
		if touch == steerTouch then
			steerTouch = nil
			setSteer(0)
		end
	end)
	steerPad.InputEnded:Connect(function(input: InputObject)
		if input == steerTouch then
			steerTouch = nil
			setSteer(0)
		end
	end)
	holdButton(buttons.Throttle, function()
		InputController.setTouchDrive(1, nil, nil, nil)
	end, function()
		InputController.setTouchDrive(0, nil, nil, nil)
	end)
	holdButton(buttons.Brake, function()
		InputController.setTouchDrive(nil, 1, nil, nil)
	end, function()
		InputController.setTouchDrive(nil, 0, nil, nil)
	end)
	holdButton(buttons.Handbrake, function()
		InputController.setTouchDrive(nil, nil, nil, true)
	end, function()
		InputController.setTouchDrive(nil, nil, nil, false)
	end)
	for _, def in TouchControlsController.BUTTONS do
		local action = def.action
		holdButton(buttons[def.id], function()
			InputController.press(action, true)
		end, function()
			InputController.press(action, false)
		end)
	end
	holdButton(buttons.Menu, function()
		InputController.press("Menu", true)
	end, function()
		InputController.press("Menu", false)
	end)
	InputController.DeviceChanged:Connect(applyVisibility)
	VehicleController.Entered:Connect(applyVisibility)
	VehicleController.Exited:Connect(applyVisibility)
	applyVisibility()
end

return TouchControlsController
