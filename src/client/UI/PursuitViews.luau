--!strict
--[[
	PursuitViews — the pursuit HUD's widgets (top centre, only while a stop or
	pursuit is live) and the end-of-incident reward card:

		panel(parent)        header (mode, level pips, timer, air/units chips),
		                     Resolve bar, gap / visual meter with distance and
		                     suspect speed, LOSING SUSPECT / SEARCHING warning,
	                     and the call-out of the suspect's next move
		arrest(parent)       Arrest Progress ring, right of the panel
		secure(parent)       standstill confirm prompt / stop conclusion buttons
		gadgets(parent)      two gadget slots with cooldown rings (tappable)
		combo(parent)        Precision combo toast, centre-low, transient
		rewardCard(parent)   RewardSummary card: lines, total, grade, rank-up
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local PursuitViews = {}

PursuitViews.WIDTH = 552 -- with the arrest ring it ends where the dispatch column starts
PursuitViews.TOP = HudLayout.PURSUIT_TOP -- under the HUD rank bar and score panel
PursuitViews.REWARD_ROWS = 8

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

--------------------------------------------------------------------------
-- Main panel
--------------------------------------------------------------------------

export type Panel = {
	frame: Frame,
	mode: TextLabel,
	level: Glyphs.Pips,
	levelLabel: TextLabel,
	timer: TextLabel,
	air: Components.Chip,
	units: Components.Chip,
	resolve: Components.Bar,
	resolveValue: TextLabel,
	gap: Components.Bar,
	gapLabel: TextLabel,
	gapValue: TextLabel,
	warning: TextLabel,
	resolveLabel: TextLabel,
	move: Frame, -- coloured strip along the foot of the panel
	moveLabel: TextLabel,
}

function PursuitViews.panel(parent: Instance): Panel
	local frame = Components.panel({
		Name = "Pursuit",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, PursuitViews.TOP),
		Size = UDim2.fromOffset(PursuitViews.WIDTH, 128),
		hud = true,
		Visible = false,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Pursuit
	stroke.Transparency = 0.45
	Components.padding(frame, Theme.Space.l, Theme.Space.m)

	-- header row
	local mode = Components.label({
		Name = "Mode",
		Text = "PURSUIT",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 22,
		TextColor3 = Theme.readable(Color.Pursuit),
		Size = UDim2.fromOffset(130, 24),
		Parent = frame,
	})
	local level = Glyphs.pips({
		Name = "Level",
		count = 5,
		size = 13,
		gap = 5,
		Position = UDim2.fromOffset(132, 5),
		Parent = frame,
	})
	local levelLabel = small(
		"L1",
		{ Name = "LevelLabel", Position = UDim2.fromOffset(226, 2), Size = UDim2.fromOffset(30, 20), Parent = frame }
	)
	local timer = Components.label({
		Name = "Timer",
		Text = "0:00",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		Position = UDim2.fromOffset(262, 2),
		Size = UDim2.fromOffset(60, 20),
		Parent = frame,
	})
	local chips = make("Frame", {
		Name = "Chips",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(220, 24),
		Parent = frame,
	})
	Components.list(chips, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 6),
	})
	local air = Components.chip({
		Name = "Air",
		text = "AIR",
		color = Color.Accent,
		LayoutOrder = 1,
		Visible = false,
		Parent = chips,
	})
	air.frame.Name = "Air"
	local units = Components.chip({ text = "1 UNIT", color = Color.TextDim, LayoutOrder = 2, Parent = chips })
	units.frame.Name = "Units"

	-- resolve
	local resolveLabel = small("SUSPECT RESOLVE", {
		Name = "ResolveCaption",
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.fromOffset(300, 16),
		Parent = frame,
	})
	local resolveValue = Components.label({
		Name = "ResolveValue",
		Text = "100%",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 30),
		Size = UDim2.fromOffset(60, 16),
		Parent = frame,
	})
	local resolve = Components.bar({
		Name = "Resolve",
		color = Color.Pursuit,
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 0, 10),
		radius = 4,
		Parent = frame,
	})

	-- gap / visual meter
	local gapLabel = small(
		"VISUAL",
		{ Name = "GapCaption", Position = UDim2.fromOffset(0, 66), Size = UDim2.fromOffset(90, 16), Parent = frame }
	)
	local gap = Components.bar({
		Name = "Gap",
		color = Color.Success,
		Position = UDim2.fromOffset(92, 70),
		Size = UDim2.new(0.5, -92, 0, 6),
		Parent = frame,
	})
	local gapValue = Components.label({
		Name = "GapValue",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 66),
		Size = UDim2.new(0.5, -12, 0, 16),
		Parent = frame,
	})
	local warning = Components.label({
		Name = "Warning",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 18,
		TextColor3 = Theme.readable(Color.Warning),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 84),
		Size = UDim2.new(1, 0, 0, 20),
		Visible = false,
		Parent = frame,
	})
	local move = make("Frame", {
		Name = "Move",
		BackgroundColor3 = Color.Warning,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 0, 28),
		Visible = false,
		Parent = frame,
	})
	Components.corner(move, Theme.Radius.s)
	local moveLabel = Components.label({
		Name = "Text",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 24,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = move,
	})
	frame.Parent = parent
	return {
		frame = frame,
		resolveLabel = resolveLabel,
		move = move,
		moveLabel = moveLabel,
		mode = mode,
		level = level,
		levelLabel = levelLabel,
		timer = timer,
		air = air,
		units = units,
		resolve = resolve,
		resolveValue = resolveValue,
		gap = gap,
		gapLabel = gapLabel,
		gapValue = gapValue,
		warning = warning,
	}
