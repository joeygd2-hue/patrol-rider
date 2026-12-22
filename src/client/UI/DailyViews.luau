--!strict
--[[
	DailyViews — the DAILY ORDERS page (DailyUiController fills it):

		timer      NEW ORDERS IN 07:42:10, monospaced, top right by BACK
		cards      the day's three orders side by side: difficulty pill
		           (EASY / MEDIUM / HARD), a glyph for the kind of work, the
		           order in plain words, a progress bar with "12 / 20", the
		           credit and XP rewards, and one action: CLAIM (lime) when done,
		           a CLAIMED stamp after
		streak     DUTY STREAK with seven day pips and what each day pays

	Pure helpers (tested): clock(seconds), bucketStyle(bucket), iconFor(event).
]]

local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local DailyViews = {}

DailyViews.CARDS = 3
DailyViews.STREAK_DAYS = 7
DailyViews.STREAK_HEIGHT = 112 -- streak strip under the cards
DailyViews.GAP = 16
DailyViews.CLAIM_HEIGHT = 56

-- "07:42:10" for a number of seconds (clamped at 0). Pure.
function DailyViews.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
end

-- Pill text and colour for a difficulty bucket. Pure.
function DailyViews.bucketStyle(bucket: string?): (string, Color3)
	if bucket == "hard" then
		return "HARD", Color.Danger
	elseif bucket == "medium" then
		return "MEDIUM", Color.Warning
	end
	return "EASY", Color.Go
end

local ICONS: { [string]: string } = {
	stop = "patrol",
	speeder_verified = "radar",
	top_speed = "radar",
	distance = "map",
	time_on_duty = "daily",
	arrest = "lights",
	clean_arrest = "lights",
	stolen_recovered = "lights",
	call_closed = "siren",
	close_pass = "career",
	activity_finished = "modes",
}

-- Glyph for a challenge's event (Icons kind). Pure.
function DailyViews.iconFor(event: string?): string
	return if event then ICONS[event] or "daily" else "daily"
end

export type Card = {
	frame: Frame,
	pill: TextLabel,
	icon: Frame,
	iconHolder: Frame,
	title: TextLabel,
	bar: Components.Bar,
	progress: TextLabel,
	credits: TextLabel,
	xp: TextLabel,
	claim: TextButton,
	stamp: TextLabel,
}

export type Pip = { frame: Frame, day: TextLabel, pay: TextLabel }

export type View = {
	timer: TextLabel,
	cards: { Card },
	streakTitle: TextLabel,
	streakNext: TextLabel,
	pips: { Pip },
}

local function card(parent: Instance, index: number): Card
	local frame = Components.panel({
		Name = "Order" .. index,
		Size = UDim2.new(1 / DailyViews.CARDS, -DailyViews.GAP * (DailyViews.CARDS - 1) / DailyViews.CARDS, 1, 0),
		LayoutOrder = index,
		Parent = parent,
	})
	frame.BackgroundColor3 = Color.PanelRaised
	Components.padding(frame, Theme.Space.xl, Theme.Space.xl)
	local pill = Components.label({
		Name = "Difficulty",
		Text = "EASY",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.Go,
		BackgroundTransparency = 0,
		Size = UDim2.fromOffset(104, 28),
		Parent = frame,
	})
	Components.corner(pill, Theme.Radius.pill)
	local holder = make("Frame", {
		Name = "Glyph",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(60, 60),
		BackgroundColor3 = Color.ProgressDeep,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Components.corner(holder, Theme.Radius.pill)
	Components.stroke(holder, Color.White, 0.6, 2)
	local icon = Icons.make("daily", {
		Name = "Icon",
		size = 30,
		color = Color.White,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = holder,
	})
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Heading,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.new(1, 0, 0, 64),
		Parent = frame,
	})
	-- bottom block, from the bottom up: action, rewards, progress
	local claim = Components.button({
		Name = "Claim",
		text = "CLAIM",
		style = "go",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, DailyViews.CLAIM_HEIGHT),
		Visible = false,
		Parent = frame,
	})
	local stamp = Components.label({
		Name = "Stamp",
		Text = "CLAIMED",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Theme.readable(Color.Money),
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, DailyViews.CLAIM_HEIGHT),
		Visible = false,
		Parent = frame,
	})
	Components.stroke(stamp, Color.Money, 0.35, 2)
	Components.corner(stamp, Theme.Radius.m)
	local rewardsY = -(DailyViews.CLAIM_HEIGHT + 14)
	local function reward(name: string, color: Color3, x: number): TextLabel
		local chip = Components.label({
			Name = name,
			Text = "",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Body,
			TextColor3 = Theme.readable(color),
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.82,
			AnchorPoint = Vector2.new(x, 1),
			Position = UDim2.new(x, 0, 1, rewardsY),
			Size = UDim2.new(0.5, -6, 0, 36),
			Parent = frame,
		})
		Components.corner(chip, Theme.Radius.s)
		Components.stroke(chip, color, 0.45, 1)
		return chip
	end
	local credits = reward("Credits", Color.Money, 0)
	local xp = reward("Xp", Color.Progress, 1)
	local barY = rewardsY - 36 - 18
	local bar = Components.bar({
		Name = "Bar",
		color = Color.Progress,
		radius = 5,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, barY),
		Size = UDim2.new(1, -110, 0, 10),
		Parent = frame,
	})
	local progress = Components.label({
		Name = "Progress",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, barY + 7),
		Size = UDim2.fromOffset(104, 24),
		Parent = frame,
	})
	return {
		frame = frame,
		pill = pill,
		icon = icon,
		iconHolder = holder,
		title = title,
		bar = bar,
		progress = progress,
		credits = credits,
		xp = xp,
		claim = claim,
		stamp = stamp,
	}
