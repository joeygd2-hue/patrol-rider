--!strict
--[[
	TutorialViews — the guided first shift's screens, from the UI kit:

		card(parent)        instruction card under the minimap: STEP n / 6,
		                    step pips, title, body, the key to press, the
		                    extra hint (after a while), SKIP
		graduation(parent)  ACADEMY COMPLETE card: bonus, shift stats, the
		                    garage hint, GARAGE / CONTINUE PATROL
		banner(parent)      main-menu note for a new recruit: PATROL starts
		                    the guided first shift
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local MenuViews = require(script.Parent.MenuViews)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local TutorialViews = {}

TutorialViews.TOP = 24 + 272 + 12 -- below the minimap
TutorialViews.WIDTH = 340
TutorialViews.STAT_ROWS = 3

local function small(text: string, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
	}
	for key, value in props do
		base[key] = value
	end
	return Components.label(base)
end

export type Card = {
	frame: Frame,
	counter: TextLabel,
	pips: Glyphs.Pips,
	title: TextLabel,
	body: TextLabel,
	keyRow: Frame,
	key: TextLabel,
	keyCaption: TextLabel,
	hint: TextLabel,
	skip: TextButton,
}

function TutorialViews.card(parent: Instance, steps: number): Card
	local frame = Components.panel({
		Name = "Card",
		Position = UDim2.fromOffset(24, TutorialViews.TOP),
		Size = UDim2.fromOffset(TutorialViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Accent
	stroke.Transparency = 0.45
	Components.padding(frame, Theme.Space.l, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 6) })
	local head = make(
		"Frame",
		{ Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, Parent = frame }
	)
	local counter = small("", {
		Name = "Counter",
		FontFace = Theme.Font.BodyHeavy,
		TextColor3 = Color.Accent,
		Size = UDim2.new(0.5, 0, 1, 0),
		Parent = head,
	})
	local pips = Glyphs.pips({
		Name = "Steps",
		count = steps,
		size = 11,
		gap = 5,
		color = Color.Accent,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Parent = head,
	})
	local title = Components.label({
		Name = "Title",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Heading,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = 2,
		Parent = frame,
	})
	local body = Components.label({
		Name = "Body",
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 3,
		Parent = frame,
	})
	local keyRow = make(
		"Frame",
		{ Name = "KeyRow", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 4, Parent = frame }
	)
	Components.list(
		keyRow,
		{ FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center }
	)
	local keyCaption = small("PRESS", {
		Name = "Caption",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 1,
		Parent = keyRow,
	})
	local glyph, key = Components.keyGlyph({ text = "", LayoutOrder = 2, Parent = keyRow })
	glyph.Visible = true
	local hint = small("", {
		Name = "Hint",
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 5,
		Visible = false,
		Parent = frame,
	})
	local skip = Components.button({
		Name = "Skip",
		text = "SKIP TRAINING",
		style = "ghost",
		Size = UDim2.new(0, 160, 0, 32),
		LayoutOrder = 6,
		Parent = frame,
	})
	local skipLabel = skip:FindFirstChild("Label") :: TextLabel
	skipLabel.TextSize = Theme.TextSize.Small
	return {
		frame = frame,
		counter = counter,
		pips = pips,
		title = title,
		body = body,
		keyRow = keyRow,
		key = key,
		keyCaption = keyCaption,
		hint = hint,
		skip = skip,
	}
end

export type StatRow = { frame: Frame, label: TextLabel, value: TextLabel }

export type Graduation = {
	frame: Frame,
	caption: TextLabel,
	title: TextLabel,
	bonus: TextLabel,
	stats: { StatRow },
	garageHint: TextLabel,
	garage: TextButton,
	continue: TextButton,
}

function TutorialViews.graduation(parent: Instance): Graduation
	local frame = Components.panel({
		Name = "Graduation",
		night = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromOffset(520, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Gold
	stroke.Transparency = 0.4
	Components.padding(frame, Theme.Space.xl, Theme.Space.l)
	Components.list(frame, { Padding = UDim.new(0, 6) })
	local caption = small(
		"MERIDIAN HIGHWAY PATROL ACADEMY",
		{ Name = "Caption", TextColor3 = Color.Gold, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1, Parent = frame }
	)
	local title = Components.label({
		Name = "Title",
		Text = "ACADEMY COMPLETE",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 2,
		Parent = frame,
	})
	local bonus = Components.label({
		Name = "Bonus",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Success,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = 3,
		Parent = frame,
	})
	Components.divider({ LayoutOrder = 4, Parent = frame })
	local stats: { StatRow } = {}
	for index = 1, TutorialViews.STAT_ROWS do
		local row = make("Frame", {
			Name = "Stat" .. index,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 22),
			LayoutOrder = 4 + index,
			Visible = false,
			Parent = frame,
		})
		local label = Components.label({
			Name = "Label",
			TextSize = Theme.TextSize.Label,
			Size = UDim2.new(1, -120, 1, 0),
			Parent = row,
		})
		local value = Components.label({
			Name = "Value",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 120, 1, 0),
			Parent = row,
		})
		stats[index] = { frame = row, label = label, value = value }
	end
	Components.divider({ LayoutOrder = 20, Parent = frame })
	local garageHint = Components.label({
		Name = "GarageHint",
		Text = "",
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 21,
		Parent = frame,
	})
	local buttons = make("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 30,
		Parent = frame,
	})
	Components.list(buttons, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, Theme.Space.s) })
	local garage = Components.button({
		Name = "Garage",
		text = "GARAGE",
		style = "success",
		Size = UDim2.new(0.5, -4, 1, 0),
		LayoutOrder = 1,
		Parent = buttons,
	})
	local continue = Components.button({
		Name = "Continue",
		text = "CONTINUE PATROL",
		style = "primary",
		Size = UDim2.new(0.5, -4, 1, 0),
		LayoutOrder = 2,
		Parent = buttons,
	})
	return {
		frame = frame,
		caption = caption,
		title = title,
		bonus = bonus,
		stats = stats,
		garageHint = garageHint,
		garage = garage,
		continue = continue,
	}
end

export type Banner = { frame: Frame, title: TextLabel, body: TextLabel }

function TutorialViews.banner(parent: Instance): Banner
	local frame = Components.panel({
		Name = "Banner",
		AnchorPoint = Vector2.new(0, 1),
		-- above the menu's status line and button row, at the menu's left edge
		Position = UDim2.new(0, MenuViews.EDGE, 1, -(MenuViews.ROW_BOTTOM + MenuViews.GO_HEIGHT + 14 + 26 + 16)),
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Accent
	stroke.Transparency = 0.4
	Components.padding(frame, Theme.Space.l, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 4) })
	local title = small(
		"NEW RECRUIT",
		{ Name = "Title", FontFace = Theme.Font.BodyHeavy, TextColor3 = Color.Accent, LayoutOrder = 1, Parent = frame }
	)
	local body = Components.label({
		Name = "Body",
		Text = "PATROL starts your guided first shift: lights, radar, a stop and your first pursuit in about a minute.",
		TextWrapped = true,
		TextSize = Theme.TextSize.Label,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 2,
		Parent = frame,
	})
	return { frame = frame, title = title, body = body }
end

return TutorialViews