end

--------------------------------------------------------------------------
-- Arrest ring, secure prompt, gadgets
--------------------------------------------------------------------------

export type Arrest = { frame: Frame, ring: Glyphs.Ring, value: TextLabel }

function PursuitViews.arrest(parent: Instance): Arrest
	local frame = Components.panel({
		Name = "Arrest",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0.5, PursuitViews.WIDTH / 2 + 12, 0, PursuitViews.TOP),
		Size = UDim2.fromOffset(128, 128),
		radius = 64,
		gradient = false,
		Visible = false,
		Parent = parent,
	})
	local ring = Glyphs.ring({
		Name = "Ring",
		size = 116,
		segments = 36,
		thickness = 7,
		color = Color.Success,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = frame,
	})
	small("ARREST", {
		Name = "Caption",
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -16),
		Size = UDim2.fromOffset(90, 16),
		Parent = frame,
	})
	local value = Components.label({
		Name = "Value",
		Text = "0%",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 8),
		Size = UDim2.fromOffset(90, 32),
		Parent = frame,
	})
	return { frame = frame, ring = ring, value = value }
end

export type Secure = {
	frame: Frame,
	title: TextLabel,
	progress: Components.Bar,
	primary: TextButton,
	secondary: TextButton,
}

function PursuitViews.secure(parent: Instance): Secure
	local frame = Components.panel({
		Name = "Secure",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, PursuitViews.TOP + 140),
		Size = UDim2.fromOffset(420, 104),
		Visible = false,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.m, Theme.Space.s)
	local title = Components.label({
		Name = "Title",
		Text = "SUSPECT STOPPED",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Body,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 22),
		Parent = frame,
	})
	local progress = Components.bar({
		Name = "Progress",
		color = Color.Success,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 6),
		Parent = frame,
	})
	local buttons = make("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, 44),
		Parent = frame,
	})
	Components.list(buttons, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalFlex = Enum.UIFlexAlignment.Fill,
		Padding = UDim.new(0, Theme.Space.s),
	})
	local secondary = Components.button({
		Name = "Warning",
		text = "WARNING",
		style = "secondary",
		LayoutOrder = 1,
		Parent = buttons,
	})
	local primary = Components.button({
		Name = "Primary",
		text = "SECURE",
		style = "success",
		key = "K",
		LayoutOrder = 2,
		Parent = buttons,
	})
	return { frame = frame, title = title, progress = progress, primary = primary, secondary = secondary }
end

export type GadgetSlot = { button: TextButton, ring: Glyphs.Ring, name: TextLabel, key: TextLabel, state: TextLabel }

function PursuitViews.gadgets(parent: Instance): (Frame, { GadgetSlot })
	local frame = make("Frame", {
		Name = "Gadgets",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, PursuitViews.TOP + 136),
		Size = UDim2.fromOffset(2 * 76 + 12, 76),
		Visible = false,
		Parent = parent,
	})
	Components.list(frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
	})
	local slots: { GadgetSlot } = {}
	for index, name in { "PULSE", "DART" } do
		local button = make("TextButton", {
			Name = "Gadget" .. index,
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = Color.Panel,
			BackgroundTransparency = Theme.Transparency.Panel,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(76, 76),
			LayoutOrder = index,
			Selectable = false, -- driving: gamepad uses the bound buttons
			AutoLocalize = false,
			Parent = frame,
		})
		Components.corner(button, 38)
		local ring = Glyphs.ring({
			Name = "Cooldown",
			size = 72,
			segments = 24,
			thickness = 4,
			color = Color.Accent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = button,
		})
		local label = Components.label({
			Name = "Name",
			Text = name,
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Small,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -6),
			Size = UDim2.fromOffset(60, 16),
			Parent = button,
		})
		local state = small("", {
			Name = "State",
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 10),
			Size = UDim2.fromOffset(60, 14),
			Parent = button,
		})
		local glyph, key = Components.keyGlyph({
			text = "",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -2),
			Parent = button,
		})
		glyph.Name = "Key"
		slots[index] = { button = button, ring = ring, name = label, key = key, state = state }
	end
	return frame, slots