end

local function streakStrip(parent: Instance): (TextLabel, TextLabel, { Pip })
	local strip = Components.panel({
		Name = "Streak",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, DailyViews.STREAK_HEIGHT),
		Parent = parent,
	})
	strip.BackgroundColor3 = Color.PanelRaised
	Components.padding(strip, Theme.Space.xl, Theme.Space.l)
	local title = Components.label({
		Name = "StreakTitle",
		Text = "DUTY STREAK",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Heading,
		Size = UDim2.new(0.3, 0, 0, 34),
		Parent = strip,
	})
	local nextLine = Components.label({
		Name = "StreakNext",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextWrapped = true,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(0.3, -12, 0, 36),
		Parent = strip,
	})
	local row = make("Frame", {
		Name = "Days",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.7, 0, 1, 0),
		Parent = strip,
	})
	Components.list(row, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) })
	local pips: { Pip } = {}
	for day = 1, DailyViews.STREAK_DAYS do
		local pip = make("Frame", {
			Name = "Day" .. day,
			BackgroundColor3 = Color.Panel,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			Size = UDim2.new(1 / DailyViews.STREAK_DAYS, -8, 1, 0),
			LayoutOrder = day,
			Parent = row,
		})
		Components.corner(pip, Theme.Radius.m)
		Components.stroke(pip, Color.Outline, 0.7, 1)
		local dayLabel = Components.label({
			Name = "DayLabel",
			Text = if day == DailyViews.STREAK_DAYS then "DAY 7+" else "DAY " .. day,
			FontFace = Theme.Font.HeadingHeavy,
			TextSize = Theme.TextSize.Small,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 8),
			Size = UDim2.new(1, 0, 0, 20),
			Parent = pip,
		})
		local pay = Components.label({
			Name = "Pay",
			Text = "",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Theme.readable(Color.Money),
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -8),
			Size = UDim2.new(1, 0, 0, 22),
			Parent = pip,
		})
		pips[day] = { frame = pip, day = dayLabel, pay = pay }
	end
	return title, nextLine, pips
end

-- Builds the page inside a screen shell (`shell` gets the timer by BACK).
function DailyViews.build(shellFrame: Instance, content: Instance): View
	local timer = Components.label({
		Name = "Timer",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -170, 0, 12),
		Size = UDim2.fromOffset(360, 26),
		Parent = shellFrame,
	})
	local row = make("Frame", {
		Name = "Orders",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -(DailyViews.STREAK_HEIGHT + DailyViews.GAP)),
		Parent = content,
	})
	Components.list(row, {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, DailyViews.GAP),
	})
	local cards: { Card } = {}
	for index = 1, DailyViews.CARDS do
		cards[index] = card(row, index)
	end
	local title, nextLine, pips = streakStrip(content)
	return { timer = timer, cards = cards, streakTitle = title, streakNext = nextLine, pips = pips }
end

return DailyViews
