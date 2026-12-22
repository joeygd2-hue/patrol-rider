--!strict
--[[
	SettingsRows — setting controls that work with mouse, touch and gamepad:

		slider(parent, label)   track + fill + value, "-" / "+" buttons (gamepad and
		                        touch step), click / drag on the track (mouse, touch)
		choice(parent, label)   "<" value ">" cycling through a list
		toggle(parent, label)   ON / OFF pill

	Each returns { frame, set(value) } plus its buttons; the controller wires
	the callbacks. Rows are selectable for GuiService gamepad navigation.
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local SettingsRows = {}

SettingsRows.ROW_HEIGHT = 48

local function row(parent: Instance, name: string, label: string, order: number): Frame
	local frame = make("Frame", {
		Name = name,
		BackgroundColor3 = Color.PanelRaised,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, SettingsRows.ROW_HEIGHT),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.corner(frame, Theme.Radius.s)
	Components.label({
		Name = "Label",
		Text = label,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(0.45, -14, 1, 0),
		Parent = frame,
	})
	return frame
end

local function smallButton(parent: Instance, name: string, text: string, x: UDim): TextButton
	local button = Components.button({
		Name = name,
		text = text,
		style = "ghost",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(x.Scale, x.Offset, 0.5, 0),
		Size = UDim2.fromOffset(40, 34),
		Parent = parent,
	})
	return button
end

export type Slider = {
	frame: Frame,
	track: TextButton,
	fill: Frame,
	value: TextLabel,
	minus: TextButton,
	plus: TextButton,
	set: (fraction: number, text: string) -> (),
}

function SettingsRows.slider(parent: Instance, name: string, label: string, order: number): Slider
	local frame = row(parent, name, label, order)
	local minus = smallButton(frame, "Minus", "-", UDim.new(0.45, 0))
	local track = make("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.Track,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.45, 48, 0.5, 0),
		Size = UDim2.new(0.55, -48 - 48 - 70, 0, 8),
		Selectable = false,
		AutoLocalize = false,
		Parent = frame,
	})
	Components.corner(track, 4)
	local fill = make(
		"Frame",
		{
			Name = "Fill",
			BackgroundColor3 = Color.Accent,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(0, 1),
			Parent = track,
		}
	)
	Components.corner(fill, 4)
	local plus = smallButton(frame, "Plus", "+", UDim.new(1, -48 - 70))
	local value = Components.label({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 62, 1, 0),
		Parent = frame,
	})
	local function set(fraction: number, text: string)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		value.Text = text
	end
	return { frame = frame, track = track, fill = fill, value = value, minus = minus, plus = plus, set = set }
end

export type Choice = {
	frame: Frame,
	previous: TextButton,
	nextButton: TextButton,
	value: TextLabel,
	set: (text: string) -> (),
}

function SettingsRows.choice(parent: Instance, name: string, label: string, order: number): Choice
	local frame = row(parent, name, label, order)
	local previous = smallButton(frame, "Previous", "<", UDim.new(0.45, 0))
	local nextButton = smallButton(frame, "Next", ">", UDim.new(1, -52))
	local value = Components.label({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0.45, 48, 0, 0),
		Size = UDim2.new(0.55, -48 - 56, 1, 0),
		Parent = frame,
	})
	local function set(text: string)
		value.Text = text
	end
	return { frame = frame, previous = previous, nextButton = nextButton, value = value, set = set }
end

export type Toggle = { frame: Frame, button: TextButton, set: (on: boolean) -> () }

function SettingsRows.toggle(parent: Instance, name: string, label: string, order: number): Toggle
	local frame = row(parent, name, label, order)
	local button = Components.button({
		Name = "Toggle",
		text = "OFF",
		style = "ghost",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(96, 34),
		Parent = frame,
	})
	local function set(on: boolean)
		Components.setButton(button, if on then "ON" else "OFF")
		button.BackgroundColor3 = if on then Color.Success else Color.Panel
		button.BackgroundTransparency = if on then 0.15 else 0.55
	end
	return { frame = frame, button = button, set = set }
end

-- A section heading inside a settings column.
function SettingsRows.heading(parent: Instance, text: string, order: number): TextLabel
	return Components.label({
		Name = "Heading_" .. text,
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.Accent,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = order,
		Parent = parent,
	})
end

return SettingsRows
