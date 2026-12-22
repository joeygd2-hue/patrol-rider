--!strict
--[[
	ActivityUiController — the game-mode UI: the activity HUD strip, the
	countdown, the results card, the Modes page and the client-side gate
	visuals (Time Attack gates are drawn here only; the server never sees
	them and validates the car's pose itself).

		ActivityUiController.openModes(onBack?, onStarted?)   -- the Modes page (menu, results card)
		ActivityUiController.closeModes()
		ActivityUiController.isModesOpen(): boolean
		ActivityUiController.setHidden(reason, hidden)        -- MenuController hides the strip with the HUD
		ActivityUiController.showResults(state)               -- ActivityController.Finished handler
		ActivityUiController.formatValue(scoreKind, value): string   -- "1:23.4" / "2,450"
		ActivityUiController.refresh(); ActivityUiController.step(dt)

	Reads ActivityController (state, results, bests) and ProfileController
	(rank gates); calls ActivityController.start / leave. Text updates at
	TEXT_HZ, write-on-change; gates and minimap markers are pooled.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local ActivityViews = require(UI.ActivityViews)
local Components = require(UI.Components)
local Format = require(UI.Format)
local Theme = require(UI.Theme)

local ActivityController = require(script.Parent.ActivityController)
local AudioController = require(script.Parent.AudioController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local VehicleController = require(script.Parent.VehicleController)

local ActivityUiController = { Priority = 82 }

ActivityUiController.TEXT_HZ = 10
ActivityUiController.GATE_WIDTH = 64 -- studs between the two posts
ActivityUiController.GATE_HEIGHT = 26

local Color = Theme.Color

local _gui: ScreenGui? = nil
local modesGui: ScreenGui? = nil
local strip: ActivityViews.Strip? = nil
local countdownLabel: TextLabel? = nil
local results: ActivityViews.Results? = nil
local modes: ActivityViews.Modes? = nil
local hiddenBy: { [string]: boolean } = {}
local textTimer = 0
local selectedMode = 1
local selectedVariant = 1
local modesBack: (() -> ())? = nil
local modesStarted: (() -> ())? = nil
local starting = false
local boardToken = 0
local lastCount = ""
type Gate = { model: Model, left: Part, right: Part, bar: Part }
local gateFolder: Folder? = nil
local gates: { Gate } = {}
local gateKey = ""
local mapMarker: Frame? = nil

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setVisible(item: GuiObject, visible: boolean)
	if item.Visible ~= visible then
		item.Visible = visible
	end
end

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function rank(): number
	local profile = ProfileController.get()
	return if profile then profile.rank else 1
end

-- "1:23.4" for times, "2,450" for points.
function ActivityUiController.formatValue(scoreKind: string?, value: number?): string
	if value == nil or value ~= value then
		return "-"
	end
	if scoreKind == "time" then
		local tenths = math.floor(value * 10 + 0.5)
		return string.format("%d:%02d.%d", tenths // 600, (tenths // 10) % 60, tenths % 10)
	end
	return Format.thousands(value)
end

--------------------------------------------------------------------------
-- HUD strip and countdown
--------------------------------------------------------------------------

local function updateStrip()
	local view, count = strip, countdownLabel
	if not view or not count then
		return
	end
	local state = ActivityController.getState()
	local show = state ~= nil and VehicleController.getModel() ~= nil and next(hiddenBy) == nil
	setVisible(view.frame, show and state ~= nil and state.modeId ~= "training")
	local countdown = ActivityController.countdown()
	local countText = if countdown and countdown > 0 then Format.countdown(countdown) else ""
	if state and state.phase == "running" and (ActivityController.elapsed() or 99) < 0.8 then
		countText = "GO"
	end
	setVisible(count, show and countText ~= "")
	if countText ~= lastCount then
		lastCount = countText
		setText(count, countText)
		count.TextColor3 = if countText == "GO" then Color.Success else Color.Text
		if countText ~= "" and show then
			AudioController.playUi(if countText == "GO" then "confirm" else "click")
		end
	end
	if not state then
		return
	end
	setText(view.title, string.upper(state.title))
	local left = ActivityController.secondsLeft()
	local elapsed = ActivityController.elapsed() or 0
	if state.scoreKind == "time" then
		setText(view.timer, ActivityUiController.formatValue("time", elapsed))
	else
		setText(view.timer, Format.clock(left or elapsed))
	end
	view.timer.TextColor3 = if left and left <= 10 and state.phase == "running" then Color.Warning else Color.Text
	setText(view.objective, state.objective)
	view.bar.set(if state.goal > 0 then state.progress / state.goal else 0)
	if state.scoreKind == "time" then
		setText(view.score, string.format("%d / %d", state.progress, state.goal))
	else
		setText(view.score, Format.thousands(state.score))
	end
	local point, distance = ActivityController.nextCheckpoint()
	local model = VehicleController.getModel()
	setVisible(view.checkpoint, point ~= nil)
	if point and model then
		local pivot = model:GetPivot()
		local toPoint = point - pivot.Position
		local forward = pivot.LookVector
		local angle = math.atan2(forward.X * toPoint.Z - forward.Z * toPoint.X, forward.X * toPoint.X + forward.Z * toPoint.Z)
		view.arrow.Rotation = math.deg(angle)
		local label = if state.nextCheckpoint and state.checkpoints
			then string.format("GATE %d/%d  ·  %s", state.nextCheckpoint, #state.checkpoints, Format.distance(distance or 0, unit()))
			else Format.distance(distance or 0, unit())
		setText(view.distance, label)
	end
end

--------------------------------------------------------------------------
-- Results card
--------------------------------------------------------------------------

local RESULT_TEXT: { [string]: string } = {
	completed = "COMPLETED",
	failed = "FAILED",
	timeout = "TIME UP",
	false_start = "FALSE START",
	rejected = "RUN REJECTED",
}

-- Shows the results card for a finished run (not for Training: its own card).
function ActivityUiController.showResults(state: Types.ActivityState)
	local card = results
	if not card or state.modeId == "training" then
		return
	end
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
		setVisible(row.frame, line ~= nil)
		if line then
			setText(row.label, line.label)
			setText(row.value, line.value)
			setText(row.extra, "")
		end
	end
	local reward = state.reward
	local lines = if reward then reward.lines else {}
	for index, row in card.rewards do
		local line = lines[index]
		setVisible(row.frame, line ~= nil)
		if line then
			setText(row.label, line.label)
			setText(row.value, Format.plusCredits(line.credits))
			setText(row.extra, Format.plusXp(line.xp))
		end
	end
	setVisible(card.total.frame, reward ~= nil)
	if reward then
		setText(card.total.value, Format.plusCredits(reward.totalCredits))
		setText(card.total.extra, Format.plusXp(reward.totalXp))
	end
	local best = if state.best then ActivityUiController.formatValue(state.scoreKind, state.best) else nil
	setText(card.best, if state.newBest then "NEW PERSONAL BEST" elseif best then "PERSONAL BEST  " .. best else "")
	setVisible(card.best, card.best.Text ~= "")
	setText(card.board, if state.boardRank then string.format("WEEKLY BOARD  #%d", state.boardRank) elseif state.boardId and completed then "WEEKLY BOARD  ..." else "")
	setVisible(card.board, card.board.Text ~= "")
	setVisible(card.practice, state.practiceFor ~= nil)
	if state.practiceFor then
		setText(card.practice, "PRACTICE RUN  ·  REWARDS AGAIN IN " .. Format.clock(state.practiceFor))
	end
	setVisible(card.frame, true)
	AudioController.playUi(if completed then "reward" else "toast")
end

local function hideResults()
	local card = results
	if card then
		setVisible(card.frame, false)
	end
	ActivityController.clearResult()
end

--------------------------------------------------------------------------
-- Modes page
--------------------------------------------------------------------------

local function modeList(): { Activities.ModeDef }
	return Activities.all()
end

local function refreshBoard(mode: Activities.ModeDef, variant: Activities.VariantDef)
	local view = modes
	if not view then
		return
	end
	boardToken += 1
	local token = boardToken
	local boardId = Activities.boardId(mode, variant)
	setVisible(view.boardTitle, boardId ~= nil)
	for _, label in view.board do
		setText(label, "")
	end
	if not boardId then
		return
	end
	setText(view.board[1], "Loading...")
	task.spawn(function()
		local ok, entries = ActivityController.fetchBoard(boardId)
		if token ~= boardToken then
			return
		end
		local list = if ok and entries then entries else {}
		for index, label in view.board do
			local entry = list[index]
			if entry then
				setText(label, string.format("%2d  %-20s %s", entry.rank, entry.name, ActivityUiController.formatValue(mode.scoreKind, entry.value)))
			else
				setText(label, if index == 1 then (if ok then "No times this week yet." else "Board unavailable.") else "")
			end
		end
	end)
end

local function refreshModes()
	local view = modes
	if not view then
		return
	end
	local list = modeList()
	local myRank = rank()
	local active = ActivityController.getState()
	for index, row in view.rows do
		local mode = list[index]
		setVisible(row.button, mode ~= nil)
		if mode then
			local locked = myRank < mode.rankGate
			setText(row.title, string.upper(mode.title))
			setText(row.short, mode.short)
			row.gate.set(if locked then "RANK " .. mode.rankGate else "OPEN", if locked then Color.TextDim else Color.Success)
			local best = ActivityController.bestFor(mode.id, nil)
			setText(row.best, if best then "BEST " .. ActivityUiController.formatValue(mode.scoreKind, best) else "")
			row.button.BackgroundColor3 = if index == selectedMode then Color.Accent else Color.PanelRaised
			row.title.TextColor3 = if locked then Color.TextDim else Color.Text
		end
	end
	local mode = list[selectedMode]
	if not mode then
		return
	end
	selectedVariant = math.clamp(selectedVariant, 1, #mode.variants)
	local variant = mode.variants[selectedVariant]
	local locked = myRank < mode.rankGate
	setText(view.detailTitle, string.upper(mode.title))
	setText(view.description, mode.description)
	setText(view.gate, if locked then string.format("Unlocks at rank %d (%s)", mode.rankGate, RankMath.title(mode.rankGate)) else "Open to your rank")
	view.gate.TextColor3 = if locked then Color.Warning else Color.Success
	for index, row in view.variants do
		local entry = mode.variants[index]
		setVisible(row.button, entry ~= nil and #mode.variants > 1)
		if entry then
			setText(row.title, entry.title)
			local best = ActivityController.bestFor(mode.id, entry.id)
			setText(row.best, if best then ActivityUiController.formatValue(mode.scoreKind, best) else "")
			row.button.BackgroundTransparency = if index == selectedVariant then 0.1 else 0.55
		end
	end
	setText(view.variantText, variant.description)
	local isActive = active ~= nil and active.modeId == mode.id
	local label = if isActive then "LEAVE ACTIVITY" elseif starting then "STARTING..." else "START"
	Components.setButton(view.start, label, InputController.getBindingText("Respond"))
	view.start.Active = not locked and not starting and (active == nil or isActive)
	view.start.BackgroundColor3 = if isActive then Color.Pursuit elseif locked or active then Color.PanelRaised else Color.Accent
	if active and not isActive then
		setText(view.status, "Leave your current activity first.")
	elseif not starting then
		setText(view.status, "")
	end
end

local function selectMode(index: number)
	selectedMode = index
	selectedVariant = 1
	refreshModes()
	local mode = modeList()[index]
	if mode then
		refreshBoard(mode, mode.variants[1])
	end
	AudioController.playUi("click")
end

local function selectVariant(index: number)
	selectedVariant = index
	refreshModes()
	local mode = modeList()[selectedMode]
	if mode and mode.variants[index] then
		refreshBoard(mode, mode.variants[index])
	end
	AudioController.playUi("click")
end

local function setGameplayHidden(reason: string, hidden: boolean)
	HudController.setHidden(reason, hidden)
	DispatchUiController.setHidden(reason, hidden)
	RadarUiController.setHidden(reason, hidden)
	MinimapController.setHidden(reason, hidden)
	ActivityUiController.setHidden(reason, hidden)
end

-- Opens the Modes page. `onBack` runs on BACK (default: just close);
-- `onStarted` after a mode started (the menu closes itself with it).
function ActivityUiController.openModes(onBack: (() -> ())?, onStarted: (() -> ())?)
	local screen, view = modesGui, modes
	if not screen or not view then
		return
	end
	modesBack = onBack
	modesStarted = onStarted
	screen.Enabled = true
	view.shell.frame.Visible = true
	setGameplayHidden("modes", true)
	local active = ActivityController.getState()
	if active then
		for index, mode in modeList() do
			if mode.id == active.modeId then
				selectedMode = index
			end
		end
	end
	selectMode(selectedMode)
	if InputController.getDevice() == "gamepad" then
		game:GetService("GuiService").SelectedObject = view.rows[selectedMode].button
	end
end

-- Closes the Modes page without running the back callback.
function ActivityUiController.closeModes()
	local screen, view = modesGui, modes
	if screen then
		screen.Enabled = false
	end
	if view then
		view.shell.frame.Visible = false
	end
	setGameplayHidden("modes", false)
end

-- True while the Modes page is open.
function ActivityUiController.isModesOpen(): boolean
	return modesGui ~= nil and (modesGui :: ScreenGui).Enabled
end

local function onStart()
	local mode = modeList()[selectedMode]
	local view = modes
	if not mode or not view or starting then
		return
	end
	local active = ActivityController.getState()
	if active and active.modeId == mode.id then
		ActivityController.leave()
		AudioController.playUi("confirm")
		return
	end
	if active or rank() < mode.rankGate then
		AudioController.playUi("error")
		return
	end
	local variant = mode.variants[selectedVariant]
	starting = true
	refreshModes()
	AudioController.playUi("confirm")
	task.spawn(function()
		local ok, code = ActivityController.start(mode.id, variant.id)
		starting = false
		if ok then
			ActivityUiController.closeModes()
			local callback = modesStarted
			if callback then
				callback()
			end
		else
			AudioController.playUi("error")
			setText(view.status, "Could not start (" .. tostring(code) .. ").")
			refreshModes()
		end
	end)
end

--------------------------------------------------------------------------
-- Gates (client-side visuals only) and the minimap objective marker
--------------------------------------------------------------------------

local function gatePart(name: string, size: Vector3, parent: Instance): Part
	return Components.make("Part", {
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

local function buildGate(index: number): Gate
	local model = Components.make("Model", { Name = "Gate" .. index })
	local height = ActivityUiController.GATE_HEIGHT
	local left = gatePart("Left", Vector3.new(2, height, 2), model)
	local right = gatePart("Right", Vector3.new(2, height, 2), model)
	local bar = gatePart("Bar", Vector3.new(ActivityUiController.GATE_WIDTH, 2.5, 1), model)
	return { model = model, left = left, right = right, bar = bar }
end

-- Orientation of the road at `point` (the lane the gate sits on).
local function gateFrame(point: Vector3): CFrame
	local graph = WorldData.get().graph
	local hit = graph:nearest(point, 120, nil)
	if hit then
		local position, direction = graph:sample(hit.laneId, hit.s)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		if flat.Magnitude > 1e-3 then
			return CFrame.lookAt(Vector3.new(point.X, position.Y, point.Z), Vector3.new(point.X, position.Y, point.Z) + flat)
		end
	end
	return CFrame.new(point)
end

local function placeGate(gate: Gate, point: Vector3, primary: boolean)
	local frame = gateFrame(point)
	local half = ActivityUiController.GATE_WIDTH * 0.5
	local height = ActivityUiController.GATE_HEIGHT
	gate.left.CFrame = frame * CFrame.new(-half, height * 0.5, 0)
	gate.right.CFrame = frame * CFrame.new(half, height * 0.5, 0)
	gate.bar.CFrame = frame * CFrame.new(0, height, 0)
	local color = if primary then Color.Accent else Color.TextDim
	local transparency = if primary then 0.25 else 0.6
	for _, part in { gate.left, gate.right, gate.bar } do
		part.Color = color
		part.Transparency = transparency
	end
	gate.model.Parent = gateFolder
end

-- Shows the next two gates (or the training marker) for `state`; hides
-- everything without one. Rebuilds only when the objective changes.
function ActivityUiController.updateGates(state: Types.ActivityState?)
	local points: { Vector3 } = {}
	if state and state.phase ~= "finished" then
		local list, index = state.checkpoints, state.nextCheckpoint
		if list and index then
			for offset = 0, 1 do
				local point = list[index + offset]
				if point then
					table.insert(points, point)
				end
			end
		elseif state.target then
			table.insert(points, state.target)
		end
	end
	local key = ""
	for _, point in points do
		key ..= string.format("%d,%d;", math.floor(point.X), math.floor(point.Z))
	end
	if key == gateKey then
		return
	end
	gateKey = key
	local folder = gateFolder
	if not folder then
		folder = Components.make("Folder", { Name = "ActivityGates", Parent = workspace })
		gateFolder = folder
	end
	for index = 1, 2 do
		local point = points[index]
		local gate = gates[index]
		if point then
			if not gate then
				gate = buildGate(index)
				gates[index] = gate
			end
			placeGate(gate, point, index == 1)
		elseif gate then
			gate.model.Parent = nil
		end
	end
	local marker = mapMarker
	if marker then
		marker.Visible = points[1] ~= nil
		if points[1] then
			marker.Position = MinimapController.mapOffset(points[1])
		end
	end
end

local function buildMapMarker()
	local overlay = MinimapController.getOverlay()
	if not overlay or mapMarker then
		return
	end
	local marker = Components.make("Frame", {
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
	mapMarker = marker
end

--------------------------------------------------------------------------
-- Driver and lifecycle
--------------------------------------------------------------------------

-- Hides (or shows again) the HUD strip for `reason`.
function ActivityUiController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	updateStrip()
end

local function applyLayout()
	local view = strip
	if view then
		local touch = InputController.getDevice() == "touch"
		view.frame.Position = UDim2.fromOffset(24, ActivityViews.STRIP_TOP + (if touch then 84 else 0))
	end
end

-- Re-reads every source and redraws (tests, device changes).
function ActivityUiController.refresh()
	updateStrip()
	if ActivityUiController.isModesOpen() then
		refreshModes()
	end
end

-- Per-frame driver. `dt` seconds; does not yield.
function ActivityUiController.step(dt: number)
	textTimer += dt
	if textTimer >= 1 / ActivityUiController.TEXT_HZ then
		textTimer = 0
		updateStrip()
	end
	ActivityUiController.updateGates(ActivityController.getState())
end

function ActivityUiController.Init(_self: any)
	local screen, root = Components.screen("Activity", { order = 12 })
	_gui = screen
	strip = ActivityViews.strip(root)
	countdownLabel = ActivityViews.countdown(root)
	results = ActivityViews.results(root)
	local page, pageRoot = Components.screen("Modes", { order = 51, enabled = false })
	modesGui = page
	modes = ActivityViews.modes(pageRoot)
end

function ActivityUiController.Start(_self: any)
	local card = results :: ActivityViews.Results
	card.close.Activated:Connect(hideResults)
	card.retry.Activated:Connect(function()
		local last = ActivityController.getResult()
		hideResults()
		if last then
			task.spawn(ActivityController.start, last.modeId, last.variantId)
		end
	end)
	card.modes.Activated:Connect(function()
		hideResults()
		ActivityUiController.openModes(nil, nil)
	end)
	local view = modes :: ActivityViews.Modes
	view.shell.back.Activated:Connect(function()
		ActivityUiController.closeModes()
		local callback = modesBack
		if callback then
			callback()
		end
	end)
	for index, row in view.rows do
		row.button.Activated:Connect(function()
			selectMode(index)
		end)
	end
	for index, row in view.variants do
		row.button.Activated:Connect(function()
			selectVariant(index)
		end)
	end
	view.start.Activated:Connect(onStart)
	ActivityController.Finished:Connect(ActivityUiController.showResults)
	ActivityController.Changed:Connect(function()
		updateStrip()
		if ActivityUiController.isModesOpen() then
			refreshModes()
		end
	end)
	ActivityController.Changed:Connect(function()
		if ActivityController.getState() ~= nil then
			local resultCard = results
			if resultCard then
				setVisible(resultCard.frame, false)
			end
		end
	end)
	ProfileController.Changed:Connect(function()
		if ActivityUiController.isModesOpen() then
			refreshModes()
		end
	end)
	InputController.DeviceChanged:Connect(applyLayout)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if pressed and actionId == "Respond" and ActivityUiController.isModesOpen() then
			onStart()
		end
	end)
	applyLayout()
	buildMapMarker()
	RunService.PreRender:Connect(ActivityUiController.step)
end

return ActivityUiController
