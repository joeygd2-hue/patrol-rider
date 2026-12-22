--!strict
--[[
	MenuViews — the main / pause menu over the live car scene (UI/MenuScene),
	laid out like the owner's reference:

		backdrop(parent)   full-bleed dark bands at the top (logo) and bottom
		                   (buttons) so text reads over any scene
		main(parent)       everything is plain text on the scene except one
		                   lime button. Logo top left; officer (rank, XP line,
		                   credits, car) and quick links (DAILY, MODES, SQUAD)
		                   top right; along the bottom:
		                     main   GARAGE  CAREER  CONTROLS  SETTINGS   [PATROL]
		                     pause  the same + STATION                   [RESUME]
		screenShell(parent, name, title)  a full-screen page: title, BACK, a
		                   content frame
]]

local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local MenuViews = {}

MenuViews.EDGE = 64 -- distance of the logo, links and button row from the screen edge
MenuViews.ROW_BOTTOM = 52 -- button row's gap to the bottom edge
MenuViews.ROW_HEIGHT = 56 -- secondary buttons in the row
MenuViews.GO_HEIGHT = 68 -- the PATROL / RESUME button
MenuViews.ROW_GAP = 4
MenuViews.LINK_WIDTH = 124

function MenuViews.backdrop(parent: Instance): Frame
	local frame = make("Frame", {
		Name = "Backdrop",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	-- a dark band fading out from one edge (rotation: 90 top, -90 bottom, 0 left)
	local function band(name: string, rotation: number, anchor: Vector2, size: UDim2, strength: number)
		local shade = make("Frame", {
			Name = name,
			BackgroundColor3 = Color.Scrim,
			BorderSizePixel = 0,
			AnchorPoint = anchor,
			Position = UDim2.fromScale(anchor.X, anchor.Y),
			Size = size,
			Parent = frame,
		})
		make("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, strength),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = shade,
		})
	end
	-- logo hard to read -> lower the Top strength; buttons hard to read -> lower Bottom
	band("Top", 90, Vector2.new(0, 0), UDim2.fromScale(1, 0.34), 0.15)
	band("Bottom", -90, Vector2.new(0, 1), UDim2.fromScale(1, 0.4), 0.05)
	band("Left", 0, Vector2.new(0, 0), UDim2.fromScale(0.45, 1), 0.45)
	return frame
end

export type Main = {
	frame: Frame,
	title: TextLabel,
	subtitle: TextLabel,
	buttons: { [string]: TextButton },
	order: { string },
	status: TextLabel,
	rank: TextLabel,
	xp: Components.Bar,
	xpText: TextLabel,
	credits: TextLabel,
	vehicle: TextLabel,
	dailyBadge: TextLabel,
}

-- `place`: "row" (bottom row, left to right by `slot`) or "link" (top right).
MenuViews.BUTTONS = {
	{ id = "Resume", text = "RESUME", style = "go", place = "row", slot = 9 },
	{ id = "Patrol", text = "PATROL", style = "go", place = "row", slot = 9 },
	{ id = "Garage", text = "GARAGE", style = "text", place = "row", slot = 1 },
	{ id = "Career", text = "CAREER", style = "text", place = "row", slot = 2 },
	{ id = "Controls", text = "CONTROLS", style = "text", place = "row", slot = 3 },
	{ id = "Settings", text = "SETTINGS", style = "text", place = "row", slot = 4 },
	{ id = "Station", text = "STATION", style = "text", place = "row", slot = 5 },
	{ id = "Daily", text = "DAILY", style = "text", place = "link", slot = 1, icon = "daily" },
	{ id = "Modes", text = "MODES", style = "text", place = "link", slot = 2, icon = "modes" }, -- (added by modes)
	{ id = "Squad", text = "SQUAD", style = "text", place = "link", slot = 3, icon = "squad" }, -- (added by modes)
}

local function rowButton(def: { [string]: any }, parent: Instance): TextButton
	local go = def.style == "go"
	local button = Components.button({
		Name = def.id,
		text = def.text,
		style = def.style,
		Size = UDim2.fromOffset(if go then 320 else 168, if go then MenuViews.GO_HEIGHT else MenuViews.ROW_HEIGHT),
		LayoutOrder = def.slot,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = if go then 32 else 22
	return button
end

local function linkButton(def: { [string]: any }, parent: Instance): TextButton
	local button = Components.button({
		Name = def.id,
		text = def.text,
		style = def.style,
		Size = UDim2.fromOffset(MenuViews.LINK_WIDTH, 46),
		LayoutOrder = def.slot,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = Theme.TextSize.Label
	Icons.make(def.icon, { Name = "Icon", size = 18, color = Color.Text, LayoutOrder = 0, Parent = button })
	return button
end

function MenuViews.main(parent: Instance): Main
	local edge = MenuViews.EDGE
	local frame = make("Frame", {
		Name = "Main",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})

	-- logo, top left
	local brand = make("Frame", {
		Name = "Brand",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(edge, 48),
		Size = UDim2.fromOffset(620, 110),
		Parent = frame,
	})
	local title = Components.label({
		Name = "Title",
		Text = "PATROLRIDER",
		FontFace = Theme.Font.Brand,
		TextSize = Theme.TextSize.Logo,
		Size = UDim2.new(1, 0, 0, 70),
		Parent = brand,
	})
	local subtitle = Components.label({
		Name = "Subtitle",
		Text = "MERIDIAN HIGHWAY PATROL",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(4, 74),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = brand,
	})

	-- quick links, top right
	local links = make("Frame", {
		Name = "Links",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -edge + 16, 0, 146),
		Size = UDim2.fromOffset(3 * MenuViews.LINK_WIDTH, 46),
		Parent = frame,
	})
	Components.list(links, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 0),
	})

	-- bottom row: text on the left, the lime button on the right
	local row = make("Frame", {
		Name = "Row",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, edge - 26, 1, -MenuViews.ROW_BOTTOM),
		Size = UDim2.new(1, -2 * edge - 340, 0, MenuViews.GO_HEIGHT),
		Parent = frame,
	})
	Components.list(row, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, MenuViews.ROW_GAP),
	})

	local buttons: { [string]: TextButton } = {}
	local order: { string } = {}
	for _, def in MenuViews.BUTTONS do
		if def.place == "link" then
			buttons[def.id] = linkButton(def, links)
		elseif def.style == "go" then
			local go = rowButton(def, frame)
			go.AnchorPoint = Vector2.new(1, 1)
			go.Position = UDim2.new(1, -edge, 1, -MenuViews.ROW_BOTTOM)
			buttons[def.id] = go
		else
			buttons[def.id] = rowButton(def, row)
		end
		table.insert(order, def.id)
	end
	-- an unclaimed-orders count on DAILY
	local dailyBadge = Components.label({
		Name = "Badge",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.Money,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(22, 22),
		Visible = false,
		ZIndex = 3,
		Parent = buttons.Daily,
	})
	Components.corner(dailyBadge, 11)

	local status = Components.label({
		Name = "Status",
		Text = "",
		TextColor3 = Color.TextDim,
		TextSize = Theme.TextSize.Body,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, edge, 1, -(MenuViews.ROW_BOTTOM + MenuViews.GO_HEIGHT + 14)),
		Size = UDim2.fromOffset(1000, 26),
		Parent = frame,
	})
	Components.textStroke(status, 0.5)

	-- officer, top right: rank and car, credits, a thin XP line
	local card = make("Frame", {
		Name = "Officer",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -edge, 0, 52),
		Size = UDim2.fromOffset(420, 90),
		Parent = frame,
	})
	local function line(name: string, y: number, height: number, props: { [string]: any }): TextLabel
		props.Name = name
		props.Text = ""
		props.Position = UDim2.fromOffset(0, y)
		props.Size = UDim2.new(1, 0, 0, height)
		props.Parent = card
		return Components.label(props)
	end
	local rank = line("Rank", 0, 28, { FontFace = Theme.Font.HeadingUpright, TextSize = Theme.TextSize.Heading })
	local credits = line("Credits", 0, 28, {
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Money,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local xp = Components.bar({
		Name = "Xp",
		color = Color.Text,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 0, 4),
		radius = 1,
		Parent = card,
	})
	local xpText = line("XpText", 50, 20, { TextSize = Theme.TextSize.Label, TextColor3 = Color.TextDim })
	local vehicle = line("Vehicle", 50, 20, {
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return {
		frame = frame,
		title = title,
		subtitle = subtitle,
		buttons = buttons,
		order = order,
		status = status,
		rank = rank,
		xp = xp,
		xpText = xpText,
		credits = credits,
		vehicle = vehicle,
		dailyBadge = dailyBadge,
	}
end

export type Shell = { frame: Frame, title: TextLabel, back: TextButton, content: Frame }

-- A full-screen page: a flat dark surface inset from the edges, title top
-- left, BACK top right.
function MenuViews.screenShell(parent: Instance, name: string, titleText: string): Shell
	local frame = Components.panel({
		Name = name,
		night = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -96, 1, -96),
		Visible = false,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.xxl, Theme.Space.xl)
	local title = Components.title({
		Name = "Title",
		Text = titleText,
		Size = UDim2.new(1, -200, 0, 40),
		Parent = frame,
	})
	local back = Components.button({
		Name = "Back",
		text = "BACK",
		style = "secondary",
		key = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(150, 48), -- >= 44 for thumbs
		Parent = frame,
	})
	Icons.make("back", { Name = "Icon", size = 16, color = Color.White, LayoutOrder = 0, Parent = back })
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 1, -60),
		Parent = frame,
	})
	return { frame = frame, title = title, back = back, content = content }
end

return MenuViews
