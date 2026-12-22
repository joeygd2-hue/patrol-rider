--!strict
--[[
	BayView — the customisation bay screen. Right: the near-black panel (title,
	stats, tiles, detail line, one lime action). Left of it: a red X, BACK and
	the column of leaning tabs. Bottom left: car and credits. The rest of the
	screen belongs to the car.

	The view only draws and reports; BayController owns the state. It is
	built when the bay opens and destroyed when it closes. `compact` is the
	phone layout (fits 590 units of height, Layout.PHONE_BOOST included).

	Named instances (tests, tutorials): Close, Back, Tab_<id>, Tile<n>, Stat_<key>,
	PageTitle, Detail, Action, Credits, CarName, Field, FieldApply, Row<n>.
]]

local Components = require(script.Parent.Parent.Components)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local BayIcons = require(script.Parent.BayIcons)
local BayKit = require(script.Parent.BayKit)
local BayMenu = require(script.Parent.BayMenu)
local BayStats = require(script.Parent.BayStats)
local ColorPicker = require(script.Parent.ColorPicker)
local LevelSliders = require(script.Parent.LevelSliders)

local make = Components.make
local Color = Theme.Color

export type RowButton = { id: string, text: string, style: string }
export type Row = { title: string, sub: string, color: Color3?, buttons: { RowButton } }

export type Handlers = {
	close: () -> (),
	back: () -> (),
	tab: (id: string) -> (),
	tile: (index: number) -> (),
	action: () -> (),
	field: (text: string) -> (),
	row: (index: number, buttonId: string) -> (),
	color: (color: Color3, final: boolean) -> (),
	level: (optionId: string, value: number, final: boolean) -> (),
}

export type View = {
	root: Frame,
	panel: Frame,
	metrics: { [string]: number },
	back: TextButton,
	tabs: { [string]: BayKit.SlantButton },
	action: BayKit.SlantButton,
	setTab: (id: string) -> (),
	setTitle: (text: string) -> (),
	setBack: (visible: boolean) -> (),
	setInfo: (car: string, sub: string, credits: string) -> (),
	setDetail: (text: string, color: Color3?) -> (),
	setAction: (text: string, style: string, enabled: boolean) -> (),
	setStats: (
		visible: boolean,
		before: { [string]: BayStats.Figure }?,
		after: { [string]: BayStats.Figure }?
	) -> (),
	showTiles: (tiles: { BayMenu.Tile }, selected: string?) -> (),
	showLevels: (rows: { LevelSliders.Row }, max: number) -> (),
	showColor: (color: Color3, swatches: { string }) -> (),
	showField: (caption: string, text: string, placeholder: string, button: string) -> (),
	showRows: (rows: { Row }, field: { caption: string, placeholder: string, button: string }?) -> (),
	firstTile: () -> GuiObject?,
	slideIn: () -> (),
	destroy: () -> (),
}

local BayView = {}

-- Sizes in units (1920 x 1080 reference). Too small on a phone -> compact;
-- the car is covered -> panel narrower.
BayView.METRICS = {
	full = {
		margin = 28,
		panel = 392,
		header = 72,
		tabWidth = 268,
		tabHeight = 64,
		tabGap = 14,
		close = 72,
		ring = 348,
		tileWidth = 156,
		tileHeight = 110,
		stat = 52,
		action = 60,
		detail = 46,
		icon = 52,
	},
	compact = {
		margin = 10,
		panel = 372,
		header = 54,
		tabWidth = 232,
		tabHeight = 50,
		tabGap = 8,
		close = 58,
		ring = 286,
		tileWidth = 152,
		tileHeight = 104,
		stat = 46,
		action = 54,
		detail = 40,
		icon = 46,
	},
} :: { [string]: { [string]: number } }

BayView.PADDING = 20
BayView.NOTE = 20 -- height of the note under the stats

-- Heights the fixed parts of the panel take (everything but the tile area).
function BayView.chrome(compact: boolean, stats: boolean): number
	local m = BayView.METRICS[if compact then "compact" else "full"]
	local top = m.header + 12 + (if stats then 2 * m.stat + 8 + BayView.NOTE + 8 else 0)
	return top + m.detail + 8 + m.action + 16
end

