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
local Types = require(Shared.Types)
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local ActivityViews = require(UI.ActivityViews)
local HudLayout = require(UI.HudLayout)
local Components = require(UI.Components)
local Format = require(UI.Format)
local ModesViews = require(UI.ModesViews)
local Theme = require(UI.Theme)

local ActivityController = require(script.Parent.ActivityController)
local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local VehicleController = require(script.Parent.VehicleController)

local ActivityUiController = { Priority = 82 }

ActivityUiController.TEXT_HZ = 10
ActivityUiController.RESULTS_SECONDS = 20 -- the results card hides itself after this long

local Color = Theme.Color

local _gui: ScreenGui? = nil
local modesGui: ScreenGui? = nil
local strip: ActivityViews.Strip? = nil
local countdownLabel: TextLabel? = nil
local results: ActivityViews.Results? = nil
local modes: ModesViews.Modes? = nil
local hiddenBy: { [string]: boolean } = {}
local textTimer = 0
local selectedMode = 1
local selectedVariant = 1
local modesBack: (() -> ())? = nil
local modesStarted: (() -> ())? = nil
local starting = false
local boardToken = 0
local lastCount = ""
local gateFolder: Folder? = nil
local gates: { ActivityViews.Gate } = {}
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
	return ActivityViews.formatValue(scoreKind, value)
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
	local point, distance = ActivityController.nextCheckpoint()
	local model = VehicleController.getModel()
	ActivityViews.fillStrip(view, state, {
		left = ActivityController.secondsLeft(),
		elapsed = ActivityController.elapsed() or 0,
		point = point,
		distance = distance,
		pivot = if model then model:GetPivot() else nil,
		unit = unit(),
	})
end

--------------------------------------------------------------------------
-- Results card
--------------------------------------------------------------------------

local resultsUntil = 0

-- Shows the results card for a finished run (not for Training: its own card).
function ActivityUiController.showResults(state: Types.ActivityState)
	local card = results
	if not card or state.modeId == "training" then
		return
	end
	ActivityViews.fillResults(card, state)
	Components.setButton(card.retry, "RETRY", InputController.getBindingText("Respond"))
	Components.setButton(card.close, "CONTINUE", InputController.getBindingText("Decline"))
	resultsUntil = os.clock() + ActivityUiController.RESULTS_SECONDS
	AudioController.playUi(if state.result == "completed" then "reward" else "toast")
end

local function hideResults()
	local card = results
	if card then
		setVisible(card.frame, false)
	end
	ActivityController.clearResult()
end

local function retry()
	local last = ActivityController.getResult()
	hideResults()
	if last then
		task.spawn(ActivityController.start, last.modeId, last.variantId)
	end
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
				setText(
					label,
					string.format(
						"%2d  %-20s %s",
						entry.rank,
						entry.name,
						ActivityUiController.formatValue(mode.scoreKind, entry.value)
					)
				)
			else
				setText(
					label,
					if index == 1 then (if ok then "No times this week yet." else "Board unavailable.") else ""
				)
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
	local mode = list[selectedMode]
	if mode then
		selectedVariant = math.clamp(selectedVariant, 1, #mode.variants)
	end
	local active = ActivityController.getState()
	ModesViews.fill(view, {
		modes = list,
		selectedMode = selectedMode,
		selectedVariant = selectedVariant,
		rank = rank(),
		activeModeId = if active then active.modeId else nil,
		starting = starting,
		startKey = InputController.getBindingText("Respond"),
		bestFor = ActivityController.bestFor,
		format = ActivityViews.formatValue,
	})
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

-- Orientation of the road at `point` (the lane the gate sits on).
local function gateFrame(point: Vector3): CFrame
	local graph = WorldData.get().graph
	local hit = graph:nearest(point, 120, nil)
	if hit then
		local position, direction = graph:sample(hit.laneId, hit.s)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		if flat.Magnitude > 1e-3 then
			return CFrame.lookAt(
				Vector3.new(point.X, position.Y, point.Z),
				Vector3.new(point.X, position.Y, point.Z) + flat
			)
		end
	end
	return CFrame.new(point)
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
				gate = ActivityViews.gate(index)
				gates[index] = gate
			end
			ActivityViews.placeGate(gate, gateFrame(point), index == 1, folder)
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
	if overlay and not mapMarker then
		mapMarker = ActivityViews.mapMarker(overlay)
	end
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
		-- touch: the speedometer owns the space under the minimap -> top centre
		local touch = InputController.getDevice() == "touch"
		view.frame.AnchorPoint = if touch then Vector2.new(0.5, 0) else Vector2.new(0, 0)
		view.frame.Position = if touch
			then UDim2.new(0.5, 0, 0, HudLayout.TOUCH_STRIP_TOP)
			else UDim2.fromOffset(24, ActivityViews.STRIP_TOP)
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
	local card = results
	if card and card.frame.Visible and resultsUntil > 0 and os.clock() >= resultsUntil then
		resultsUntil = 0
		setVisible(card.frame, false)
	end
end

function ActivityUiController.Init(_self: any)
	local screen, root = Components.screen("Activity", { order = 12 })
	_gui = screen
	strip = ActivityViews.strip(root)
	countdownLabel = ActivityViews.countdown(root)
	results = ActivityViews.results(root)
	local page, pageRoot = Components.screen("Modes", { order = 51, enabled = false })
	modesGui = page
	modes = ModesViews.page(pageRoot)
end

function ActivityUiController.Start(_self: any)
	local card = results :: ActivityViews.Results
	card.close.Activated:Connect(hideResults)
	card.retry.Activated:Connect(retry)
	card.modes.Activated:Connect(function()
		hideResults()
		ActivityUiController.openModes(nil, nil)
	end)
	local view = modes :: ModesViews.Modes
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
		if not pressed then
			return
		end
		if actionId == "Respond" and ActivityUiController.isModesOpen() then
			onStart()
			return
		end
		local resultCard = results
		if resultCard and resultCard.frame.Visible and DispatchController.getOffer() == nil then
			if actionId == "Respond" then
				retry()
			elseif actionId == "Decline" then
				hideResults()
			end
		end
	end)
	applyLayout()
	buildMapMarker()
	RunService.PreRender:Connect(ActivityUiController.step)
end

return ActivityUiController
