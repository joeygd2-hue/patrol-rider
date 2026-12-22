--!strict
--[[
	HudPanels — the top-centre "points loop" of the driving HUD:

		rankBar(parent)      rank badge, rank title, "RANK n" pill, XP bar with
		                     percent, "NEXT: <title>"
		scorePanel(parent)   four cells + the cream shift-score bar + the last
		                     gain line. On patrol the cells are
		                     [unit status | SHIFT time | CONDUCT | PAY x];
		                     in a pursuit or stop they switch to
		                     [unit status | TIME | COMBO | ARREST x].

	The pure helpers (rankState, payMultiplier, patrolCells, pursuitCells,
	gainText) turn profile / pursuit data into display strings so the specs
	can check them without a HUD. The shift score is the XP earned since the
	shift began (deploy), the number every patrol action feeds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RankMath = require(Shared.Progression.RankMath)
local Rewards = require(Shared.Progression.Rewards)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local HudPanels = {}

HudPanels.GAIN_SECONDS = 3.5 -- how long "+$150  +60 XP" stays under the score bar

--------------------------------------------------------------------------
-- Pure helpers
--------------------------------------------------------------------------

export type RankState = { index: number, title: string, fraction: number, percent: string, nextTitle: string }

-- Rank bar contents for a cumulative XP total.
function HudPanels.rankState(xp: number): RankState
	local progress = RankMath.progress(xp)
	local fraction = if progress.xpForNextRank > 0 then progress.xpIntoRank / progress.xpForNextRank else 1
	local nextTitle = if progress.isMax then "MAX RANK" else "NEXT: " .. string.upper(RankMath.title(progress.rank + 1))
	return {
		index = progress.rank,
		title = string.upper(progress.title),
		fraction = math.clamp(fraction, 0, 1),
		percent = Format.percent(math.clamp(fraction, 0, 1)),
		nextTitle = nextTitle,
	}
end

-- Duty-pay multiplier shown in the PAY pill: rank pay grade x conduct tier.
function HudPanels.payMultiplier(rank: number, conduct: number): number
	return RankMath.pay(rank) * (1 + Rewards.conductTier(conduct).bonus)
end

-- "1.15X" style multiplier text.
function HudPanels.multiplierText(value: number): string
	return string.format("%.2fX", value)
end

export type Cell = { value: string, caption: string }
export type Cells = { status: Cell, statusColor: Color3, a: Cell, b: Cell, pill: Cell }

-- Patrol cells: status (+ call sign), shift time, conduct, pay multiplier.
function HudPanels.patrolCells(
	status: string,
	callSign: string,
	shiftSeconds: number,
	rank: number,
	conduct: number
): Cells
	return {
		status = { value = Format.status(status), caption = string.upper(callSign) },
		statusColor = Theme.statusColor(status),
		a = { value = Format.clock(shiftSeconds), caption = "SHIFT" },
		b = { value = tostring(math.floor(conduct + 0.5)), caption = "CONDUCT" },
		pill = { value = HudPanels.multiplierText(HudPanels.payMultiplier(rank, conduct)), caption = "PAY" },
	}
end

-- Pursuit / stop cells: status, elapsed time, precision combo, arrest multiplier.
function HudPanels.pursuitCells(
	status: string,
	callSign: string,
	elapsed: number,
	combo: number?,
	multiplier: number?
): Cells
	return {
		status = { value = Format.status(status), caption = string.upper(callSign) },
		statusColor = Theme.statusColor(status),
		a = { value = Format.clock(elapsed), caption = "TIME" },
		b = { value = string.format("%dX", combo or 0), caption = "COMBO" },
		pill = { value = HudPanels.multiplierText(multiplier or 1), caption = "ARREST" },
	}
end

-- RichText gain line: credits in money green, XP in progress blue; "" when nothing rose.
function HudPanels.gainText(credits: number, xp: number): string
	local parts = {}
	if credits > 0 then
		table.insert(
			parts,
			string.format('<font color="%s">%s</font>', Theme.hex(Color.Money), Format.plusCredits(credits))
		)
	end
	if xp > 0 then
		table.insert(parts, string.format('<font color="%s">%s</font>', Theme.hex(Color.Progress), Format.plusXp(xp)))
	end
	return table.concat(parts, "   ")
end

--------------------------------------------------------------------------
-- Rank bar
--------------------------------------------------------------------------

export type RankBar = {
	frame: Frame,
	badge: TextLabel,
	title: TextLabel,
	index: TextLabel,
	progress: Components.Bar,
	percent: TextLabel,
	nextTitle: TextLabel,
}

function HudPanels.rankBar(parent: Instance): RankBar
	local size = HudLayout.RANK_SIZE
	local frame = Components.panel({
		Name = "RankBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, HudLayout.RANK_TOP),
		Size = UDim2.fromOffset(size.X, size.Y),
		radius = Theme.Radius.pill,
		hud = true,
		Parent = parent,
	})
	-- gold rank disc carrying the dark rank number
	local badge = Components.label({
		Name = "Badge",
		Text = "1",
		FontFace = Theme.Font.Number,
		TextSize = 17,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.Rank,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 30, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		Parent = frame,
	})
	Components.corner(badge, Theme.Radius.pill)
	make("UIGradient", { Rotation = 90, Color = Theme.Gradient.Button, Parent = badge })
	Components.stroke(badge, Color.White, 0.55, 1.5)
	local title = Components.label({
		Name = "RankTitle",
		Text = "CADET",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 19,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(54, 0),
		Size = UDim2.new(0, 188, 1, 0),
		Parent = frame,
	})
	local pill = make("Frame", {
		Name = "IndexPill",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 248, 0.5, 0),
		Size = UDim2.fromOffset(78, 24),
		Parent = frame,
	})
	Components.corner(pill, Theme.Radius.pill)
	Components.stroke(pill, Color.Text, 0.4, 1.5)
	local index = Components.label({
		Name = "RankIndex",
		Text = "RANK 1",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Caption,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = pill,
	})
	local progress = Components.bar({
		Name = "XpBar",
		color = Color.Progress,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 340, 0.5, 0),
		Size = UDim2.fromOffset(150, 10),
		radius = Theme.Radius.pill,
		Parent = frame,
	})
	local percent = Components.label({
		Name = "Percent",
		Text = "0%",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Theme.readable(Color.Progress),
		Position = UDim2.fromOffset(498, 0),
		Size = UDim2.new(0, 48, 1, 0),
		Parent = frame,
	})
	make("Frame", {
		Name = "Rule",
		BackgroundColor3 = Color.Stroke,
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 548, 0.5, 0),
		Size = UDim2.fromOffset(1, 22),
		Parent = frame,
	})
	local nextTitle = Components.label({
		Name = "NextTitle",
		Text = "",
		FontFace = Theme.Font.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(558, 0),
		Size = UDim2.new(1, -572, 1, 0),
		Parent = frame,
	})
	return {
		frame = frame,
		badge = badge,
		title = title,
		index = index,
		progress = progress,
		percent = percent,
		nextTitle = nextTitle,
	}
