--!strict
--[[
	Components — the UI kit's building blocks. Every screen is assembled from
	these so panels, type, chips, bars and buttons look the same everywhere.

		local C = require(UI.Components)
		local gui, root = C.screen("Hud", { order = 10 })
		local card = C.panel({ Size = UDim2.fromOffset(320, 120), Parent = root })
		C.label({ Text = "72", TextSize = Theme.TextSize.Speed, FontFace = Theme.Font.Display, Parent = card })

	`props` tables are written straight onto the instance (unknown properties
	error, exactly like the engine), Parent last. Nothing here yields.
]]

local Players = game:GetService("Players")

local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

local Components = {}

export type Props = { [string]: any }

-- Creates `className`, applies `props` (Parent last) and parents `children`.
function Components.make(className: string, props: Props?, children: { Instance }?): any
	local instance = Instance.new(className)
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(instance :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local make = Components.make

local function merge(base: Props, props: Props?): Props
	if props then
		for key, value in props do
			base[key] = value
		end
	end
	return base
end

-- Rounded corners on `parent`.
function Components.corner(parent: Instance, radius: number?): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Radius.m), Parent = parent })
end

-- Hairline border on `parent` (Border mode, never a text outline).
function Components.stroke(parent: Instance, color: Color3?, transparency: number?, thickness: number?): UIStroke
	return make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color or Theme.Color.Stroke,
		Transparency = transparency or Theme.Transparency.Stroke,
		Thickness = thickness or 1,
		Parent = parent,
	})
end

-- Text outline for labels drawn over the world (markers, toasts).
function Components.textStroke(parent: Instance, transparency: number?): UIStroke
	return make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = Theme.Color.Black,
		Transparency = transparency or 0.55,
		Thickness = 1,
		Parent = parent,
	})
end

-- Equal padding inside `parent`.
function Components.padding(parent: Instance, x: number, y: number?): UIPadding
	local vertical = y or x
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
		Parent = parent,
	})
end

-- Vertical (default) or horizontal list layout ordered by LayoutOrder.
function Components.list(parent: Instance, props: Props?): UIListLayout
	return make(
		"UIListLayout",
		merge({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Theme.Space.s),
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Parent = parent,
		}, props)
	)
end

-- A ScreenGui with ResetOnSpawn off, Sibling z-order and deliberate insets,
-- holding one full-size root Frame with the shared UIScale. Parented to the
-- local PlayerGui when one exists. Returns gui, root, scale.
--   opts.order    DisplayOrder (default 0)
--   opts.insets   Enum.ScreenInsets (default CoreUISafeInsets: clear of notches and the top bar)
--   opts.scaled   false: no UIScale (full-bleed overlays)
function Components.screen(name: string, opts: Props?): (ScreenGui, Frame, UIScale?)
	local options: Props = opts or {}
	local gui = make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = options.insets or Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = options.order or 0,
		Enabled = options.enabled ~= false,
	})
	local root = make("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	})
	local scale: UIScale? = nil
	if options.scaled ~= false then
		-- the root is resized to (1/scale) of the screen so that children
		-- anchored to its edges stay on the screen edges after scaling
		local uiScale = make("UIScale", { Name = "Scale", Parent = root })
		Layout.attach(uiScale)
		scale = uiScale
		local function fit(value: number)
			if root.Parent then
				root.Size = UDim2.fromScale(1 / value, 1 / value)
			end
		end
		fit(uiScale.Scale)
		Layout.onChanged(fit)
	end
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		gui.Parent = playerGui
	end
	return gui, root, scale
end

-- Dark translucent rounded panel with a hairline border and a soft top-down
-- gradient. `props.night` = more opaque.
function Components.panel(props: Props?): Frame
	local options: Props = props or {}
	local night = options.night
	options.night = nil
	local gradient = options.gradient ~= false
	options.gradient = nil
	local radius = options.radius
	options.radius = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = Theme.Color.Panel,
			BackgroundTransparency = if night then Theme.Transparency.PanelNight else Theme.Transparency.Panel,
			BorderSizePixel = 0,
		}, options)
	)
	Components.corner(frame, radius)
	Components.stroke(frame)
	if gradient then
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(0, 0.18),
			Parent = frame,
		})
	end
	return frame
end

-- Transparent-background text in the body face.
function Components.label(props: Props?): TextLabel
	return make(
		"TextLabel",
		merge({
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Theme.Font.Body,
			TextColor3 = Theme.Color.Text,
			TextSize = Theme.TextSize.Body,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextWrapped = false,
			Text = "",
			Size = UDim2.new(1, 0, 0, (props and props.TextSize or Theme.TextSize.Body) + 6),
			AutoLocalize = false,
		}, props)
	)
end

export type Chip = { frame: Frame, label: TextLabel, set: (text: string, color: Color3?) -> () }

-- A pill-shaped status chip: coloured dot-less fill at low alpha, coloured
-- border, upper-case label. `set` only writes when something changed.
function Components.chip(props: Props?): Chip
	local options: Props = props or {}
	local color: Color3 = options.color or Theme.Color.Accent
	options.color = nil
	local text: string = options.text or ""
	options.text = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = color,
			BackgroundTransparency = 0.78,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 26),
		}, options)
	)
	Components.corner(frame, 13)
	local border = Components.stroke(frame, color, 0.25)
	Components.padding(frame, 10, 0)
	local label = Components.label({
		Name = "Text",
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Color.Text,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = frame,
	})
	local currentText, currentColor = text, color
	local function set(newText: string, newColor: Color3?)
		if newText ~= currentText then
			currentText = newText
			label.Text = newText
		end
		if newColor and newColor ~= currentColor then
			currentColor = newColor
			frame.BackgroundColor3 = newColor
			border.Color = newColor
		end
	end
	return { frame = frame, label = label, set = set }
