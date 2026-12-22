--!strict
--[[
	GarageViews — the motor pool screen (inside MenuViews.screenShell, which
	brings the title bar and the red BACK):

		left    the selected car: a lit ViewportFrame showroom, brand and tier
		        pill, the name in heavy italic, class line, five green stat
		        bars (POWER, ACCELERATION, TOP SPEED, WEIGHT, HANDLING) with
		        real figures and deltas against the active car, the gate line
		        and ONE lime primary action (BUY / SET AS ACTIVE), CUSTOMIZE
		        beside it once owned, the message line
		right   tier filters and a search box over a grid of car cards, each
		        with its own ViewportFrame thumbnail (GaragePreview fills
		        them), brand, name, class and a price / OWNED / ACTIVE / rank
		        tag; while customizing the right column shows
		        GarageCustomViews instead

	Built once; GarageUiController fills it. Pure helpers (brand, stat lines)
	are in GarageStats, tested in tests/specs/ui/Garage.spec.luau.
]]

local Components = require(script.Parent.Components)
local GarageCustomViews = require(script.Parent.GarageCustomViews)
local GarageStats = require(script.Parent.GarageStats)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local GarageViews = {}

GarageViews.TIER_NAMES = { "ROOKIE", "PATROL", "HIGHWAY", "SPECIALIZED", "ELITE" }
GarageViews.LEFT_SHARE = 0.42 -- width share of the showroom column: preview too small -> raise
GarageViews.CARD_HEIGHT = 208 -- grid cards: thumbnails cramped -> raise
GarageViews.CARD_COLUMNS = 3

GarageViews.STATS = GarageStats.STATS

-- Re-exports so callers keep one view module.
GarageViews.ITEM_ROWS = GarageCustomViews.ITEM_ROWS
GarageViews.CART_ROWS = GarageCustomViews.CART_ROWS
GarageViews.SLOT_TABS = GarageCustomViews.SLOT_TABS

export type Card = {
	button: TextButton,
	thumb: ViewportFrame,
	camera: Camera,
	brand: TextLabel,
	name: TextLabel,
	detail: TextLabel,
	tag: TextLabel,
}
export type StatRow = { bar: Components.Bar, value: TextLabel, delta: TextLabel }
export type ItemRow = GarageCustomViews.ItemRow
export type CartRow = GarageCustomViews.CartRow

export type View = {
	credits: TextLabel,
	tiers: { TextButton },
	search: TextBox,
	cards: { [string]: Card },
	viewport: ViewportFrame,
	camera: Camera,
	brand: TextLabel,
	tierPill: TextLabel,
	name: TextLabel,
	class: TextLabel,
	blurb: TextLabel,
	stats: { [string]: StatRow },
	gate: TextLabel,
	buy: TextButton,
	selectButton: TextButton,
	customize: TextButton,
	detailPanel: Frame,
	browsePanel: Frame,
	customPanel: Frame,
	slotTabs: { TextButton },
	items: { ItemRow },
	cart: { CartRow },
	cartTotal: TextLabel,
	checkout: TextButton,
	revert: TextButton,
	doneCustom: TextButton,
	plateBox: TextBox,
	plateApply: TextButton,
	message: TextLabel,
}

-- Pure helpers live in GarageStats (re-exported for callers and tests).
GarageViews.brand = GarageStats.brand
GarageViews.statLine = GarageStats.statLine
GarageViews.deltaText = GarageStats.deltaText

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
		BackgroundColor3 = Color.PanelSunken,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(120, 128, 146),
		LightColor = Color3.fromRGB(255, 244, 228),
		LightDirection = Vector3.new(-0.6, -1, -0.4),
		Parent = parent,
	})
	-- floor glow: lighter towards the bottom, like a lit showroom floor
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(140, 150, 172), Color3.fromRGB(255, 255, 255)),
		Parent = viewport,
	})
	local camera = make("Camera", { Name = name .. "Camera", FieldOfView = fov, Parent = viewport })
	viewport.CurrentCamera = camera
	return viewport, camera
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
	Components.corner(button, Theme.Radius.m)
	local rim = Components.stroke(button, Color.Stroke, 0.86)
	Components.hover(button, rim)
	local thumb, camera = showroom(button, "Thumb", 30)
	thumb.Position = UDim2.fromOffset(6, 6)
	thumb.Size = UDim2.new(1, -12, 1, -82)
	Components.corner(thumb, Theme.Radius.s)
	local brand = small({
		Name = "Brand",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Caption,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -54),
		Size = UDim2.new(1, -24, 0, 16),
		Parent = button,
	})
	local name = Components.label({
		Name = "Name",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Body,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -30),
		Size = UDim2.new(1, -24, 0, 24),
		Parent = button,
	})
	local detail = small({
		Name = "Detail",
		Text = "",
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -10),
		Size = UDim2.new(0.6, -12, 0, 18),
		Parent = button,
	})
	local tag = Components.label({
		Name = "Tag",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -10),
		Size = UDim2.new(0.4, 0, 0, 18),
		Parent = button,
	})
	return { button = button, thumb = thumb, camera = camera, brand = brand, name = name, detail = detail, tag = tag }
end