end

export type Combo = { frame: Frame, label: TextLabel, amount: TextLabel, counter: TextLabel }

function PursuitViews.combo(parent: Instance): Combo
	-- a dark plate: floating text vanished against a bright sky
	local frame = Components.panel({
		Name = "Combo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.fromOffset(420, 76),
		hud = true,
		Visible = false,
		Parent = parent,
	})
	Components.padding(frame, 0, 3)
	local label = Components.label({
		Name = "Label",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Toast,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = frame,
	})
	Components.textStroke(label, 0.4)
	local amount = Components.label({
		Name = "Amount",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Theme.readable(Color.Success),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = frame,
	})
	Components.textStroke(amount, 0.4)
	local counter = Components.label({
		Name = "Counter",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.readable(Color.Gold),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = frame,
	})
	Components.textStroke(counter, 0.4)
	return { frame = frame, label = label, amount = amount, counter = counter }
end

--------------------------------------------------------------------------
-- Reward card
--------------------------------------------------------------------------

export type RewardRow = { frame: Frame, label: TextLabel, credits: TextLabel, xp: TextLabel }
export type RewardCard = {
	frame: Frame,
	title: TextLabel,
	result: TextLabel,
	grade: TextLabel,
	rows: { RewardRow },
	totalCredits: TextLabel,
	totalXp: TextLabel,
	rankUp: TextLabel,
	best: TextLabel,
	close: TextButton,
}

local function row(parent: Instance, name: string, order: number, bold: boolean?): RewardRow
	local frame = make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, if bold then 28 else 22),
		LayoutOrder = order,
		Visible = false,
		Parent = parent,
	})
	local face = if bold then Theme.Font.BodyHeavy else Theme.Font.Body
	local size = if bold then Theme.TextSize.Body else Theme.TextSize.Label
	local label = Components.label({
		Name = "Label",
		Text = "",
		FontFace = face,
		TextSize = size,
		Size = UDim2.new(1, -200, 1, 0),
		Parent = frame,
	})
	local credits = Components.label({
		Name = "Credits",
		Text = "",
		FontFace = if bold then Theme.Font.BodyHeavy else Theme.Font.BodyBold,
		TextSize = size,
		TextColor3 = Color.Success,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -90, 0, 0),
		Size = UDim2.new(0, 110, 1, 0),
		Parent = frame,
	})
	local xp = Components.label({
		Name = "Xp",
		Text = "",
		FontFace = if bold then Theme.Font.BodyHeavy else Theme.Font.BodyBold,
		TextSize = size,
		TextColor3 = Theme.readable(Color.Accent),
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 86, 1, 0),
		Parent = frame,
	})
	return { frame = frame, label = label, credits = credits, xp = xp }
end

function PursuitViews.rewardCard(parent: Instance): RewardCard
	local frame = Components.panel({
		Name = "Reward",
		hud = true,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, PursuitViews.TOP),
		Size = UDim2.fromOffset(520, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Gold
	stroke.Transparency = 0.4
	Components.padding(frame, Theme.Space.xl, Theme.Space.l)
	Components.list(frame, { Padding = UDim.new(0, 4) })
	local head = make(
		"Frame",
		{ Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 0, Parent = frame }
	)
	local result =
		small("CODE 4", { Name = "Result", TextColor3 = Color.Gold, Size = UDim2.new(1, -80, 0, 18), Parent = head })
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, -80, 0, 40),
		Parent = head,
	})
	local grade = Components.label({
		Name = "Grade",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 60,
		TextColor3 = Color.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(72, 64),
		Parent = head,
	})
	Components.divider({ LayoutOrder = 1, Parent = frame })
	local rows: { RewardRow } = {}
	for index = 1, PursuitViews.REWARD_ROWS do
		rows[index] = row(frame, "Line" .. index, 1 + index)
	end
	Components.divider({ LayoutOrder = 50, Parent = frame })
	local total = row(frame, "Total", 51, true)
	total.label.Text = "TOTAL"
	total.frame.Visible = true
	local rankUp = Components.label({
		Name = "RankUp",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Color.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = 60,
		Visible = false,
		Parent = frame,
	})
	local best = small("NEW PERSONAL BEST", {
		Name = "Best",
		TextColor3 = Color.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 61,
		Visible = false,
		Parent = frame,
	})
	local close = Components.button({
		Name = "Close",
		text = "CONTINUE",
		style = "primary",
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 70,
		Parent = frame,
	})
	return {
		frame = frame,
		title = title,
		result = result,
		grade = grade,
		rows = rows,
		totalCredits = total.credits,
		totalXp = total.xp,
		rankUp = rankUp,
		best = best,
		close = close,
	}
end

return PursuitViews
