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
local InputController = require(script.Parent.InputController)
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
local location: HudLocation.LocationCluster? = nil
local money: HudViews.MoneyPill? = nil
local actions: HudActions.ActionColumn? = nil
local rankBar: HudPanels.RankBar? = nil
local score: HudPanels.ScorePanel? = nil

local hiddenBy: { [string]: boolean } = {}
local textTimer, arcTimer, locationTimer = 0, 0, 0

-- Shift bookkeeping (the shift starts when the player takes the wheel).
local shift = { started = 0, xp = -1, lastXp = -1, lastCredits = -1, gainUntil = 0, profileDirty = true }

-- Cached shown values (write-on-change).
local shown = {
	speed = -1,
	unit = "",
	gear = "",
	transmission = "",
	nearRedline = false,
	keysDevice = "",
	points = "",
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

local function placeLayout()
	local view, where, cash, column, rank, panel = cluster, location, money, actions, rankBar, score
	if not view or not where or not cash or not column or not rank or not panel then
		return
	end
	local m = HudLayout.MARGIN
	local h = HudLayout.CLUSTER_SIZE.Y
	local touch = layoutMode == "touch"
	if touch then
		-- thumbs own both bottom corners: speedometer and credits bottom centre,
		-- no rank bar / tiles / road sign (the touch buttons and minimap cover them)
		local bottom = HudLayout.CLUSTER_TOUCH_BOTTOM
		view.frame.AnchorPoint = Vector2.new(0.5, 1)
		view.frame.Position = UDim2.new(0.5, 0, 1, -bottom)
		cash.frame.AnchorPoint = Vector2.new(0.5, 1)
		cash.frame.Position = UDim2.new(0.5, 0, 1, -(bottom + h + 8))
		panel.frame.Position = UDim2.new(0.5, 0, 0, HudLayout.TOUCH_SCORE_TOP)
	else
		view.frame.AnchorPoint = Vector2.new(1, 1)
		view.frame.Position = UDim2.new(1, -m, 1, -m)
		cash.frame.AnchorPoint = Vector2.new(0, 1)
		cash.frame.Position = UDim2.new(0, m, 1, -m)
		panel.frame.Position = UDim2.new(0.5, 0, 0, HudLayout.SCORE_TOP)
	end
	where.frame.Visible = not touch
	column.frame.Visible = not touch
	rank.frame.Visible = not touch
end

-- "default" (reference layout) or "touch" (speedometer bottom centre).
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
	view.rpm.set(fraction, if nearRedline then Color.Redline else Color.Text)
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
	local cells = if hud
		then HudPanels.pursuitCells(display, sign, hud.elapsed, hud.combo, hud.multiplier)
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
		local points = Format.thousands(math.max(profile.xp - shift.xp, 0)) .. " XP"
		if points ~= shown.points then
			shown.points = points
			panel.points.Text = points
		end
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
	if gainOn ~= shown.gainShown then
		shown.gainShown = gainOn
		panel.gain.Visible = gainOn
		cash.gain.Visible = gainOn and cash.gain.Text ~= ""
	end
end

local function updateText()
	local view = cluster
	local state = VehicleController.getState()
	if not view or not state then
		return
	end
	local speedUnit = unit()
	local speed = Format.speedValue(state.speed, speedUnit)
	if speed ~= shown.speed then
		shown.speed = speed
		view.speed.Text = tostring(speed)
	end
	if speedUnit ~= shown.unit then
		shown.unit = speedUnit
		view.unit.Text = Format.unitLabel(speedUnit)
	end
	local gear = Format.gear(state.gear)
	if gear ~= shown.gear then
		shown.gear = gear
		view.gear.Text = gear
	end
	local nearRedline = state.transmission == "manual" and state.rpm >= state.redline * 0.94
	if nearRedline ~= shown.nearRedline then
		shown.nearRedline = nearRedline
		view.gear.TextColor3 = if nearRedline then Color.Redline else Color.Text
	end
	local transmission = if state.transmission == "manual" then "M" else "A"
	if transmission ~= shown.transmission then
		shown.transmission = transmission
		view.transmission.Text = transmission
	end
	-- Focus: the pursuit's boost meter (dim outside a pursuit)
	local hud = PursuitController.getHud()
	local focus = if hud and hud.focus then hud.focus else 0
	local boosting = hud ~= nil and (hud.boost or 0) > 0
	view.focus.set(focus, if boosting then Color.Warning else Color.Go)
	local captionColor = if hud then Color.TextDim else Color.TextFaint
	if view.focusLabel.TextColor3 ~= captionColor then
		view.focusLabel.TextColor3 = captionColor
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

-- Profile changed: queue the rank / credits rewrite and show what rose.
local function onProfile(profile: any)
	shift.profileDirty = true
	local credits, xp = profile.credits :: number, profile.xp :: number
	if shift.lastXp >= 0 then
		local gainedCredits = math.max(credits - shift.lastCredits, 0)
		local gainedXp = math.max(xp - shift.lastXp, 0)
		local text = HudPanels.gainText(gainedCredits, gainedXp)
		if text ~= "" and score and money then
			score.gain.Text = text
			money.gain.Text = if gainedCredits > 0 then Format.plusCredits(gainedCredits) else ""
			shift.gainUntil = os.clock() + HudPanels.GAIN_SECONDS
			shown.gainShown = false
			score.gain.Visible = true
			money.gain.Visible = gainedCredits > 0
			Motion.tween(score.gain, { TextTransparency = 0 }, Theme.Motion.In)
		end
	end
	shift.lastCredits, shift.lastXp = credits, xp
	textTimer = math.huge
end

local function onEntered(_model: Model, _vehicleId: string)
	for key, value in shown :: any do
		if type(value) == "number" then
			(shown :: any)[key] = -1
		elseif type(value) == "string" then
			(shown :: any)[key] = ""
		end
	end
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
	local view = cluster
	local state = VehicleController.getState()
	if view and state then
		local maxRpm = math.max(state.redline * 1.12, 1)
		view.rpm.setZone(state.redline / maxRpm, Color.Redline)
		HudViews.setTicks(view, maxRpm)
	end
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
end

function HudController.Start(_self: any)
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
		end
	end)
	RunService.PreRender:Connect(HudController.step)
end

return HudController
