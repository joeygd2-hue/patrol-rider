--!strict
--[[
	SettingsUiController — every Types.Settings key, plus HUD scale.

		AUDIO      master / engine / sirens / radio / ambient / interface volume
		DRIVING    transmission, steering assist, camera, camera shake
		DISPLAY    speed unit, HUD scale, reduced flashing, low graphics
		RADAR AND RADIO  radar theme, radar tones, auto-lock threshold,
		           dispatcher voice, radio subtitles

	One plain list (UI/SettingsDefs, in that order) with section jump tabs
	over it; the focused row (hover, gamepad selection, any press) is
	explained in the side panel: what it does, its value now, the default,
	how to change it on this device, and RESET TO DEFAULT.

	Changes go through ProfileController.setSetting (validated with the same
	SettingsSchema as the server, applied at once, sent as one coalesced
	UpdateSettings patch); incoming snapshots redraw the rows. HUD scale is
	applied through UI/Layout at once; it is stored with the profile when the
	schema knows the key "hudScale", otherwise it lasts for the session.

	Sliders step with - / + (gamepad, touch) and follow clicks / drags on the
	track (mouse, touch). Rows are reachable with gamepad navigation.

		SettingsUiController.open(onClose?) / .close() / .isOpen()
		SettingsUiController.change(key, value)   -- what every control calls
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioCredits = require(Shared.Config.AudioCredits)
local SettingsSchema = require(Shared.Progression.SettingsSchema)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Layout = require(UI.Layout)
local Theme = require(UI.Theme)
local MenuViews = require(UI.MenuViews)
local SettingsDefs = require(UI.SettingsDefs)
local SettingsRows = require(UI.SettingsRows)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)

local SettingsUiController = { Priority = 86 }

export type Def = SettingsDefs.Def

SettingsUiController.SECTIONS = SettingsDefs.SECTIONS
SettingsUiController.DEFS = SettingsDefs.DEFS

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local controls: { [string]: any } = {}
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local localHudScale = 1
local dragging: { def: Def, track: TextButton }? = nil
local firstControl: GuiObject? = nil
local list: ScrollingFrame? = nil
local explain: SettingsRows.Explain? = nil
local sectionTabs: { TextButton } = {}
local focused: string? = nil

local defFor = SettingsDefs.get

-- Current value of a setting as the screen shows it.
function SettingsUiController.value(key: string): any
	if key == "hudScale" then
		local stored = ProfileController.getSetting("hudScale")
		return if type(stored) == "number" then stored else localHudScale
	end
	return ProfileController.getSetting(key)
end

-- The schema default of a setting (HUD scale: 1).
function SettingsUiController.default(key: string): any
	local spec = SettingsSchema.specs[key]
	if spec then
		return spec.default
	end
	return if key == "hudScale" then 1 else nil
end

local function hintFor(def: Def): string
	local device = InputController.getDevice()
	if device == "gamepad" then
		return if def.kind == "toggle" then "PRESS A TO SWITCH" else "D-PAD LEFT / RIGHT TO CHANGE"
	elseif device == "touch" then
		return if def.kind == "slider" then "TAP - / + OR DRAG THE BAR" else "TAP TO CHANGE"
	end
	return if def.kind == "slider" then "CLICK - / + OR DRAG THE BAR" else "CLICK TO CHANGE"
end

local function renderExplain()
	local panel = explain
	local def = if focused then defFor(focused) else nil
	if not panel or not def then
		return
	end
	panel.section.Text = SettingsUiController.SECTIONS[def.section]
	panel.title.Text = string.upper(def.label)
	panel.body.Text = def.help
	panel.current.Text = SettingsDefs.text(def, SettingsUiController.value(def.key))
	panel.default.Text = SettingsDefs.text(def, SettingsUiController.default(def.key))
	panel.hint.Text = hintFor(def)
end

-- Focuses a row: marks it and explains it in the side panel.
function SettingsUiController.focus(key: string)
	if not defFor(key) then
		return
	end
	if focused ~= key then
		local old = if focused then controls[focused] else nil
		if old then
			SettingsRows.focus(old.frame, false)
		end
		focused = key
		SettingsRows.focus(controls[key].frame, true)
	end
	renderExplain()
end

-- The focused setting (tests).
function SettingsUiController.getFocused(): string?
	return focused
end

local function render(def: Def)
	local control = controls[def.key]
	if not control then
		return
	end
	local value = SettingsUiController.value(def.key)
	local text = SettingsDefs.text(def, value)
	if def.kind == "slider" then
		local min, max = def.min or 0, def.max or 1
		local number = if type(value) == "number" then value else min
		control.set((number - min) / (max - min), text)
	elseif def.kind == "choice" then
		control.set(text)
	else
		control.set(value == true)
	end
	if def.key == focused then
		renderExplain()
	end
end

-- Scroll offset of the heading of `section` in the list (rows have fixed
-- heights, so this needs no AbsolutePosition). Pure.
function SettingsUiController.sectionOffset(section: number): number
	local y = 0
	local seen: { [number]: boolean } = {}
	for _, def in SettingsUiController.DEFS do
		if not seen[def.section] then
			seen[def.section] = true
			if def.section == section then
				return y
			end
			y += SettingsRows.HEADING_HEIGHT + SettingsRows.GAP
		end
		y += SettingsRows.ROW_HEIGHT + SettingsRows.GAP
	end
	return y
end

-- Scrolls the list to a section and focuses its first row.
function SettingsUiController.jump(section: number)
	local scroller = list
	if scroller then
		scroller.CanvasPosition = Vector2.new(0, SettingsUiController.sectionOffset(section))
	end
	for index, tab in sectionTabs do
		local on = index == section
		tab.BackgroundColor3 = if on then Theme.Color.ProgressDeep else Theme.Color.Panel
	end
	for _, def in SettingsUiController.DEFS do
		if def.section == section then
			SettingsUiController.focus(def.key)
			break
		end
	end
end

-- Redraws every row from the current settings.
function SettingsUiController.refresh()
	for _, def in SettingsUiController.DEFS do
		render(def)
	end
end

-- Applies one change (validated by the profile controller). Returns true when accepted.
function SettingsUiController.change(key: string, value: any): boolean
	local accepted: boolean
	if key == "hudScale" then
		local number = math.clamp(tonumber(value) or 1, Layout.HUD_SCALE_MIN, Layout.HUD_SCALE_MAX)
		number = math.floor(number * 20 + 0.5) / 20
		localHudScale = number
		Layout.setHudScale(number)
		-- persisted once the backend schema knows the key; session-only before
		if SettingsSchema.specs.hudScale then
			ProfileController.setSetting("hudScale", number)
		end
		accepted = true
	else
		accepted = ProfileController.setSetting(key, value)
	end
	local def = defFor(key)
	if def then
		render(def)
	end
	return accepted
end

local function stepSlider(def: Def, direction: number)
	local value = SettingsUiController.value(def.key)
	local step = def.step or 0.05
	local number = (if type(value) == "number" then value else def.min or 0) + step * direction
	SettingsUiController.change(def.key, math.clamp(number, def.min or 0, def.max or 1))
	AudioController.playUi("click")
end

local function sliderFromInput(def: Def, track: TextButton, input: InputObject)
	local ok, fraction = pcall(function(): number
		return (input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
	end)
	if not ok then
		return
	end
	local min, max = def.min or 0, def.max or 1
	local raw = min + math.clamp(fraction, 0, 1) * (max - min)
	local step = def.step or 0.05
	SettingsUiController.change(def.key, math.floor(raw / step + 0.5) * step)
end

local function cycle(def: Def, direction: number)
	local values = def.values :: { any }
	local index = table.find(values, SettingsUiController.value(def.key)) or 1
	local nextIndex = (index - 1 + direction) % #values + 1
	SettingsUiController.change(def.key, values[nextIndex])
	AudioController.playUi("click")
end

function SettingsUiController.isOpen(): boolean
	return isOpen
end

function SettingsUiController.open(onClose: (() -> ())?)
	local screen = gui
	if not screen then
		return
	end
	onCloseCallback = onClose
	isOpen = true
	screen.Enabled = true
	SettingsUiController.refresh()
	SettingsUiController.focus(focused or SettingsUiController.DEFS[1].key)
	if InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = firstControl
	end
end

function SettingsUiController.close()
	local screen = gui
	if screen and isOpen then
		isOpen = false
		screen.Enabled = false
		dragging = nil
	end
end

-- The control table of one setting (tests).
function SettingsUiController.control(key: string): any
	return controls[key]
end

function SettingsUiController.Init(_self: any)
	local screen, root = Components.screen("Settings", { order = 53, enabled = false })
	gui = screen
	local page = MenuViews.screenShell(root, "Settings", "SETTINGS")
	page.frame.Visible = true
	shell = page
	sectionTabs = SettingsRows.tabs(page.content, SettingsUiController.SECTIONS)
	local top = SettingsRows.TAB_HEIGHT + 12
	local scroller = Components.make("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(SettingsRows.LIST_SHARE, -12, 1, -top),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Color.Outline,
		Parent = page.content,
	})
	Components.list(scroller, { Padding = UDim.new(0, SettingsRows.GAP) })
	list = scroller
	explain = SettingsRows.explain(page.content)
	local headed: { [number]: boolean } = {}
	for order, def in SettingsUiController.DEFS do
		if not headed[def.section] then
			headed[def.section] = true
			SettingsRows.heading(scroller, SettingsUiController.SECTIONS[def.section], order * 2 - 1)
		end
		local control: any
		if def.kind == "slider" then
			control = SettingsRows.slider(scroller, def.key, def.label, order * 2)
			firstControl = firstControl or control.minus
		elseif def.kind == "choice" then
			control = SettingsRows.choice(scroller, def.key, def.label, order * 2)
			firstControl = firstControl or control.previous
		else
			control = SettingsRows.toggle(scroller, def.key, def.label, order * 2)
			firstControl = firstControl or control.button
		end
		controls[def.key] = control
	end
	SettingsRows.credits(scroller, AudioCredits, #SettingsUiController.DEFS * 2 + 1)
end

function SettingsUiController.Start(_self: any)
	local page = shell :: MenuViews.Shell
	page.back.Activated:Connect(function()
		SettingsUiController.close()
		local callback = onCloseCallback
		if callback then
			callback()
		end
	end)
	for index, tab in sectionTabs do
		tab.Activated:Connect(function()
			SettingsUiController.jump(index)
			AudioController.playUi("click")
		end)
	end
	local panel = explain :: SettingsRows.Explain
	panel.reset.Activated:Connect(function()
		local key = focused
		if key then
			SettingsUiController.change(key, SettingsUiController.default(key))
			AudioController.playUi("click")
		end
	end)
	for _, def in SettingsUiController.DEFS do
		local control = controls[def.key]
		local function focusRow()
			SettingsUiController.focus(def.key)
		end
		control.frame.MouseEnter:Connect(focusRow)
		for _, child in control.frame:GetChildren() do
			if child:IsA("GuiButton") then
				child.SelectionGained:Connect(focusRow)
				child.Activated:Connect(focusRow)
			end
		end
		if def.kind == "slider" then
			control.minus.Activated:Connect(function()
				stepSlider(def, -1)
			end)
			control.plus.Activated:Connect(function()
				stepSlider(def, 1)
			end)
			local track = control.track :: TextButton
			track.InputBegan:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
					dragging = { def = def, track = track }
					sliderFromInput(def, track, input)
				end
			end)
		elseif def.kind == "choice" then
			control.previous.Activated:Connect(function()
				cycle(def, -1)
			end)
			control.nextButton.Activated:Connect(function()
				cycle(def, 1)
			end)
		else
			control.button.Activated:Connect(function()
				SettingsUiController.change(def.key, SettingsUiController.value(def.key) ~= true)
				AudioController.playUi("click")
			end)
		end
	end
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = dragging
		if
			drag
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			sliderFromInput(drag.def, drag.track, input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = nil
		end
	end)
	ProfileController.SettingChanged:Connect(function(key: string)
		local def = defFor(key)
		if def then
			render(def)
		end
		if key == "hudScale" then
			local value = ProfileController.getSetting("hudScale")
			if type(value) == "number" then
				Layout.setHudScale(value)
			end
		end
	end)
	ProfileController.Changed:Connect(function()
		if isOpen then
			SettingsUiController.refresh()
		end
	end)
	InputController.DeviceChanged:Connect(renderExplain)
	SettingsUiController.refresh()
end

return SettingsUiController
