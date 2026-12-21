--!strict
--[[
	HudController — the driving HUD (bottom-right only; the road stays clear).

		speed digits + unit (speedUnit setting), gear R/N/1.., transmission tag,
		RPM arc with the redline zone, Focus bar (pursuit), light stage and siren
		tone chips with key glyphs, unit status chip with a timer, location
		cluster (road sign, cross street, heading, district, speed limit).

	Update discipline: nothing is rebuilt after Init; setters write only when
	a value changes; text refreshes at most TEXT_HZ (10 Hz), the RPM arc at
	ARC_HZ, the location cluster at LOCATION_HZ. The HUD shows while the local
	player drives and no screen has hidden it (HudController.setHidden).

	Emergency controls: LightsUp / LightsDown / SirenCycle / Horn actions are
	turned into SetEmergency / SetHorn requests (the server validates and
	writes the model attributes the chips read back).

		HudController.setHidden(reason, hidden)   -- e.g. ("menu", true)
		HudController.isShown(): boolean
		HudController.refresh()                   -- immediate full update (tests)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local HudViews = require(UI.HudViews)
local Layout = require(UI.Layout)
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
local strip: HudViews.EmergencyStrip? = nil
local status: HudViews.StatusChip? = nil
local location: HudViews.LocationCluster? = nil

local hiddenBy: { [string]: boolean } = {}
local textTimer, arcTimer, locationTimer = 0, 0, 0
local statusSince = 0
local lastStatus = "Available"

-- Cached shown values (write-on-change).
local shown = {
	speed = -1,
	unit = "",
	gear = "",
	transmission = "",
	nearRedline = false,
	lightStage = -1,
	siren = "",
	timer = "",
	road = "",
	cross = "",
	district = "",
	heading = "",
	limit = -1,
	limitUnit = "",
	speeding = false,
	keysDevice = "",
}

local LIGHT_TEXT = { [0] = "LIGHTS OFF", [1] = "CRUISE", [2] = "CODE 2", [3] = "CODE 3" }
local LIGHT_COLOR = { [0] = Color.TextDim, [1] = Color.Warning, [2] = Color.EmergencyBlue, [3] = Color.EmergencyRed }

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

-- "default" (bottom-right cluster) or "touch" (cluster bottom centre so the
-- thumbs own both corners; location cluster under the minimap).
function HudController.setLayout(mode: string)
	if mode == layoutMode then
		return
	end
	layoutMode = mode
	local view, stripView, statusView, where = cluster, strip, status, location
	if not view or not stripView or not statusView or not where then
		return
	end
	local m = HudViews.MARGIN
	local h = HudViews.CLUSTER_SIZE.Y
	if mode == "touch" then
		view.frame.AnchorPoint = Vector2.new(0.5, 1)
		view.frame.Position = UDim2.new(0.5, 0, 1, -16)
		stripView.frame.AnchorPoint = Vector2.new(0.5, 1)
		stripView.frame.Position = UDim2.new(0.5, 0, 1, -(16 + h + 10))
		statusView.frame.AnchorPoint = Vector2.new(0.5, 1)
		statusView.frame.Position = UDim2.new(0.5, 0, 1, -(16 + h + 46))
		where.frame.AnchorPoint = Vector2.new(0, 0)
		where.frame.Position = UDim2.fromOffset(24, 24 + 272 + 12)
	else
		view.frame.AnchorPoint = Vector2.new(1, 1)
		view.frame.Position = UDim2.new(1, -m, 1, -m)
		stripView.frame.AnchorPoint = Vector2.new(1, 1)
		stripView.frame.Position = UDim2.new(1, -m, 1, -(m + h + 10))
		statusView.frame.AnchorPoint = Vector2.new(1, 1)
		statusView.frame.Position = UDim2.new(1, -m, 1, -(m + h + 46))
		where.frame.AnchorPoint = Vector2.new(1, 1)
		where.frame.Position = UDim2.new(1, -(m + HudViews.CLUSTER_SIZE.X + 14), 1, -m)
	end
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
	local model = VehicleController.getModel()
	if not model then
		return
	end
	-- optimistic: the chips change at once; the server's attributes win later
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
	view.ring.set(fraction, if nearRedline then Color.Redline else Color.Text)
end

local function updateKeys()
	local view = strip
	local device = InputController.getDevice()
	if not view or device == shown.keysDevice then
		return
	end
	shown.keysDevice = device
	local lights = InputController.getBindingText("LightsUp")
	local siren = InputController.getBindingText("SirenCycle")
	view.lightsKey.Text = lights
	view.sirenKey.Text = siren
	local lightsGlyph = view.lightsKey.Parent :: Frame
	local sirenGlyph = view.sirenKey.Parent :: Frame
	lightsGlyph.Visible = lights ~= ""
	sirenGlyph.Visible = siren ~= ""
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
	view.focus.set(focus, if boosting then Color.Warning else Color.Accent)
	view.focusLabel.TextColor3 = if hud then Color.TextDim else Color.TextFaint

	-- emergency chips
	local stripView = strip
	if stripView then
		local stage, tone = emergencyState()
		if stage ~= shown.lightStage then
			shown.lightStage = stage
			stripView.lights.set(LIGHT_TEXT[stage] or "LIGHTS", LIGHT_COLOR[stage] or Color.TextDim)
		end
		local sirenText = if tone == "off" or stage < 3 then "SIREN OFF" else string.upper(tone)
		if sirenText ~= shown.siren then
			shown.siren = sirenText
			stripView.siren.set(sirenText, if sirenText == "SIREN OFF" then Color.TextDim else Color.EmergencyRed)
		end
		updateKeys()
	end

	-- unit status + timer
	local statusView = status
	if statusView then
		local current = DispatchController.getStatus()
		if current ~= lastStatus then
			lastStatus = current
			statusSince = os.clock()
		end
		local active = DispatchController.getActive()
		local display = current
		if active and (active.phase == "Pursuit" or active.phase == "Escalated") then
			display = "Pursuit"
		elseif active and active.mode == "stop" then
			display = "Stop"
		end
		statusView.status.set(Format.status(display), Theme.statusColor(display))
		local sign = DispatchController.getCallSign() or ""
		if statusView.sign.Text ~= string.upper(sign) then
			statusView.sign.Text = string.upper(sign)
		end
		local timer = Format.clock(os.clock() - statusSince)
		if timer ~= shown.timer then
			shown.timer = timer
			statusView.timer.Text = timer
		end
	end
end

local function updateLocation()
	local view = location
	local model = VehicleController.getModel()
	local state = VehicleController.getState()
	if not view or not model or not state then
		return
	end
	local pivot = model:GetPivot()
	local graph = WorldData.get().graph
	local where = graph:describe(pivot.Position)
	local hit = graph:nearest(pivot.Position, 60, pivot.LookVector)
	local road = string.upper(where.road)
	local limitSps: number? = nil
	if hit then
		local lane = graph:lane(hit.laneId)
		road = string.upper(lane.roadName)
		limitSps = lane.speedLimit
	end
	if road ~= shown.road then
		shown.road = road
		view.road.Text = road
	end
	local cross = if where.cross then "near " .. where.cross else ""
	if cross ~= shown.cross then
		shown.cross = cross
		view.cross.Text = cross
	end
	local district = string.upper(where.district)
	if district ~= shown.district then
		shown.district = district
		view.district.Text = district
	end
	local heading = Format.compass(pivot.LookVector)
	if heading ~= shown.heading then
		shown.heading = heading
		view.heading.Text = heading
	end
	local speedUnit = unit()
	local limit = if limitSps then Format.limitValue(limitSps, speedUnit) else -1
	if limit ~= shown.limit or speedUnit ~= shown.limitUnit then
		shown.limit = limit
		shown.limitUnit = speedUnit
		local text = if limit > 0 then tostring(limit) else "--"
		view.limitUsValue.Text = text
		view.limitRoundValue.Text = text
		view.limitUs.Visible = speedUnit == "mph"
		view.limitRound.Visible = speedUnit == "kph"
	end
	local stage = emergencyState()
	local speeding = limitSps ~= nil and stage < 2 and math.abs(state.speed) > (limitSps :: number) * 1.1
	if speeding ~= shown.speeding then
		shown.speeding = speeding
		view.limitStroke.Color = if speeding then Color.Warning else Color.Black
	end
end

-- Immediate full update of every widget (used on entry and by tests).
function HudController.refresh()
	updateArc()
	updateText()
	updateLocation()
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
		arcTimer = 0
		updateArc()
	end
	if textTimer >= 1 / HudController.TEXT_HZ then
		textTimer = 0
		updateText()
	end
	if locationTimer >= 1 / HudController.LOCATION_HZ then
		locationTimer = 0
		updateLocation()
	end
end

local function onEntered(_model: Model, _vehicleId: string)
	for key, value in shown :: any do
		if type(value) == "number" then
			(shown :: any)[key] = -1
		elseif type(value) == "string" then
			(shown :: any)[key] = ""
		end
	end
	local view = cluster
	local state = VehicleController.getState()
	if view and state then
		view.ring.setZone(state.redline / math.max(state.redline * 1.12, 1), Color.Redline)
	end
	applyVisibility()
	HudController.refresh()
end

function HudController.Init(_self: any)
	local screen, root = Components.screen("Hud", { order = 10, enabled = false })
	gui = screen
	cluster = HudViews.speedCluster(root)
	strip = HudViews.emergencyStrip(root)
	status = HudViews.statusChip(root)
	location = HudViews.locationCluster(root)
end

function HudController.Start(_self: any)
	VehicleController.Entered:Connect(onEntered)
	VehicleController.Exited:Connect(applyVisibility)
	InputController.Action:Connect(onAction)
	InputController.DeviceChanged:Connect(function(device: string)
		Layout.setDevice(device)
		updateKeys()
	end)
	Layout.setDevice(InputController.getDevice())
	DispatchController.UnitStatusChanged:Connect(function()
		textTimer = math.huge -- refresh the chip on the next frame
	end)
	ProfileController.SettingChanged:Connect(function(key: string)
		if key == "speedUnit" then
			textTimer, locationTimer = math.huge, math.huge
		end
	end)
	RunService.PreRender:Connect(HudController.step)
end

return HudController
