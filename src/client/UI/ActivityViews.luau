--!strict
--[[
	ActivityViews — the game-mode screens, built from the UI kit so they read
	as the same game:

		strip(parent)        activity HUD strip under the minimap: mode title,
		                     timer, objective, progress bar + score, and the
		                     next checkpoint's arrow and distance
		countdown(parent)    3-2-1-GO, centre, text only (nothing opaque in the
		                     centre third while driving)
		results(parent)      results card: result, title, grade S-C, stat rows,
		                     reward lines + total, best, weekly board position,
		                     RETRY / MODES / CONTINUE
		(the Modes page is UI/ModesViews)
		gate(index)          a client-side checkpoint gate (two neon posts + bar)
		mapMarker(overlay)   the objective diamond on the minimap overlay
		fillResults(card, state), formatValue(kind, value)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared").Types)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local ActivityViews = {}

ActivityViews.STRIP_TOP = 24 + 272 + 12 -- below the minimap (MinimapController.MARGIN + size + 8)
ActivityViews.STRIP_WIDTH = 300
ActivityViews.STAT_ROWS = 6
ActivityViews.REWARD_ROWS = 5
ActivityViews.GATE_WIDTH = 64 -- studs between the two posts
ActivityViews.GATE_HEIGHT = 26

ActivityViews.GRADE_COLOR =
	{ S = Color.Gold, A = Color.Success, B = Color.Accent, C = Color.TextDim } :: { [string]: Color3 }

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
-- HUD strip
--------------------------------------------------------------------------

export type Strip = {
	frame: Frame,
	title: TextLabel,
	timer: TextLabel,
	objective: TextLabel,
	bar: Components.Bar,
	score: TextLabel,
	arrow: Frame,
	distance: TextLabel,
	checkpoint: Frame,
}

function ActivityViews.strip(parent: Instance): Strip
	local frame = Components.panel({
		Name = "Strip",
		Position = UDim2.fromOffset(24, ActivityViews.STRIP_TOP),
		Size = UDim2.fromOffset(ActivityViews.STRIP_WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.l, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 6) })
	local head = make(
		"Frame",
		{ Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Parent = frame }
	)
	local title = small("", {
		Name = "Title",
		FontFace = Theme.Font.BodyHeavy,
		TextColor3 = Color.Accent,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -96, 1, 0),
		Parent = head,
	})
	local timer = Components.label({
		Name = "Timer",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 96, 1, 0),
		Parent = head,
	})
	local objective = Components.label({
		Name = "Objective",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 2,
		Parent = frame,
	})
	local barRow = make(
		"Frame",
		{ Name = "Progress", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 3, Parent = frame }
	)
	local bar = Components.bar({
		Name = "Bar",
		color = Color.Accent,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, -110, 0, 6),
		Parent = barRow,
	})
	local score = Components.label({
		Name = "Score",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 104, 1, 0),
		Parent = barRow,
	})
	local checkpoint = make(
		"Frame",
		{
			Name = "Checkpoint",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 30),
			LayoutOrder = 4,
			Parent = frame,
		}
	)
	local dial = make("Frame", {
		Name = "Dial",
		BackgroundColor3 = Color.PanelSunken,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(30, 30),
		Parent = checkpoint,
	})
	Components.corner(dial, 15)
	Components.stroke(dial, Color.Accent, 0.5)
	local arrow = make("Frame", {
		Name = "Arrow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		Parent = dial,
	})
	for side = -1, 1, 2 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * 4, 0.42, 0),
			Size = UDim2.fromOffset(14, 4),
			Rotation = side * 60,
			BackgroundColor3 = Color.Accent,
			BorderSizePixel = 0,
			Parent = arrow,
		})
	end
	local distance = Components.label({
		Name = "Distance",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -40, 1, 0),
		Parent = checkpoint,
	})
	return {
		frame = frame,
		title = title,
		timer = timer,
		objective = objective,
		bar = bar,
		score = score,
		arrow = arrow,
		distance = distance,
		checkpoint = checkpoint,
	}
end

--------------------------------------------------------------------------
-- Countdown
--------------------------------------------------------------------------

function ActivityViews.countdown(parent: Instance): TextLabel
	local label = Components.label({
		Name = "Countdown",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 140,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(600, 160),
		Visible = false,
		Parent = parent,
	})
	Components.textStroke(label, 0.3)
	return label
end

--------------------------------------------------------------------------
-- Results card
--------------------------------------------------------------------------

export type Row = { frame: Frame, label: TextLabel, value: TextLabel, extra: TextLabel }

export type Results = {
	frame: Frame,
	result: TextLabel,
	title: TextLabel,
	grade: TextLabel,
	stats: { Row },
	rewards: { Row },
	total: Row,
	best: TextLabel,
	board: TextLabel,
	practice: TextLabel,
	retry: TextButton,
	modes: TextButton,
	close: TextButton,
}

