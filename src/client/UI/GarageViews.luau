--!strict
--[[
	GarageViews — the motor pool screen (inside MenuViews.screenShell, which
	brings the title bar and the red BACK), laid out like the garage panel of
	the owner's recording:

		left    the selected car: name and tier chip, class line, a lit
		        ViewportFrame showroom, five green stat bars (POWER,
		        ACCELERATION, TOP SPEED, WEIGHT, HANDLING) with real figures,
		        a white tick and a delta for the active car, the gate line
		        (price / rank needed / owned) and one lime action: BUY, or
		        SPAWN THIS VEHICLE once owned; beside it TEST DRIVE or
		        CUSTOMIZE; the message line
		right   ALL BRANDS and ALL TYPES filters and the search box over a
		        grid of car cards (name, thumbnail, tier, price / OWNED /
		        ACTIVE / rank); along the bottom the leaning tier tabs, ALL
		        first

	Built once; GarageUiController fills it. Tiers, brands and types come from
	the catalog. Pure helpers (brand, stat lines) are in GarageStats.
]]

local Components = require(script.Parent.Components)
local BayKit = require(script.Parent.Bay.BayKit)
local Dropdown = require(script.Parent.Dropdown)
local GarageStats = require(script.Parent.GarageStats)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local GarageViews = {}

GarageViews.LEFT_SHARE = 0.37 -- width share of the showroom column: preview too small -> raise
GarageViews.CARD_HEIGHT = 212 -- grid cards: thumbnails cramped -> raise
GarageViews.CARD_COLUMNS = 3
GarageViews.TAB_WIDTH = 138 -- tier tabs: names cut off -> raise
GarageViews.TOP = 62 -- name and class line above the showroom
GarageViews.STAT_STEP = 31 -- a stat row
GarageViews.STAT_STEP_COMPACT = 28 -- on phones

GarageViews.STATS = GarageStats.STATS

-- Tier colours, dullest to rarest: chip and card line.
GarageViews.TIER_COLORS = {
	Color3.fromRGB(110, 118, 132),
	Color3.fromRGB(52, 120, 214),
	Color3.fromRGB(28, 150, 108),
	Color3.fromRGB(214, 122, 24),
	Color3.fromRGB(198, 40, 52),
	Color3.fromRGB(142, 62, 214),
	Color3.fromRGB(214, 164, 32),
}

export type Card = {
	button: TextButton,
	thumb: ViewportFrame,
	picture: ImageLabel, -- over `thumb`, empty until CarPicture fills it
	camera: Camera,
	name: TextLabel,
	detail: TextLabel,
	tag: TextLabel,
	rim: UIStroke,
}
export type StatRow = { frame: Frame, bar: Components.Bar, value: TextLabel, delta: TextLabel, tick: Frame }

export type View = {
	credits: TextLabel,
	owned: TextLabel,
	tiers: { [number]: BayKit.SlantButton }, -- 0 = ALL
	search: TextBox,
	brands: Dropdown.Dropdown,
	kinds: Dropdown.Dropdown,
	cards: { [string]: Card },
	list: ScrollingFrame,
	none: TextLabel,
	viewport: ViewportFrame,
	picture: ImageLabel, -- stands in while the selected car's meshes are built
	camera: Camera,
	tierPill: TextLabel,
	name: TextLabel,
	class: TextLabel,
	blurb: TextLabel,
	stats: { [string]: StatRow },
	gate: TextLabel,
	compare: TextLabel,
	buy: TextButton,
	testDrive: TextButton,
	selectButton: TextButton,
	customize: TextButton,
	message: TextLabel,
	arrange: (compact: boolean) -> (),
}
export type Handlers = { brand: (value: string?) -> (), kind: (value: string?) -> () }

-- Pure helpers live in GarageStats (re-exported for callers and tests).
GarageViews.brand = GarageStats.brand
GarageViews.statLine = GarageStats.statLine
GarageViews.deltaText = GarageStats.deltaText

