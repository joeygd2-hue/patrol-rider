--!strict
--[[
	BayKit — the bay's own controls on top of UI/Components: leaning buttons,
	leaning tiles and the stat cells, in the colours of the owner's reference
	(near-black panel, lime for the active tab and the main action, light blue
	OWNED, purple EQUIPPED, green prices).
]]

local Components = require(script.Parent.Parent.Components)
local Theme = require(script.Parent.Parent.Theme)
local BayIcons = require(script.Parent.BayIcons)
local Slant = require(script.Parent.Slant)

local make = Components.make
local Color = Theme.Color

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local BayKit = {}

BayKit.Color = {
	Panel = rgb(13, 13, 15),
	Checker = rgb(18, 18, 21),
	Header = rgb(38, 38, 42),
	HeaderChecker = rgb(52, 52, 57),
	Cell = rgb(58, 58, 63),
	CellTrack = rgb(30, 30, 34),
	Bar = rgb(84, 196, 238),
	Better = rgb(150, 234, 52),
	Worse = rgb(240, 84, 84),
	Owned = rgb(122, 212, 255),
	Equipped = rgb(228, 110, 255),
	Price = rgb(84, 240, 92),
	Note = rgb(176, 178, 186),
	Rim = rgb(92, 92, 98),
	BackTop = rgb(150, 232, 255),
	BackBottom = rgb(64, 176, 250),
	Close = rgb(196, 34, 54),
}

-- Fill gradients (top, bottom) of leaning plates by style.
BayKit.Fill = {
	go = { rgb(56, 158, 40), rgb(140, 232, 44) },
	tab = { rgb(78, 78, 82), rgb(126, 126, 130) },
	idle = { rgb(44, 44, 48), rgb(58, 58, 62) },
	danger = { rgb(130, 22, 36), rgb(196, 34, 54) },
	tile = { rgb(66, 66, 70), rgb(46, 46, 50) },
	equipped = { rgb(66, 4, 104), rgb(46, 2, 74) },
} :: { [string]: { Color3 } }

-- Colour of a tile's state line.
BayKit.StateColor = {
	equipped = BayKit.Color.Equipped,
	owned = BayKit.Color.Owned,
	price = BayKit.Color.Price,
	earned = Color.Go,
	locked = Color.TextDim,
	pass = Color.Rank,
} :: { [string]: Color3 }

export type SlantButton = {
	button: TextButton,
	label: TextLabel,
	style: (name: string) -> (),
	text: (value: string) -> (),
}

export type Tile = {
	button: TextButton,
	name: TextLabel,
	state: TextLabel,
	icon: Frame,
	swatch: Frame,
	set: (style: string, selected: boolean) -> (),
}

export type StatCell = {
	frame: Frame,
	value: TextLabel,
	set: (fraction: number, before: number, verdict: number) -> (),
}

-- White heavy caps with a dark outline, the lettering of the whole screen.
function BayKit.label(props: { [string]: any }): TextLabel
	local label = Components.label(props)
	if props.FontFace == nil then
		label.FontFace = Theme.Font.HeadingUpright
	end
	Components.textStroke(label, 0.25)
	return label
end

local function plateButton(name: string, width: number, height: number, parent: Instance?): TextButton
	local button = make("TextButton", {
		Name = name,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(width, height),
		Text = "",
		Selectable = true,
		AutoLocalize = false,
		Parent = parent,
	})
	return button
end

-- Lights the rim while hovered or selected; `rest` gives the resting rim.
local function hover(button: TextButton, plate: Slant.Plate, rest: () -> (Color3, number))
	local function on()
		plate.rim(Color.White, 0.1)
	end
	local function off()
		plate.rim(rest())
	end
	button.MouseEnter:Connect(on)
	button.MouseLeave:Connect(off)
	button.SelectionGained:Connect(on)
	button.SelectionLost:Connect(off)
end

-- A leaning button. Styles: the keys of BayKit.Fill. `plain` leaves the light
-- bands out (a third of the instances).
function BayKit.button(
	name: string,
	text: string,
	width: number,
	height: number,
	parent: Instance?,
	plain: boolean?
): SlantButton
	local button = plateButton(name, width, height, parent)
	local plate = Slant.make(button, width, height, { lean = height * 0.24, shine = plain ~= true })
	local label = BayKit.label({
		Name = "Label",
		Text = text,
		FontFace = Theme.Font.Block,
		TextSize = math.floor(height * 0.36),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = button,
	})
	local rim = Color.Black
	hover(button, plate, function(): (Color3, number)
		return rim, 0.35
	end)
	Components.press(button)
	local made = { button = button, label = label } :: any
	function made.style(style: string)
		local fill = BayKit.Fill[style] or BayKit.Fill.tab
		plate.fill(fill[1], fill[2])
		plate.rim(rim, 0.35)
		label.TextColor3 = if style == "idle" then Color.TextDim else Color.White
	end
	function made.text(value: string)
		if label.Text ~= value then
			label.Text = value
		end
	end
	made.style("tab")
	return made :: SlantButton