end

--------------------------------------------------------------------------
-- Score panel
--------------------------------------------------------------------------

export type CellView = { frame: Frame, value: TextLabel, caption: TextLabel }

export type ScorePanel = {
	frame: Frame,
	status: CellView,
	a: CellView,
	b: CellView,
	pill: CellView,
	points: TextLabel,
	pointsCaption: TextLabel,
	gain: TextLabel,
}

local function cell(parent: Instance, name: string, x: number, width: number, pill: boolean?): CellView
	local frame: Frame
	if pill then
		frame = make("Frame", {
			Name = name,
			BackgroundColor3 = Color.White,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(width, 52),
			Parent = parent,
		})
		Components.corner(frame, Theme.Radius.s)
		make("UIGradient", { Rotation = 0, Color = Theme.Gradient.Multiply, Parent = frame })
	else
		frame = Components.panel({
			Name = name,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(width, 52),
			radius = Theme.Radius.s,
			hud = true,
			Parent = parent,
		})
	end
	local value = Components.label({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(4, 5),
		Size = UDim2.new(1, -8, 0, 26),
		Parent = frame,
	})
	local caption = Components.caption({
		Name = "Caption",
		Text = "",
		TextColor3 = if pill then Color.White else Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(4, 31),
		Size = UDim2.new(1, -8, 0, 16),
		Parent = frame,
	})
	return { frame = frame, value = value, caption = caption }
