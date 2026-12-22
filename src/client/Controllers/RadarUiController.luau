--!strict
--[[
	RadarUiController — the radar head (bottom centre-left) and its controls.

		windows      TARGET (nearest) | FAST or LOCK | PATROL (own speed), digits
		             in the speedUnit setting over ghost 888s, chevrons
		             (down = closing, up = moving away)
		antenna      FRONT / REAR / BOTH (RadarAntenna action, or tap the chip);
		             BOTH shows whichever antenna has the more urgent reading
		lock         LOCK badge, "+N over" helper colour-stepped at +10 / +20 / +40
		             display units, zone limit, plate reader with BOLO hits
		stop         INITIATE STOP prompt on a locked violator (Respond action when
		             no call offer is pending, or the button)
		themes       radarTheme setting (amber, crimson, emerald, ice), each with a
		             day and a night variant chosen from Lighting.ClockTime
		audio        lock tone / plate-hit tone through AudioController when the
		             radarAudio setting is on

	Input: RadarLock locks FAST (else TARGET) on the shown antenna, again to
	release (RadarController.lock); tapping the head does the same on touch.
	Reads RadarController.getState() on its Changed signal (<= 10 Hz).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local HudLayout = require(UI.HudLayout)
local Layout = require(UI.Layout)
local RadarViews = require(UI.RadarViews)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)
local RadarController = require(script.Parent.RadarController)
local VehicleController = require(script.Parent.VehicleController)

local RadarUiController = { Priority = 76 }

RadarUiController.MODES = { "front", "rear", "both" }

local Color = Theme.Color

local gui: ScreenGui? = nil
local head: RadarViews.Head? = nil
local prompt: RadarViews.StopPrompt? = nil
local hiddenBy: { [string]: boolean } = {}
local mode = "front"
local night = false
local themeKey = ""
local lastLockId: { [string]: number? } = { front = nil, rear = nil }
local lastPlate = ""
local stopping = false
local themeTimer = 0
local layoutMode = "default"
local offerClearedAt = -math.huge -- Respond that just answered an offer must not also start a stop

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function audioOn(): boolean
	return ProfileController.getSetting("radarAudio") ~= false
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- Colour for an over-limit amount in display units.
function RadarUiController.overColor(over: number): Color3
	if over >= 40 then
		return Color.Pursuit
	elseif over >= 20 then
		return Color3.fromRGB(255, 120, 40)
	elseif over >= 10 then
		return Color.Warning
	end
	return Color.TextDim
end

local function isNight(): boolean
	local ok, clock = pcall(function(): number
		return Lighting.ClockTime
	end)
	local hour = if ok and type(clock) == "number" then clock else 12
	return hour < 6.5 or hour > 18.5
end

local function applyVisibility()
	local screen = gui
	if not screen then
		return
	end
	local visible = VehicleController.getModel() ~= nil and next(hiddenBy) == nil
	if screen.Enabled ~= visible then
		screen.Enabled = visible
	end
end

-- Hides (or shows again) the radar for `reason`.
function RadarUiController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	applyVisibility()
end

local function applyTheme(force: boolean?)
	local view = head
	if not view then
		return
	end
	local id = ProfileController.getSetting("radarTheme")
	local themeId = if type(id) == "string" and RadarViews.THEMES[id] then id else "amber"
	night = isNight()
	local key = themeId .. (if night then ":night" else ":day")
	if key == themeKey and not force then
		return
	end
	themeKey = key
	local colors = RadarViews.theme(themeId, night)
	view.frame.BackgroundColor3 = colors.panel
	view.frame.BackgroundTransparency = colors.panelTransparency
	for _, window in { view.target, view.fast, view.patrol } do
		window.digits.TextColor3 = colors.digits
		window.ghost.TextColor3 = colors.ghost
		window.caption.TextColor3 = colors.label
		window.setChevron(nil, colors.digits)
	end
end

-- The antenna whose reading is shown: the chosen one, or in BOTH mode the
-- one with a lock, else a violator, else any target (front first).
function RadarUiController.shownAntenna(state: any): string
	if mode ~= "both" then
		return mode
	end
	for _, antenna in { "front", "rear" } do
		if state[antenna].locked then
			return antenna
		end
	end
	for _, antenna in { "front", "rear" } do
		local fast = state[antenna].fastest
		local target = state[antenna].strongest
		if (fast and fast.overLimit > 0) or (target and target.overLimit > 0) then
			return antenna
		end
	end
	return if state.rear.strongest and not state.front.strongest then "rear" else "front"
end

local function showContact(window: RadarViews.Window, contact: Types.RadarContact?)
	local speedUnit = unit()
	setText(window.digits, Format.radarDigits(if contact then contact.speed else nil, speedUnit))
	if contact then
		window.setChevron(contact.direction == "receding")
	else
		window.setChevron(nil)
	end
end

-- Redraws the head from RadarController's state.
function RadarUiController.refresh()
	local view = head
	if not view then
		return
	end
	applyVisibility()
	applyTheme()
	local active = DispatchController.getActive()
	local pursuit = active ~= nil and (active.phase == "Pursuit" or active.phase == "Escalated")
	view.frame.Visible = not (layoutMode == "touch" and pursuit)
	local state = RadarController.getState()
	local antenna = RadarUiController.shownAntenna(state)
	local display: Types.RadarAntennaState = (state :: any)[antenna]
	local speedUnit = unit()

	local chipText = if mode == "both" then "BOTH · " .. string.upper(antenna) else string.upper(mode)
	view.antenna.set(chipText, if display.enabled then Color.Accent else Color.TextDim)
	local key = InputController.getBindingText("RadarAntenna")
	setText(view.antennaKey, key)
	local glyph = view.antennaKey.Parent :: Frame
	glyph.Visible = key ~= ""

	showContact(view.target, display.strongest)
	local locked = display.locked
	view.fast.caption.Text = if locked then "LOCK" else "FAST"
	showContact(view.fast, locked or display.fastest)
	setText(view.patrol.digits, Format.radarDigits(state.patrolSpeed, speedUnit))
	view.patrol.setChevron(nil)
	view.lock.frame.Visible = locked ~= nil

	-- "+N over" helper for the lock (or the fastest violator)
	local focus = locked or display.fastest or display.strongest
	local overText = if focus then Format.overLimit(focus.overLimit, speedUnit) else ""
	setText(view.over, if overText ~= "" then overText .. " OVER" else "")
	if focus and overText ~= "" then
		view.over.TextColor3 = RadarUiController.overColor(Format.speedValue(focus.overLimit, speedUnit))
	end
	if focus then
		local limitSps = focus.speed - focus.overLimit
		setText(view.limit, string.format("LIMIT %d", Format.limitValue(limitSps, speedUnit)))
	else
		setText(view.limit, "")
	end

	-- plate reader
	local plate = state.plate
	if plate then
		setText(view.plate, (if plate.suspect then "BOLO " else "PLATE ") .. string.upper(plate.plate))
		view.plate.TextColor3 = if plate.suspect then Color.Pursuit else Color.TextDim
		if plate.suspect and plate.plate ~= lastPlate and audioOn() then
			AudioController.playUi("radar_bolo")
		end
		lastPlate = plate.plate
	else
		setText(view.plate, "")
		lastPlate = ""
	end
	setText(view.status, if not display.enabled then "ANTENNA OFF" elseif display.strongest then "" else "NO TARGET")

	-- lock tone on a new lock
	for _, name in { "front", "rear" } do
		local current = (state :: any)[name].locked
		local id = if current then current.carId else nil
		if id ~= lastLockId[name] then
			lastLockId[name] = id
			if id and audioOn() then
				AudioController.playUi("radar_lock")
			end
		end
	end

	-- initiate-stop prompt on a locked violator
	local stopView = prompt
	if stopView then
		local lockedAny = state.front.locked or state.rear.locked
		local show = lockedAny ~= nil
			and lockedAny.overLimit > 0
			and DispatchController.getActive() == nil
			and not stopping
		stopView.frame.Visible = show
		if show and lockedAny then
			setText(
				stopView.detail,
				string.format(
					"%s %s  ·  %s",
					Format.speed(lockedAny.speed, speedUnit),
					Format.unitLabel(speedUnit),
					if overText ~= "" then overText .. " over" else ""
				)
			)
			Components.setButton(stopView.button, nil, InputController.getBindingText("Respond"))
		end
	end
end

-- "default" (bottom left over the credits, clear of the car's band) or
-- "touch" (top left beside the minimap and MENU, clear of the steering pad
-- and the pedals; hidden during a pursuit so the pursuit HUD has the top of
-- the screen). Zones and fit scales come from HudLayout.
function RadarUiController.setLayout(layout: string)
	local view, stopView = head, prompt
	if not view or not stopView then
		return
	end
	layoutMode = layout
	local size = HudLayout.rootSize()
	local mode = if layout == "touch" then "touch" else "default"
	local radarZone = HudLayout.zone(size.X, size.Y, mode, "Radar")
	local stopZone = HudLayout.zone(size.X, size.Y, mode, "StopPrompt")
	if radarZone and stopZone then
		HudLayout.apply(view.frame, radarZone, size.X, size.Y)
		HudLayout.apply(stopView.frame, stopZone, size.X, size.Y)
	end
end

-- Cycles FRONT -> REAR -> BOTH (antennas not shown are switched off).
function RadarUiController.cycleAntenna()
	local index = table.find(RadarUiController.MODES, mode) or 1
	mode = RadarUiController.MODES[index % #RadarUiController.MODES + 1]
	RadarController.setAntennaEnabled("front", mode ~= "rear")
	RadarController.setAntennaEnabled("rear", mode ~= "front")
	AudioController.playUi("click")
	RadarUiController.refresh()
end

function RadarUiController.getMode(): string
	return mode
end

-- Locks / releases on the shown antenna.
function RadarUiController.toggleLock()
	local antenna = RadarUiController.shownAntenna(RadarController.getState())
	RadarController.lock(antenna)
	RadarUiController.refresh()
end

-- Starts a traffic stop on the locked car (yields inside its own thread).
function RadarUiController.initiateStop()
	if stopping then
		return
	end
	stopping = true
	RadarUiController.refresh()
	task.spawn(function()
		local ok = RadarController.initiateStop()
		stopping = false
		AudioController.playUi(if ok then "confirm" else "error")
		RadarUiController.refresh()
	end)
end

function RadarUiController.Init(_self: any)
	local screen, root = Components.screen("Radar", { order = 11, enabled = false })
	gui = screen
	head = RadarViews.head(root)
	prompt = RadarViews.stopPrompt(root)
	RadarUiController.setLayout(layoutMode)
	Layout.onChanged(function()
		RadarUiController.setLayout(layoutMode)
	end)
end

function RadarUiController.Start(_self: any)
	local view = head :: RadarViews.Head
	view.button.Activated:Connect(RadarUiController.toggleLock)
	local stopView = prompt :: RadarViews.StopPrompt
	stopView.button.Activated:Connect(RadarUiController.initiateStop)
	RadarController.Changed:Connect(RadarUiController.refresh)
	DispatchController.OfferChanged:Connect(function()
		if DispatchController.getOffer() == nil then
			offerClearedAt = os.clock()
		end
	end)
	RadarController.Alert:Connect(function()
		RadarUiController.refresh()
	end)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if not pressed or not VehicleController.getModel() then
			return
		end
		if actionId == "RadarLock" then
			RadarUiController.toggleLock()
		elseif actionId == "RadarAntenna" then
			RadarUiController.cycleAntenna()
		elseif
			actionId == "Respond"
			and DispatchController.getOffer() == nil
			and os.clock() - offerClearedAt > 0.25
		then
			local frame = (prompt :: RadarViews.StopPrompt).frame
			if frame.Visible then
				RadarUiController.initiateStop()
			end
		end
	end)
	InputController.DeviceChanged:Connect(RadarUiController.refresh)
	ProfileController.SettingChanged:Connect(function(key: string)
		if key == "radarTheme" or key == "speedUnit" then
			applyTheme(true)
			RadarUiController.refresh()
		end
	end)
	VehicleController.Entered:Connect(RadarUiController.refresh)
	VehicleController.Exited:Connect(applyVisibility)
	RunService.Heartbeat:Connect(function(dt: number)
		themeTimer += dt
		if themeTimer >= 5 then
			themeTimer = 0
			applyTheme()
		end
	end)
	applyTheme(true)
end

return RadarUiController
