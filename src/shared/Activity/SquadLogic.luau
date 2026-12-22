--!strict
--[[
	SquadLogic — squads (Multiplayer Patrol) as a pure state machine over user
	ids: invites with an expiry, accept / decline, leave, leader hand-over,
	at most Activities.Squad.maxMembers members. A squad lives while its
	members are in the server; it disbands when one member is left.

	Rules
	  * Any member may invite (a player without a squad founds one when the
	    first invite is accepted); the target must not be in a squad.
	  * One pending invite per (from, to) pair; it lapses after inviteSeconds.
	  * Accepting a lapsed invite, or into a full squad, fails.
	  * The leader leaving hands the lead to the longest-serving member.
]]

local Activities = require(script.Parent.Parent.Config.Activities)

export type Squad = { id: number, leader: number, members: { number } }
export type Invite = { from: number, to: number, expiresAt: number }

export type State = {
	squads: { [number]: Squad },
	of: { [number]: number }, -- user id -> squad id
	invites: { [string]: Invite },
	nextId: number,
}

local SquadLogic = {}

local function key(from: number, to: number): string
	return tostring(from) .. ":" .. tostring(to)
end

-- An empty registry.
function SquadLogic.new(): State
	return { squads = {}, of = {}, invites = {}, nextId = 1 }
end

-- The squad a user is in, or nil.
function SquadLogic.squadOf(state: State, userId: number): Squad?
	local id = state.of[userId]
	return if id then state.squads[id] else nil
end

-- The other members of the user's squad (empty when solo).
function SquadLogic.mates(state: State, userId: number): { number }
	local squad = SquadLogic.squadOf(state, userId)
	local out: { number } = {}
	if squad then
		for _, member in squad.members do
			if member ~= userId then
				table.insert(out, member)
			end
		end
	end
	return out
end

-- Pending invites addressed to `userId` (not lapsed at `now`).
function SquadLogic.invitesFor(state: State, userId: number, now: number): { Invite }
	local out: { Invite } = {}
	for _, invite in state.invites do
		if invite.to == userId and invite.expiresAt > now then
			table.insert(out, invite)
		end
	end
	table.sort(out, function(a: Invite, b: Invite): boolean
		return a.expiresAt < b.expiresAt
	end)
	return out
end

-- Sends an invite. Returns ok, errorCode ("self" | "in_squad" | "full" | "pending").
function SquadLogic.invite(state: State, from: number, to: number, now: number): (boolean, string?)
	if from == to then
		return false, "self"
	end
	if state.of[to] then
		return false, "in_squad"
	end
	local squad = SquadLogic.squadOf(state, from)
	if squad and #squad.members >= Activities.Squad.maxMembers then
		return false, "full"
	end
	local existing = state.invites[key(from, to)]
	if existing and existing.expiresAt > now then
		return false, "pending"
	end
	state.invites[key(from, to)] = { from = from, to = to, expiresAt = now + Activities.Squad.inviteSeconds }
	return true, nil
end

-- Answers an invite. Returns ok, errorCode ("no_invite" | "expired" |
-- "in_squad" | "full" | "declined"), and the squad joined.
function SquadLogic.respond(
	state: State,
	to: number,
	from: number,
	accept: boolean,
	now: number
): (boolean, string?, Squad?)
	local invite = state.invites[key(from, to)]
	if not invite then
		return false, "no_invite", nil
	end
	state.invites[key(from, to)] = nil
	if invite.expiresAt <= now then
		return false, "expired", nil
	end
	if not accept then
		return false, "declined", nil
	end
	if state.of[to] then
		return false, "in_squad", nil
	end
	local squad = SquadLogic.squadOf(state, from)
	if not squad then
		local created: Squad = { id = state.nextId, leader = from, members = { from } }
		state.nextId += 1
		state.squads[created.id] = created
		state.of[from] = created.id
		squad = created
	end
	local joined = squad :: Squad
	if #joined.members >= Activities.Squad.maxMembers then
		return false, "full", nil
	end
	table.insert(joined.members, to)
	state.of[to] = joined.id
	-- the joiner's own outstanding invites are void now
	for inviteKey, other in state.invites do
		if other.to == to then
			state.invites[inviteKey] = nil
		end
	end
	return true, nil, joined
end

-- Removes a user from their squad. Returns the squad (as it is after the
-- leave; nil when the user had none) and whether it disbanded.
function SquadLogic.leave(state: State, userId: number): (Squad?, boolean)
	local squad = SquadLogic.squadOf(state, userId)
	if not squad then
		return nil, false
	end
	local index = table.find(squad.members, userId)
	if index then
		table.remove(squad.members, index)
	end
	state.of[userId] = nil
	if squad.leader == userId and #squad.members > 0 then
		squad.leader = squad.members[1]
	end
	if #squad.members <= 1 then
		for _, member in squad.members do
			state.of[member] = nil
		end
		state.squads[squad.id] = nil
		return squad, true
	end
	return squad, false
end

-- A user left the server: leaves their squad and drops every invite from or to them.
function SquadLogic.purge(state: State, userId: number): (Squad?, boolean)
	for inviteKey, invite in state.invites do
		if invite.from == userId or invite.to == userId then
			state.invites[inviteKey] = nil
		end
	end
	return SquadLogic.leave(state, userId)
end

-- Drops lapsed invites; returns them.
function SquadLogic.expire(state: State, now: number): { Invite }
	local out: { Invite } = {}
	for inviteKey, invite in state.invites do
		if invite.expiresAt <= now then
			state.invites[inviteKey] = nil
			table.insert(out, invite)
		end
	end
	return out
end

return SquadLogic
