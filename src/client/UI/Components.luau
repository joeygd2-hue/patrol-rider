--!strict
--[[
	Components — the UI kit's building blocks. Every screen is assembled from
	these so panels, type, chips, bars and buttons look the same everywhere
	(Theme describes the look).

		local C = require(UI.Components)
		local gui, root = C.screen("Hud", { order = 10 })
		local card = C.panel({ Size = UDim2.fromOffset(320, 120), Parent = root })
		C.label({ Text = "72", TextSize = Theme.TextSize.Speed, FontFace = Theme.Font.Number, Parent = card })

	`props` tables are written straight onto the instance (unknown properties
	error, exactly like the engine), Parent last. Nothing here yields.

	Structure other code relies on (keep it):
	  * a panel has exactly one direct UIStroke (its rim; callers recolour it);
	  * a button has children "Label" (TextLabel), "Key" (Frame with "Text")
	    and one UIListLayout.
]]

local Players = game:GetService("Players")

local Layout = require(script.Parent.Layout)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)

local Components = {}

local Color = Theme.Color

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
		Color = color or Color.Stroke,
		Transparency = transparency or Theme.Transparency.Stroke,
		Thickness = thickness or 1,
		Parent = parent,
	})
end

-- Text outline for labels drawn over the world (markers, toasts).
function Components.textStroke(parent: Instance, transparency: number?): UIStroke
	return make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = Color.Black,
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

-- The gamepad selection ring every selectable control shows (one shared
-- template set on PlayerGui.SelectionImageObject). Does nothing without a
-- PlayerGui or when the property is unavailable.
local selectionSet = false
local function installSelection(playerGui: Instance)
	if selectionSet then
		return
	end
	selectionSet = true
	local ring = make("Frame", {
		Name = "PatrolriderSelection",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 8, 1, 8),
		Position = UDim2.fromOffset(-4, -4),
	})
	Components.corner(ring, Theme.Radius.m + 2)
	Components.stroke(ring, Color.Focus, 0, 3)
	pcall(function()
		(playerGui :: any).SelectionImageObject = ring
	end)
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
		installSelection(playerGui)
		gui.Parent = playerGui
	end
	return gui, root, scale
end

-- Dark translucent glass panel: top-lit gradient fill, a thin rim brighter
-- at the top, 8 px corners. props.night = more opaque; props.hud = the
-- driving-HUD glass (Transparency.Hud, even fill: text over a bright sky);
-- props.gradient = false for a flat fill; props.radius overrides the corner.
function Components.panel(props: Props?): Frame
	local options: Props = props or {}
	local night = options.night
	options.night = nil
	local gradient = options.gradient ~= false
	options.gradient = nil
	local radius = options.radius
	options.radius = nil
	local hud = options.hud
	options.hud = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = Color.Panel,
			BackgroundTransparency = if hud
				then Theme.Transparency.Hud
				elseif night then Theme.Transparency.PanelNight
				else Theme.Transparency.Panel,
			BorderSizePixel = 0,
		}, options)
	)
	Components.corner(frame, radius)
	local rim = Components.stroke(frame)
	if gradient then
		make("UIGradient", { Rotation = 90, Transparency = Theme.Gradient.Rim, Parent = rim })
		make("UIGradient", {
			Rotation = 90,
			Color = Theme.Gradient.Panel,
			-- HUD glass stays even (text sits on it over a bright sky)
			Transparency = if hud then NumberSequence.new(0) else NumberSequence.new(0, 0.06),
			Parent = frame,
		})
	end
	return frame
end

-- A soft drop shadow behind `target` (a sibling, so call it once `target`
-- is parented). Only for large panels: it costs two instances.
function Components.shadow(target: GuiObject, spread: number?, radius: number?): Frame?
	local parent = target.Parent
	if not parent then
		return nil
	end
	local grow = spread or 18
	local shadow = make("Frame", {
		Name = target.Name .. "Shadow",
		BackgroundColor3 = Color.Black,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		AnchorPoint = target.AnchorPoint,
		Position = target.Position + UDim2.fromOffset(0, math.floor(grow * 0.35)),
		Size = target.Size + UDim2.fromOffset(grow, grow),
		ZIndex = math.max(target.ZIndex - 1, 0),
		Visible = target.Visible,
		Parent = parent,
	})
	Components.corner(shadow, (radius or Theme.Radius.m) + math.floor(grow / 2))
	return shadow
end

-- The identity stripe: a thin red | white | blue lightbar rule.
function Components.stripe(props: Props?): Frame
	local frame = make(
		"Frame",
		merge({
			Name = "Stripe",
			BackgroundColor3 = Color.White,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 3),
		}, props)
	)
	make("UIGradient", { Color = Theme.Gradient.Lightbar, Parent = frame })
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
			TextColor3 = Color.Text,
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

-- A heavy italic caps title (screen titles, panel headers).
function Components.title(props: Props?): TextLabel
	return Components.label(merge({
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Title,
		TextColor3 = Color.Text,
	}, props))
end

-- A small caps caption over a value ("SPEED", "TIMER").
function Components.caption(props: Props?): TextLabel
	return Components.label(merge({
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.TextDim,
	}, props))
end

export type Chip = { frame: Frame, label: TextLabel, set: (text: string, color: Color3?) -> () }

