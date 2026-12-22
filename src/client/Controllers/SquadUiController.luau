--!strict
--[[
	SquadUiController — squads on screen:

		Squad page     from the menu: members (leader chip, status: patrol /
		               pursuit / mode, JOIN a squadmate's incident), LEAVE
		               SQUAD, officers in the server with INVITE
		invite card    an incoming invite with ACCEPT / DECLINE (buttons, or
		               the Respond / Decline actions when no dispatch offer
		               is up), a draining timer
		minimap        squadmates' cars as green dots (pooled, through the
		               minimap's overlay API)

		SquadUiController.open(onBack?); .close(); .isOpen()
		SquadUiController.refresh(); SquadUiController.step(dt)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local Glyphs = require(UI.Glyphs)
local SquadViews = require(UI.SquadViews)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local SquadController = require(script.Parent.SquadController)
local VehicleController = require(script.Parent.VehicleController)

local SquadUiController = { Priority = 84 }

SquadUiController.MARKER_HZ = 4

local Color = Theme.Color

local pageGui: ScreenGui? = nil
local page: SquadViews.Page? = nil
local card: SquadViews.InviteCard? = nil
local markers: { Frame } = {}
local onBackCallback: (() -> ())? = nil
local markerTimer = 0
local candidateIds: { number } = {}
local memberIncidents: { number? } = {}

local MODE_TEXT: { [string]: string } = {}
for _, mode in Activities.all() do
	MODE_TEXT[mode.id] = mode.title
end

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

local function refreshPage()
	local view = page
	if not view then
		return
	end
	local state = SquadController.getState()
	local members = if state then state.members else {}
	for index, row in view.members do
		local member = members[index]
		setVisible(row.frame, member ~= nil)
		memberIncidents[index] = if member then member.incidentId else nil
		if member then
			setText(row.name, member.name)
			setVisible(row.leader.frame, state ~= nil and state.leader == member.userId)
			local status = "On patrol"
			if member.activity then
				status = "Playing " .. (MODE_TEXT[member.activity] or member.activity)
			elseif member.incidentId then
				status = "Working an incident"
			end
			setText(row.status, status)
			local mine = DispatchController.getActive()
			setVisible(
				row.join,
				member.incidentId ~= nil and member.activity == nil and (mine == nil or mine.id ~= member.incidentId)
			)
		end
	end
	setVisible(view.empty, state == nil)
	setVisible(view.leave, state ~= nil)
	local list = SquadController.candidates()
	table.clear(candidateIds)
	for index, row in view.candidates do
		local candidate = list[index]
		setVisible(row.frame, candidate ~= nil)
		if candidate then
			candidateIds[index] = candidate.userId
			setText(row.name, candidate.name)
			setText(row.distance, if candidate.distance then Format.distance(candidate.distance, unit()) else "")
		end
	end
	setVisible(view.noCandidates, #list == 0)
end

local function refreshCard()
	local view = card
	if not view then
		return
	end
	local invites = SquadController.getInvites()
	local invite = invites[1]
	setVisible(view.frame, invite ~= nil and not SquadUiController.isOpen())
	if invite then
		setText(view.name, invite.name)
		view.timer.set(math.max(0, invite.expiresAt - os.clock()) / Activities.Squad.inviteSeconds)
		Components.setButton(view.accept, "ACCEPT", InputController.getBindingText("Respond"))
		Components.setButton(view.decline, "DECLINE", InputController.getBindingText("Decline"))
	end
end

local function updateMarkers()
	local mates = SquadController.getMates()
	local driving = VehicleController.getModel() ~= nil
	for index, marker in markers do
		local userId = mates[index]
		local position = if userId and driving then SquadController.matePosition(userId) else nil
		setVisible(marker, position ~= nil)
		if position then
			marker.Position = MinimapController.mapOffset(position)
		end
	end
end

local function buildMarkers()
	local overlay = MinimapController.getOverlay()
	if not overlay or #markers > 0 then
		return
	end
	for index = 1, Activities.Squad.maxMembers - 1 do
		markers[index] = Glyphs.dot({
			Name = "Squadmate" .. index,
			size = 11,
			color = Color.Success,
			ring = true,
			Visible = false,
			ZIndex = 7,
			Parent = overlay,
		})
	end
end

local function setGameplayHidden(hidden: boolean)
	HudController.setHidden("squad", hidden)
	DispatchUiController.setHidden("squad", hidden)
	RadarUiController.setHidden("squad", hidden)
	MinimapController.setHidden("squad", hidden)
end

-- Opens the Squad page; `onBack` runs on BACK.
function SquadUiController.open(onBack: (() -> ())?)
	local screen, view = pageGui, page
	if not screen or not view then
		return
	end
	onBackCallback = onBack
	screen.Enabled = true
	view.shell.frame.Visible = true
	setGameplayHidden(true)
	refreshPage()
	refreshCard()
	if InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = view.shell.back
	end
end

-- Closes the Squad page.
function SquadUiController.close()
	local screen, view = pageGui, page
	if screen then
		screen.Enabled = false
	end
	if view then
		view.shell.frame.Visible = false
	end
	setGameplayHidden(false)
	refreshCard()
end

-- True while the Squad page is open.
function SquadUiController.isOpen(): boolean
	return pageGui ~= nil and (pageGui :: ScreenGui).Enabled
end

-- Re-reads every source and redraws.
function SquadUiController.refresh()
	refreshPage()
	refreshCard()
	updateMarkers()
end

-- Per-frame driver. `dt` seconds; does not yield.
function SquadUiController.step(dt: number)
	markerTimer += dt
	if markerTimer >= 1 / SquadUiController.MARKER_HZ then
		markerTimer = 0
		updateMarkers()
		refreshCard()
	end
end

local function answer(accept: boolean)
	local invite = SquadController.getInvites()[1]
	if invite then
		SquadController.respond(invite.from, accept)
		AudioController.playUi(if accept then "confirm" else "click")
		refreshCard()
	end
end

function SquadUiController.Init(_self: any)
	local _screen, root = Components.screen("Squad", { order = 14 })
	card = SquadViews.inviteCard(root)
	local pageScreen, pageRoot = Components.screen("SquadMenu", { order = 51, enabled = false })
	pageGui = pageScreen
	page = SquadViews.page(pageRoot)
end

function SquadUiController.Start(_self: any)
	local view = page :: SquadViews.Page
	view.shell.back.Activated:Connect(function()
		SquadUiController.close()
		local callback = onBackCallback
		if callback then
			callback()
		end
	end)
	view.leave.Activated:Connect(function()
		AudioController.playUi("confirm")
		SquadController.leave()
	end)
	for index, row in view.candidates do
		row.invite.Activated:Connect(function()
			local userId = candidateIds[index]
			if userId then
				SquadController.invite(userId)
				AudioController.playUi("confirm")
				setText(view.status, "Invite sent.")
			end
		end)
	end
	for index, row in view.members do
		row.join.Activated:Connect(function()
			local incidentId = memberIncidents[index]
			if incidentId then
				SquadController.join(incidentId)
				AudioController.playUi("confirm")
			end
		end)
	end
	local invite = card :: SquadViews.InviteCard
	invite.accept.Activated:Connect(function()
		answer(true)
	end)
	invite.decline.Activated:Connect(function()
		answer(false)
	end)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if not pressed or DispatchController.getOffer() ~= nil or #SquadController.getInvites() == 0 then
			return
		end
		if actionId == "Respond" then
			answer(true)
		elseif actionId == "Decline" then
			answer(false)
		end
	end)
	SquadController.Changed:Connect(function()
		refreshPage()
		refreshCard()
	end)
	SquadController.InviteReceived:Connect(function()
		AudioController.playUi("toast")
	end)
	buildMarkers()
	RunService.PreRender:Connect(SquadUiController.step)
end

return SquadUiController
