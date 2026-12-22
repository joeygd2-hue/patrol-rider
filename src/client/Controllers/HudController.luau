--!strict
--[[
	HudController — the driving HUD, laid out like the owner's reference
	(zones in UI/HudLayout; the road in the centre stays clear):

		top centre    rank bar (title, XP bar, next rank) and the patrol score
		              panel: four cells (unit status, shift time, conduct, pay
		              multiplier; in a pursuit: time, combo, arrest multiplier),
		              the cream shift-score bar and the last gain
		right edge    six action tiles (lights, siren, radar, camera, map,
		              menu) with the key printed under each; the lights and
		              siren tiles show their state in a tag
		bottom right  speedometer: gear, big speed + unit, segmented rev bar
		              with 1000-rpm ticks and the redline zone, green Focus
		              meter; the road sign and speed limit above it
		bottom left   credits and the last credit gain

	The hudStyle setting "clean" leaves one small ring gauge (revs around, gear,
	speed) in the speedometer's place; the score strip, minimap and road sign
	come back during a highway run, a call or a pursuit.

	Update discipline: nothing is rebuilt after Init; every write happens
	only on change; text refreshes at most TEXT_HZ (10 Hz), the rev bar at
	ARC_HZ, the location at LOCATION_HZ. The HUD shows while the local player
	drives and no screen has hidden it (HudController.setHidden).

	Emergency controls: LightsUp / LightsDown / SirenCycle / Horn actions are
	turned into SetEmergency / SetHorn requests (the server validates and
	writes the model attributes the tiles read back). Clicking a tile fires
	the same action as its key.

		HudController.setHidden(reason, hidden)   -- e.g. ("menu", true)
		HudController.setLayout("default" | "touch")
		HudController.isShown(): boolean
		HudController.refresh()                   -- immediate full update (tests)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local HudActions = require(UI.HudActions)
local HudLayout = require(UI.HudLayout)
local HudLocation = require(UI.HudLocation)
local HudPanels = require(UI.HudPanels)
local HudViews = require(UI.HudViews)
local Layout = require(UI.Layout)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local DispatchController = require(script.Parent.DispatchController)
local HighwayController = require(script.Parent.HighwayController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local ProfileController = require(script.Parent.ProfileController)
local PursuitController = require(script.Parent.PursuitController)
local VehicleController = require(script.Parent.VehicleController)

local HudController = { Priority = 60 }

HudController.TEXT_HZ = 10
HudController.ARC_HZ = 30
HudController.LOCATION_HZ = 2

local Attr = GameConfig.VehicleAttributes
local Color = Theme.Color

local gui: ScreenGui? = nil
local cluster: HudViews.SpeedCluster? = nil
local ringGauge: HudViews.RingGauge? = nil -- built when the clean style is first chosen
local location: HudLocation.LocationCluster? = nil
local money: HudViews.MoneyPill? = nil
local actions: HudActions.ActionColumn? = nil
local rankBar: HudPanels.RankBar? = nil
local score: HudPanels.ScorePanel? = nil

local hiddenBy: { [string]: boolean } = {}
local textTimer, arcTimer, locationTimer = 0, 0, 0

-- Shift bookkeeping (the shift starts when the player takes the wheel).
local shift =
	{ started = 0, xp = -1, lastXp = -1, lastCredits = -1, gainUntil = 0, runTextUntil = 0, profileDirty = true }

-- Cached shown values (write-on-change).
local shown = {
	speed = -1,
	unit = "",
	gear = "",
	transmission = "",
	nearRedline = false,
	keysDevice = "",
	gainShown = false,
}

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function driving(): boolean
	return VehicleController.getState() ~= nil
end

local function applyVisibility()
	local screen = gui
	if not screen then
		return
	end
	local visible = driving() and next(hiddenBy) == nil
	if screen.Enabled ~= visible then
		screen.Enabled = visible
	end
end

-- Hides (or shows again) the HUD for `reason` ("menu", "cinematic", ...).
function HudController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	applyVisibility()
end

local layoutMode = "default"

-- Clean style (setting hudStyle): one ring gauge. What a run, a call or a
-- pursuit needs comes back while it lasts (`busy`).
local style = { clean = false, busy = false }

local function applyStyle()
	local view, where, cash, column, rank = cluster, location, money, actions, rankBar
	if not view or not where or not cash or not column or not rank then
		return
	end
	local touch = layoutMode == "touch"
	local bare = style.clean and not style.busy
	view.frame.Visible = not style.clean
	if ringGauge then
		ringGauge.frame.Visible = style.clean
	end
	where.frame.Visible = not touch and not bare
	column.frame.Visible = not touch and not style.clean
	rank.frame.Visible = not touch and not style.clean
	cash.frame.Visible = not style.clean
	MinimapController.setHidden("hudStyle", bare)
end

local function placeLayout()
	local view, where, cash, panel = cluster, location, money, score
	if not view or not where or not cash or not panel then
		return
	end
	-- zones from HudLayout: the lower-centre band stays clear for the car;
	-- touch moves the speedometer and credits under the minimap
	local touch = layoutMode == "touch"
	local size = HudLayout.rootSize()
	local mode = if touch then "touch" else "default"
	for name, frame in { Cluster = view.frame, Money = cash.frame, Location = where.frame } :: { [string]: GuiObject } do
		local zone = HudLayout.zone(size.X, size.Y, mode, name)
		if zone then
			HudLayout.apply(frame, zone, size.X, size.Y)
		end
	end
	local ring = ringGauge
	if ring then
		ring.frame.AnchorPoint, ring.frame.Position = view.frame.AnchorPoint, view.frame.Position
	end
	panel.frame.Position = UDim2.new(0.5, 0, 0, if touch then HudLayout.TOUCH_STRIP_TOP else HudLayout.SCORE_TOP)
	panel.frame.Visible = not (touch or style.clean) or HighwayController.getRun() ~= nil
	applyStyle()
end

-- Forgets what the texts show and marks the redline: after taking the wheel,
-- and when the ring gauge appears.
local function resetGauges()
	for key, value in shown :: any do
		if type(value) == "number" then
			(shown :: any)[key] = -1
		elseif type(value) == "string" then
			(shown :: any)[key] = ""
		end
	end
	local view, ring = cluster, ringGauge
	local state = VehicleController.getState()
	if view and state then
		local maxRpm = math.max(state.redline * 1.12, 1)
		view.rpm.setZone(state.redline / maxRpm, Color.Redline)
		HudViews.setTicks(view, maxRpm)
		if ring then
			ring.rpm.setZone(state.redline / maxRpm, Color.Redline)
		end
	end
end

local function setStyle(clean: boolean)
	local view = cluster
	if clean == style.clean or not view then
		return
	end
	style.clean = clean
	if clean and not ringGauge then
		ringGauge = HudViews.ringGauge(view.frame.Parent :: Instance)
		resetGauges()
	end
	placeLayout()
end

-- "default" (reference layout) or "touch" (speedometer under the minimap).
function HudController.setLayout(mode: string)
	if mode == layoutMode then
		return
	end
	layoutMode = mode
	placeLayout()
end

-- True when the HUD is on screen.
function HudController.isShown(): boolean
	return gui ~= nil and (gui :: ScreenGui).Enabled
end

--------------------------------------------------------------------------
-- Emergency controls (light stage / siren tone / horn requests)
--------------------------------------------------------------------------

local function emergencyState(): (number, string)
	local model = VehicleController.getModel()
	if not model then
		return 0, "off"
	end
	local stage = model:GetAttribute(Attr.LightStage)
	local tone = model:GetAttribute(Attr.SirenTone)
	return if type(stage) == "number" then stage else 0, if type(tone) == "string" then tone else "off"
end

local lastTone = GameConfig.SirenTones[1]

local function requestEmergency(stage: number, tone: string)
	stage = math.clamp(stage, 0, 3)
	if not VehicleController.getModel() then
		return
	end
	Net.fire("SetEmergency", stage, tone)
end

local function onAction(actionId: string, pressed: boolean)
	if not driving() then
		return
	end
	if actionId == "Horn" then
		Net.fire("SetHorn", pressed)
		return
	end
	if not pressed then
		return
	end
	local stage, tone = emergencyState()
	if tone ~= "off" then
		lastTone = tone
	end
	if actionId == "LightsUp" then
		requestEmergency(stage + 1, lastTone)
	elseif actionId == "LightsDown" then
		requestEmergency(stage - 1, lastTone)
	elseif actionId == "SirenCycle" then
		if stage < GameConfig.LightStage.Code3 then
			requestEmergency(GameConfig.LightStage.Code3, lastTone)
		else
			local tones = GameConfig.SirenTones
			local index = table.find(tones, lastTone) or 0
			lastTone = tones[index % #tones + 1]
			requestEmergency(stage, lastTone)
		end
	end
end

--------------------------------------------------------------------------
-- Updates
--------------------------------------------------------------------------

local function updateArc()
	local view = cluster
	local state = VehicleController.getState()
	if not view or not state then
		return
	end
	local maxRpm = math.max(state.redline * 1.12, 1)
	local fraction = math.clamp(state.rpm / maxRpm, 0, 1)
	local nearRedline = state.rpm >= state.redline * 0.94
	local lit = if nearRedline then Color.Redline else Color.Text
	local ring = ringGauge
	if style.clean and ring then
		ring.rpm.set(fraction, lit)
	else
		view.rpm.set(fraction, lit)
	end
end

local function updateKeys()
	local column = actions
	local device = InputController.getDevice()
	if not column or device == shown.keysDevice then
		return
	end
	shown.keysDevice = device
	HudActions.applyKeys(column, InputController.getBindingText)
end

local function updateTiles()
	local column = actions
	if not column then
		return
	end
	local stage, tone = emergencyState()
	HudActions.applyEmergency(column, stage, tone)
	updateKeys()
end

local function statusDisplay(): string
	local current = DispatchController.getStatus()
	local active = DispatchController.getActive()
	if active and (active.phase == "Pursuit" or active.phase == "Escalated") then
		return "Pursuit"
	elseif active and active.mode == "stop" then
		return "Stop"
	end
	return current
end

local function updatePatrol()
	local panel, cash, rank = score, money, rankBar
	if not panel or not cash or not rank then
		return
	end
	local profile = ProfileController.get()
	local display = statusDisplay()
	local sign = DispatchController.getCallSign() or ""
	local hud = PursuitController.getHud()
	local run = if hud then nil else HighwayController.getRun()
	local cells = if hud
		then HudPanels.pursuitCells(display, sign, hud.elapsed, hud.combo, hud.multiplier)
		elseif run then HudPanels.runCells(run)
		else HudPanels.patrolCells(
			display,
			sign,
			os.clock() - shift.started,
			if profile then profile.rank else 1,
			if profile then profile.conduct else 50
		)
	HudPanels.applyCells(panel, cells)
	if profile then
		if shift.xp < 0 then
			shift.xp = profile.xp
		end
		HudPanels.applyPoints(
			panel,
			if run
				then Format.thousands(run.points) .. " PTS"
				else Format.thousands(math.max(profile.xp - shift.xp, 0)) .. " XP",
			run
		)
		if shift.profileDirty then
			shift.profileDirty = false
			HudPanels.applyRank(rank, profile.xp)
			local credits = Format.credits(profile.credits)
			if cash.credits.Text ~= credits then
				cash.credits.Text = credits
			end
		end
	end
	local gainOn = os.clock() < shift.gainUntil
	-- phones and the clean style: only while a run (or a pursuit) is on, and
	-- for the line that says how it ended
	local short = run ~= nil or os.clock() < shift.runTextUntil
	panel.frame.Visible = short or (layoutMode ~= "touch" and (not style.clean or hud ~= nil))
	local busy = short or hud ~= nil or DispatchController.getActive() ~= nil
	if busy ~= style.busy then
		style.busy = busy
		if style.clean then
			applyStyle()
		end
	end
	if gainOn ~= shown.gainShown then
		shown.gainShown = gainOn
		panel.gain.Visible = gainOn
		cash.gain.Visible = gainOn and cash.gain.Text ~= ""
	end
end

local function updateText()
	local view, ring = cluster, ringGauge
	local state = VehicleController.getState()
	if not view or not state then
		return
	end
	local speedUnit = unit()
	local speed = Format.speedValue(state.speed, speedUnit)
	if speed ~= shown.speed then
		shown.speed = speed
		view.speed.Text = tostring(speed)
		if ring then
			ring.speed.Text = view.speed.Text
		end
	end
	if speedUnit ~= shown.unit then
		shown.unit = speedUnit
		view.unit.Text = Format.unitLabel(speedUnit)
		if ring then
			ring.unit.Text = view.unit.Text
		end
	end
	local gear = Format.gear(state.gear)
	if gear ~= shown.gear then
		shown.gear = gear
		view.gear.Text = gear
		if ring then
			ring.gear.Text = gear
		end
	end
	local nearRedline = state.transmission == "manual" and state.rpm >= state.redline * 0.94
	if nearRedline ~= shown.nearRedline then
		shown.nearRedline = nearRedline
		view.gear.TextColor3 = if nearRedline then Color.Redline else Color.Text
		if ring then
			ring.gear.TextColor3 = view.gear.TextColor3
		end
	end
	local transmission = if state.transmission == "manual" then "M" else "A"
	if transmission ~= shown.transmission then
		shown.transmission = transmission
		view.transmission.Text = transmission
	end
	-- Focus: the pursuit's boost meter (hidden outside a pursuit)
	local hud = PursuitController.getHud()
	local focus = if hud and hud.focus then hud.focus else 0
	local boosting = hud ~= nil and (hud.boost or 0) > 0
	view.focus.set(focus, if boosting then Color.Warning else Color.Go)
	if view.focusRow.Visible ~= (hud ~= nil) then
		view.focusRow.Visible = hud ~= nil
	end
	updateTiles()
	updatePatrol()
end

local function updateLocation()
	local view = location
	local model = VehicleController.getModel()
	local state = VehicleController.getState()
	if not view or not model or not state then
		return
	end
	local stage = emergencyState()
	HudLocation.update(view, model:GetPivot(), state.speed, unit(), stage)
end

-- Immediate full update of every widget (used on entry and by tests).
function HudController.refresh()
	updateArc()
	updateText()
	updateLocation()
end

-- Keeps a throttle's phase (a true N Hz, not N Hz minus float drift) unless
-- it fell far behind or was forced with math.huge.
local function throttle(timer: number, period: number): number
	return if timer >= period * 2 then 0 else timer - period
end

-- Per-frame driver: throttled widget updates. `dt` in seconds; does not yield.
function HudController.step(dt: number)
	applyVisibility()
	if not driving() then
		return
	end
	arcTimer += dt
	textTimer += dt
	locationTimer += dt
	if arcTimer >= 1 / HudController.ARC_HZ then
		arcTimer = throttle(arcTimer, 1 / HudController.ARC_HZ)
		updateArc()
	end
	if textTimer >= 1 / HudController.TEXT_HZ then
		textTimer = throttle(textTimer, 1 / HudController.TEXT_HZ)
		updateText()
	end
	if locationTimer >= 1 / HudController.LOCATION_HZ then
		locationTimer = throttle(locationTimer, 1 / HudController.LOCATION_HZ)
		updateLocation()
	end
end

-- Shows the line under the score bar for a while.
local function showGain()
	if score then
		shift.gainUntil = os.clock() + HudPanels.GAIN_SECONDS
		shown.gainShown = false
		score.gain.Visible = true
		Motion.tween(score.gain, { TextTransparency = 0 }, Theme.Motion.In)
	end
end

local function onPass(points: number, precision: boolean)
	if score then
		score.gain.Text = HudPanels.passText(points, precision)
		showGain()
		textTimer = math.huge
	end
end

local function onRunEnded(result: HighwayController.Result)
	if score and result.shown then
		score.gain.Text = HudPanels.runEndText(result.crashed, result.points, result.credits, result.best)
		shift.runTextUntil = os.clock() + HudPanels.GAIN_SECONDS
		showGain()
	end
	textTimer = math.huge
end

-- Profile changed: queue the rank / credits rewrite and show what rose.
local function onProfile(profile: any)
	setStyle(ProfileController.getSetting("hudStyle") == "clean")
	shift.profileDirty = true
	local credits, xp = profile.credits :: number, profile.xp :: number
	if shift.lastXp >= 0 then
		local gainedCredits = math.max(credits - shift.lastCredits, 0)
		local gainedXp = math.max(xp - shift.lastXp, 0)
		local text = HudPanels.gainText(gainedCredits, gainedXp)
		if text ~= "" and score and money then
			if os.clock() >= shift.runTextUntil then -- the end of a run says more than its pay
				score.gain.Text = text
			end
			money.gain.Text = if gainedCredits > 0 then Format.plusCredits(gainedCredits) else ""
			money.gain.Visible = gainedCredits > 0
			showGain()
		end
	end
	shift.lastCredits, shift.lastXp = credits, xp
	textTimer = math.huge
end

local function onEntered(_model: Model, _vehicleId: string)
	resetGauges()
	if location then
		HudLocation.reset(location)
	end
	if actions then
		actions.shown.stage, actions.shown.siren = -1, "-"
	end
	shift.started = os.clock()
	local profile = ProfileController.get()
	shift.xp = if profile then profile.xp else -1
	shift.profileDirty = true
	applyVisibility()
	HudController.refresh()
end

function HudController.Init(_self: any)
	local screen, root = Components.screen("Hud", { order = 10, enabled = false })
	gui = screen
	rankBar = HudPanels.rankBar(root)
	score = HudPanels.scorePanel(root)
	actions = HudActions.build(root)
	location = HudLocation.build(root)
	cluster = HudViews.speedCluster(root)
	money = HudViews.moneyPill(root)
	placeLayout()
	Layout.onChanged(function()
		placeLayout() -- the root's size follows the screen: re-fit the edge widgets
	end)
end

function HudController.Start(_self: any)
	HighwayController.Passed:Connect(onPass)
	HighwayController.Ended:Connect(onRunEnded)
	VehicleController.Entered:Connect(onEntered)
	VehicleController.Exited:Connect(applyVisibility)
	InputController.Action:Connect(onAction)
	InputController.DeviceChanged:Connect(function(device: string)
		Layout.setDevice(device)
		HudController.setLayout(if device == "touch" then "touch" else "default")
		updateKeys()
	end)
	Layout.setDevice(InputController.getDevice())
	HudController.setLayout(if InputController.getDevice() == "touch" then "touch" else "default")
	local column = actions
	if column then
		for _, tile in column.tiles do
			tile.button.Activated:Connect(function()
				InputController.press(tile.def.action, true)
				InputController.press(tile.def.action, false)
			end)
		end
	end
	DispatchController.UnitStatusChanged:Connect(function()
		textTimer = math.huge -- refresh the status cell on the next frame
	end)
	ProfileController.Changed:Connect(onProfile)
	local profile = ProfileController.get()
	if profile then
		onProfile(profile)
	end
	ProfileController.SettingChanged:Connect(function(key: string)
		if key == "speedUnit" then
			textTimer, locationTimer = math.huge, math.huge
		elseif key == "hudStyle" then
			setStyle(ProfileController.getSetting("hudStyle") == "clean")
		end
	end)
	RunService.PreRender:Connect(HudController.step)
end

return HudController