end

export type Bar = { frame: Frame, fill: Frame, set: (fraction: number, color: Color3?) -> (), value: () -> number }

-- Horizontal (default) or vertical progress bar. Writes only when the
-- displayed fraction moves by more than half a percent.
function Components.bar(props: Props?): Bar
	local options: Props = props or {}
	local color: Color3 = options.color or Theme.Color.Accent
	options.color = nil
	local vertical = options.vertical == true
	options.vertical = nil
	local radius = options.radius or 3
	options.radius = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = Theme.Color.Track,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 6),
			ClipsDescendants = true,
		}, options)
	)
	Components.corner(frame, radius)
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		AnchorPoint = if vertical then Vector2.new(0, 1) else Vector2.zero,
		Position = if vertical then UDim2.fromScale(0, 1) else UDim2.fromScale(0, 0),
		Size = if vertical then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 1),
		Parent = frame,
	})
	Components.corner(fill, radius)
	local shown = 0
	local shownColor = color
	local function set(fraction: number, newColor: Color3?)
		if fraction ~= fraction then
			fraction = 0
		end
		local value = math.clamp(fraction, 0, 1)
		if math.abs(value - shown) >= 0.005 or (value == 0) ~= (shown == 0) or (value == 1) ~= (shown == 1) then
			shown = value
			fill.Size = if vertical then UDim2.fromScale(1, value) else UDim2.fromScale(value, 1)
		end
		if newColor and newColor ~= shownColor then
			shownColor = newColor
			fill.BackgroundColor3 = newColor
		end
	end
	return {
		frame = frame,
		fill = fill,
		set = set,
		value = function(): number
			return shown
		end,
	}
end

-- Key / button glyph: a small rounded key cap with the binding text
-- ("Q", "RB", "Shift"). Hidden when `text` is empty (touch).
function Components.keyGlyph(props: Props?): (Frame, TextLabel)
	local options: Props = props or {}
	local text: string = options.text or ""
	options.text = nil
	local frame = make(
		"Frame",
		merge({
			Name = "Key",
			BackgroundColor3 = Theme.Color.Text,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(22, 22),
			Visible = text ~= "",
		}, options)
	)
	Components.corner(frame, Theme.Radius.s)
	Components.stroke(frame, Theme.Color.Text, 0.6)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = frame })
	local label = Components.label({
		Name = "Text",
		Text = text,
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = frame,
	})
	return frame, label
end

export type ButtonStyle = "primary" | "secondary" | "ghost" | "danger" | "success"

local BUTTON_FILL: { [string]: Color3 } = {
	primary = Theme.Color.Accent,
	secondary = Theme.Color.PanelRaised,
	ghost = Theme.Color.Panel,
	danger = Theme.Color.Pursuit,
	success = Theme.Color.Success,
}

-- A TextButton in the kit's style: selectable for gamepad navigation, with
-- an optional key glyph (`key = "E"`) on its left. Use `.Activated`.
function Components.button(props: Props?): TextButton
	local options: Props = props or {}
	local style: string = options.style or "secondary"
	options.style = nil
	local key: string? = options.key
	options.key = nil
	local text: string = options.text or ""
	options.text = nil
	local fill = BUTTON_FILL[style] or BUTTON_FILL.secondary
	local button = make(
		"TextButton",
		merge({
			AutoButtonColor = true,
			BackgroundColor3 = fill,
			BackgroundTransparency = if style == "ghost" then 0.55 else 0.05,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(200, 44),
			Text = "",
			Selectable = true,
			AutoLocalize = false,
		}, options)
	)
	Components.corner(button, Theme.Radius.m)
	Components.stroke(button, Theme.Color.Stroke, if style == "secondary" or style == "ghost" then 0.8 else 0.7)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, Theme.Space.s),
		Parent = button,
	})
	local glyph = Components.keyGlyph({ text = key or "", LayoutOrder = 1, Parent = button })
	glyph.Name = "Key"
	Components.label({
		Name = "Label",
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 2,
		Parent = button,
	})
	return button
end

-- Updates a kit button's label and key glyph.
function Components.setButton(button: TextButton, text: string?, key: string?)
	local label = button:FindFirstChild("Label")
	if text and label and label:IsA("TextLabel") and label.Text ~= text then
		label.Text = text
	end
	local glyph = button:FindFirstChild("Key")
	if key ~= nil and glyph and glyph:IsA("Frame") then
		glyph.Visible = key ~= ""
		local keyText = glyph:FindFirstChild("Text")
		if keyText and keyText:IsA("TextLabel") and keyText.Text ~= key then
			keyText.Text = key
		end
	end
end

-- Thin horizontal rule.
function Components.divider(props: Props?): Frame
	return make(
		"Frame",
		merge({
			BackgroundColor3 = Theme.Color.Stroke,
			BackgroundTransparency = 0.9,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1),
		}, props)
	)
end

-- Counts every descendant of `root` (instance budget checks).
function Components.count(root: Instance): number
	return #root:GetDescendants()
end

return Components