end

-- A leaning tile: name, icon or colour swatch, state line.
function BayKit.tile(index: number, width: number, height: number, parent: Instance): Tile
	local button = plateButton("Tile" .. index, width, height, parent)
	button.LayoutOrder = index
	local lean = height * 0.14
	local plate = Slant.make(button, width, height, { lean = lean })
	local name = BayKit.label({
		Name = "TileName",
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -20, 0, 36),
		ZIndex = 3,
		Parent = button,
	})
	local state = BayKit.label({
		Name = "TileState",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, -lean, 0, 22),
		ZIndex = 3,
		Parent = button,
	})
	local icon = BayIcons.make("setup", 40, Color.White, button, 2)
	local swatch = make("Frame", {
		Name = "Swatch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.56, 0),
		Size = UDim2.fromOffset(30, 30),
		BorderSizePixel = 0,
		ZIndex = 3,
		Visible = false,
		Parent = button,
	})
	Components.corner(swatch, Theme.Radius.pill)
	Components.stroke(swatch, Color.White, 0.35, 2)
	local rimColor, rimTransparency = BayKit.Color.Rim, 0.35
	hover(button, plate, function(): (Color3, number)
		return rimColor, rimTransparency
	end)
	Components.press(button)
	local tile = { button = button, name = name, state = state, icon = icon, swatch = swatch } :: any
	function tile.set(style: string, selected: boolean)
		local fill = if style == "equipped" then BayKit.Fill.equipped else BayKit.Fill.tile
		plate.fill(fill[1], fill[2])
		rimColor = if selected
			then Color.White
			elseif style == "equipped" then BayKit.Color.Equipped
			else BayKit.Color.Rim
		rimTransparency = if selected then 0 else 0.35
		plate.rim(rimColor, rimTransparency)
	end
	return tile :: Tile
end

-- A stat cell: caption and figure over a bar; the change a part would make
-- shows as a lime (better) or red (worse) piece of the bar.
function BayKit.stat(key: string, caption: string, height: number, parent: Instance): StatCell
	local frame = make("Frame", {
		Name = "Stat_" .. key,
		BackgroundColor3 = BayKit.Color.Cell,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(100, height),
		Parent = parent,
	})
	Components.corner(frame, Theme.Radius.s)
	BayKit.label({
		Name = "Caption",
		Text = caption,
		TextSize = 16,
		Position = UDim2.fromOffset(8, 3),
		Size = UDim2.new(0.5, 0, 0, height - 22),
		ZIndex = 2,
		Parent = frame,
	})
	local value = BayKit.label({
		Name = "Value",
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 3),
		Size = UDim2.new(0.7, 0, 0, height - 22),
		ZIndex = 2,
		Parent = frame,
	})
	local track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = BayKit.Color.CellTrack,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -7),
		Size = UDim2.new(1, -16, 0, 9),
		Parent = frame,
	})
	Components.corner(track, Theme.Radius.pill)
	local function piece(name: string, z: number): Frame
		local bar = make("Frame", {
			Name = name,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = BayKit.Color.Bar,
			ZIndex = z,
			Parent = track,
		})
		Components.corner(bar, Theme.Radius.pill)
		return bar
	end
	local change = piece("Change", 2)
	local fill = piece("Fill", 3)
	local cell = { frame = frame, value = value } :: any
	function cell.set(fraction: number, before: number, verdict: number)
		fill.Size = UDim2.fromScale(math.min(fraction, before), 1)
		change.Size = UDim2.fromScale(math.max(fraction, before), 1)
		change.Visible = verdict ~= 0
		local color = if verdict > 0 then BayKit.Color.Better else BayKit.Color.Worse
		change.BackgroundColor3 = color
		value.TextColor3 = if verdict == 0 then Color.White else color
	end
	return cell :: StatCell
end

-- Dark two-tone squares behind the panel title and body.
function BayKit.checker(parent: Frame, width: number, height: number, cell: number, color: Color3)
	for row = 0, math.floor(height / cell) - 1 do
		for column = 0, math.ceil(width / cell) - 1 do
			if (row + column) % 2 == 0 then
				make("Frame", {
					Name = "Check",
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(column * cell, row * cell),
					Size = UDim2.fromOffset(math.min(cell, width - column * cell), cell),
					Parent = parent,
				})
			end
		end
	end
end

return BayKit
