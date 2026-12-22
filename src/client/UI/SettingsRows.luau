--!strict
--[[
	SettingsRows — the settings screen's pieces, for mouse, touch and gamepad:

		slider(parent, key, label)   track + fill + value, "-" / "+" (gamepad and
		                             touch step), click / drag on the track
		choice(parent, key, label)   "<" value ">" cycling through a list
		toggle(parent, key, label)   ON / OFF pill
		heading(parent, text)        section heading in the list
		focus(frame, on)             the focused row: blue bar on the left, rim
		tabs(parent, sections)       section jump tabs above the list
		explain(parent)              the side panel that explains the focused row
		credits(parent, list)        names of the recordings that need a credit

	Each control returns { frame, set(...) } plus its buttons; the controller
	wires the callbacks. Every button is at least 44 units tall (thumbs).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioCredits = require(Shared.Config.AudioCredits)

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local SettingsRows = {}

SettingsRows.ROW_HEIGHT = 60 -- rows feel cramped -> raise; list too long on phones -> lower (>= 52)
SettingsRows.HEADING_HEIGHT = 36
SettingsRows.GAP = 6
SettingsRows.BUTTON = Vector2.new(52, 44) -- "-" "+" "<" ">"
SettingsRows.LABEL_SHARE = 0.42 -- share of the row for the label
SettingsRows.TAB_HEIGHT = 44
SettingsRows.LIST_SHARE = 0.6 -- share of the page for the list; the panel gets the rest

local function row(parent: Instance, name: string, label: string, order: number): Frame
	local frame = make("Frame", {
		Name = name,
		BackgroundColor3 = Color.PanelRaised,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -8, 0, SettingsRows.ROW_HEIGHT),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.corner(frame, Theme.Radius.s)
	local rim = Components.stroke(frame, Color.Focus, 1, 2)
	rim.Name = "FocusRim"
	make("Frame", {
		Name = "FocusBar",
		BackgroundColor3 = Color.ProgressDeep,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 5, 1, 0),
		Visible = false,
		Parent = frame,
	})
	Components.label({
		Name = "Label",
		Text = string.upper(label),
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(SettingsRows.LABEL_SHARE, -20, 1, 0),
		Parent = frame,
	})
	return frame
end

local function smallButton(parent: Instance, name: string, text: string, x: UDim): TextButton
	return Components.button({
		Name = name,
		text = text,
		style = "ghost",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(x.Scale, x.Offset, 0.5, 0),
		Size = UDim2.fromOffset(SettingsRows.BUTTON.X, SettingsRows.BUTTON.Y),
		Parent = parent,
	})
end

-- Shows or hides the focus marks of a row.
function SettingsRows.focus(frame: Frame, on: boolean)
	local rim = frame:FindFirstChild("FocusRim") :: UIStroke?
	if rim then
		rim.Transparency = if on then 0.25 else 1
	end
	local bar = frame:FindFirstChild("FocusBar") :: Frame?
	if bar then
		bar.Visible = on
	end
	frame.BackgroundColor3 = if on then Color.PanelHover else Color.PanelRaised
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

local VALUE_WIDTH = 72

function SettingsRows.slider(parent: Instance, name: string, label: string, order: number): Slider
	local frame = row(parent, name, label, order)
	local b = SettingsRows.BUTTON.X
	local minus = smallButton(frame, "Minus", "-", UDim.new(SettingsRows.LABEL_SHARE, 0))
	local track = make("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.Track,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(SettingsRows.LABEL_SHARE, b + 12, 0.5, 0),
		Size = UDim2.new(1 - SettingsRows.LABEL_SHARE, -(b + 12) * 2 - VALUE_WIDTH - 12, 0, 10),
		Selectable = false,
		AutoLocalize = false,
		Parent = frame,
	})
	Components.corner(track, 5)
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Color.Progress,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	})
	Components.corner(fill, 5)
	make("UIGradient", {
		Color = ColorSequence.new(Color.ProgressDeep, Color.Focus),
		Parent = fill,
	})
	local plus = smallButton(frame, "Plus", "+", UDim.new(1, -(b + 12 + VALUE_WIDTH)))
	local value = Components.label({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, VALUE_WIDTH - 8, 1, 0),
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
	local b = SettingsRows.BUTTON.X
	local previous = smallButton(frame, "Previous", "<", UDim.new(SettingsRows.LABEL_SHARE, 0))
	local nextButton = smallButton(frame, "Next", ">", UDim.new(1, -(b + 12)))
	local value = Components.label({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(SettingsRows.LABEL_SHARE, b + 8, 0, 0),
		Size = UDim2.new(1 - SettingsRows.LABEL_SHARE, -(b + 8) - (b + 20), 1, 0),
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
		Size = UDim2.fromOffset(120, 44),
		Parent = frame,
	})
	local function set(on: boolean)
		Components.setButton(button, if on then "ON" else "OFF")
		button.BackgroundColor3 = if on then Color.ProgressDeep else Color.Panel
		button.BackgroundTransparency = if on then 0 else 0.45
	end
	return { frame = frame, button = button, set = set }
end

-- A section heading inside the list: slanted, with a thin rule.
function SettingsRows.heading(parent: Instance, text: string, order: number): TextLabel
	local label = Components.label({
		Name = "Heading_" .. text,
		Text = text,
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Theme.readable(Color.Progress),
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Size = UDim2.new(1, -8, 0, SettingsRows.HEADING_HEIGHT),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.padding(label, 4, 6)
	return label
end

-- Section jump tabs over the list (one per section).
function SettingsRows.tabs(parent: Instance, sections: { string }): { TextButton }
	local strip = make("Frame", {
		Name = "Sections",
		BackgroundTransparency = 1,
		Size = UDim2.new(SettingsRows.LIST_SHARE, -12, 0, SettingsRows.TAB_HEIGHT),
		Parent = parent,
	})
	Components.list(strip, {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
	})
	local tabs: { TextButton } = {}
	for index, text in sections do
		tabs[index] = Components.button({
			Name = "Section" .. index,
			text = text,
			style = "outline",
			Size = UDim2.new(1 / #sections, -6, 1, 0),
			LayoutOrder = index,
			Parent = strip,
		})
	end
	return tabs
end

-- The closing block of the list: title, author, licence and address of every
-- recording whose licence asks for a visible credit (Config/AudioCredits).
-- Selectable, so a gamepad can scroll down to it.
function SettingsRows.credits(parent: Instance, credits: { AudioCredits.Credit }, order: number): TextLabel
	local lines = {}
	for _, credit in credits do
		table.insert(
			lines,
			string.format('"%s" by %s (%s)\n%s', credit.title, credit.author, credit.licence, credit.url)
		)
	end
	SettingsRows.heading(parent, "SOUND CREDITS", order)
	return Components.label({
		Name = "SoundCredits",
		Text = table.concat(lines, "\n\n"),
		FontFace = Theme.Font.Body,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -8, 0, 0),
		Selectable = true,
		AutoLocalize = false,
		LayoutOrder = order + 1,
		Parent = parent,
	})
end

export type Explain = {
	frame: Frame,
	section: TextLabel,
	title: TextLabel,
	body: TextLabel,
	current: TextLabel,
	default: TextLabel,
	hint: TextLabel,
	reset: TextButton,
}

-- The side panel: section, setting name, explanation, current and default
-- value, a hint for the device, and RESET TO DEFAULT.
function SettingsRows.explain(parent: Instance): Explain
	local frame = Components.panel({
		Name = "Explain",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - SettingsRows.LIST_SHARE, -12, 1, 0),
		Parent = parent,
	})
	frame.BackgroundColor3 = Color.PanelRaised
	Components.padding(frame, Theme.Space.xl, Theme.Space.xl)
	Components.stripe({ Size = UDim2.fromOffset(96, 3), Parent = frame })
	local section = Components.label({
		Name = "Section",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.readable(Color.Progress),
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = frame,
	})
	local title = Components.label({
		Name = "Setting",
		Text = "",
		FontFace = Theme.Font.Brand,
		TextSize = Theme.TextSize.Title,
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 44),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local body = Components.label({
		Name = "Body",
		Text = "",
		FontFace = Theme.Font.Body,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.Text,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 92),
		Size = UDim2.new(1, 0, 1, -92 - 168),
		Parent = frame,
	})
	local function figure(name: string, caption: string, y: number): TextLabel
		Components.label({
			Name = name .. "Caption",
			Text = caption,
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Small,
			TextColor3 = Color.TextDim,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, y),
			Size = UDim2.new(0.4, 0, 0, 26),
			Parent = frame,
		})
		return Components.label({
			Name = name,
			Text = "",
			FontFace = Theme.Font.HeadingHeavy,
			TextSize = Theme.TextSize.Body,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, y),
			Size = UDim2.new(0.6, 0, 0, 26),
			Parent = frame,
		})
	end
	local current = figure("Current", "NOW", -136)
	local default = figure("Default", "DEFAULT", -106)
	local hint = Components.label({
		Name = "Hint",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -64),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = frame,
	})
	local reset = Components.button({
		Name = "Reset",
		text = "RESET TO DEFAULT",
		style = "outline",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 48),
		Parent = frame,
	})
	return {
		frame = frame,
		section = section,
		title = title,
		body = body,
		current = current,
		default = default,
		hint = hint,
		reset = reset,
	}
end

return SettingsRows
