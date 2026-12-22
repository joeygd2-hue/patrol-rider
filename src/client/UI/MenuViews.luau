--!strict
--[[
	MenuViews — the main / pause menu over the live car scene (UI/MenuScene),
	laid out like the owner's reference:

		backdrop(parent)   full-bleed dark bands at the top (logo) and bottom
		                   (buttons) so text reads over any scene
		main(parent)       logo top left (chrome heavy italic + lightbar
		                   stripe), quick links top right (DAILY, MODES, SQUAD),
		                   the officer card under them, a status line, and ONE
		                   row of big buttons along the bottom:
		                     main   SETTINGS  CONTROLS  CAREER  GARAGE  [PATROL]
		                     pause  STATION  SETTINGS  CONTROLS  CAREER  GARAGE  [RESUME]
		                   PATROL / RESUME is the lime go button.
		screenShell(parent, name, title)  a full-screen page: title with the
		                   lightbar stripe, a red BACK pill, a content frame
]]

local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local MenuViews = {}

MenuViews.EDGE = 64 -- distance of the logo, links and button row from the screen edge
MenuViews.ROW_BOTTOM = 56 -- button row's gap to the bottom edge
MenuViews.ROW_HEIGHT = 72 -- secondary buttons in the row
MenuViews.GO_HEIGHT = 84 -- the PATROL / RESUME button
MenuViews.ROW_GAP = 16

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
	{ id = "Garage", text = "GARAGE", style = "outline", place = "row", slot = 5 },
	{ id = "Career", text = "CAREER", style = "outline", place = "row", slot = 4 },
	{ id = "Controls", text = "CONTROLS", style = "outline", place = "row", slot = 3 },
	{ id = "Settings", text = "SETTINGS", style = "outline", place = "row", slot = 2 },
	{ id = "Station", text = "STATION", style = "outline", place = "row", slot = 1 },
	{ id = "Daily", text = "DAILY", style = "outline", place = "link", slot = 1, icon = "daily" },
	{ id = "Modes", text = "MODES", style = "outline", place = "link", slot = 2, icon = "modes" }, -- (added by modes)
	{ id = "Squad", text = "SQUAD", style = "outline", place = "link", slot = 3, icon = "squad" }, -- (added by modes)
}

local function rowButton(def: { [string]: any }, parent: Instance): TextButton
	local go = def.style == "go"
	local button = Components.button({
		Name = def.id,
		text = def.text,
		style = def.style,
		Size = UDim2.fromOffset(if go then 380 else 200, if go then MenuViews.GO_HEIGHT else MenuViews.ROW_HEIGHT),
		LayoutOrder = def.slot,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = if go then 38 else Theme.TextSize.Heading
	if def.id == "Station" then
		label.TextColor3 = Color.Danger
	end
	if go then
		Icons.make("patrol", { Name = "Icon", size = 30, color = Color.TextOnLight, LayoutOrder = 0, Parent = button })
	end
	return button
end

local function linkButton(def: { [string]: any }, parent: Instance): TextButton
	local button = Components.button({
		Name = def.id,
		text = def.text,
		style = def.style,
		Size = UDim2.fromOffset(150, 46),
		LayoutOrder = def.slot,
		Parent = parent,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.TextSize = Theme.TextSize.Label
	Icons.make(def.icon, { Name = "Icon", size = 20, color = Color.Text, LayoutOrder = 0, Parent = button })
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
		Position = UDim2.fromOffset(edge, 44),
		Size = UDim2.fromOffset(760, 160),
		Parent = frame,
	})
	local title = Components.label({
		Name = "Title",
		Text = "PATROLRIDER",
		FontFace = Theme.Font.Brand,
		TextSize = Theme.TextSize.Logo,
		Size = UDim2.new(1, 0, 0, 100),
		Parent = brand,
	})
	make("UIGradient", { Rotation = 90, Color = Theme.Gradient.Chrome, Parent = title })
	Components.textStroke(title, 0.35)
	Components.stripe({ Position = UDim2.fromOffset(6, 104), Size = UDim2.fromOffset(420, 5), Parent = brand })
	local subtitle = Components.label({
		Name = "Subtitle",
		Text = "MERIDIAN HIGHWAY PATROL",
		FontFace = Theme.Font.HeadingUpright,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(6, 118),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = brand,
	})

	-- quick links, top right
	local links = make("Frame", {
		Name = "Links",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -edge, 0, 52),
		Size = UDim2.fromOffset(3 * 150 + 2 * 12, 46),
		Parent = frame,
	})
	Components.list(links, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 12),
	})

	-- bottom row
	local row = make("Frame", {
		Name = "Row",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -MenuViews.ROW_BOTTOM),
		Size = UDim2.new(1, -2 * edge, 0, MenuViews.GO_HEIGHT),
		Parent = frame,
	})
	Components.list(row, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, MenuViews.ROW_GAP),
	})

	local buttons: { [string]: TextButton } = {}
	local order: { string } = {}
	for _, def in MenuViews.BUTTONS do
		buttons[def.id] = if def.place == "link" then linkButton(def, links) else rowButton(def, row)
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
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -(MenuViews.ROW_BOTTOM + MenuViews.GO_HEIGHT + 14)),
		Size = UDim2.fromOffset(1000, 26),
		Parent = frame,
	})
	Components.textStroke(status, 0.5)

	-- officer card, top right under the links
	local card = Components.panel({
		Name = "Officer",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -edge, 0, 52 + 46 + 14),
		Size = UDim2.fromOffset(3 * 150 + 2 * 12, 132),
		Parent = frame,
	})
	Components.padding(card, Theme.Space.l, Theme.Space.m)
	Components.caption({ Name = "Caption", Text = "OFFICER", Size = UDim2.new(1, 0, 0, 16), Parent = card })
	local rank = Components.label({
		Name = "Rank",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Heading,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = card,
	})
	local xp = Components.bar({
		Name = "Xp",
		color = Color.Progress,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 6),
		Parent = card,
	})
	local xpText = Components.label({
		Name = "XpText",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = card,
	})
	local credits = Components.label({
		Name = "Credits",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Money,
		Position = UDim2.fromOffset(0, 82),
		Size = UDim2.new(0.5, 0, 0, 28),
		Parent = card,
	})
	local vehicle = Components.label({
		Name = "Vehicle",
		Text = "",
		FontFace = Theme.Font.Heading,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 86),
		Size = UDim2.new(0.5, 0, 0, 22),
		Parent = card,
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

-- A full-screen page: dark glass inset from the edges, a heavy italic
-- title over the lightbar stripe, a red BACK pill top right.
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
	Components.stripe({ Position = UDim2.fromOffset(2, 42), Size = UDim2.fromOffset(180, 3), Parent = frame })
	local back = Components.button({
		Name = "Back",
		text = "BACK",
		style = "danger",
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