-- Colour of a tier; tiers past the list keep the last one.
function GarageViews.tierColor(tier: number): Color3
	local colors = GarageViews.TIER_COLORS
	return colors[math.clamp(tier, 1, #colors)]
end

-- Height of the block under the showroom.
local function infoHeight(compact: boolean): number
	local step = if compact then GarageViews.STAT_STEP_COMPACT else GarageViews.STAT_STEP
	return #GarageViews.STATS * step + 2 + 28 + 56 + 22
end

-- Width / height of the showroom and of a card's thumbnail for a content
-- area of `width` x `height` units. Pure.
function GarageViews.aspects(width: number, height: number, compact: boolean): { preview: number, thumb: number }
	local inner = 2 * Theme.Space.l
	local tall = height - inner - GarageViews.TOP - infoHeight(compact) - 10
	local card = (width * (1 - GarageViews.LEFT_SHARE) - 12) / GarageViews.CARD_COLUMNS - 12
	return {
		preview = math.max(1, width * GarageViews.LEFT_SHARE - 12 - inner) / math.max(60, tall),
		thumb = math.max(1, card - 12) / (GarageViews.CARD_HEIGHT - 68),
	}
end

--------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------

local function small(props: { [string]: any }): TextLabel
	local base: { [string]: any } =
		{ FontFace = Theme.Font.BodyBold, TextSize = Theme.TextSize.Small, TextColor3 = Color.TextDim }
	for key, value in props do
		base[key] = value
	end
	return Components.label(base)
end

local function showroom(parent: Instance, name: string, fov: number): (ViewportFrame, Camera)
	local viewport = make("ViewportFrame", {
		Name = name,
		BackgroundColor3 = Color3.fromRGB(74, 82, 100),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(120, 128, 146),
		LightColor = Color3.fromRGB(255, 244, 228),
		LightDirection = Vector3.new(-0.6, -1, 0.5), -- from the camera's side, onto the nose
		Parent = parent,
	})
	-- floor glow: lighter towards the bottom, like a lit showroom floor
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(70, 76, 90), Color3.fromRGB(255, 255, 255)),
		Parent = viewport,
	})
	local camera = make("Camera", { Name = name .. "Camera", FieldOfView = fov, Parent = viewport })
	viewport.CurrentCamera = camera
	return viewport, camera
end

-- A see-through picture of a car over a showroom frame (CarPicture).
local function pictureOver(viewport: ViewportFrame): ImageLabel
	return make("ImageLabel", {
		Name = viewport.Name .. "Picture",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		ZIndex = viewport.ZIndex + 1,
		Parent = viewport.Parent,
	})
end

local function buildCard(list: Instance, id: string, order: number): Card
	local button = make("TextButton", {
		Name = id,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.PanelRaised,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Selectable = true,
		AutoLocalize = false,
		Parent = list,
	})
	Components.corner(button, Theme.Radius.s)
	local rim = Components.stroke(button, Color.Stroke, 0.86)
	Components.hover(button, rim)
	local name = Components.label({
		Name = "Name",
		Text = "",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 17,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 24),
		Parent = button,
	})
	local thumb, camera = showroom(button, "Thumb", 30)
	thumb.Position = UDim2.fromOffset(6, 34)
	thumb.Size = UDim2.new(1, -12, 1, -68)
	Components.corner(thumb, Theme.Radius.s)
	local picture = pictureOver(thumb)
	picture.Position = thumb.Position + UDim2.fromOffset(8, 4)
	picture.Size = thumb.Size - UDim2.fromOffset(16, 8)
	local detail = small({
		Name = "Detail",
		Text = "",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 14,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -7),
		Size = UDim2.new(0.55, -12, 0, 20),
		Parent = button,
	})
	local tag = Components.label({
		Name = "Tag",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -7),
		Size = UDim2.new(0.45, 0, 0, 20),
		Parent = button,
	})
	return {
		button = button,
		thumb = thumb,
		picture = picture,
		camera = camera,
		name = name,
		detail = detail,
		tag = tag,
		rim = rim,
	}
end

