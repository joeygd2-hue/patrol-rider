--!strict
--[[
	GarageViews — the motor pool screen (Night Rider-style stat deltas and a
	cart, Patrol-Sim-style tiers):

		left     tier tabs (T1 Rookie .. T5 Elite) and the vehicle cards of the tier
		centre   ViewportFrame preview of the selected vehicle, name, class, blurb
		right    stat bars with live deltas against the active vehicle, spec
		         lines (top speed, power, drivetrain, 0-60), price / rank gate,
		         BUY / SELECT / CUSTOMIZE
		custom   slot tabs, items for the slot (price, rank gate, owned), the
		         cart with its total, BUY & APPLY / REVERT ALL, plate text entry

	Pools: one card per catalog vehicle, ITEM_ROWS item rows, CART_ROWS cart rows.
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local GarageViews = {}

GarageViews.TIER_NAMES = { "ROOKIE", "PATROL", "HIGHWAY", "SPECIALIZED", "ELITE" }
GarageViews.STATS = {
	{ key = "speed", label = "TOP SPEED" },
	{ key = "accel", label = "ACCELERATION" },
	{ key = "handling", label = "HANDLING" },
	{ key = "braking", label = "BRAKING" },
}
GarageViews.ITEM_ROWS = 12
GarageViews.CART_ROWS = 6
GarageViews.SLOT_TABS = 20

export type Card = { button: TextButton, name: TextLabel, detail: TextLabel, tag: TextLabel }
export type StatRow = { bar: Components.Bar, value: TextLabel, delta: TextLabel }
export type ItemRow = { button: TextButton, name: TextLabel, price: TextLabel, state: TextLabel }
export type CartRow = { frame: Frame, name: TextLabel, price: TextLabel }

export type View = {
	credits: TextLabel,
	tiers: { TextButton },
	cards: { [string]: Card },
	viewport: ViewportFrame,
	camera: Camera,
	name: TextLabel,
	class: TextLabel,
	blurb: TextLabel,
	stats: { [string]: StatRow },
	specs: TextLabel,
	gate: TextLabel,
	buy: TextButton,
	selectButton: TextButton,
	customize: TextButton,
	detailPanel: Frame,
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

local function small(props: { [string]: any }): TextLabel
	local base: { [string]: any } =
		{ FontFace = Theme.Font.BodyBold, TextSize = Theme.TextSize.Small, TextColor3 = Color.TextDim }
	for key, value in props do
		base[key] = value
	end
	return Components.label(base)
end

local function tabButton(parent: Instance, name: string, text: string, order: number, width: number): TextButton
	local button = Components.button({
		Name = name,
		text = text,
		style = "ghost",
		Size = UDim2.fromOffset(width, 34),
		LayoutOrder = order,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = Theme.TextSize.Small
	return button
end

function GarageViews.build(parent: Instance, vehicleIds: { string }): View
	-- header credits (the shell provides title and Back)
	local credits = Components.label({
		Name = "Credits",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Success,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -180, 0, -52),
		Size = UDim2.fromOffset(300, 36),
		Parent = parent,
	})

	-- left: tiers + cards
	local left =
		make("Frame", { Name = "Left", BackgroundTransparency = 1, Size = UDim2.new(0, 340, 1, 0), Parent = parent })
	local tierRow =
		make("Frame", { Name = "Tiers", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = left })
	Components.list(tierRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) })
	local tiers: { TextButton } = {}
	for tier = 1, 5 do
		tiers[tier] = tabButton(tierRow, "Tier" .. tier, "T" .. tier, tier, 64)
	end
	local list = make("ScrollingFrame", {
		Name = "Cards",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		Parent = left,
	})
	Components.list(list, { Padding = UDim.new(0, 6) })
	local cards: { [string]: Card } = {}
	for index, id in vehicleIds do
		local button = make("TextButton", {
			Name = id,
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Size = UDim2.new(1, -8, 0, 64),
			LayoutOrder = index,
			Selectable = true,
			AutoLocalize = false,
			Parent = list,
		})
		Components.corner(button, Theme.Radius.m)
		Components.stroke(button, Color.Stroke, 0.88)
		local name = Components.label({
			Name = "Name",
			Text = "",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Body,
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -120, 0, 24),
			Parent = button,
		})
		local detail = small({
			Name = "Detail",
			Text = "",
			Position = UDim2.fromOffset(14, 34),
			Size = UDim2.new(1, -120, 0, 18),
			Parent = button,
		})
		local tag = Components.label({
			Name = "Tag",
			Text = "",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Small,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(100, 20),
			Parent = button,
		})
		cards[id] = { button = button, name = name, detail = detail, tag = tag }
	end

	-- centre: preview
	local centre = make(
		"Frame",
		{
			Name = "Centre",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(360, 0),
			Size = UDim2.new(1, -780, 1, 0),
			Parent = parent,
		}
	)
	local viewport = make("ViewportFrame", {
		Name = "Preview",
		BackgroundColor3 = Color3.fromRGB(18, 22, 30),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -110),
		Ambient = Color3.fromRGB(150, 156, 170),
		LightColor = Color3.fromRGB(255, 246, 232),
		LightDirection = Vector3.new(-0.6, -1, -0.4),
		Parent = centre,
	})
	Components.corner(viewport, Theme.Radius.l)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.3, 0), Parent = viewport })
	local camera = make("Camera", { Name = "PreviewCamera", FieldOfView = 32, Parent = viewport })
	viewport.CurrentCamera = camera
	local name = Components.label({
		Name = "VehicleName",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -62),
		Size = UDim2.new(1, -8, 0, 40),
		Parent = centre,
	})
	local class = small({
		Name = "Class",
		Text = "",
		TextColor3 = Color.Accent,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -42),
		Size = UDim2.new(1, -8, 0, 18),
		Parent = centre,
	})
	local blurb = Components.label({
		Name = "Blurb",
		Text = "",
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, 0),
		Size = UDim2.new(1, -8, 0, 40),
		Parent = centre,
	})

	-- right: details
	local right = make(
		"Frame",
		{
			Name = "Right",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 400, 1, 0),
			Parent = parent,
		}
	)
	local detailPanel =
		make("Frame", { Name = "Details", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = right })
	Components.list(detailPanel, { Padding = UDim.new(0, 10) })
	local stats: { [string]: StatRow } = {}
	for index, stat in GarageViews.STATS do
		local row = make(
			"Frame",
			{
				Name = "Stat_" .. stat.key,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 36),
				LayoutOrder = index,
				Parent = detailPanel,
			}
		)
		small({ Name = "Label", Text = stat.label, Size = UDim2.new(1, -120, 0, 16), Parent = row })
		local value = Components.label({
			Name = "Value",
			Text = "",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -56, 0, 0),
			Size = UDim2.fromOffset(60, 16),
			Parent = row,
		})
		local delta = Components.label({
			Name = "Delta",
			Text = "",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Small,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(50, 16),
			Parent = row,
		})
		local bar = Components.bar({
			Name = "Bar",
			color = Color.Accent,
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 8),
			Parent = row,
		})
		stats[stat.key] = { bar = bar, value = value, delta = delta }
	end
	local specs = Components.label({
		Name = "Specs",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, 0, 0, 84),
		LayoutOrder = 10,
		Parent = detailPanel,
	})
	local gate = Components.label({
		Name = "Gate",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Body,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 11,
		Parent = detailPanel,
	})
	local buy = Components.button({
		Name = "Buy",
		text = "BUY",
		style = "success",
		Size = UDim2.new(1, 0, 0, 52),
		LayoutOrder = 12,
		Parent = detailPanel,
	})
	local selectButton = Components.button({
		Name = "Select",
		text = "SET AS ACTIVE",
		style = "primary",
		Size = UDim2.new(1, 0, 0, 52),
		LayoutOrder = 13,
		Parent = detailPanel,
	})
	local customize = Components.button({
		Name = "Customize",
		text = "CUSTOMIZE",
		style = "secondary",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 14,
		Parent = detailPanel,
	})
	local message = small({
		Name = "Message",
		Text = "",
		TextColor3 = Color.Warning,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 36),
		LayoutOrder = 15,
		Parent = detailPanel,
	})

	-- right: customization
	local customPanel = make(
		"Frame",
		{ Name = "Custom", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = right }
	)
	local slotRow = make("ScrollingFrame", {
		Name = "Slots",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 42),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 3,
		Parent = customPanel,
	})
	Components.list(slotRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) })
	local slotTabs: { TextButton } = {}
	for index = 1, GarageViews.SLOT_TABS do
		local tab = tabButton(slotRow, "Slot" .. index, "", index, 96)
		tab.Visible = false
		slotTabs[index] = tab
	end
	local itemList = make("ScrollingFrame", {
		Name = "Items",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0.5, -50),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		Parent = customPanel,
	})
	Components.list(itemList, { Padding = UDim.new(0, 4) })
	local items: { ItemRow } = {}
	for index = 1, GarageViews.ITEM_ROWS do
		local button = make("TextButton", {
			Name = "Item" .. index,
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Size = UDim2.new(1, -8, 0, 40),
			LayoutOrder = index,
			Visible = false,
			Selectable = true,
			AutoLocalize = false,
			Parent = itemList,
		})
		Components.corner(button, Theme.Radius.s)
		local itemName = Components.label({
			Name = "Name",
			Text = "",
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Label,
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -170, 1, 0),
			Parent = button,
		})
		local price = Components.label({
			Name = "Price",
			Text = "",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Small,
			TextColor3 = Color.Success,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -86, 0, 0),
			Size = UDim2.fromOffset(80, 40),
			Parent = button,
		})
		local state = small({
			Name = "State",
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 0),
			Size = UDim2.fromOffset(74, 40),
			Parent = button,
		})
		items[index] = { button = button, name = itemName, price = price, state = state }
	end
	local cartFrame = make(
		"Frame",
		{
			Name = "Cart",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0.5, -10),
			Parent = customPanel,
		}
	)
	Components.list(cartFrame, { Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Bottom })
	small({
		Name = "CartCaption",
		Text = "CART",
		TextColor3 = Color.Accent,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = cartFrame,
	})
	local cart: { CartRow } = {}
	for index = 1, GarageViews.CART_ROWS do
		local row = make(
			"Frame",
			{
				Name = "CartLine" .. index,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 20),
				LayoutOrder = 1 + index,
				Visible = false,
				Parent = cartFrame,
			}
		)
		local cartName = Components.label({
			Name = "Name",
			Text = "",
			TextSize = Theme.TextSize.Label,
			Size = UDim2.new(1, -100, 1, 0),
			Parent = row,
		})
		local cartPrice = Components.label({
			Name = "Price",
			Text = "",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.Success,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(100, 20),
			Parent = row,
		})
		cart[index] = { frame = row, name = cartName, price = cartPrice }
	end
	local cartTotal = Components.label({
		Name = "Total",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 20,
		Parent = cartFrame,
	})
	local plateRow = make(
		"Frame",
		{
			Name = "PlateRow",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 21,
			Parent = cartFrame,
		}
	)
	local plateBox = make("TextBox", {
		Name = "Plate",
		Text = "",
		PlaceholderText = "PLATE TEXT",
		ClearTextOnFocus = false,
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.Black,
		PlaceholderColor3 = Color3.fromRGB(110, 110, 110),
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -150, 1, 0),
		AutoLocalize = false,
		Parent = plateRow,
	})
	Components.corner(plateBox, Theme.Radius.s)
	local plateApply = Components.button({
		Name = "PlateApply",
		text = "SET PLATE",
		style = "secondary",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 140, 1, 0),
		Parent = plateRow,
	})
	local buttons = make(
		"Frame",
		{
			Name = "CartButtons",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 48),
			LayoutOrder = 22,
			Parent = cartFrame,
		}
	)
	Components.list(
		buttons,
		{
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 6),
		}
	)
	local revert =
		Components.button({ Name = "Revert", text = "REVERT ALL", style = "ghost", LayoutOrder = 1, Parent = buttons })
	local checkout = Components.button({
		Name = "Checkout",
		text = "BUY & APPLY",
		style = "success",
		LayoutOrder = 2,
		Parent = buttons,
	})
	local doneCustom =
		Components.button({ Name = "Done", text = "DONE", style = "secondary", LayoutOrder = 3, Parent = buttons })

	return {
		credits = credits,
		tiers = tiers,
		cards = cards,
		viewport = viewport,
		camera = camera,
		name = name,
		class = class,
		blurb = blurb,
		stats = stats,
		specs = specs,
		gate = gate,
		buy = buy,
		selectButton = selectButton,
		customize = customize,
		detailPanel = detailPanel,
		customPanel = customPanel,
		slotTabs = slotTabs,
		items = items,
		cart = cart,
		cartTotal = cartTotal,
		checkout = checkout,
		revert = revert,
		doneCustom = doneCustom,
		plateBox = plateBox,
		plateApply = plateApply,
		message = message,
	}
end

return GarageViews
