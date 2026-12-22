--!strict
--[[
	SettingsUiController — every Types.Settings key, plus HUD scale.

		AUDIO      master / engine / sirens / radio / ambient / interface volume
		DRIVING    transmission, steering assist, camera, camera shake
		DISPLAY    speed unit, HUD scale, reduced flashing, low graphics
		RADAR AND RADIO  radar theme, radar tones, auto-lock threshold,
		           dispatcher voice, radio subtitles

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
local DispatchLexicon = require(Shared.Config.DispatchLexicon)
local SettingsSchema = require(Shared.Progression.SettingsSchema)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Layout = require(UI.Layout)
local MenuViews = require(UI.MenuViews)
local RadarViews = require(UI.RadarViews)
local SettingsRows = require(UI.SettingsRows)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)

local SettingsUiController = { Priority = 86 }

export type Def = {
	key: string,
	kind: "slider" | "choice" | "toggle",
	label: string,
	section: number,
	min: number?,
	max: number?,
	step: number?,
	values: { any }?,
	names: { string }?,
	percent: boolean?,
	prefix: string?,
}

local function voices(): ({ string }, { string })
	local ids, names = {}, {}
	for _, voice in DispatchLexicon.voices do
		table.insert(ids, voice.id)
		table.insert(names, string.upper(voice.name))
	end
	return ids, names
end
local voiceIds, voiceNames = voices()

local function volume(key: string, label: string): Def
	return { key = key, kind = "slider", label = label, section = 1, min = 0, max = 1, step = 0.05, percent = true }
end

SettingsUiController.SECTIONS = { "AUDIO", "DRIVING", "DISPLAY", "RADAR AND RADIO" }

SettingsUiController.DEFS = {
	volume("masterVolume", "Master volume"),
	volume("engineVolume", "Engine"),
	volume("sirenVolume", "Sirens"),
	volume("radioVolume", "Radio"),
	volume("ambientVolume", "Ambient"),
	volume("uiVolume", "Interface"),
	{
		key = "transmission",
		kind = "choice",
		label = "Transmission",
		section = 2,
		values = { "auto", "manual" },
		names = { "AUTOMATIC", "MANUAL" },
	},
	{ key = "steeringAssist", kind = "toggle", label = "Steering assist", section = 2 },
	{
		key = "cameraMode",
		kind = "choice",
		label = "Camera",
		section = 2,
		values = { "chase", "hood", "cockpit", "cinematic" },
		names = { "CHASE", "HOOD", "COCKPIT", "CINEMATIC" },
	},
	{ key = "cameraShake", kind = "toggle", label = "Camera shake", section = 2 },
	{
		key = "speedUnit",
		kind = "choice",
		label = "Speed unit",
		section = 3,
		values = { "mph", "kph" },
		names = { "MPH", "KM/H" },
	},
	{
		key = "hudScale",
		kind = "slider",
		label = "HUD scale",
		section = 3,
		min = Layout.HUD_SCALE_MIN,
		max = Layout.HUD_SCALE_MAX,
		step = 0.05,
		percent = true,
	},
	{ key = "reducedFlashing", kind = "toggle", label = "Reduced flashing", section = 3 },
	{ key = "graphicsLow", kind = "toggle", label = "Low graphics", section = 3 },
	{
		key = "radarTheme",
		kind = "choice",
		label = "Radar theme",
		section = 4,
		values = RadarViews.THEME_ORDER,
		names = { "AMBER", "CRIMSON", "EMERALD", "ICE" },
	},
	{ key = "radarAudio", kind = "toggle", label = "Radar tones", section = 4 },
	{
		key = "radarThreshold",
		kind = "slider",
		label = "Auto-lock over limit",
		section = 4,
		min = 1,
		max = 60,
		step = 1,
		prefix = "+",
	},
	{
		key = "dispatcher",
		kind = "choice",
		label = "Dispatcher voice",
		section = 4,
		values = voiceIds,
		names = voiceNames,
	},
	{ key = "subtitles", kind = "toggle", label = "Radio subtitles", section = 4 },
} :: { Def }

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local controls: { [string]: any } = {}
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local localHudScale = 1
local dragging: { def: Def, track: TextButton }? = nil
local firstControl: GuiObject? = nil

local function defFor(key: string): Def?
	for _, def in SettingsUiController.DEFS do
		if def.key == key then
			return def
		end
	end
	return nil
end

-- Current value of a setting as the screen shows it.
function SettingsUiController.value(key: string): any
	if key == "hudScale" then
		local stored = ProfileController.getSetting("hudScale")
		return if type(stored) == "number" then stored else localHudScale
	end
	return ProfileController.getSetting(key)
end

local function render(def: Def)
	local control = controls[def.key]
	if not control then
		return
	end
	local value = SettingsUiController.value(def.key)
	if def.kind == "slider" then
		local min, max = def.min or 0, def.max or 1
		local number = if type(value) == "number" then value else min
		local text = if def.percent
			then string.format("%d%%", math.floor(number * 100 + 0.5))
			else (def.prefix or "") .. tostring(math.floor(number + 0.5))
		control.set((number - min) / (max - min), text)
	elseif def.kind == "choice" then
		local values = def.values :: { any }
		local index = table.find(values, value) or 1
		local names = def.names
		control.set(if names then names[index] else tostring(values[index]))
	else
		control.set(value == true)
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
	local columns: { ScrollingFrame } = {}
	for index = 1, 2 do
		local column = Components.make("ScrollingFrame", {
			Name = "Column" .. index,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.new((index - 1) * 0.5, if index == 2 then 12 else 0, 0, 0),
			Size = UDim2.new(0.5, -12, 1, 0),
			CanvasSize = UDim2.fromScale(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			Parent = page.content,
		})
		Components.list(column, { Padding = UDim.new(0, 6) })
		columns[index] = column
	end
	local headed: { [number]: boolean } = {}
	for order, def in SettingsUiController.DEFS do
		local column = columns[if def.section <= 2 then 1 else 2]
		if not headed[def.section] then
			headed[def.section] = true
			SettingsRows.heading(column, SettingsUiController.SECTIONS[def.section], order * 2 - 1)
		end
		local control: any
		if def.kind == "slider" then
			control = SettingsRows.slider(column, def.key, def.label, order * 2)
			firstControl = firstControl or control.minus
		elseif def.kind == "choice" then
			control = SettingsRows.choice(column, def.key, def.label, order * 2)
			firstControl = firstControl or control.previous
		else
			control = SettingsRows.toggle(column, def.key, def.label, order * 2)
			firstControl = firstControl or control.button
		end
		controls[def.key] = control
	end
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
	for _, def in SettingsUiController.DEFS do
		local control = controls[def.key]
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
	SettingsUiController.refresh()
end

return SettingsUiController