-- A pill-shaped status chip: coloured fill at low alpha, coloured border,
-- upper-case label. `set` only writes when something changed.
function Components.chip(props: Props?): Chip
	local options: Props = props or {}
	local color: Color3 = options.color or Color.Accent
	options.color = nil
	local text: string = options.text or ""
	options.text = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = color,
			BackgroundTransparency = 0.74,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 26),
		}, options)
	)
	Components.corner(frame, Theme.Radius.pill)
	local border = Components.stroke(frame, color, 0.2)
	Components.padding(frame, 11, 0)
	local label = Components.label({
		Name = "Text",
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.Text,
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

-- Horizontal (default) or vertical progress bar with a lit fill. Writes only
-- when the displayed fraction moves by more than half a percent.
function Components.bar(props: Props?): Bar
	local options: Props = props or {}
	local color: Color3 = options.color or Color.Accent
	options.color = nil
	local vertical = options.vertical == true
	options.vertical = nil
	local radius = options.radius or 3
	options.radius = nil
	local frame = make(
		"Frame",
		merge({
			BackgroundColor3 = Color.Track,
			BackgroundTransparency = 0.15,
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
	make("UIGradient", {
		Rotation = if vertical then 0 else 90,
		Color = Theme.Gradient.Button,
		Parent = fill,
	})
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

-- Key hint: a magenta pill with the binding text ("Q", "RB", "Shift").
-- Hidden when `text` is empty (touch).
function Components.keyGlyph(props: Props?): (Frame, TextLabel)
	local options: Props = props or {}
	local text: string = options.text or ""
	options.text = nil
	local frame = make(
		"Frame",
		merge({
			Name = "Key",
			BackgroundColor3 = Color.Key,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(20, 20),
			Visible = text ~= "",
		}, options)
	)
	Components.corner(frame, Theme.Radius.pill)
	make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), Parent = frame })
	local label = Components.label({
		Name = "Text",
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = frame,
	})
	return frame, label
end

-- Hover / gamepad-selection feedback: the rim lights up in the focus colour
-- (the fill is left alone, so callers may recolour it freely).
function Components.hover(button: GuiButton, rim: UIStroke)
	local baseColor, baseTransparency, baseThickness = rim.Color, rim.Transparency, rim.Thickness
	local function on()
		baseColor, baseTransparency, baseThickness = rim.Color, rim.Transparency, rim.Thickness
		rim.Color = Color.Focus
		rim.Thickness = math.max(baseThickness, 2)
		Motion.tween(rim, { Transparency = 0.05 }, Theme.Motion.Hover)
	end
	local function off()
		rim.Color = baseColor
		rim.Thickness = baseThickness
		Motion.tween(rim, { Transparency = baseTransparency }, Theme.Motion.Hover)
	end
	local inside = false
	button.MouseEnter:Connect(function()
		if not inside then
			inside = true
			on()
		end
	end)
	button.MouseLeave:Connect(function()
		if inside then
			inside = false
			off()
		end
	end)
	button.SelectionGained:Connect(function()
		if not inside then
			inside = true
			on()
		end
	end)
	button.SelectionLost:Connect(function()
		if inside then
			inside = false
			off()
		end
	end)
end

export type ButtonStyle = "primary" | "go" | "secondary" | "ghost" | "outline" | "danger" | "success" | "money"

-- A TextButton in the kit's style: heavy italic caps label, selectable for
-- gamepad navigation, an optional key pill (`key = "E"`) on its left, a rim
-- that lights up on hover / selection. Use `.Activated`.
function Components.button(props: Props?): TextButton
	local options: Props = props or {}
	local style: string = options.style or "secondary"
	options.style = nil
	local key: string? = options.key
	options.key = nil
	local text: string = options.text or ""
	options.text = nil
	local fill = Theme.ButtonFill[style] or Theme.ButtonFill.secondary
	local filled = style ~= "secondary" and style ~= "ghost" and style ~= "outline"
	local button = make(
		"TextButton",
		merge({
			AutoButtonColor = false,
			BackgroundColor3 = fill,
			BackgroundTransparency = if style == "ghost" then 0.45 elseif style == "outline" then 0.15 else 0.02,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(200, 44),
			Text = "",
			Selectable = true,
			AutoLocalize = false,
		}, options)
	)
	Components.corner(button, Theme.Radius.s)
	local rim = if style == "outline"
		then Components.stroke(button, Color.Outline, 0.15, 1.5)
		else Components.stroke(button, Color.Stroke, if filled then 0.7 else 0.82)
	if filled then
		make("UIGradient", { Rotation = 90, Color = Theme.Gradient.Button, Parent = button })
	end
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
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Theme.ButtonText[style] or Color.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 2,
		Parent = button,
	})
	Components.hover(button, rim)
	Components.press(button)
	return button
end

-- Press feedback: the button dips to Theme.Motion.PressScale while held and
-- springs back on release. The UIScale ("Press") is made on the first press,
-- so idle buttons cost no instance.
function Components.press(button: GuiButton)
	local function scale(): UIScale
		local existing = button:FindFirstChild("Press")
		if existing and existing:IsA("UIScale") then
			return existing
		end
		return make("UIScale", { Name = "Press", Scale = 1, Parent = button })
	end
	button.MouseButton1Down:Connect(function()
		Motion.tween(scale(), { Scale = Theme.Motion.PressScale }, Theme.Motion.Press)
	end)
	local function release()
		local existing = button:FindFirstChild("Press")
		if existing and existing:IsA("UIScale") and existing.Scale ~= 1 then
			Motion.tween(existing, { Scale = 1 }, Theme.Motion.Hover, Enum.EasingStyle.Back)
		end
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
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
			BackgroundColor3 = Color.Stroke,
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