function BayView.build(root: Frame, compact: boolean, on: Handlers): View
	local m = BayView.METRICS[if compact then "compact" else "full"]
	local pad = BayView.PADDING
	local inner = m.panel - 2 * pad

	local stage = make("Frame", {
		Name = "Bay",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	})

	-- the panel ------------------------------------------------------------
	local panel = make("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -m.margin, 0, m.margin),
		Size = UDim2.new(0, m.panel, 1, -2 * m.margin),
		BackgroundColor3 = BayKit.Color.Panel,
		BackgroundTransparency = 0.03,
		BorderSizePixel = 0,
		Active = true, -- clicks on the panel never reach the car
		Parent = stage,
	})
	Components.corner(panel, Theme.Radius.xs)
	Components.stroke(panel, Color.Black, 0.2, 2)
	local pattern = make("Frame", {
		Name = "Pattern",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(0, m.header),
		Size = UDim2.new(1, 0, 1, -m.header),
		Parent = panel,
	})
	BayKit.checker(pattern, m.panel, 980, 49, BayKit.Color.Checker)
	local header = make("Frame", {
		Name = "Header",
		BackgroundColor3 = BayKit.Color.Header,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Size = UDim2.new(1, 0, 0, m.header),
		Parent = panel,
	})
	BayKit.checker(header, m.panel, m.header, m.header / 2, BayKit.Color.HeaderChecker)
	make("Frame", {
		Name = "Edge",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Color.Black,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = header,
	})
	local title = BayKit.label({
		Name = "PageTitle",
		FontFace = Theme.Font.Block,
		TextSize = if compact then 26 else 32,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = header,
	})

	-- stats ----------------------------------------------------------------
	local stats = make("Frame", {
		Name = "Stats",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(pad, m.header + 12),
		Size = UDim2.new(1, -2 * pad, 0, 2 * m.stat + 8 + BayView.NOTE),
		Parent = panel,
	})
	local cells: { [string]: BayKit.StatCell } = {}
	local captions = { speed = "Speed", power = "Power", weight = "Weight", brakes = "Brakes" }
	local cellWidth = (inner - 8) / 2
	for index, key in BayStats.KEYS do
		local cell = BayKit.stat(key, captions[key], m.stat, stats)
		local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
		cell.frame.Position = UDim2.fromOffset(column * (cellWidth + 8), row * (m.stat + 8))
		cell.frame.Size = UDim2.fromOffset(cellWidth, m.stat)
		cells[key] = cell
	end
	Components.label({
		Name = "Note",
		Text = BayStats.NOTE,
		FontFace = Theme.Font.BodyBold,
		TextSize = 14,
		TextColor3 = BayKit.Color.Note,
		Position = UDim2.fromOffset(2, 2 * m.stat + 12),
		Size = UDim2.new(1, 0, 0, BayView.NOTE - 4),
		Parent = stats,
	})

	-- body: tiles, rows, picker or field -------------------------------------
	local bottom = m.detail + 8 + m.action + 16
	local body = make("ScrollingFrame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color.TextDim,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Selectable = false,
		Parent = panel,
	})
	Components.padding(body, 0, 4)
	local grid = make("Frame", {
		Name = "Grid",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = body,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(m.tileWidth, m.tileHeight),
		CellPadding = UDim2.fromOffset(inner - 2 * m.tileWidth - 12, 14),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local list = make("Frame", {
		Name = "Rows",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -10, 0, 0),
		Visible = false,
		Parent = body,
	})
	Components.list(list, { Padding = UDim.new(0, 10) })

	local function placeBody(withStats: boolean)
		local top = m.header + 12 + (if withStats then 2 * m.stat + 8 + BayView.NOTE + 8 else 0)
		body.Position = UDim2.fromOffset(pad, top)
		body.Size = UDim2.new(1, -2 * pad + 8, 1, -(top + bottom))
	end
	placeBody(false)

	local field = make("Frame", {
		Name = "FieldRow",
		LayoutOrder = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 84),
		Visible = false,
		Parent = list,
	})
	local fieldCaption = Components.label({
		Name = "FieldCaption",
		FontFace = Theme.Font.BodyBold,
		TextSize = 16,
		TextColor3 = BayKit.Color.Note,
		Size = UDim2.new(1, 0, 0, 24),
		Parent = field,
	})
	local fieldBox = make("TextBox", {
		Name = "Field",
		BackgroundColor3 = BayKit.Color.CellTrack,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 20,
		TextColor3 = Color.White,
		PlaceholderColor3 = Color.TextDim,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, -124, 0, 52),
		Parent = field,
	})
	Components.corner(fieldBox, Theme.Radius.s)
	Components.stroke(fieldBox, Color.White, 0.75)
	Components.padding(fieldBox, 12, 0)
	local fieldApply = Components.button({
		Name = "FieldApply",
		style = "go",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 28),
		Size = UDim2.fromOffset(112, 52),
		Parent = field,
	})

	-- detail line and the action ---------------------------------------------
	local detail = Components.label({
		Name = "Detail",
		FontFace = Theme.Font.BodyBold,
		TextSize = 17,
		TextColor3 = BayKit.Color.Note,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, pad, 1, -(m.action + 24)),
		Size = UDim2.new(1, -2 * pad, 0, m.detail),
		Parent = panel,
	})
	local action = BayKit.button("Action", "SAVE SETTINGS", inner - 40, m.action, panel)
	action.button.AnchorPoint = Vector2.new(0.5, 1)
	action.button.Position = UDim2.new(0.5, 0, 1, -16)

	-- X, BACK and the tabs ---------------------------------------------------
	local column = make("Frame", {
		Name = "Column",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(m.margin + m.panel + 14), 0, m.margin),
		Size = UDim2.new(0, m.tabWidth, 1, -2 * m.margin),
		Parent = stage,
	})
	local close = make("TextButton", {
		Name = "Close",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = BayKit.Color.Close,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(m.close, m.close),
		Parent = column,
	})
	Components.corner(close, Theme.Radius.xs)
	Components.hover(close, Components.stroke(close, Color.White, 0.55, 2))
	Components.press(close)
	for _, angle in { 45, -45 } do
		for _, layer in { { 0.66, 0.26, Color.Black, 2 }, { 0.58, 0.15, Color.White, 3 } } do
			local bar = make("Frame", {
				Name = "Cross",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(m.close * (layer[1] :: number), m.close * (layer[2] :: number)),
				Rotation = angle,
				BackgroundColor3 = layer[3],
				BorderSizePixel = 0,
				ZIndex = layer[4],
				Parent = close,
			})
			Components.corner(bar, Theme.Radius.xs)
		end
	end
	local back = make("TextButton", {
		Name = "Back",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(m.close + 12, 2),
		Size = UDim2.new(1, -(m.close + 12), 0, m.close - 4),
		Parent = column,
	})
	Components.corner(back, Theme.Radius.l)
	Components.hover(back, Components.stroke(back, Color.Black, 0.2, 2.5))
	Components.press(back)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(BayKit.Color.BackTop, BayKit.Color.BackBottom),
		Parent = back,
	})
	Components.label({
		Name = "Label",
		Text = "BACK",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 24,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = back,
	})
	local tabs: { [string]: BayKit.SlantButton } = {}
	local top = m.close + (if compact then 14 else 34)
	for index, def in BayMenu.TABS do
		local tab = BayKit.button("Tab_" .. def.id, def.name, m.tabWidth, m.tabHeight, column)
		tab.button.Position = UDim2.fromOffset(0, top + (index - 1) * (m.tabHeight + m.tabGap))
		tab.button.LayoutOrder = index
		tab.button.Activated:Connect(function()
			on.tab(def.id)
		end)
		tabs[def.id] = tab
	end

	-- car and credits ----------------------------------------------------------
	local carName = BayKit.label({
		Name = "CarName",
		FontFace = Theme.Font.Block,
		TextSize = if compact then 28 else 36,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -(if compact then 72 else 96)),
		Size = UDim2.fromOffset(640, 40),
		Parent = stage,
	})
	local carSub = BayKit.label({
		Name = "CarSub",
		TextSize = 17,
		TextColor3 = Color.TextDim,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 30, 1, -(if compact then 50 else 70)),
		Size = UDim2.fromOffset(640, 24),
		Parent = stage,
	})
	local credits = BayKit.label({
		Name = "Credits",
		FontFace = Theme.Font.Number,
		TextSize = if compact then 32 else 42,
		TextColor3 = BayKit.Color.Price,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -(if compact then 8 else 20)),
		Size = UDim2.fromOffset(420, 44),
		Parent = stage,
	})

	-- behaviour ------------------------------------------------------------
	close.Activated:Connect(function()
		on.close()
	end)
	back.Activated:Connect(function()
		on.back()
	end)
	action.button.Activated:Connect(function()
		on.action()
	end)
	fieldApply.Activated:Connect(function()
		on.field(fieldBox.Text)
	end)

	local tiles: { BayKit.Tile } = {}
	local rowFrames: { Frame } = {}
	local picker: ColorPicker.Picker? = nil
	local sliders: LevelSliders.Column? = nil
	local slidersOf = ""

	local function clearBody()
		grid.Visible = false
		list.Visible = false
		field.Visible = false
		for _, frame in rowFrames do
			frame:Destroy()
		end
		table.clear(rowFrames)
	end
	local function dropPicker()
		if picker then
			picker.destroy()
			picker = nil
		end
		if sliders then
			sliders.destroy()
			sliders = nil
		end
	end
	local shown = ""
	-- A new page starts at the top; a redraw of the same page keeps its place.
	local function begin(key: string)
		clearBody()
		if key ~= shown then
			shown = key
			body.CanvasPosition = Vector2.zero
		end
	end

	local view = {
		root = stage,
		panel = panel,
		metrics = m,
		back = back,
		tabs = tabs,
		action = action,
	} :: any

	function view.setTab(id: string)
		for key, tab in tabs do
			tab.style(if key == id then "go" else "tab")
		end
	end
	function view.setTitle(text: string)
		title.Text = text
	end
	function view.setBack(visible: boolean)
		back.Visible = visible
	end
	function view.setInfo(car: string, sub: string, money: string)
		carName.Text = car
		carSub.Text = sub
		credits.Text = money
	end
	function view.setDetail(text: string, color: Color3?)
		detail.Text = text
		detail.TextColor3 = color or BayKit.Color.Note
	end
	function view.setAction(text: string, style: string, enabled: boolean)
		action.text(text)
		action.style(style)
		action.button.Active = enabled
		action.button.Selectable = enabled
	end
	function view.setStats(
		visible: boolean,
		before: { [string]: BayStats.Figure }?,
		after: { [string]: BayStats.Figure }?
	)
		stats.Visible = visible
		placeBody(visible)
		if visible and before and after then
			for key, cell in cells do
				cell.value.Text = after[key].text
				cell.set(after[key].fraction, before[key].fraction, BayStats.verdict(before[key], after[key]))
			end
		end
	end

	function view.showTiles(items: { BayMenu.Tile }, selected: string?)
		begin(title.Text)
		dropPicker()
		grid.Visible = true
		for index, item in items do
			local tile = tiles[index]
			if not tile then
				tile = BayKit.tile(index, m.tileWidth, m.tileHeight, grid)
				tile.button.Activated:Connect(function()
					on.tile(index)
				end)
				tiles[index] = tile
			end
			local nav = item.state == "nav"
			tile.button.Visible = true
			tile.name.Text = item.name
			tile.name.TextYAlignment = if nav then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Top
			tile.name.Position = if nav then UDim2.new(0, 4, 1, -42) else UDim2.new(0, 12, 0, 6)
			tile.name.Size = if nav then UDim2.new(1, -12, 0, 36) else UDim2.new(1, -18, 0, 36)
			tile.state.Text = item.note
			tile.state.TextColor3 = BayKit.StateColor[item.state] or Color.TextDim
			tile.swatch.Visible = item.color ~= nil and not nav
			if item.color then
				tile.swatch.BackgroundColor3 = item.color
			end
			local size = if nav then m.icon else m.icon * 0.62
			tile.icon.Visible = item.color == nil and item.icon ~= nil
			if item.icon then
				tile.icon:SetAttribute("Kind", nil)
				tile.icon.Size = UDim2.fromOffset(size, size)
				tile.icon.Position = if nav then UDim2.new(0.5, 0, 0.38, 0) else UDim2.new(0.5, 0, 0.56, 0)
				BayIcons.draw(tile.icon, item.icon, size, if nav then Color.White else BayKit.Color.Note)
			end
			tile.set(item.state, item.id == selected)
		end
		for index = #items + 1, #tiles do
			tiles[index].button.Visible = false
		end
	end

	function view.showColor(color: Color3, swatches: { string })
		begin(title.Text)
		if not picker then
			local made = ColorPicker.build(body, { size = inner - 4, ring = m.ring, swatches = swatches })
			made.changed = on.color
			made.set(color)
			picker = made
		end
	end

	-- One slider per row; a redraw of the same page only moves the knobs.
	function view.showLevels(rows: { LevelSliders.Row }, max: number)
		begin(title.Text)
		if not sliders or slidersOf ~= title.Text then
			dropPicker()
			slidersOf = title.Text
			local made = LevelSliders.build(body, { width = inner - 4, max = max, rows = rows })
			made.changed = on.level
			sliders = made
			return
		end
		for _, row in rows do
			(sliders :: LevelSliders.Column).set(row.id, row.value)
		end
	end

	local function setField(caption: string, text: string?, placeholder: string, button: string)
		field.Visible = true
		fieldCaption.Text = caption
		fieldBox.PlaceholderText = placeholder
		if text and not fieldBox:IsFocused() then
			fieldBox.Text = text
		end
		Components.setButton(fieldApply, button)
	end

	function view.showField(caption: string, text: string, placeholder: string, button: string)
		begin(title.Text)
		dropPicker()
		list.Visible = true
		setField(caption, text, placeholder, button)
	end

	function view.showRows(rows: { Row }, input: { caption: string, placeholder: string, button: string }?)
		if title.Text ~= shown then
			fieldBox.Text = ""
		end
		begin(title.Text)
		dropPicker()
		list.Visible = true
		if input then
			setField(input.caption, nil, input.placeholder, input.button)
		end
		for index, row in rows do
			local tall = #row.buttons > 0
			local frame = make("Frame", {
				Name = "Row" .. index,
				LayoutOrder = index,
				BackgroundColor3 = BayKit.Color.Cell,
				BackgroundTransparency = 0.25,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, if tall then 112 else 60),
			})
			Components.corner(frame, Theme.Radius.s)
			BayKit.label({
				Name = "RowTitle",
				Text = row.title,
				TextSize = 19,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(1, -24, 0, 26),
				Parent = frame,
			})
			Components.label({
				Name = "RowSub",
				Text = row.sub,
				FontFace = Theme.Font.BodyBold,
				TextSize = 16,
				TextColor3 = row.color or BayKit.Color.Note,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(12, 32),
				Size = UDim2.new(1, -24, 0, 22),
				Parent = frame,
			})
			local count = #row.buttons
			for position, each in row.buttons do
				local button = Components.button({
					Name = "Row_" .. each.id,
					style = each.style,
					text = each.text,
					Position = UDim2.new((position - 1) / count, 8, 0, 60),
					Size = UDim2.new(1 / count, if position == count then -16 else -10, 0, 44),
					Parent = frame,
				})
				local label = button:FindFirstChild("Label") :: TextLabel
				label.FontFace = Theme.Font.Block
				label.TextSize = if count > 3 then 13 else 15
				button.Activated:Connect(function()
					on.row(index, each.id)
				end)
			end
			frame.Parent = list
			table.insert(rowFrames, frame)
		end
	end

	function view.firstTile(): GuiObject?
		local first = tiles[1]
		if grid.Visible and first and first.button.Visible then
			return first.button
		end
		return if field.Visible then fieldBox else action.button
	end

	-- The panel and the column come in from the right, the tabs one by one.
	function view.slideIn()
		if Motion.reduced() then
			return
		end
		local rest = panel.Position
		panel.Position = rest + UDim2.fromOffset(m.panel + 2 * m.margin, 0)
		Motion.tween(panel, { Position = rest }, 0.32, Enum.EasingStyle.Quint)
		for index, def in BayMenu.TABS do
			local button = tabs[def.id].button
			local home = button.Position
			button.Position = home + UDim2.fromOffset(m.panel + m.tabWidth + 80, 0)
			Motion.tween(button, { Position = home }, 0.28 + index * 0.05, Enum.EasingStyle.Quint)
		end
	end

	function view.destroy()
		dropPicker()
		stage:Destroy()
	end

	return view :: View
end

return BayView
