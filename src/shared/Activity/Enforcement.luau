--!strict
--[[
	Enforcement — Highway Enforcement: a timed radar shift on the expressway.

	Scoring (Activities.Enforcement.points), all from server records:
	  verified        +100  a radar lock (RadarService evidence record) on a car
	                        at least `verifyMargin` over its lane limit, once per car
	  stop            +250  a traffic stop concluded (warning / citation)
	  arrest          +600  a pursuit ended in an arrest
	  unverifiedStop  -150  a stop / arrest on a car with no radar evidence this shift
	  falseReading     -40  a lock on a car at or under the limit, once per car
	Accuracy = good / (good + bad) actions; the shift score is the raw points
	x (accuracyFloor + (1 - accuracyFloor) x accuracy), never below zero.

	Pure machine (Enforcement.new / lock / incidentSeen / incidentClosed /
	score / stats) plus the driver ActivityService runs.
]]

local Activities = require(script.Parent.Parent.Config.Activities)
local ActivityCore = require(script.Parent.ActivityCore)
local Drivers = require(script.Parent.Drivers)

local Enforcement = {}

export type Counts = {
	verified: number,
	stops: number,
	arrests: number,
	unverifiedStops: number,
	falseReadings: number,
	escapes: number,
}

export type Tracked = { carId: number?, record: any, counted: boolean }

export type Machine = {
	counts: Counts,
	evidence: { [number]: number }, -- car id -> server time it was verified
	readings: { [number]: boolean }, -- car ids already judged (verified or false)
	lastLockTime: number,
	incidents: { [number]: Tracked },
}

-- An empty shift.
function Enforcement.new(): Machine
	return {
		counts = { verified = 0, stops = 0, arrests = 0, unverifiedStops = 0, falseReadings = 0, escapes = 0 },
		evidence = {},
		readings = {},
		lastLockTime = -math.huge,
		incidents = {},
	}
end

-- Judges a radar lock record: "verified", "false_reading", or nil (repeat /
-- slightly over but under the margin).
function Enforcement.lock(machine: Machine, carId: number, overLimit: number, time: number): string?
	if time <= machine.lastLockTime then
		return nil
	end
	machine.lastLockTime = time
	if machine.readings[carId] then
		return nil
	end
	if overLimit >= Activities.Enforcement.verifyMargin then
		machine.readings[carId] = true
		machine.evidence[carId] = time
		machine.counts.verified += 1
		return "verified"
	elseif overLimit <= 0 then
		machine.readings[carId] = true
		machine.counts.falseReadings += 1
		return "false_reading"
	end
	return nil
end

-- Starts tracking an incident the officer is attached to.
function Enforcement.incidentSeen(machine: Machine, id: number, carId: number?, record: any)
	if not machine.incidents[id] then
		machine.incidents[id] = { carId = carId, record = record, counted = false }
	end
end

-- Scores a closed incident from its PursuitLogic outcome. Returns what it
-- counted ("stop" | "arrest" | "escape") or nil.
function Enforcement.incidentClosed(machine: Machine, id: number, outcome: string?): string?
	local tracked = machine.incidents[id]
	if not tracked or tracked.counted then
		return nil
	end
	tracked.counted = true
	local counts = machine.counts
	local evidenced = tracked.carId ~= nil and machine.evidence[tracked.carId :: number] ~= nil
	if outcome == "warning" or outcome == "citation" then
		counts.stops += 1
		if not evidenced then
			counts.unverifiedStops += 1
		end
		return "stop"
	elseif outcome == "arrested" then
		counts.arrests += 1
		if not evidenced then
			counts.unverifiedStops += 1
		end
		return "arrest"
	elseif outcome == "escaped" then
		counts.escapes += 1
		return "escape"
	end
	return nil
end

-- Raw points, accuracy (0..1) and the shift score.
function Enforcement.score(machine: Machine): (number, number, number)
	local points = Activities.Enforcement.points
	local c = machine.counts
	local raw = c.verified * points.verified
		+ c.stops * points.stop
		+ c.arrests * points.arrest
		+ c.unverifiedStops * points.unverifiedStop
		+ c.falseReadings * points.falseReading
	local good = c.verified + c.stops + c.arrests
	local bad = c.unverifiedStops + c.falseReadings
	local accuracy = if good + bad > 0 then good / (good + bad) else 1
	local floor = Activities.Enforcement.accuracyFloor
	local final = math.max(0, math.floor(raw * (floor + (1 - floor) * accuracy) + 0.5))
	return raw, accuracy, final
end

-- Results card lines.
function Enforcement.stats(machine: Machine): { { label: string, value: string } }
	local c = machine.counts
	local _, accuracy, final = Enforcement.score(machine)
	return {
		{ label = "Speeders verified", value = tostring(c.verified) },
		{ label = "Stops", value = tostring(c.stops) },
		{ label = "Arrests", value = tostring(c.arrests) },
		{
			label = "Without evidence / false readings",
			value = string.format("%d / %d", c.unverifiedStops, c.falseReadings),
		},
		{ label = "Accuracy", value = string.format("%d%%", math.floor(accuracy * 100 + 0.5)) },
		{ label = "Shift score", value = tostring(final) },
	}
end

Enforcement.QUOTA = 8 -- verified speeders shown as the progress bar's goal

local function refresh(run: ActivityCore.Run, machine: Machine)
	local _, _, final = Enforcement.score(machine)
	local progress = machine.counts.verified
	if final ~= run.score or progress ~= run.progress then
		run.score = final
		run.progress = progress
		run.dirty = true
	end
end

-- The driver ActivityService runs for "enforcement".
function Enforcement.driver(): Drivers.Driver
	return {
		begin = function(_player: Player, run: ActivityCore.Run, _deps: Drivers.Deps): (boolean, string?)
			local duration = run.variant.duration or 360
			run.endsAt = run.startedAt + duration
			run.machine = Enforcement.new()
			run.objective = "Verify speeders with radar, then stop them"
			run.goal = Enforcement.QUOTA
			return true, nil
		end,
		tick = function(
			player: Player,
			run: ActivityCore.Run,
			_dt: number,
			_now: number,
			event: string?,
			deps: Drivers.Deps
		)
			local machine = run.machine :: Machine
			if event == "expired" then
				local _, _, final = Enforcement.score(machine)
				deps.complete(player, { result = "completed", value = final, stats = Enforcement.stats(machine) })
				return
			end
			if run.phase ~= "running" then
				return
			end
			local lock = deps.getLock(player)
			if lock and lock.time >= run.startedAt then
				Enforcement.lock(machine, lock.carId, lock.overLimit, lock.time)
			end
			local incident = deps.getActiveIncident(player)
			if incident and not machine.incidents[incident.id] then
				Enforcement.incidentSeen(
					machine,
					incident.id,
					incident.suspectCarId,
					deps.getIncidentRecord(incident.id)
				)
			end
			refresh(run, machine)
		end,
		stop = function(_player: Player, _run: ActivityCore.Run, _reason: string, _deps: Drivers.Deps) end,
		incidentClosed = function(
			_player: Player,
			run: ActivityCore.Run,
			id: number,
			_outcome: any,
			_deps: Drivers.Deps
		)
			local machine = run.machine :: Machine
			local tracked = machine.incidents[id]
			local record = if tracked then tracked.record else nil
			local state = if record then record.state else nil
			Enforcement.incidentClosed(machine, id, if state then state.outcome else nil)
			refresh(run, machine)
		end,
	}
end

return Enforcement
