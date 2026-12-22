--!strict
--[[
	MenuViews — the main / pause menu layout:

		backdrop(parent)   full-bleed vignette + left gradient for legibility
		                   over the cinematic camera (its own unscaled layer)
		main(parent)       title block, the button column (Patrol / Modes / Squad /
		                   Garage / Career / Settings / Resume / Return to station),
		                   status line, and the officer card (rank, XP bar,
		                   credits, active vehicle)
		screenShell(parent, name, title)  a full-screen page with a header,
		                   a Back button and a content frame (career, etc.)
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local MenuViews = {}

function MenuViews.backdrop(parent: Instance): Frame
	local frame = make("Frame", {
		Name = "Backdrop",
		BackgroundColor3 = Color.Black,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	make("UIGradient", {
		Rotation = 0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = frame,
	})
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
}

MenuViews.BUTTONS = {
	{ id = "Resume", text = "RESUME", style = "primary" },
	{ id = "Patrol", text = "PATROL", style = "primary" },
	{ id = "Modes", text = "MODES", style = "secondary" }, -- (added by modes)
	{ id = "Squad", text = "SQUAD", style = "secondary" }, -- (added by modes)
	{ id = "Garage", text = "GARAGE", style = "secondary" },
	{ id = "Career", text = "CAREER FILE", style = "secondary" },
	{ id = "Settings", text = "SETTINGS", style = "secondary" },
	{ id = "Station", text = "RETURN TO STATION", style = "ghost" },
}

function MenuViews.main(parent: Instance): Main
	local frame = make("Frame", {
		Name = "Main",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	local column = make("Frame", {
		Name = "Column",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 120, 0.5, 0),
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = frame,
	})
	Components.list(column, { Padding = UDim.new(0, Theme.Space.m) })
	local title = Components.label({
		Name = "Title",
		Text = "PATROLRIDER",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 84,
		Size = UDim2.new(1, 0, 0, 86),
		LayoutOrder = 1,
		Parent = column,
	})
	Components.textStroke(title, 0.6)
	local subtitle = Components.label({
		Name = "Subtitle",
		Text = "MERIDIAN HIGHWAY PATROL",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.Accent,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 2,
		Parent = column,
	})
	-- a thin red / blue rule under the title: the lightbar colours
	local rule = make(
		"Frame",
		{ Name = "Rule", BackgroundTransparency = 1, Size = UDim2.fromOffset(220, 4), LayoutOrder = 3, Parent = column }
	)
	make(
		"Frame",
		{ BackgroundColor3 = Color.EmergencyRed, BorderSizePixel = 0, Size = UDim2.fromScale(0.5, 1), Parent = rule }
	)
	make("Frame", {
		BackgroundColor3 = Color.EmergencyBlue,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		Parent = rule,
	})
	make(
		"Frame",
		{ Name = "Gap", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 18), LayoutOrder = 4, Parent = column }
	)

	local buttons: { [string]: TextButton } = {}
	local order: { string } = {}
	for index, def in MenuViews.BUTTONS do
		local button = Components.button({
			Name = def.id,
			text = def.text,
			style = def.style,
			Size = UDim2.fromOffset(360, if def.style == "primary" then 58 else 48),
			LayoutOrder = 10 + index,
			Parent = column,
		})
		local label = button:FindFirstChild("Label") :: TextLabel
		label.TextSize = if def.style == "primary" then Theme.TextSize.Heading else Theme.TextSize.Body
		buttons[def.id] = button
		table.insert(order, def.id)
	end
	local status = Components.label({
		Name = "Status",
		Text = "",
		TextColor3 = Color.TextDim,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 40,
		Parent = column,
	})

	-- officer card, bottom right
	local card = Components.panel({
		Name = "Officer",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -48, 1, -48),
		Size = UDim2.fromOffset(380, 150),
		Parent = frame,
	})
	Components.padding(card, Theme.Space.l, Theme.Space.m)
	Components.label({
		Name = "Caption",
		Text = "OFFICER",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		Size = UDim2.new(1, 0, 0, 16),
		Parent = card,
	})
	local rank = Components.label({
		Name = "Rank",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Heading,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = card,
	})
	local xp = Components.bar({
		Name = "Xp",
		color = Color.Accent,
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
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Success,
		Position = UDim2.fromOffset(0, 86),
		Size = UDim2.new(0.5, 0, 0, 28),
		Parent = card,
	})
	local vehicle = Components.label({
		Name = "Vehicle",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 92),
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
	}
end

export type Shell = { frame: Frame, title: TextLabel, back: TextButton, content: Frame }

-- A full-screen page: dark panel inset from the edges, header + Back.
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
	local title = Components.label({
		Name = "Title",
		Text = titleText,
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		Size = UDim2.new(1, -200, 0, 40),
		Parent = frame,
	})
	local back = Components.button({
		Name = "Back",
		text = "BACK",
		style = "ghost",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(160, 40),
		Parent = frame,
	})
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 1, -56),
		Parent = frame,
	})
	return { frame = frame, title = title, back = back, content = content }
end

return MenuViews