local function buildStat(parent: Instance, stat: { key: string, label: string }): StatRow
	local row = make("Frame", {
		Name = "Stat_" .. stat.key,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = parent,
	})
	small({
		Name = "Label",
		Text = stat.label,
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 14,
		TextColor3 = Color.White,
		Size = UDim2.new(0, 170, 0, 16),
		Parent = row,
	})
	local function figure(name: string, x: number, width: number, size: number): TextLabel
		return Components.label({
			Name = name,
			Text = "",
			FontFace = Theme.Font.Number,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, x, 0, 0),
			Size = UDim2.fromOffset(width, 16),
			Parent = row,
		})
	end
	local value = figure("Value", -64, 120, Theme.TextSize.Label)
	local delta = figure("Delta", 0, 60, Theme.TextSize.Small)
	local bar = Components.bar({
		Name = "Bar",
		color = Color.Money,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 8),
		radius = Theme.Radius.pill,
		Parent = row,
	})
	-- where the active car stands
	local tick = make("Frame", {
		Name = "Tick",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.fromOffset(3, 12),
		BackgroundColor3 = Color.White,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
		Parent = row,
	})
	return { frame = row, bar = bar, value = value, delta = delta, tick = tick }
end

-- Builds the screen. `tierNames`: one name per tier (GarageStats.tierNames).
function GarageViews.build(parent: Instance, vehicleIds: { string }, tierNames: { string }, on: Handlers): View
	local share = GarageViews.LEFT_SHARE
	-- header figures (the shell provides title and Back)
	local credits = Components.label({
		Name = "Credits",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Money,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -170, 0, -54),
		Size = UDim2.fromOffset(220, 36),
		Parent = parent,
	})
	local owned = small({
		Name = "Owned",
		Text = "",
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -410, 0, -54),
		Size = UDim2.fromOffset(200, 36),
		Parent = parent,
	})

	------------------------------------------------------------------ left
	local left = Components.panel({
		Name = "Showroom",
		Size = UDim2.new(share, -12, 1, 0),
		Parent = parent,
	})
	Components.padding(left, Theme.Space.l)
	local name = Components.label({
		Name = "VehicleName",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 28,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -168, 0, 36),
		Parent = left,
	})
	local tierPill = Components.label({
		Name = "TierPill",
		Text = "",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 14,
		TextColor3 = Color.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 4),
		Size = UDim2.fromOffset(156, 28),
		Parent = left,
	})
	Components.corner(tierPill, Theme.Radius.pill)
	Components.textStroke(tierPill, 0.4)
	local class = small({
		Name = "Class",
		Text = "",
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = left,
	})
	local viewport, camera = showroom(left, "Preview", 32)
	viewport.Position = UDim2.fromOffset(0, GarageViews.TOP)
	Components.corner(viewport, Theme.Radius.m)
	local picture = pictureOver(viewport)
	local blurb = small({
		Name = "Blurb",
		Text = "",
		FontFace = Theme.Font.Body,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -24, 0, 40),
		ZIndex = 2,
		Parent = viewport,
	})
	local info = make("Frame", {
		Name = "Info",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Parent = left,
	})
	local stats: { [string]: StatRow } = {}
	for index, stat in GarageViews.STATS do
		stats[stat.key] = buildStat(info, stat)
	end
	local gate = Components.label({
		Name = "Gate",
		Text = "",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = 18,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(0.62, 0, 0, 26),
		Parent = info,
	})
	local compare = small({
		Name = "Compare",
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.new(0.38, -8, 0, 26),
		Parent = info,
	})
	local function action(id: string, text: string, style: string, primary: boolean): TextButton
		local button = Components.button({
			Name = id,
			text = text,
			style = style,
			AnchorPoint = Vector2.new(if primary then 0 else 1, 0),
			Position = UDim2.fromScale(if primary then 0 else 1, 0),
			Size = if primary then UDim2.new(0.64, -6, 0, 56) else UDim2.new(0.36, -6, 0, 56),
			Parent = info,
		})
		local label = button:FindFirstChild("Label") :: TextLabel
		label.TextSize = 17
		return button
	end
	local buy = action("Buy", "BUY", "go", true)
	local selectButton = action("Select", "SPAWN THIS VEHICLE", "go", true)
	local testDrive = action("TestDrive", "TEST DRIVE", "outline", false)
	local customize = action("Customize", "CUSTOMIZE", "outline", false)
	local message = small({
		Name = "Message",
		Text = "",
		TextColor3 = Color.Warning,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = info,
	})

	------------------------------------------------------------------ right
	local browse = make("Frame", {
		Name = "Browse",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - share, -12, 1, 0),
		Parent = parent,
	})
	local brands = Dropdown.build(browse, {
		name = "Brands",
		all = "ALL BRANDS",
		options = GarageStats.brands(),
		position = UDim2.fromOffset(0, 0),
		size = UDim2.fromOffset(196, 44),
		changed = on.brand,
	})
	local kinds = Dropdown.build(browse, {
		name = "Types",
		all = "ALL TYPES",
		options = GarageStats.kinds(),
		position = UDim2.fromOffset(206, 0),
		size = UDim2.fromOffset(176, 44),
		changed = on.kind,
	})
	local search = make("TextBox", {
		Name = "Search",
		Text = "",
		PlaceholderText = "SEARCH",
		ClearTextOnFocus = false,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		PlaceholderColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color.PanelSunken,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(392, 0),
		Size = UDim2.new(1, -392, 0, 44),
		AutoLocalize = false,
		Parent = browse,
	})
	Components.corner(search, Theme.Radius.m)
	Components.stroke(search, Color.Outline, 0.4, 1.5)
	Components.padding(search, 14, 0)
	local list = make("ScrollingFrame", {
		Name = "Cards",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 1, -54 - 60),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		Parent = browse,
	})
	-- room for the selected card's rim, which is drawn outside the card
	Components.padding(list, 2, 2)
	make("UIGridLayout", {
		CellSize = UDim2.new(1 / GarageViews.CARD_COLUMNS, -12, 0, GarageViews.CARD_HEIGHT),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list,
	})
	local cards: { [string]: Card } = {}
	for index, id in vehicleIds do
		cards[id] = buildCard(list, id, index)
	end
	local none = Components.label({
		Name = "None",
		Text = "No car matches these filters.",
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 120),
		Size = UDim2.new(1, 0, 0, 40),
		Visible = false,
		Parent = browse,
	})
	local tabRow = make("ScrollingFrame", {
		Name = "Tiers",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 50),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		Parent = browse,
	})
	Components.list(tabRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 0) })
	local tiers: { [number]: BayKit.SlantButton } = {}
	local function tierTab(tier: number, id: string, text: string, width: number)
		local tab = BayKit.button(id, text, width, 46, nil, true)
		tab.label.TextSize = 13
		tab.button.LayoutOrder = tier
		tab.button.Parent = tabRow
		tiers[tier] = tab
	end
	tierTab(0, "TierAll", "ALL", 84)
	for tier, text in tierNames do
		tierTab(tier, "Tier" .. tier, text, GarageViews.TAB_WIDTH)
	end

	-- Heights of the showroom column; phones get tighter rows, no blurb.
	local function arrange(compact: boolean)
		local step = if compact then GarageViews.STAT_STEP_COMPACT else GarageViews.STAT_STEP
		for index, stat in GarageViews.STATS do
			stats[stat.key].frame.Position = UDim2.fromOffset(0, (index - 1) * step)
		end
		local y = #GarageViews.STATS * step + 2
		gate.Position = UDim2.fromOffset(0, y)
		compare.Position = UDim2.new(1, 0, 0, y)
		for _, button in { buy, selectButton, testDrive, customize } do
			button.Position = UDim2.new(button.Position.X.Scale, 0, 0, y + 28)
		end
		local height = infoHeight(compact)
		info.Size = UDim2.new(1, 0, 0, height)
		viewport.Size = UDim2.new(1, 0, 1, -GarageViews.TOP - height - 10)
		picture.Position = viewport.Position + UDim2.fromOffset(20, 0)
		picture.Size = viewport.Size - UDim2.fromOffset(40, 0)
		blurb.Visible = not compact
		name.TextSize = if compact then 23 else 28
		tierPill.Size = UDim2.fromOffset(if compact then 124 else 156, 28)
		name.Size = UDim2.new(1, if compact then -132 else -168, 0, 36)
		for _, card in cards do
			card.name.TextSize = if compact then 15 else 17
		end
	end
	arrange(false)

	return {
		arrange = arrange,
		credits = credits,
		owned = owned,
		tiers = tiers,
		search = search,
		brands = brands,
		kinds = kinds,
		cards = cards,
		list = list,
		none = none,
		viewport = viewport,
		picture = picture,
		camera = camera,
		tierPill = tierPill,
		name = name,
		class = class,
		blurb = blurb,
		stats = stats,
		gate = gate,
		compare = compare,
		buy = buy,
		testDrive = testDrive,
		selectButton = selectButton,
		customize = customize,
		message = message,
	}
end

return GarageViews
