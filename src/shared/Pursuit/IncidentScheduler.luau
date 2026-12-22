--!strict
--[[
	IncidentScheduler — when each officer gets their next dispatch call and
	ambient violation (research/02 §4.7). Pure: explicit `now`, randomness
	through the injected Core/Rng. IncidentService asks it; tests drive it
	with a fake clock.

		local scheduler = IncidentScheduler.new(PursuitConfig.Schedule, Rng.new(1))
		scheduler:add(userId, now)                  -- first call 25..45 s later
		if available and scheduler:callDue(userId, now) then ... scheduler:offered(userId, now) end
		local ok, wait = scheduler:request(userId, now)   -- "Request call" (20 s cooldown)
		if scheduler:ambientReady(userId, now) then ... end
		scheduler:ambientEnded(userId, now)          -- 45 s gap after a violation ends

	Server-wide limits: IncidentScheduler.maxActive(players) incidents in
	progress, IncidentScheduler.maxOpenCalls(players) unanswered calls.
]]

local PursuitConfig = require(script.Parent.Parent.Config.PursuitConfig)
local Rng = require(script.Parent.Parent.Core.Rng)

export type Settings = typeof(PursuitConfig.Schedule)

type Entry = { nextCall: number, requestAt: number, ambientAt: number }

export type Scheduler = {
	add: (self: Scheduler, id: number, now: number) -> (),
	remove: (self: Scheduler, id: number) -> (),
	has: (self: Scheduler, id: number) -> boolean,
	callDue: (self: Scheduler, id: number, now: number) -> boolean,
	nextCallAt: (self: Scheduler, id: number) -> number?,
	offered: (self: Scheduler, id: number, now: number) -> (),
	retry: (self: Scheduler, id: number, now: number) -> (),
	request: (self: Scheduler, id: number, now: number) -> (boolean, number?),
	ambientReady: (self: Scheduler, id: number, now: number) -> boolean,
	ambientEnded: (self: Scheduler, id: number, now: number) -> (),
}

local IncidentScheduler = {}
IncidentScheduler.__index = IncidentScheduler

local function range(rng: Rng.Rng, bounds: { number }): number
	return rng:Range(bounds[1], bounds[2])
end

-- A scheduler with no officers.
function IncidentScheduler.new(settings: Settings, rng: Rng.Rng): Scheduler
	local self =
		setmetatable({ _settings = settings, _rng = rng, _entries = {} :: { [number]: Entry } }, IncidentScheduler)
	return (self :: any) :: Scheduler
end

-- Starts scheduling for an officer: the first call comes sooner.
function IncidentScheduler.add(self: any, id: number, now: number)
	if self._entries[id] then
		return
	end
	self._entries[id] = {
		nextCall = now + range(self._rng, self._settings.firstCall),
		requestAt = now,
		ambientAt = now,
	}
end

-- Forgets an officer.
function IncidentScheduler.remove(self: any, id: number)
	self._entries[id] = nil
end

-- True when the officer is scheduled.
function IncidentScheduler.has(self: any, id: number): boolean
	return self._entries[id] ~= nil
end

-- True when the officer's next call is due (the caller checks availability).
function IncidentScheduler.callDue(self: any, id: number, now: number): boolean
	local entry: Entry? = self._entries[id]
	return entry ~= nil and now >= entry.nextCall
end

-- Server time of the officer's next call, if scheduled.
function IncidentScheduler.nextCallAt(self: any, id: number): number?
	local entry: Entry? = self._entries[id]
	return if entry then entry.nextCall else nil
end

-- A call was offered (accepted or not): the next one is 90..180 s away.
function IncidentScheduler.offered(self: any, id: number, now: number)
	local entry: Entry? = self._entries[id]
	if entry then
		entry.nextCall = now + range(self._rng, self._settings.callInterval)
	end
end

-- No call could be created (no lane, limits): try again shortly.
function IncidentScheduler.retry(self: any, id: number, now: number)
	local entry: Entry? = self._entries[id]
	if entry then
		entry.nextCall = now + self._settings.retryDelay
	end
end

-- "Request call": makes the next call due now. Returns false and the
-- seconds left while the cooldown runs.
function IncidentScheduler.request(self: any, id: number, now: number): (boolean, number?)
	local entry: Entry? = self._entries[id]
	if not entry then
		return false, nil
	end
	if now < entry.requestAt then
		return false, entry.requestAt - now
	end
	entry.requestAt = now + self._settings.requestCooldown
	entry.nextCall = now
	return true, nil
end

-- True when the gap after the officer's previous ambient violation has passed.
function IncidentScheduler.ambientReady(self: any, id: number, now: number): boolean
	local entry: Entry? = self._entries[id]
	return entry ~= nil and now >= entry.ambientAt
end

-- An ambient violation involving this officer ended (or started: it blocks until it ends).
function IncidentScheduler.ambientEnded(self: any, id: number, now: number)
	local entry: Entry? = self._entries[id]
	if entry then
		entry.ambientAt = now + self._settings.ambientGap
	end
end

-- Incidents allowed in progress at once on a server with `players` players.
function IncidentScheduler.maxActive(players: number): number
	local settings = PursuitConfig.Schedule
	return math.max(settings.minActive, math.ceil(players * settings.activePerPlayer))
end

-- Unanswered dispatch calls allowed at once (one per four players, at least one).
function IncidentScheduler.maxOpenCalls(players: number): number
	return math.max(1, math.floor(players / PursuitConfig.Schedule.playersPerOpenCall))
end

return IncidentScheduler