function GarageViews.build(parent: Instance, vehicleIds: { string }): View
	local share = GarageViews.LEFT_SHARE
	-- header credits (the shell provides title and Back)
	local credits = Components.label({
		Name = "Credits",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Money,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -170, 0, -54),
		Size = UDim2.fromOffset(300, 36),
		Parent = parent,
	})

	------------------------------------------------------------------ left
	local left = Components.panel({
		Name = "Showroom",
		Size = UDim2.new(share, -12, 1, 0),
		Parent = parent,
	})
	Components.padding(left, Theme.Space.l)
	local detailPanel = make("Frame", {
		Name = "Details",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = left,
	})
	-- fixed block under the preview: identity 92, stats 5 x 34, actions 64, message 22
	local infoHeight = 92 + 5 * 34 + 8 + 64 + 26
	local viewport, camera = showroom(detailPanel, "Preview", 32)
	viewport.Size = UDim2.new(1, 0, 1, -infoHeight)
	Components.corner(viewport, Theme.Radius.m)
	local blurb = small({
		Name = "Blurb",
		Text = "",
		FontFace = Theme.Font.Body,
		TextColor3 = Color.TextDim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -24, 0, 36),
		Parent = viewport,
	})
	local info = make("Frame", {
		Name = "Info",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, infoHeight - 8),
		Parent = detailPanel,
	})
	local brand = small({
		Name = "Brand",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Rank,
		Size = UDim2.new(1, -150, 0, 20),
		Parent = info,
	})
	local tierPill = Components.label({
		Name = "TierPill",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.ProgressDeep,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(140, 22),
		Parent = info,
	})
	Components.corner(tierPill, Theme.Radius.pill)
	local name = Components.label({
		Name = "VehicleName",
		Text = "",
		FontFace = Theme.Font.Brand,
		TextSize = Theme.TextSize.Title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 42),
		Parent = info,
	})
	local class = small({
		Name = "Class",
		Text = "",
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = info,
	})
	local stats: { [string]: StatRow } = {}
	for index, stat in GarageViews.STATS do
		local row = make("Frame", {
			Name = "Stat_" .. stat.key,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 92 + (index - 1) * 34),
			Size = UDim2.new(1, 0, 0, 30),
			Parent = info,
		})
		small({
			Name = "Label",
			Text = stat.label,
			FontFace = Theme.Font.HeadingHeavy,
			Size = UDim2.new(0, 150, 0, 16),
			Parent = row,
		})
		local value = Components.label({
			Name = "Value",
			Text = "",
			FontFace = Theme.Font.Number,
			TextSize = Theme.TextSize.Label,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -64, 0, 0),
			Size = UDim2.fromOffset(120, 16),
			Parent = row,
		})
		local delta = Components.label({
			Name = "Delta",
			Text = "",
			FontFace = Theme.Font.Number,
			TextSize = Theme.TextSize.Small,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(60, 16),
			Parent = row,
		})
		local bar = Components.bar({
			Name = "Bar",
			color = Color.Money,
			Position = UDim2.fromOffset(0, 20),
			Size = UDim2.new(1, 0, 0, 8),
			radius = Theme.Radius.pill,
			Parent = row,
		})
		stats[stat.key] = { bar = bar, value = value, delta = delta }
	end
	local actions = make("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 92 + 5 * 34 + 8),
		Size = UDim2.new(1, 0, 0, 60),
		Parent = info,
	})
	local gate = Components.label({
		Name = "Gate",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.new(0.3, -8, 1, 0),
		TextWrapped = true,
		Parent = actions,
	})
	local buy = Components.button({
		Name = "Buy",
		text = "BUY",
		style = "go",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.7, 0, 1, 0),
		Parent = actions,
	})
	local selectButton = Components.button({
		Name = "Select",
		text = "SET AS ACTIVE",
		style = "go",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -172, 0, 0),
		Size = UDim2.new(0.7, -172, 1, 0),
		Parent = actions,
	})
	local customize = Components.button({
		Name = "Customize",
		text = "CUSTOMIZE",
		style = "outline",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 164, 1, 0),
		Parent = actions,
	})
	local message = small({
		Name = "Message",
		Text = "",
		TextColor3 = Color.Warning,
		TextWrapped = true,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = info,
	})

	------------------------------------------------------------------ right
	local right = make("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1 - share, -12, 1, 0),
		Parent = parent,
	})
	local browse =
		make("Frame", { Name = "Browse", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = right })
	local filterRow = make("Frame", {
		Name = "Tiers",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -260, 0, 44),
		Parent = browse,
	})
	Components.list(filterRow, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalFlex = Enum.UIFlexAlignment.Fill,
		Padding = UDim.new(0, 6),
	})
	local tiers: { TextButton } = {}
	for tier = 1, 5 do
		tiers[tier] = GarageCustomViews.tab(filterRow, "Tier" .. tier, GarageViews.TIER_NAMES[tier], tier, 100)
	end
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
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(248, 44),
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
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 1, -56),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		Parent = browse,
	})
	local columns = GarageViews.CARD_COLUMNS
	make("UIGridLayout", {
		CellSize = UDim2.new(1 / columns, -10, 0, GarageViews.CARD_HEIGHT),
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list,
	})
	local cards: { [string]: Card } = {}
	for index, id in vehicleIds do
		cards[id] = buildCard(list, id, index)
	end

	local custom = GarageCustomViews.build(right)

	return {
		credits = credits,
		tiers = tiers,
		search = search,
		cards = cards,
		viewport = viewport,
		camera = camera,
		brand = brand,
		tierPill = tierPill,
		name = name,
		class = class,
		blurb = blurb,
		stats = stats,
		gate = gate,
		buy = buy,
		selectButton = selectButton,
		customize = customize,
		detailPanel = detailPanel,
		browsePanel = browse,
		customPanel = custom.panel,
		slotTabs = custom.slotTabs,
		items = custom.items,
		cart = custom.cart,
		cartTotal = custom.cartTotal,
		checkout = custom.checkout,
		revert = custom.revert,
		doneCustom = custom.doneCustom,
		plateBox = custom.plateBox,
		plateApply = custom.plateApply,
		message = message,
	}
end

return GarageViews
