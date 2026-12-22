--!strict
--[[
	SquadService — squads (Multiplayer Patrol, GAME_DESIGN §5) on the server,
	over Activity/SquadLogic.

	  * SquadInvite(targetUserId): the target must be in this server; they get
	    SquadInvited(fromUserId, fromName) and a toast. Invites lapse after
	    Activities.Squad.inviteSeconds.
	  * SquadRespond(inviterUserId, accept), SquadLeave; at most 4 members; the
	    leader leaving hands over the lead; a squad lives while its members are
	    in the server and disbands at one member.
	  * SquadState(state?) to every member on each change, after the profile
	    loads and after ClientReady; members carry the incident they are on and
	    the mode they are playing (the squad panel's JOIN / status).
	  * Squad bonus: IncidentService.setSquadResolver counts the participant's
	    squadmates on the same incident; IncidentService passes it to
	    EconomyService.grant as `squadmates` (+5 % each, capped, applied once).
	  * Shared incident offers: when a member starts working an incident, the
	    other members within Activities.Squad.shareRange (not in an activity or
	    another incident) are told and can join it from the squad panel or the
	    calls board.

	Public API
		SquadService.getSquad(player): SquadLogic.Squad?
		SquadService.getMates(player): { Player }       -- squadmates in the server
		SquadService.invite(player, targetUserId): (ok, errorCode?)
		SquadService.respond(player, inviterUserId, accept): (ok, errorCode?)
		SquadService.leave(player)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local SquadLogic = require(Shared.Activity.SquadLogic)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Types = require(Shared.Types)
local ActivityService = require(script.Parent.ActivityService)
local DataService = require(script.Parent.DataService)
local DispatchService = require(script.Parent.DispatchService)
local IncidentService = require(script.Parent.IncidentService)
local VehicleService = require(script.Parent.VehicleService)

local log = Log.scope("Squad")

local SquadService = { Priority = 100 }

SquadService.SCAN_INTERVAL = 1 -- seconds between member status scans

local state = SquadLogic.new()
local lastIncident: { [number]: number } = {} -- user id -> incident id last seen
local signature: { [number]: string } = {} -- squad id -> last sent member statuses
local accumulator = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function playerOf(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function toast(player: Player, kind: string, title: string, body: string?)
	Net.send(player, "Notify", { kind = kind, title = title, body = body, duration = 5 } :: Types.Toast)
end

local function nameOf(userId: number): string
	local player = playerOf(userId)
	return if player then player.DisplayName else "Officer"
end

local function memberStatus(userId: number): (number?, string?)
	local player = playerOf(userId)
	if not player then
		return nil, nil
	end
	local incident = IncidentService.getActiveFor(player)
	local activity = ActivityService.getState(player)
	return if incident then incident.id else nil,
		if activity and activity.phase ~= "finished" then activity.modeId else nil
end

local function stateOf(squad: SquadLogic.Squad): Types.SquadState
	local members = {}
	for _, userId in squad.members do
		local incidentId, activity = memberStatus(userId)
		table.insert(members, { userId = userId, name = nameOf(userId), incidentId = incidentId, activity = activity })
	end
	return { leader = squad.leader, members = members }
end

local function sendSquad(squad: SquadLogic.Squad)
	local snapshot = stateOf(squad)
	local parts: { string } = { tostring(snapshot.leader) }
	for _, member in snapshot.members do
		table.insert(
			parts,
			string.format("%d/%s/%s", member.userId, tostring(member.incidentId), tostring(member.activity))
		)
	end
	signature[squad.id] = table.concat(parts, ",")
	for _, userId in squad.members do
		local player = playerOf(userId)
		if player then
			Net.send(player, "SquadState", snapshot)
		end
	end
end

local function sendSolo(player: Player)
	if player.Parent ~= nil then
		Net.send(player, "SquadState", nil)
	end
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- The player's squad, or nil.
function SquadService.getSquad(player: Player): SquadLogic.Squad?
	return SquadLogic.squadOf(state, player.UserId)
end

-- The player's squadmates who are in this server.
function SquadService.getMates(player: Player): { Player }
	local out: { Player } = {}
	for _, userId in SquadLogic.mates(state, player.UserId) do
		local mate = playerOf(userId)
		if mate then
			table.insert(out, mate)
		end
	end
	return out
end

-- Invites another player in this server. Returns ok, errorCode
-- ("not_here" | SquadLogic codes).
function SquadService.invite(player: Player, targetUserId: number): (boolean, string?)
	local target = playerOf(targetUserId)
	if not target then
		return false, "not_here"
	end
	local ok, code = SquadLogic.invite(state, player.UserId, targetUserId, now())
	if not ok then
		return false, code
	end
	Net.send(target, "SquadInvited", player.UserId, player.DisplayName)
	toast(target, "info", "Squad invite", player.DisplayName .. " wants you in their squad.")
	toast(player, "info", "Invite sent", "Waiting for " .. target.DisplayName .. ".")
	return true, nil
end

-- Answers an invite. Returns ok, errorCode.
function SquadService.respond(player: Player, inviterUserId: number, accept: boolean): (boolean, string?)
	local ok, code, squad = SquadLogic.respond(state, player.UserId, inviterUserId, accept, now())
	local inviter = playerOf(inviterUserId)
	if not ok or not squad then
		if code == "declined" and inviter then
			toast(inviter, "info", "Invite declined", player.DisplayName .. " declined.")
		elseif code == "full" then
			toast(
				player,
				"warning",
				"Squad full",
				"That squad already has " .. Activities.Squad.maxMembers .. " officers."
			)
		end
		return false, code
	end
	for _, userId in squad.members do
		local member = playerOf(userId)
		if member and member ~= player then
			toast(member, "success", "Squad", player.DisplayName .. " joined the squad.")
		end
	end
	sendSquad(squad)
	log.info("%s joined squad %d (%d members)", player.Name, squad.id, #squad.members)
	return true, nil
end

-- Leaves the player's squad.
function SquadService.leave(player: Player)
	local squad, disbanded = SquadLogic.leave(state, player.UserId)
	if not squad then
		return
	end
	sendSolo(player)
	for _, userId in squad.members do
		local member = playerOf(userId)
		if member then
			toast(
				member,
				"info",
				"Squad",
				player.DisplayName .. if disbanded then " left; the squad disbanded." else " left the squad."
			)
			if disbanded then
				sendSolo(member)
			end
		end
	end
	if not disbanded then
		sendSquad(squad)
	else
		signature[squad.id] = nil
	end
end

--------------------------------------------------------------------------
-- Status scan: member statuses and shared incident offers
--------------------------------------------------------------------------

local function shareIncident(player: Player, incidentId: number)
	local incident = IncidentService.getActiveFor(player)
	if not incident or incident.id ~= incidentId or incident.origin == "activity" then
		return
	end
	local callSign = DispatchService.getCallSign(player)
	for _, mate in SquadService.getMates(player) do
		if IncidentService.getActiveFor(mate) == nil and not ActivityService.isActive(mate) then
			local cframe = VehicleService.getPose(mate)
			if cframe and (cframe.Position - incident.position).Magnitude <= Activities.Squad.shareRange then
				toast(
					mate,
					"pursuit",
					"Squadmate needs backup",
					string.format("%s: %s on %s. Join from the squad panel.", callSign, incident.title, incident.road)
				)
			end
		end
	end
end

-- Rescans member statuses; resends a squad whose statuses changed. Does not yield.
function SquadService.scan()
	for _, squad in state.squads do
		for _, userId in squad.members do
			local player = playerOf(userId)
			local incidentId = if player then memberStatus(userId) else nil
			if incidentId and lastIncident[userId] ~= incidentId and player then
				shareIncident(player, incidentId)
			end
			lastIncident[userId] = incidentId
		end
		local snapshot = stateOf(squad)
		local parts: { string } = { tostring(snapshot.leader) }
		for _, member in snapshot.members do
			table.insert(
				parts,
				string.format("%d/%s/%s", member.userId, tostring(member.incidentId), tostring(member.activity))
			)
		end
		if table.concat(parts, ",") ~= signature[squad.id] then
			sendSquad(squad)
		end
	end
	SquadLogic.expire(state, now())
end

-- Squad bonus hook: squadmates of `player` among the incident's participants.
function SquadService.matesAmong(player: Player, participants: { Player }): number
	local count = 0
	for _, userId in SquadLogic.mates(state, player.UserId) do
		local mate = playerOf(userId)
		if mate and table.find(participants, mate) then
			count += 1
		end
	end
	return count
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

local function resend(player: Player)
	local squad = SquadLogic.squadOf(state, player.UserId)
	if squad then
		Net.send(player, "SquadState", stateOf(squad))
	else
		sendSolo(player)
	end
end

function SquadService.Init(_self: any)
	Net.on("SquadInvite", function(player: Player, targetUserId: number)
		SquadService.invite(player, targetUserId)
	end)
	Net.on("SquadRespond", function(player: Player, inviterUserId: number, accept: boolean)
		SquadService.respond(player, inviterUserId, accept)
	end)
	Net.on("SquadLeave", function(player: Player)
		SquadService.leave(player)
	end)
	Net.on("ClientReady", resend)
	DataService.ProfileLoaded:Connect(function(player: Player)
		resend(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local squad, disbanded = SquadLogic.purge(state, player.UserId)
		lastIncident[player.UserId] = nil
		if squad then
			for _, userId in squad.members do
				local member = playerOf(userId)
				if member and member ~= player then
					toast(member, "info", "Squad", player.DisplayName .. " left the server.")
					if disbanded then
						sendSolo(member)
					end
				end
			end
			if not disbanded then
				sendSquad(squad)
			end
		end
	end)
end

function SquadService.Start(_self: any)
	IncidentService.setSquadResolver(SquadService.matesAmong)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= SquadService.SCAN_INTERVAL then
			accumulator = 0
			SquadService.scan()
		end
	end)
end

return SquadService
