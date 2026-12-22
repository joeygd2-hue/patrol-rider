--!strict
--[[
	DispatchUiController — the dispatch column, top right:

		transcript   last radio lines with speaker tags ("DISPATCH: ..." /
		             "YOU: Copy, en route."), typewriter reveal, older lines
		             dimmed, the panel fades away after a quiet spell; hidden
		             entirely when the `subtitles` setting is off
		offer card   the 12-second call offer: type, response code, vehicle,
		             location, distance, payout, countdown, Accept / Decline
		             (key glyphs on keyboard / gamepad, large buttons on touch)
		active card  the incident you are attached to: type, phase, vehicle,
		             location, live distance, units
		calls board  MDT-lite list of every active call with Attach buttons
		             and Request a call; toggled with the Map action (M)

	Reads DispatchController (getters + Signals) and calls its actions; never
	decides anything itself. Updates: countdown 10 Hz, distances 2 Hz.

		DispatchUiController.setHidden(reason, hidden)
		DispatchUiController.toggleCalls(open?)
		DispatchUiController.refresh()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RadioQueue = require(Shared.Dispatch.RadioQueue)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local DispatchViews = require(UI.DispatchViews)
local Format = require(UI.Format)
local HudLayout = require(UI.HudLayout)
local Layout = require(UI.Layout)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local DispatchUiController = { Priority = 70 }

DispatchUiController.OFFER_SECONDS = 12
DispatchUiController.IDLE_HIDE = 14 -- seconds of radio silence before the transcript fades
DispatchUiController.REVEAL_RATE = 60 -- characters per second of the typewriter

local Color = Theme.Color
local ROW_FADE = { 0.6, 0.42, 0.22, 0 } -- oldest .. newest

type Entry = { speaker: string, text: string, rich: string }

local gui: ScreenGui? = nil
local transcript: DispatchViews.Transcript? = nil
local offerCard: DispatchViews.OfferCard? = nil
local activeCard: DispatchViews.ActiveCard? = nil
local calls: DispatchViews.CallsBoard? = nil

local hiddenBy: { [string]: boolean } = {}
local entries: { Entry } = {}
local lastLineAt = -math.huge
local reveal = 0 -- characters revealed of the newest row
local revealTarget = 0
local callsOpen = false
local offerTotal = DispatchUiController.OFFER_SECONDS
local offerShownId: number? = nil
local countdownTimer, distanceTimer = 0, 0
local callRowIds: { number? } = {}
local shownSeconds = ""

local SPEAKER_COLOR: { [string]: Color3 } = {
	dispatch = Color.Accent,
	unit = Color.Success,
	system = Color.TextDim,
}

local PRIORITY_COLOR = { Color.Accent, Color.Warning, Color.Pursuit }

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function subtitlesOn(): boolean
	return ProfileController.getSetting("subtitles") ~= false
end

-- Rich text for one transcript line; the body is escaped (server text only,
-- but escaping keeps any map name from breaking the markup).
local function richLine(speaker: string, text: string): string
	local color = SPEAKER_COLOR[speaker] or Color.Text
	return string.format(
		'<font color="%s"><b>%s:</b></font> %s',
		Theme.hex(color),
		Format.speaker(speaker),
		Format.escape(text)
	)
end

local function distanceTo(position: Vector3): string
	local model = VehicleController.getModel()
	if not model then
		return ""
	end
	local offset = position - model:GetPivot().Position
	return Format.distance(Vector3.new(offset.X, 0, offset.Z).Magnitude, unit())
end

local function describeVehicle(incident: Types.IncidentPublic): string
	local text = string.format("%s %s", incident.vehicleColor, incident.vehicleClass)
	text = string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	if incident.plate and incident.plate ~= "" then
		text ..= "  ·  " .. string.upper(incident.plate)
	end
	if incident.reportedSpeed and incident.reportedSpeed > 0 then
		text ..= string.format("  ·  %s %s", Format.speed(incident.reportedSpeed, unit()), Format.unitLabel(unit()))
	end
	return text
end

local function describeLocation(incident: Types.IncidentPublic): string
	local parts = { incident.road }
	if incident.heading ~= "" then
		table.insert(parts, incident.heading)
	end
	if incident.district ~= "" then
		table.insert(parts, incident.district)
	end
	return table.concat(parts, "  ·  ")
end

--------------------------------------------------------------------------
-- Visibility
--------------------------------------------------------------------------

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

-- Hides (or shows again) the dispatch column for `reason`.
function DispatchUiController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	applyVisibility()
end

--------------------------------------------------------------------------
-- Transcript
--------------------------------------------------------------------------

local function renderTranscript()
	local view = transcript
	if not view then
		return
	end
	local rows = view.rows
	local count = #entries
	local first = math.max(1, count - #rows + 1)
	for index, row in rows do
		local entry = entries[first + index - 1]
		if entry then
			row.Visible = true
			if row.Text ~= entry.rich then
				row.Text = entry.rich
			end
			local age = (math.min(count, #rows) - index) -- 0 = newest
			row.TextTransparency = ROW_FADE[#ROW_FADE - age] or 0.6
			row.MaxVisibleGraphemes = if first + index - 1 == count and reveal < revealTarget
				then math.floor(reveal)
				else -1
		else
			row.Visible = false
		end
	end
	view.frame.Visible = subtitlesOn() and count > 0 and os.clock() - lastLineAt < DispatchUiController.IDLE_HIDE
end

local function onLine(line: Types.DispatchLine)
	if line.speaker == "system" or line.text == "" then
		return
	end
	table.insert(entries, { speaker = line.speaker, text = line.text, rich = richLine(line.speaker, line.text) })
	while #entries > DispatchViews.TRANSCRIPT_ROWS do
		table.remove(entries, 1)
	end
	lastLineAt = os.clock()
	-- reveal over the visible characters (the speaker tag counts too)
	revealTarget = #Format.speaker(line.speaker) + 2 + #line.text
	reveal = if Motion.reduced() then revealTarget else #Format.speaker(line.speaker) + 2
	renderTranscript()
end

-- Seconds a transcript line keeps the channel busy (RadioQueue estimate).
function DispatchUiController.lineDuration(text: string): number
	return RadioQueue.estimateDuration(text)
end

--------------------------------------------------------------------------
-- Offer card
--------------------------------------------------------------------------

local columnFrame: Frame? = nil

-- Puts the column in its touch zone (left of the button grid, scaled) or
-- back top right under the edge inset.
local function placeColumn()
	local column = columnFrame
	if not column then
		return
	end
	local size = HudLayout.rootSize()
	local zone = if InputController.getDevice() == "touch"
		then HudLayout.zone(size.X, size.Y, "touch", "Dispatch")
		else nil
	if zone then
		HudLayout.apply(column, zone, column.Size.X.Offset, 0)
	else
		column.AnchorPoint = Vector2.new(1, 0)
		column.Position = UDim2.new(1, -DispatchViews.RIGHT, 0, DispatchViews.MARGIN)
		local fit = column:FindFirstChild("FitScale") :: UIScale?
		if fit then
			fit.Scale = 1
		end
	end
end

local function updateKeys()
	local card = offerCard
	if not card then
		return
	end
	Components.setButton(card.accept, nil, InputController.getBindingText("Respond"))
	Components.setButton(card.decline, nil, InputController.getBindingText("Decline"))
	local touch = InputController.getDevice() == "touch"
	local height = if touch then 58 else 46
	local buttons = card.accept.Parent :: Frame
	if buttons.Size.Y.Offset ~= height then
		buttons.Size = UDim2.new(1, 0, 0, height)
		card.accept.Size = UDim2.new(0, 200, 0, height)
		card.decline.Size = UDim2.new(0, 200, 0, height)
	end
	local close = calls and calls.close
	if close then
		Components.setButton(close, nil, InputController.getBindingText("Map"))
	end
end

local function updateCountdown()
	local card = offerCard
	local offer = DispatchController.getOffer()
	if not card or not offer then
		return
	end
	local remaining = math.max(0, offer.expiresAt - workspace:GetServerTimeNow())
	card.countdown.set(remaining / offerTotal)
	local seconds = Format.countdown(remaining)
	if seconds ~= shownSeconds then
		shownSeconds = seconds
		card.seconds.Text = seconds
	end
end

local function renderOffer()
	local card = offerCard
	if not card then
		return
	end
	local offer = DispatchController.getOffer()
	if not offer then
		if card.frame.Visible then
			card.frame.Visible = false
		end
		offerShownId = nil
		return
	end
	local incident = offer.incident
	if offerShownId ~= incident.id then
		offerShownId = incident.id
		offerTotal = math.max(offer.expiresAt - workspace:GetServerTimeNow(), DispatchUiController.OFFER_SECONDS)
		AudioController.playUi("offer")
	end
	card.title.Text = string.upper(incident.title)
	local priority = math.clamp(incident.priority, 1, 3)
	card.code.set(Format.priority(priority), PRIORITY_COLOR[priority])
	card.vehicle.Text = describeVehicle(incident)
	card.location.Text = describeLocation(incident)
	card.distance.Text = distanceTo(incident.position)
	card.payout.Text = if incident.payout > 0 then "EST. " .. Format.credits(incident.payout) else ""
	card.frame.Visible = true
	updateKeys()
	updateCountdown()
end

--------------------------------------------------------------------------
-- Active card
--------------------------------------------------------------------------

local function phaseColor(incident: Types.IncidentPublic): Color3
	if incident.phase == "Pursuit" or incident.phase == "Escalated" then
		return Color.Pursuit
	elseif incident.phase == "Stopping" then
		return Color.Warning
	end
	return Color.Accent
end

local function renderActive()
	local card = activeCard
	if not card then
		return
	end
	local incident = DispatchController.getActive()
	if not incident then
		card.frame.Visible = false
		return
	end
	card.frame.Visible = true
	card.title.Text = string.upper(incident.title)
	local phase = Format.phase(incident.phase)
	if incident.level and (incident.phase == "Pursuit" or incident.phase == "Escalated") then
		phase ..= " L" .. tostring(incident.level)
	end
	card.phase.set(phase, phaseColor(incident))
	card.vehicle.Text = describeVehicle(incident)
	card.location.Text = describeLocation(incident)
	card.distance.Text = distanceTo(incident.position)
	local count = #incident.units
	card.units.Text = string.format("%d UNIT%s", count, if count == 1 then "" else "S")
end

--------------------------------------------------------------------------
-- Calls board
--------------------------------------------------------------------------

local function renderCalls()
	local board = calls
	if not board then
		return
	end
	board.frame.Visible = callsOpen
	if not callsOpen then
		return
	end
	local list = DispatchController.getIncidents()
	local active = DispatchController.getActive()
	local now = workspace:GetServerTimeNow()
	board.empty.Visible = #list == 0
	for index, row in board.rows do
		local incident = list[index]
		callRowIds[index] = if incident then incident.id else nil
		row.frame.Visible = incident ~= nil
		if incident then
			row.title.Text =
				string.format("%s  ·  %s", string.upper(incident.title), Format.priority(incident.priority))
			row.detail.Text = string.format(
				"%s  ·  %s  ·  %s  ·  %d unit%s",
				incident.district,
				distanceTo(incident.position),
				Format.clock(now - incident.createdAt),
				#incident.units,
				if #incident.units == 1 then "" else "s"
			)
			row.phase.set(Format.phase(incident.phase), phaseColor(incident))
			local joinable = (active == nil or active.id ~= incident.id)
				and incident.phase ~= "Resolved"
				and incident.phase ~= "Failed"
			row.attach.Visible = joinable
		end
	end
end

local mapOwned = false

-- MapUiController takes the Map action (the board then opens with the map).
function DispatchUiController.setMapOwner(owned: boolean)
	mapOwned = owned
end

-- Opens / closes the MDT calls board (toggles when `open` is nil).
function DispatchUiController.toggleCalls(open: boolean?)
	local value = if open == nil then not callsOpen else open
	if value == callsOpen then
		return
	end
	callsOpen = value
	AudioController.playUi("click")
	renderCalls()
	local board = calls
	if board and InputController.getDevice() == "gamepad" then
		if callsOpen then
			local first = board.rows[1]
			GuiService.SelectedObject = if first
					and first.frame.Visible
					and first.attach.Visible
				then first.attach
				else board.request
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(board.frame) then
			GuiService.SelectedObject = nil
		end
	end
end

function DispatchUiController.isCallsOpen(): boolean
	return callsOpen
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

-- Immediate full redraw of every widget.
function DispatchUiController.refresh()
	applyVisibility()
	renderTranscript()
	renderOffer()
	renderActive()
	renderCalls()
end

-- Per-frame driver. `dt` seconds; does not yield.
function DispatchUiController.step(dt: number)
	applyVisibility()
	if reveal < revealTarget then
		reveal = math.min(revealTarget, reveal + DispatchUiController.REVEAL_RATE * dt)
		renderTranscript()
	end
	countdownTimer += dt
	distanceTimer += dt
	if countdownTimer >= 0.1 then
		countdownTimer = 0
		updateCountdown()
		local view = transcript
		if view and view.frame.Visible and os.clock() - lastLineAt >= DispatchUiController.IDLE_HIDE then
			renderTranscript()
		end
	end
	if distanceTimer >= 0.5 then
		distanceTimer = 0
		local card = offerCard
		local offer = DispatchController.getOffer()
		if card and offer then
			card.distance.Text = distanceTo(offer.incident.position)
		end
		renderActive()
		renderCalls()
	end
end

function DispatchUiController.Init(_self: any)
	local screen, root = Components.screen("Dispatch", { order = 13, enabled = false }) -- above the full map (12)
	gui = screen
	local column = DispatchViews.column(root)
	columnFrame = column
	transcript = DispatchViews.transcript(column)
	offerCard = DispatchViews.offerCard(column)
	activeCard = DispatchViews.activeCard(column)
	calls = DispatchViews.callsBoard(column)
end

function DispatchUiController.Start(_self: any)
	local card = offerCard :: DispatchViews.OfferCard
	card.accept.Activated:Connect(function()
		AudioController.playUi("confirm")
		DispatchController.respond(true)
	end)
	card.decline.Activated:Connect(function()
		AudioController.playUi("cancel")
		DispatchController.respond(false)
	end)
	local board = calls :: DispatchViews.CallsBoard
	for index, row in board.rows do
		row.attach.Activated:Connect(function()
			local id = callRowIds[index]
			if id then
				AudioController.playUi("confirm")
				DispatchController.attach(id)
				DispatchUiController.toggleCalls(false)
			end
		end)
	end
	board.request.Activated:Connect(function()
		AudioController.playUi("confirm")
		DispatchController.requestCall()
		DispatchUiController.toggleCalls(false)
	end)
	board.close.Activated:Connect(function()
		DispatchUiController.toggleCalls(false)
	end)

	DispatchController.Line:Connect(onLine)
	DispatchController.OfferChanged:Connect(renderOffer)
	DispatchController.IncidentChanged:Connect(function()
		renderActive()
		renderCalls()
		renderOffer()
	end)
	DispatchController.IncidentClosed:Connect(function()
		renderActive()
		renderCalls()
	end)
	InputController.DeviceChanged:Connect(function()
		updateKeys()
		placeColumn()
	end)
	Layout.onChanged(placeColumn)
	placeColumn()
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		-- with MapUiController loaded the Map action opens the full map, which
		-- opens this board beside it
		if pressed and actionId == "Map" and not mapOwned and VehicleController.getModel() then
			DispatchUiController.toggleCalls()
		end
	end)
	ProfileController.SettingChanged:Connect(function(key: string)
		if key == "subtitles" or key == "speedUnit" then
			DispatchUiController.refresh()
		end
	end)
	VehicleController.Entered:Connect(DispatchUiController.refresh)
	VehicleController.Exited:Connect(function()
		DispatchUiController.toggleCalls(false)
		applyVisibility()
	end)
	RunService.PreRender:Connect(DispatchUiController.step)
	DispatchUiController.refresh()
end

return DispatchUiController
