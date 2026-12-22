--!strict
--[[
	GarageCustomViews — the customization side of the garage (right column
	while customizing): heavy italic category tabs, item tiles in a two-wide
	grid (name, price, state), the cart with its total, the plate box and
	REVERT ALL / BUY & APPLY / DONE. Built once; GarageUiController fills it.

		local custom = GarageCustomViews.build(rightColumn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Types = require(Shared.Types)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local GarageCustomViews = {}

GarageCustomViews.ITEM_ROWS = 12
GarageCustomViews.CART_ROWS = 6
GarageCustomViews.SLOT_TABS = 20
GarageCustomViews.TILE_HEIGHT = 58 -- item tiles: names cut off -> raise

export type ItemRow = { button: TextButton, name: TextLabel, price: TextLabel, state: TextLabel }
export type CartRow = { frame: Frame, name: TextLabel, price: TextLabel }

export type View = {
	panel: Frame,
	slotTabs: { TextButton },
	items: { ItemRow },
	cart: { CartRow },
	cartTotal: TextLabel,
	checkout: TextButton,
	revert: TextButton,
	doneCustom: TextButton,
	plateBox: TextBox,
	plateApply: TextButton,
}

local function small(props: { [string]: any }): TextLabel
	local base: { [string]: any } =
		{ FontFace = Theme.Font.BodyBold, TextSize = Theme.TextSize.Small, TextColor3 = Color.TextDim }
	for key, value in props do
		base[key] = value
	end
	return Components.label(base)
end

-- Category / filter tab: heavy italic caps on dark glass; the selected one
-- is painted by the controller (GarageCustomViews.setTab).
function GarageCustomViews.tab(parent: Instance, name: string, text: string, order: number, width: number): TextButton
	local button = Components.button({
		Name = name,
		text = text,
		style = "outline",
		Size = UDim2.fromOffset(width, 44),
		LayoutOrder = order,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = Theme.TextSize.Small
	label.FontFace = Theme.Font.HeadingHeavy
	return button
end

-- Paints a tab as selected (deep blue, white text) or not (dark, dim text).
function GarageCustomViews.setTab(button: TextButton, selected: boolean)
	local fill = if selected then Color.ProgressDeep else Theme.ButtonFill.outline
	if button.BackgroundColor3 ~= fill then
		button.BackgroundColor3 = fill
		button.BackgroundTransparency = if selected then 0 else 0.15
		local label = button:FindFirstChild("Label") :: TextLabel?
		if label then
			label.TextColor3 = if selected then Color.White else Color.TextDim
		end
	end
end

function GarageCustomViews.build(parent: Instance): View
	local panel = make("Frame", {
		Name = "Custom",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = parent,
	})
	local slotRow = make("ScrollingFrame", {
		Name = "Slots",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 52),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 3,
		Parent = panel,
	})
	Components.list(slotRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) })
	local slotTabs: { TextButton } = {}
	for index = 1, GarageCustomViews.SLOT_TABS do
		local tab = GarageCustomViews.tab(slotRow, "Slot" .. index, "", index, 128)
		tab.Visible = false
		slotTabs[index] = tab
	end

	local itemList = make("ScrollingFrame", {
		Name = "Items",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0.55, -60),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		Parent = panel,
	})
	make("UIGridLayout", {
		CellSize = UDim2.new(0.5, -6, 0, GarageCustomViews.TILE_HEIGHT),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = itemList,
	})
	local items: { ItemRow } = {}
	for index = 1, GarageCustomViews.ITEM_ROWS do
		local button = make("TextButton", {
			Name = "Item" .. index,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Visible = false,
			Selectable = true,
			AutoLocalize = false,
			Parent = itemList,
		})
		Components.corner(button, Theme.Radius.m)
		local rim = Components.stroke(button, Color.Stroke, 0.86)
		Components.hover(button, rim)
		local itemName = Components.label({
			Name = "Name",
			Text = "",
			FontFace = Theme.Font.HeadingHeavy,
			TextSize = Theme.TextSize.Label,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 24),
			Parent = button,
		})
		local price = Components.label({
			Name = "Price",
			Text = "",
			FontFace = Theme.Font.Number,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.Money,
			Position = UDim2.fromOffset(12, 30),
			Size = UDim2.new(0.5, -12, 0, 20),
			Parent = button,
		})
		local state = small({
			Name = "State",
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 30),
			Size = UDim2.new(0.5, -12, 0, 20),
			Parent = button,
		})
		items[index] = { button = button, name = itemName, price = price, state = state }
	end

	local cartFrame = make("Frame", {
		Name = "Cart",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.45, -10),
		Parent = panel,
	})
	Components.list(cartFrame, { Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Bottom })
	small({
		Name = "CartCaption",
		Text = "CART",
		FontFace = Theme.Font.HeadingHeavy,
		TextColor3 = Color.TextDim,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = cartFrame,
	})
	local cart: { CartRow } = {}
	for index = 1, GarageCustomViews.CART_ROWS do
		local row = make("Frame", {
			Name = "CartLine" .. index,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 1 + index,
			Visible = false,
			Parent = cartFrame,
		})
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
			FontFace = Theme.Font.Number,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.Money,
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
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 20,
		Parent = cartFrame,
	})
	local plateRow = make("Frame", {
		Name = "PlateRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 21,
		Parent = cartFrame,
	})
	local plateBox = make("TextBox", {
		Name = "Plate",
		Text = "",
		PlaceholderText = "PLATE TEXT",
		ClearTextOnFocus = false,
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.Black,
		PlaceholderColor3 = Color3.fromRGB(96, 98, 104),
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -170, 1, 0),
		AutoLocalize = false,
		Parent = plateRow,
	})
	Components.corner(plateBox, Theme.Radius.s)
	local plateApply = Components.button({
		Name = "PlateApply",
		text = "SET PLATE",
		style = "outline",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 160, 1, 0),
		Parent = plateRow,
	})
	local buttons = make("Frame", {
		Name = "CartButtons",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 56),
		LayoutOrder = 22,
		Parent = cartFrame,
	})
	Components.list(buttons, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalFlex = Enum.UIFlexAlignment.Fill,
		Padding = UDim.new(0, 8),
	})
	local revert = Components.button({
		Name = "Revert",
		text = "REVERT ALL",
		style = "outline",
		LayoutOrder = 1,
		Parent = buttons,
	})
	local checkout = Components.button({
		Name = "Checkout",
		text = "BUY & APPLY",
		style = "go",
		Size = UDim2.new(0, 100, 1, 0),
		LayoutOrder = 2,
		Parent = buttons,
	})
	local doneCustom = Components.button({
		Name = "Done",
		text = "DONE",
		style = "outline",
		Size = UDim2.new(0, 100, 1, 0),
		LayoutOrder = 3,
		Parent = buttons,
	})

	return {
		panel = panel,
		slotTabs = slotTabs,
		items = items,
		cart = cart,
		cartTotal = cartTotal,
		checkout = checkout,
		revert = revert,
		doneCustom = doneCustom,
		plateBox = plateBox,
		plateApply = plateApply,
	}
