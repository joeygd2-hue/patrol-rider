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
		modes(parent)        the Modes page (MenuViews.screenShell): a mode list
		                     with rank gates and bests, a detail pane with the
		                     description, variants, weekly board and START
]]

local Components = require(script.Parent.Components)
local MenuViews = require(script.Parent.MenuViews)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local ActivityViews = {}

ActivityViews.STRIP_TOP = 24 + 272 + 12 -- below the minimap (MinimapController.MARGIN + size + 8)
ActivityViews.STRIP_WIDTH = 300
ActivityViews.STAT_ROWS = 6
ActivityViews.REWARD_ROWS = 5
ActivityViews.MODE_ROWS = 6
ActivityViews.VARIANT_ROWS = 4
ActivityViews.BOARD_ROWS = 5

ActivityViews.GRADE_COLOR = { S = Color.Gold, A = Color.Success, B = Color.Accent, C = Color.TextDim } :: { [string]: Color3 }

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
	local head = make("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Parent = frame })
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
	local barRow = make("Frame", { Name = "Progress", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 3, Parent = frame })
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
	local checkpoint = make("Frame", { Name = "Checkpoint", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, Parent = frame })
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
	local frame = make("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = order, Visible = false, Parent = parent })
	local face = if strong then Theme.Font.BodyHeavy else Theme.Font.Body
	local label = Components.label({ Name = "Label", FontFace = face, TextSize = Theme.TextSize.Label, Size = UDim2.new(1, -200, 1, 0), Parent = frame })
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
	local head = make("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 0, Parent = frame })
	local result = small("", { Name = "Result", TextColor3 = Color.Gold, Size = UDim2.new(1, -80, 0, 18), Parent = head })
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
	local best = small("", { Name = "Best", TextColor3 = Color.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 50, Parent = frame })
	local board = small("", { Name = "Board", TextColor3 = Color.Text, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 51, Parent = frame })
	local practice = small("", { Name = "Practice", TextColor3 = Color.Warning, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 52, Visible = false, Parent = frame })
	local buttons = make("Frame", { Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 60, Parent = frame })
	Components.list(buttons, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, Theme.Space.s) })
	local retry = Components.button({ Name = "Retry", text = "RETRY", style = "secondary", Size = UDim2.new(1 / 3, -6, 1, 0), LayoutOrder = 1, Parent = buttons })
	local modes = Components.button({ Name = "Modes", text = "MODES", style = "secondary", Size = UDim2.new(1 / 3, -6, 1, 0), LayoutOrder = 2, Parent = buttons })
	local close = Components.button({ Name = "Close", text = "CONTINUE", style = "primary", Size = UDim2.new(1 / 3, -6, 1, 0), LayoutOrder = 3, Parent = buttons })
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
-- Modes page
--------------------------------------------------------------------------

export type ModeRow = { button: TextButton, title: TextLabel, short: TextLabel, gate: Components.Chip, best: TextLabel }
export type VariantRow = { button: TextButton, title: TextLabel, best: TextLabel }

export type Modes = {
	shell: MenuViews.Shell,
	rows: { ModeRow },
	detailTitle: TextLabel,
	description: TextLabel,
	gate: TextLabel,
	variants: { VariantRow },
	variantText: TextLabel,
	boardTitle: TextLabel,
	board: { TextLabel },
	start: TextButton,
	status: TextLabel,
}

function ActivityViews.modes(parent: Instance): Modes
	local shell = MenuViews.screenShell(parent, "ModesPage", "MODES")
	local content = shell.content
	local list = make("Frame", { Name = "List", BackgroundTransparency = 1, Size = UDim2.new(0.42, -12, 1, 0), Parent = content })
	Components.list(list, { Padding = UDim.new(0, Theme.Space.s) })
	local rows: { ModeRow } = {}
	for index = 1, ActivityViews.MODE_ROWS do
		local button = Components.button({ Name = "Mode" .. index, text = "", style = "secondary", Size = UDim2.new(1, 0, 0, 72), LayoutOrder = index, Visible = false, Parent = list })
		local layout = button:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout:Destroy()
		end
		Components.padding(button, Theme.Space.l, Theme.Space.s)
		local title = Components.label({ Name = "ModeTitle", FontFace = Theme.Font.DisplayHeavy, TextSize = Theme.TextSize.Heading, Size = UDim2.new(1, -120, 0, 30), Parent = button })
		local short = small("", { Name = "Short", TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, -120, 0, 18), Parent = button })
		local gate = Components.chip({ Name = "Gate", text = "", color = Color.Accent, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = button })
		local best = small("", { Name = "Best", TextColor3 = Color.Gold, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 32), Size = UDim2.fromOffset(120, 18), Parent = button })
		rows[index] = { button = button, title = title, short = short, gate = gate, best = best }
	end
	local detail = Components.panel({ Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.58, -12, 1, 0), Parent = content })
	Components.padding(detail, Theme.Space.xl, Theme.Space.l)
	Components.list(detail, { Padding = UDim.new(0, Theme.Space.s) })
	local detailTitle = Components.label({ Name = "DetailTitle", FontFace = Theme.Font.DisplayHeavy, TextSize = Theme.TextSize.Title, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1, Parent = detail })
	local description = Components.label({ Name = "Description", TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 2, Parent = detail })
	local gate = small("", { Name = "GateText", LayoutOrder = 3, Parent = detail })
	local variants: { VariantRow } = {}
	for index = 1, ActivityViews.VARIANT_ROWS do
		local button = Components.button({ Name = "Variant" .. index, text = "", style = "ghost", Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 10 + index, Visible = false, Parent = detail })
		local layout = button:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout:Destroy()
		end
		Components.padding(button, Theme.Space.l, 0)
		local title = Components.label({ Name = "VariantTitle", FontFace = Theme.Font.BodyBold, Size = UDim2.new(1, -120, 1, 0), Parent = button })
		local best = Components.label({ Name = "Best", FontFace = Theme.Font.Mono, TextSize = Theme.TextSize.Label, TextColor3 = Color.Gold, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 120, 1, 0), Parent = button })
		variants[index] = { button = button, title = title, best = best }
	end
	local variantText = small("", { Name = "VariantText", TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 20, Parent = detail })
	local boardTitle = small("WEEKLY BOARD", { Name = "BoardTitle", FontFace = Theme.Font.BodyHeavy, LayoutOrder = 30, Parent = detail })
	local board: { TextLabel } = {}
	for index = 1, ActivityViews.BOARD_ROWS do
		board[index] = Components.label({ Name = "Board" .. index, FontFace = Theme.Font.Mono, TextSize = Theme.TextSize.Label, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 30 + index, Parent = detail })
	end
	local start = Components.button({ Name = "Start", text = "START", style = "primary", key = "", Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 50, Parent = detail })
	local status = small("", { Name = "Status", TextColor3 = Color.Warning, LayoutOrder = 51, Parent = detail })
	return {
		shell = shell,
		rows = rows,
		detailTitle = detailTitle,
		description = description,
		gate = gate,
		variants = variants,
		variantText = variantText,
		boardTitle = boardTitle,
		board = board,
		start = start,
		status = status,
	}
end

return ActivityViews