local function row(parent: Instance, name: string, order: number, strong: boolean?): Row
	local frame = make(
		"Frame",
		{
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = order,
			Visible = false,
			Parent = parent,
		}
	)
	local face = if strong then Theme.Font.BodyHeavy else Theme.Font.Body
	local label = Components.label({
		Name = "Label",
		FontFace = face,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.new(1, -200, 1, 0),
		Parent = frame,
	})
	local value = Components.label({
		Name = "Value",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -86, 0, 0),
		Size = UDim2.fromOffset(120, 24),
		Parent = frame,
	})
	local extra = Components.label({
		Name = "Extra",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(80, 24),
		Parent = frame,
	})
	return { frame = frame, label = label, value = value, extra = extra }
end

function ActivityViews.results(parent: Instance): Results
	local frame = Components.panel({
		Name = "Results",
		night = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromOffset(540, 0),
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
		small("", { Name = "Result", TextColor3 = Color.Gold, Size = UDim2.new(1, -80, 0, 18), Parent = head })
	local title = Components.label({
		Name = "Title",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, -80, 0, 40),
		Parent = head,
	})
	local grade = Components.label({
		Name = "Grade",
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
	local stats: { Row } = {}
	for index = 1, ActivityViews.STAT_ROWS do
		stats[index] = row(frame, "Stat" .. index, 1 + index)
	end
	Components.divider({ LayoutOrder = 20, Parent = frame })
	local rewards: { Row } = {}
	for index = 1, ActivityViews.REWARD_ROWS do
		rewards[index] = row(frame, "Reward" .. index, 20 + index)
	end
	local total = row(frame, "Total", 40, true)
	total.label.Text = "TOTAL"
	local best = small(
		"",
		{
			Name = "Best",
			TextColor3 = Color.Gold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 50,
			Parent = frame,
		}
	)
	local board = small(
		"",
		{
			Name = "Board",
			TextColor3 = Color.Text,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 51,
			Parent = frame,
		}
	)
	local practice = small(
		"",
		{
			Name = "Practice",
			TextColor3 = Color.Warning,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 52,
			Visible = false,
			Parent = frame,
		}
	)
	local buttons = make(
		"Frame",
		{ Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 60, Parent = frame }
	)
	Components.list(buttons, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, Theme.Space.s) })
	local retry = Components.button({
		Name = "Retry",
		text = "RETRY",
		style = "secondary",
		Size = UDim2.new(1 / 3, -6, 1, 0),
		LayoutOrder = 1,
		Parent = buttons,
	})
	local modes = Components.button({
		Name = "Modes",
		text = "MODES",
		style = "secondary",
		Size = UDim2.new(1 / 3, -6, 1, 0),
		LayoutOrder = 2,
		Parent = buttons,
	})
	local close = Components.button({
		Name = "Close",
		text = "CONTINUE",
		style = "primary",
		Size = UDim2.new(1 / 3, -6, 1, 0),
		LayoutOrder = 3,
		Parent = buttons,
	})
	return {
		frame = frame,
		result = result,
		title = title,
		grade = grade,
		stats = stats,
		rewards = rewards,
		total = total,
		best = best,
		board = board,
		practice = practice,
		retry = retry,
		modes = modes,
		close = close,
	}
end

--------------------------------------------------------------------------
-- Formatting and the results card's contents
--------------------------------------------------------------------------

-- "1:23.4" for times, "2,450" for points, "-" without a value.
function ActivityViews.formatValue(scoreKind: string?, value: number?): string
	if value == nil or value ~= value then
		return "-"
	end
	if scoreKind == "time" then
		local tenths = math.floor(value * 10 + 0.5)
		return string.format("%d:%02d.%d", tenths // 600, (tenths // 10) % 60, tenths % 10)
	end
	return Format.thousands(value)
end

local RESULT_TEXT: { [string]: string } = {
	completed = "COMPLETED",
	failed = "FAILED",
	timeout = "TIME UP",
	false_start = "FALSE START",
	rejected = "RUN REJECTED",
}

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function fillRow(row: Row, label: string?, value: string, extra: string)
	row.frame.Visible = label ~= nil
	if label then
		setText(row.label, label)
		setText(row.value, value)
		setText(row.extra, extra)
	end
end

-- Writes a finished run into the results card and shows it.
function ActivityViews.fillResults(card: Results, state: Types.ActivityState)
	local completed = state.result == "completed"
	setText(card.result, RESULT_TEXT[state.result or ""] or string.upper(state.result or ""))
	card.result.TextColor3 = if completed then Color.Gold else Color.Warning
	setText(card.title, string.upper(state.title))
	local grade = state.grade or ""
	setText(card.grade, grade)
	card.grade.TextColor3 = ActivityViews.GRADE_COLOR[grade] or Color.Text
	local stats = state.stats or {}
	for index, row in card.stats do
		local line = stats[index]
		fillRow(row, if line then line.label else nil, if line then line.value else "", "")
	end
	local reward = state.reward
	local lines = if reward then reward.lines else {}
	for index, row in card.rewards do
		local line = lines[index]
		fillRow(
			row,
			if line then line.label else nil,
			if line then Format.plusCredits(line.credits) else "",
			if line then Format.plusXp(line.xp) else ""
		)
	end
	card.total.frame.Visible = reward ~= nil
	if reward then
		setText(card.total.value, Format.plusCredits(reward.totalCredits))
		setText(card.total.extra, Format.plusXp(reward.totalXp))
	end
	local best = if state.best then ActivityViews.formatValue(state.scoreKind, state.best) else nil
	setText(card.best, if state.newBest then "NEW PERSONAL BEST" elseif best then "PERSONAL BEST  " .. best else "")
	card.best.Visible = card.best.Text ~= ""
	local board = ""
	if state.boardRank then
		board = string.format("WEEKLY BOARD  #%d", state.boardRank)
	elseif state.boardId and completed then
		board = "WEEKLY BOARD  ..."
	end
	setText(card.board, board)
	card.board.Visible = board ~= ""
	card.practice.Visible = state.practiceFor ~= nil
	if state.practiceFor then
		setText(card.practice, "PRACTICE RUN  ·  REWARDS AGAIN IN " .. Format.clock(state.practiceFor))
	end
	card.frame.Visible = true
end

export type StripInput = {
	left: number?, -- seconds left on a timed run
	elapsed: number, -- seconds since GO
	point: Vector3?, -- next objective
	distance: number?, -- studs to it
	pivot: CFrame?, -- the local car
	unit: Format.SpeedUnit,
}

-- Writes the live run into the HUD strip (write-on-change).
function ActivityViews.fillStrip(view: Strip, state: Types.ActivityState, input: StripInput)
	setText(view.title, string.upper(state.title))
	local left = input.left
	if state.scoreKind == "time" then
		setText(view.timer, ActivityViews.formatValue("time", input.elapsed))
	else
		setText(view.timer, Format.clock(left or input.elapsed))
	end
	view.timer.TextColor3 = if left and left <= 10 and state.phase == "running" then Color.Warning else Color.Text
	setText(view.objective, state.objective)
	view.bar.set(if state.goal > 0 then state.progress / state.goal else 0)
	if state.scoreKind == "time" then
		setText(view.score, string.format("%d / %d", state.progress, state.goal))
	else
		setText(view.score, Format.thousands(state.score))
	end
	local point, pivot = input.point, input.pivot
	if view.checkpoint.Visible ~= (point ~= nil) then
		view.checkpoint.Visible = point ~= nil
	end
	if point and pivot then
		local toPoint = point - pivot.Position
		local forward = pivot.LookVector
		local angle =
			math.atan2(forward.X * toPoint.Z - forward.Z * toPoint.X, forward.X * toPoint.X + forward.Z * toPoint.Z)
		view.arrow.Rotation = math.deg(angle)
		local distance = Format.distance(input.distance or 0, input.unit)
		local list, index = state.checkpoints, state.nextCheckpoint
		setText(
			view.distance,
			if list and index then string.format("GATE %d/%d  ·  %s", index, #list, distance) else distance
		)
	end
end

--------------------------------------------------------------------------
-- World gates and the minimap marker
--------------------------------------------------------------------------

export type Gate = { model: Model, left: Part, right: Part, bar: Part }

local function gatePart(name: string, size: Vector3, parent: Instance): Part
	return make("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Color = Color.Accent,
		Transparency = 0.25,
		Size = size,
		Parent = parent,
	})
end

-- An unparented checkpoint gate (client-side visual only).
function ActivityViews.gate(index: number): Gate
	local model = make("Model", { Name = "Gate" .. index })
	local height = ActivityViews.GATE_HEIGHT
	local left = gatePart("Left", Vector3.new(2, height, 2), model)
	local right = gatePart("Right", Vector3.new(2, height, 2), model)
	local bar = gatePart("Bar", Vector3.new(ActivityViews.GATE_WIDTH, 2.5, 1), model)
	return { model = model, left = left, right = right, bar = bar }
end

-- Places a gate across the road at `frame` (road surface, facing travel) under `folder`.
function ActivityViews.placeGate(gate: Gate, frame: CFrame, primary: boolean, folder: Instance)
	local half = ActivityViews.GATE_WIDTH * 0.5
	local height = ActivityViews.GATE_HEIGHT
	gate.left.CFrame = frame * CFrame.new(-half, height * 0.5, 0)
	gate.right.CFrame = frame * CFrame.new(half, height * 0.5, 0)
	gate.bar.CFrame = frame * CFrame.new(0, height, 0)
	local color = if primary then Color.Accent else Color.TextDim
	local transparency = if primary then 0.25 else 0.6
	for _, part in { gate.left, gate.right, gate.bar } do
		part.Color = color
		part.Transparency = transparency
	end
	gate.model.Parent = folder
end

-- The objective diamond on the minimap overlay (hidden until placed).
function ActivityViews.mapMarker(overlay: Instance): Frame
	local marker = make("Frame", {
		Name = "ActivityObjective",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(13, 13),
		Rotation = 45,
		BackgroundColor3 = Color.Accent,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
		Parent = overlay,
	})
	Components.stroke(marker, Color.White, 0.2, 2)
	return marker
end

return ActivityViews