end

export type State = {
	slotId: string?,
	slotIds: { string },
	itemIds: { string? },
	draft: Types.Loadout,
	cart: { string },
	owns: (itemId: string) -> boolean,
}

-- Fills the panel for `def`: slot tabs, the selected slot's items with
-- their state, the cart and its total. Rewrites state.slotIds / itemIds and
-- returns the selected slot.
function GarageCustomViews.render(
	v: View,
	def: VehicleCatalog.VehicleDef,
	p: Types.PublicProfile?,
	state: State
): string?
	local slotIds, itemIds, draft, cart = state.slotIds, state.itemIds, state.draft, state.cart
	table.clear(slotIds)
	for _, slot in Customization.slots do
		if table.find(def.slots, slot.id) then
			table.insert(slotIds, slot.id)
		end
	end
	local slotId = state.slotId
	if slotId == nil or not table.find(slotIds, slotId) then
		slotId = slotIds[1]
	end
	for index, tab in v.slotTabs do
		local id = slotIds[index]
		tab.Visible = id ~= nil
		if id then
			local name = id
			for _, slot in Customization.slots do
				if slot.id == id then
					name = slot.name
				end
			end
			Components.setButton(tab, string.upper(name))
			GarageCustomViews.setTab(tab, id == slotId)
		end
	end
	local list = if slotId then Customization.itemsForSlot(slotId, def) else {}
	for index, row in v.items do
		local item = list[index]
		itemIds[index] = if item then item.id else nil
		row.button.Visible = item ~= nil
		if item then
			row.name.Text = item.name
			row.price.Text = if item.price > 0 then Format.credits(item.price) else "FREE"
			local equipped = slotId ~= nil and draft[slotId] == item.id
			local text = ""
			if equipped then
				text = "EQUIPPED"
			elseif state.owns(item.id) then
				text = "OWNED"
			elseif item.passKey and not (p and p.passes[item.passKey]) then
				text = "PASS"
			elseif p and p.rank < item.unlockRank then
				text = "RANK " .. item.unlockRank
			end
			row.state.Text = text
			row.state.TextColor3 = if equipped then Color.White else Color.TextDim
			row.button.BackgroundColor3 = if equipped then Color.ProgressDeep else Color.PanelRaised
			row.button.BackgroundTransparency = if equipped then 0 else 0.1
		end
	end
	local total = 0
	for index, row in v.cart do
		local itemId = cart[index]
		local item = if itemId then Customization.getItem(itemId) else nil
		row.frame.Visible = item ~= nil
		if item then
			row.name.Text = item.name
			row.price.Text = Format.credits(item.price)
		end
	end
	for _, itemId in cart do
		local item = Customization.getItem(itemId)
		if item then
			total += item.price
		end
	end
	v.cartTotal.Text = if #cart > 0 then "TOTAL  " .. Format.credits(total) else "CART EMPTY"
	v.cartTotal.TextColor3 = if p and total > p.credits then Theme.readable(Color.Danger) else Color.Text
	Components.setButton(v.checkout, if #cart > 0 then "BUY & APPLY" else "APPLY")
	return slotId
end

return GarageCustomViews
