--!strict
--[[
	SquadController — the client's mirror of the local player's squad and
	pending invites. No UI: SquadUiController reads it.

		SquadController.getState(): Types.SquadState?
		SquadController.getInvites(): { Invite }             -- not yet lapsed, oldest first
		SquadController.getMates(): { number }               -- other members' user ids
		SquadController.isLeader(): boolean
		SquadController.candidates(): { Candidate }          -- players in the server to invite, nearest first
		SquadController.invite(userId); .respond(fromUserId, accept); .leave()
		SquadController.join(incidentId)                     -- back up a squadmate (RespondIncident)
		SquadController.matePosition(userId): Vector3?       -- their car, when streamed in
		SquadController.Changed: Signal<>; SquadController.InviteReceived: Signal<number, string>

	The server decides everything (SquadService); invites lapse after
	Activities.Squad.inviteSeconds on both sides.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local DispatchController = require(script.Parent.DispatchController)
local VehicleController = require(script.Parent.VehicleController)

export type Invite = { from: number, name: string, expiresAt: number }
export type Candidate = { userId: number, name: string, distance: number? }

local SquadController = {
	Priority = 64,
	Changed = Signal.new() :: Signal.Signal<>,
	InviteReceived = Signal.new() :: Signal.Signal<number, string>,
}

local state: Types.SquadState? = nil
local invites: { Invite } = {}

local function myId(): number
	local player = Players.LocalPlayer
	return if player then player.UserId else 0
end

local function prune()
	local clock = os.clock()
	for index = #invites, 1, -1 do
		if invites[index].expiresAt <= clock then
			table.remove(invites, index)
		end
	end
end

-- The squad as the server last sent it, or nil when solo.
function SquadController.getState(): Types.SquadState?
	return state
end

-- Pending invites (lapsed ones dropped), oldest first.
function SquadController.getInvites(): { Invite }
	prune()
	return invites
end

-- Other members' user ids.
function SquadController.getMates(): { number }
	local out: { number } = {}
	local current = state
	if current then
		for _, member in current.members do
			if member.userId ~= myId() then
				table.insert(out, member.userId)
			end
		end
	end
	return out
end

-- True when the local player leads a squad.
function SquadController.isLeader(): boolean
	local current = state
	return current ~= nil and current.leader == myId()
end

-- Position of a player's car if it is streamed in.
function SquadController.matePosition(userId: number): Vector3?
	for _, model in CollectionService:GetTagged(GameConfig.Tags.PlayerVehicle) do
		if
			model:IsA("Model")
			and model.Parent
			and model:GetAttribute(GameConfig.VehicleAttributes.OwnerUserId) == userId
		then
			return model:GetPivot().Position
		end
	end
	return nil
end

-- Players in the server who could be invited (not in our squad), nearest first.
function SquadController.candidates(): { Candidate }
	local mine = VehicleController.getModel()
	local origin = if mine then mine:GetPivot().Position else nil
	local inSquad: { [number]: boolean } = {}
	local current = state
	if current then
		for _, member in current.members do
			inSquad[member.userId] = true
		end
	end
	local out: { Candidate } = {}
	for _, player in Players:GetPlayers() do
		if player.UserId ~= myId() and not inSquad[player.UserId] then
			local position = SquadController.matePosition(player.UserId)
			local distance = if origin and position then (position - origin).Magnitude else nil
			table.insert(out, { userId = player.UserId, name = player.DisplayName, distance = distance })
		end
	end
	table.sort(out, function(a: Candidate, b: Candidate): boolean
		local da, db = a.distance or math.huge, b.distance or math.huge
		if da == db then
			return a.name < b.name
		end
		return da < db
	end)
	return out
end

-- Invites a player. Does not yield.
function SquadController.invite(userId: number)
	Net.fire("SquadInvite", userId)
end

-- Answers an invite. Does not yield.
function SquadController.respond(fromUserId: number, accept: boolean)
	Net.fire("SquadRespond", fromUserId, accept)
	for index = #invites, 1, -1 do
		if invites[index].from == fromUserId then
			table.remove(invites, index)
		end
	end
	SquadController.Changed:Fire()
end

-- Leaves the squad. Does not yield.
function SquadController.leave()
	Net.fire("SquadLeave")
end

-- Joins a squadmate's incident (the server checks the unit limit).
function SquadController.join(incidentId: number)
	DispatchController.attach(incidentId)
end

function SquadController.Init(_self: any)
	Net.on("SquadState", function(incoming: Types.SquadState?)
		state = incoming
		SquadController.Changed:Fire()
	end)
	Net.on("SquadInvited", function(fromUserId: number, fromName: string)
		for index = #invites, 1, -1 do
			if invites[index].from == fromUserId then
				table.remove(invites, index)
			end
		end
		table.insert(
			invites,
			{ from = fromUserId, name = fromName, expiresAt = os.clock() + Activities.Squad.inviteSeconds }
		)
		SquadController.InviteReceived:Fire(fromUserId, fromName)
		SquadController.Changed:Fire()
	end)
end

function SquadController.Start(_self: any) end

return SquadController
