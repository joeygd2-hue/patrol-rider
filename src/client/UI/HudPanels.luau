--!strict
--[[
	HudPanels — the top-centre "points loop" of the driving HUD:

		rankBar(parent)      one line of text: rank title, "RANK n", a thin XP
		                     line with percent, "NEXT: <title>"
		scorePanel(parent)   four plain cells + the shift-score bar + the last
		                     gain line. On patrol the cells are
		                     [unit status | SHIFT time | CONDUCT | PAY x];
		                     in a pursuit or stop they switch to
		                     [unit status | TIME | COMBO | ARREST x];
		                     in a highway run to
		                     [SPEED x | CLOSE x | COMBO x | total x], with the
		                     run's points on a gold bar whose lower edge runs
		                     out until the next pass.

	The pure helpers (rankState, payMultiplier, patrolCells, pursuitCells,
	gainText) turn profile / pursuit data into display strings so the specs
	can check them without a HUD. The shift score is the XP earned since the
	shift began (deploy), the number every patrol action feeds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HighwayRun = require(Shared.Highway.HighwayRun)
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

-- Highway run cells: the three factors and their product.
function HudPanels.runCells(run: HighwayRun.View): Cells
	return {
		status = { value = string.format("%.1fX", run.speedX), caption = "SPEED" },
		statusColor = Color.Text,
		a = { value = string.format("%.1fX", run.closeX), caption = "CLOSE" },
		b = { value = string.format("%.1fX", run.comboX), caption = "COMBO" },
		pill = {
			value = if run.total >= 100 then string.format("%dX", run.total) else string.format("%.1fX", run.total),
			caption = "TOTAL",
		},
	}
end

-- RichText line under the bar for one pass, and for the end of a run.
function HudPanels.passText(points: number, precision: boolean): string
	local gold = Theme.hex(Color.Rank)
	local text = string.format('<font color="%s">+%s</font>', gold, Format.thousands(points))
	return if precision then text .. "   THREADED" else text
end

function HudPanels.runEndText(crashed: boolean, points: number, credits: number, best: boolean): string
	local word = if crashed then "CRASHED" elseif best then "NEW BEST" else "RUN BANKED"
	local color = if crashed then Theme.readable(Color.Danger) else Color.Rank
	return string.format(
		'<font color="%s">%s  %s</font>   <font color="%s">%s</font>',
		Theme.hex(color),
		word,
		Format.thousands(points),
		Theme.hex(Color.Money),
		Format.plusCredits(credits)
	)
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
	title: TextLabel,
	index: TextLabel,
	progress: Components.Bar,
	percent: TextLabel,
	nextTitle: TextLabel,
}

function HudPanels.rankBar(parent: Instance): RankBar
	local size = HudLayout.RANK_SIZE
	local frame = make("Frame", {
		Name = "RankBar",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, HudLayout.RANK_TOP),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	Components.list(frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 12),
	})
	local function text(name: string, order: number, font: Font, textSize: number, color: Color3): TextLabel
		return Components.onScene({
			Name = name,
			FontFace = font,
			TextSize = textSize,
			TextColor3 = color,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			LayoutOrder = order,
			Parent = frame,
		})
	end
	local title = text("RankTitle", 1, Theme.Font.HeadingUpright, Theme.TextSize.Label, Color.Text)
	local index = text("RankIndex", 2, Theme.Font.BodyBold, Theme.TextSize.Small, Color.TextDim)
	local progress = Components.bar({
		Name = "XpBar",
		color = Color.Text,
		Size = UDim2.fromOffset(120, 4),
		radius = 1,
		LayoutOrder = 3,
		Parent = frame,
	})
	local percent = text("Percent", 4, Theme.Font.BodyBold, Theme.TextSize.Small, Color.Text)
	local nextTitle = text("NextTitle", 5, Theme.Font.BodyBold, Theme.TextSize.Small, Color.TextDim)
	return {
		frame = frame,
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
	bar: Frame,
	points: TextLabel,
	pointsCaption: TextLabel,
	hold: Frame, -- highway run: time left until the next pass
	gain: TextLabel,
}

local CELL_HEIGHT = 38

local function cell(parent: Instance, name: string, x: number, width: number, pill: boolean?): CellView
	local frame = make("Frame", {
		Name = name,
		BackgroundColor3 = Color.ProgressDeep,
		BackgroundTransparency = if pill then 0 else 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.fromOffset(width, CELL_HEIGHT),
		Parent = parent,
	})
	if pill then
		Components.corner(frame, Theme.Radius.s)
	end
	local text = if pill then Components.label else Components.onScene
	local value = text({
		Name = "Value",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 0, 20),
		Parent = frame,
	})
	local caption = text({
		Name = "Caption",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = if pill then Color.White else Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(2, 22),
		Size = UDim2.new(1, -4, 0, 14),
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
	local statusW, cellW = 116, 72
	local pillX = statusW + cellW * 2 + 6
	local status = cell(frame, "Status", 0, statusW)
	local a = cell(frame, "CellA", statusW, cellW)
	local b = cell(frame, "CellB", statusW + cellW, cellW)
	local pill = cell(frame, "Pill", pillX, size.X - pillX, true)
	status.value.TextSize = Theme.TextSize.Label

	local bar = make("Frame", {
		Name = "Points",
		BackgroundColor3 = Color.Points,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, CELL_HEIGHT + 4),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = frame,
	})
	Components.corner(bar, Theme.Radius.s)
	local hold = make("Frame", {
		Name = "Hold",
		BackgroundColor3 = Color.TextOnLight,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		Visible = false,
		Parent = bar,
	})
	local pointsCaption = Components.label({
		Name = "PointsCaption",
		Text = "SHIFT",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.TextOnLight,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(0, 60, 1, 0),
		Parent = bar,
	})
	local points = Components.label({
		Name = "Value",
		Text = "0 XP",
		FontFace = Theme.Font.Number,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = bar,
	})
	local gain = Components.onScene({
		Name = "Gain",
		Text = "",
		RichText = true,
		FontFace = Theme.Font.Number,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, CELL_HEIGHT + 28),
		Size = UDim2.new(1, 0, 0, 24),
		Visible = false,
		Parent = frame,
	})
	return {
		frame = frame,
		status = status,
		a = a,
		b = b,
		pill = pill,
		bar = bar,
		hold = hold,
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

-- The points bar: the shift's XP (white) or a run's points (gold, running out).
function HudPanels.applyPoints(view: ScorePanel, text: string, run: HighwayRun.View?)
	setText(view.points, text)
	setText(view.pointsCaption, if run then "RUN" else "SHIFT")
	local color = if run then Color.Rank else Color.Points
	if view.bar.BackgroundColor3 ~= color then
		view.bar.BackgroundColor3 = color
	end
	view.hold.Visible = run ~= nil
	if run then
		view.hold.Size = UDim2.new(run.hold, 0, 0, 3)
	end
end

-- Writes the rank bar for a cumulative XP total.
function HudPanels.applyRank(view: RankBar, xp: number)
	local state = HudPanels.rankState(xp)
	setText(view.title, state.title)
	setText(view.index, "RANK " .. state.index)
	view.progress.set(state.fraction)
	setText(view.percent, state.percent)
	setText(view.nextTitle, state.nextTitle)
end

return HudPanels