end

function HudPanels.scorePanel(parent: Instance): ScorePanel
	local size = HudLayout.SCORE_SIZE
	local frame = make("Frame", {
		Name = "Score",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, HudLayout.SCORE_TOP),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	local gap = 8
	local statusW, cellW, pillW = 136, 88, size.X - 136 - 88 * 2 - gap * 3
	local status = cell(frame, "Status", 0, statusW)
	local a = cell(frame, "CellA", statusW + gap, cellW)
	local b = cell(frame, "CellB", statusW + cellW + gap * 2, cellW)
	local pill = cell(frame, "Pill", statusW + cellW * 2 + gap * 3, pillW, true)
	status.value.TextSize = 18
	status.value.FontFace = Theme.Font.HeadingHeavy

	local bar = make("Frame", {
		Name = "Points",
		BackgroundColor3 = Color.Points,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = frame,
	})
	Components.corner(bar, Theme.Radius.s)
	make("UIGradient", { Rotation = 90, Color = Theme.Gradient.Button, Parent = bar })
	local pointsCaption = Components.label({
		Name = "PointsCaption",
		Text = "SHIFT SCORE",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.TextOnLight,
		TextTransparency = 0.15,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(0, 120, 1, 0),
		Parent = bar,
	})
	local points = Components.label({
		Name = "Value",
		Text = "0 XP",
		FontFace = Theme.Font.Number,
		TextSize = 20,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = bar,
	})
	local gain = Components.label({
		Name = "Gain",
		Text = "",
		RichText = true,
		FontFace = Theme.Font.Number,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.Panel,
		BackgroundTransparency = Theme.Transparency.Hud,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 94),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
		Parent = frame,
	})
	Components.corner(gain, Theme.Radius.pill)
	Components.padding(gain, 12, 0)
	return {
		frame = frame,
		status = status,
		a = a,
		b = b,
		pill = pill,
		points = points,
		pointsCaption = pointsCaption,
		gain = gain,
	}
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- Writes a Cells table into the panel (only what changed).
function HudPanels.applyCells(view: ScorePanel, cells: Cells)
	setText(view.status.value, cells.status.value)
	setText(view.status.caption, cells.status.caption)
	local statusColor = Theme.readable(cells.statusColor)
	if view.status.value.TextColor3 ~= statusColor then
		view.status.value.TextColor3 = statusColor
	end
	setText(view.a.value, cells.a.value)
	setText(view.a.caption, cells.a.caption)
	setText(view.b.value, cells.b.value)
	setText(view.b.caption, cells.b.caption)
	setText(view.pill.value, cells.pill.value)
	setText(view.pill.caption, cells.pill.caption)
end

-- Writes the rank bar for a cumulative XP total.
function HudPanels.applyRank(view: RankBar, xp: number)
	local state = HudPanels.rankState(xp)
	setText(view.badge, tostring(state.index))
	setText(view.title, state.title)
	setText(view.index, "RANK " .. state.index)
	view.progress.set(state.fraction)
	setText(view.percent, state.percent)
	setText(view.nextTitle, state.nextTitle)
end

return HudPanels
