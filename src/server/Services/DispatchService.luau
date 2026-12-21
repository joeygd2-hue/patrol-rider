--!strict
--[[
	DispatchService — the radio. Owns, per player:
	  * the unit call sign (derived from the UserId, unique on this server),
	  * the unit status: "Available" | "EnRoute" | "OnScene" | "Busy", with
	    the time it was entered and an optional timed return to Available,
	  * one radio channel (Dispatch/RadioQueue): lines never overlap, a
	    higher priority line goes ahead of queued lower ones, stale lines are
	    dropped, a newer update replaces an older one of the same kind,
	  * a DispatchComposer with that player's dispatcher personality
	    (profile setting `dispatcher`), so nobody hears the same variant twice
	    in a row.

	Public API
		DispatchService.getCallSign(player): string            -- "4-Henry-21"
		DispatchService.getStatus(player): string
		DispatchService.getStatusAge(player): number           -- seconds in the current status
		DispatchService.isAvailable(player): boolean
		DispatchService.setStatus(player, status, holdSeconds?) -- Busy for N s, then Available
		DispatchService.StatusChanged: Signal<Player, string>
		DispatchService.call / update / stopOutcome / clear / decline / ack   -- queue a radio line
		DispatchService.sync(player)                           -- resend status + call sign
		DispatchService.step(dt)                               -- pump (driven from Heartbeat)

	Unit status reaches the client as a "system" DispatchLine whose segments
	are { "status.<Status>", "callsign.<sign>" }; it is not voiced and does
	not occupy the channel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DispatchLexicon = require(Shared.Config.DispatchLexicon)
local Net = require(Shared.Core.Net)
local Rng = require(Shared.Core.Rng)
local Signal = require(Shared.Core.Signal)
local CallSign = require(Shared.Dispatch.CallSign)
local DispatchComposer = require(Shared.Dispatch.DispatchComposer)
local RadioQueue = require(Shared.Dispatch.RadioQueue)
local Types = require(Shared.Types)
local DataService = require(script.Parent.DataService)

export type UnitStatus = "Available" | "EnRoute" | "OnScene" | "Busy"

type Unit = {
	sign: CallSign.CallSign,
	callsign: string,
	status: UnitStatus,
	since: number,
	holdUntil: number?, -- Busy returns to Available at this time
	queue: RadioQueue.RadioQueue<Types.DispatchLine>,
	composer: DispatchComposer.Composer,
}

export type LineOptions = {
	key: string?, -- replaces a queued line with the same key
	ttl: number?,
	priority: number?, -- overrides the line's own priority in the queue
}

local DispatchService = {
	StatusChanged = Signal.new() :: Signal.Signal<Player, string>,
}

local PUMP_INTERVAL = 0.1

local units: { [Player]: Unit } = {}
local taken: { [string]: Player } = {}
local nextLineId = 1
local pumpAccumulator = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function ensure(player: Player): Unit
	local unit = units[player]
	if unit then
		return unit
	end
	local sign = CallSign.derive(player.UserId)
	local callsign = CallSign.format(sign)
	-- two user ids can map to the same sign: walk the beat until it is free
	for _ = 1, 100 do
		if taken[callsign] == nil then
			break
		end
		sign = CallSign.nextBeat(sign)
		callsign = CallSign.format(sign)
	end
	taken[callsign] = player
	local created: Unit = {
		sign = sign,
		callsign = callsign,
		status = "Available",
		since = now(),
		holdUntil = nil,
		queue = RadioQueue.new(),
		composer = DispatchComposer.new(Rng.new(Rng.hashString("radio") + player.UserId)),
	}
	units[player] = created
	return created
end

local function transmit(player: Player, line: Types.DispatchLine)
	line.id = nextLineId
	nextLineId += 1
	Net.send(player, "DispatchLine", line)
end

local function sendStatus(player: Player, unit: Unit)
	transmit(player, unit.composer:status(unit.callsign, unit.status))
end

local function enqueue(player: Player, line: Types.DispatchLine, options: LineOptions?)
	if player.Parent == nil then
		return
	end
	local unit = ensure(player)
	local opts: LineOptions = options or {}
	unit.queue:push(now(), line, {
		priority = opts.priority or line.priority,
		key = opts.key,
		ttl = opts.ttl,
		duration = RadioQueue.estimateDuration(line.text),
	})
end

--------------------------------------------------------------------------
-- Unit identity and status
--------------------------------------------------------------------------

-- The player's unit call sign, e.g. "4-Henry-21". Never the username.
function DispatchService.getCallSign(player: Player): string
	return ensure(player).callsign
end

-- The dispatcher personality the player chose (falls back to the default).
function DispatchService.getVoice(player: Player): string
	local profile = DataService.getProfile(player)
	local setting = if profile then profile.settings.dispatcher else nil
	return DispatchLexicon.resolveVoice(setting)
end

-- "Available" | "EnRoute" | "OnScene" | "Busy"
function DispatchService.getStatus(player: Player): UnitStatus
	return ensure(player).status
end

-- Seconds the unit has been in its current status.
function DispatchService.getStatusAge(player: Player): number
	return now() - ensure(player).since
end

-- True when the unit can be offered work.
function DispatchService.isAvailable(player: Player): boolean
	return ensure(player).status == "Available"
end

-- Sets the unit status and tells the client. With `holdSeconds`, the unit
-- returns to Available by itself after that long (used for Busy).
function DispatchService.setStatus(player: Player, status: UnitStatus, holdSeconds: number?)
	if player.Parent == nil then
		return
	end
	local unit = ensure(player)
	unit.holdUntil = if holdSeconds then now() + holdSeconds else nil
	if unit.status == status then
		return
	end
	unit.status = status
	unit.since = now()
	sendStatus(player, unit)
	DispatchService.StatusChanged:Fire(player, status)
end

-- Resends the unit's status and call sign (after ClientReady).
function DispatchService.sync(player: Player)
	if player.Parent ~= nil then
		sendStatus(player, ensure(player))
	end
end

--------------------------------------------------------------------------
-- Radio lines
--------------------------------------------------------------------------

local function withSign(player: Player, info: DispatchComposer.Info): DispatchComposer.Info
	if info.callsign == nil then
		info.callsign = ensure(player).callsign
	end
	return info
end

-- A new call for this unit (alert tone by priority; stays worth saying for the accept window).
function DispatchService.call(player: Player, info: DispatchComposer.Info, options: LineOptions?)
	local unit = ensure(player)
	local line = unit.composer:call(DispatchService.getVoice(player), withSign(player, info))
	local opts: LineOptions = options or {}
	enqueue(player, line, {
		key = opts.key or ("call:" .. tostring(info.incidentId)),
		ttl = opts.ttl or 12,
		priority = opts.priority,
	})
end

-- A pursuit / incident update (DispatchComposer.updateKinds).
function DispatchService.update(player: Player, kind: string, info: DispatchComposer.Info, options: LineOptions?)
	local unit = ensure(player)
	local line = unit.composer:update(DispatchService.getVoice(player), kind, withSign(player, info))
	local opts: LineOptions = options or {}
	-- position reports supersede each other; everything else is keyed by kind
	local family = if kind == "direction" or kind == "speeds" then "position" else kind
	enqueue(player, line, {
		key = opts.key or ("update:" .. family),
		ttl = opts.ttl or (if line.priority >= 3 then 20 else 9),
		priority = opts.priority,
	})
end

-- Dispatch's reply to a traffic stop outcome.
function DispatchService.stopOutcome(player: Player, outcome: string, info: DispatchComposer.Info)
	local unit = ensure(player)
	enqueue(player, unit.composer:stopOutcome(DispatchService.getVoice(player), outcome, withSign(player, info)), {
		key = "stop",
		ttl = 12,
	})
end

-- Code 4 ("custody" | "lost" | "stop" | "cancelled").
function DispatchService.clear(player: Player, result: string, info: DispatchComposer.Info)
	local unit = ensure(player)
	enqueue(player, unit.composer:clear(DispatchService.getVoice(player), result, withSign(player, info)), {
		key = "clear",
		ttl = 20,
		priority = 3,
	})
end

-- "Copy, another unit is taking it."
function DispatchService.decline(player: Player, info: DispatchComposer.Info)
	local unit = ensure(player)
	enqueue(player, unit.composer:decline(DispatchService.getVoice(player), withSign(player, info)), {
		key = "decline",
		ttl = 8,
	})
end

-- The unit's own acknowledgement, e.g. "Copy, en route." (shown as YOU).
function DispatchService.ack(player: Player, kind: string, info: DispatchComposer.Info)
	local unit = ensure(player)
	enqueue(player, unit.composer:ack(kind, withSign(player, info)), {
		key = "ack:" .. kind,
		ttl = 8,
		priority = 2,
	})
end

-- Lines waiting on the player's channel (diagnostics / tests).
function DispatchService.getQueueSize(player: Player): number
	return ensure(player).queue:size()
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

-- Transmits whatever each channel is free to say and runs status timers.
-- Driven from Heartbeat; does not yield.
function DispatchService.step(dt: number)
	pumpAccumulator += dt
	if pumpAccumulator < PUMP_INTERVAL then
		return
	end
	pumpAccumulator = 0
	local time = now()
	for player, unit in units do
		if player.Parent == nil then
			continue
		end
		if unit.holdUntil and time >= unit.holdUntil then
			unit.holdUntil = nil
			if unit.status == "Busy" then
				DispatchService.setStatus(player, "Available")
			end
		end
		local line = unit.queue:pop(time)
		if line then
			transmit(player, line)
		end
	end
end

local function onPlayerRemoving(player: Player)
	local unit = units[player]
	if unit then
		if taken[unit.callsign] == player then
			taken[unit.callsign] = nil
		end
		units[player] = nil
	end
end

function DispatchService.Init(_self: any)
	Players.PlayerAdded:Connect(function(player: Player)
		ensure(player)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Net.on("ClientReady", function(player: Player)
		DispatchService.sync(player)
	end)
end

function DispatchService.Start(_self: any)
	for _, player in Players:GetPlayers() do
		ensure(player)
	end
	RunService.Heartbeat:Connect(function(dt: number)
		DispatchService.step(dt)
	end)
end

return DispatchService
