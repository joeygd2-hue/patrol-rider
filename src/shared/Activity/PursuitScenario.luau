--!strict
--[[
	PursuitScenario — Pursuit Challenge and Elite Pursuit: a fixed scenario
	(incident type, difficulty, start, start level, time limit) built on
	IncidentService.createScripted. The incident is UNPAID (rewards = false):
	the activity pays its graded reward instead, once per mode cooldown, so a
	chain of scripted pursuits cannot out-earn Free Patrol.

	Score of an arrest (Activities.Pursuit):
		base + time x (share of the time limit left) + clean x clean score
	Escaping, a cancelled incident or the time limit failing the run: no
	grade, no reward. Leaving cancels the scripted incident.

	Pure scoring (score / stats) plus the driver for both modes.
]]

local Activities = require(script.Parent.Parent.Config.Activities)
local ActivityCore = require(script.Parent.ActivityCore)
local Drivers = require(script.Parent.Drivers)

local PursuitScenario = {}

PursuitScenario.SPAWN_RETRY = 3 -- seconds after GO to keep trying to place the suspect

export type Machine = {
	incidentId: number?,
	record: any,
	timeLimit: number,
	spawnUntil: number?,
	result: string?,
}

-- Points for an arrest after `elapsed` of `timeLimit` seconds with `clean` (0..1).
function PursuitScenario.score(timeLimit: number, elapsed: number, clean: number): number
	local tuning = Activities.Pursuit
	local left = math.clamp((timeLimit - elapsed) / math.max(timeLimit, 1), 0, 1)
	return math.floor(tuning.base + tuning.time * left + tuning.clean * math.clamp(clean, 0, 1) + 0.5)
end

local function clock(seconds: number): string
	local tenths = math.floor(math.max(0, seconds) * 10 + 0.5)
	return string.format("%d:%02d.%d", tenths // 600, (tenths // 10) % 60, tenths % 10)
end

-- Results card lines for a finished scenario.
function PursuitScenario.stats(
	elapsed: number,
	clean: number,
	level: number,
	score: number?
): { { label: string, value: string } }
	local out = {
		{ label = "Pursuit time", value = clock(elapsed) },
		{ label = "Clean driving", value = string.format("%d%%", math.floor(clean * 100 + 0.5)) },
		{ label = "Peak level", value = tostring(level) },
	}
	if score then
		table.insert(out, { label = "Score", value = tostring(score) })
	end
	return out
end

local function officerOf(record: any, userId: number): any
	local state = if record then record.state else nil
	return if state then state.officers[userId] else nil
end

-- The driver ActivityService runs for "challenge" and "elite".
function PursuitScenario.driver(): Drivers.Driver
	local function finish(player: Player, run: ActivityCore.Run, deps: Drivers.Deps)
		local machine = run.machine :: Machine
		local record = machine.record
		local state = record.state
		local officer = officerOf(record, player.UserId)
		local clean = if officer then officer.cleanScore else 0
		local elapsed = deps.now() - run.startedAt
		if state.outcome == "arrested" then
			local score = PursuitScenario.score(machine.timeLimit, elapsed, clean)
			deps.complete(player, {
				result = "completed",
				value = score,
				stats = PursuitScenario.stats(elapsed, clean, state.peakLevel, score),
			})
		else
			deps.complete(
				player,
				{ result = "failed", stats = PursuitScenario.stats(elapsed, clean, state.peakLevel, nil) }
			)
		end
	end
	return {
		begin = function(_player: Player, run: ActivityCore.Run, _deps: Drivers.Deps): (boolean, string?)
			local scenario = run.variant.scenario
			if not scenario then
				return false, "no_scenario"
			end
			run.machine = {
				incidentId = nil,
				record = nil,
				timeLimit = scenario.timeLimit,
				spawnUntil = nil,
				result = nil,
			} :: Machine
			run.endsAt = run.startedAt + scenario.timeLimit
			run.objective = "Arrest the suspect before the clock runs out"
			run.goal = 100
			return true, nil
		end,
		tick = function(
			player: Player,
			run: ActivityCore.Run,
			_dt: number,
			now: number,
			event: string?,
			deps: Drivers.Deps
		)
			local machine = run.machine :: Machine
			local scenario = run.variant.scenario
			if run.phase ~= "running" or not scenario then
				return
			end
			if event == "go" then
				machine.spawnUntil = now + PursuitScenario.SPAWN_RETRY
			end
			if machine.incidentId == nil and event ~= "expired" then
				local cframe = deps.getPose(player)
				local id = deps.createScripted({
					kind = scenario.kind,
					player = player,
					difficulty = scenario.difficulty,
					near = if cframe then cframe.Position else nil,
					minDistance = Activities.Pursuit.spawnMin,
					maxDistance = Activities.Pursuit.spawnMax,
					flee = true,
					startLevel = scenario.startLevel,
					rewards = false,
				})
				if id then
					machine.incidentId = id
					machine.record = deps.getIncidentRecord(id)
					run.dirty = true
				elseif now >= (machine.spawnUntil or now) then
					deps.complete(
						player,
						{ result = "failed", stats = { { label = "Reason", value = "No suspect could be placed" } } }
					)
				end
				return
			end
			local record = machine.record
			if not record then
				return
			end
			if record.closed then
				finish(player, run, deps)
				return
			end
			local resolve = record.state.resolve / math.max(record.state.config.Resolve.max, 1)
			local progress = math.floor((1 - resolve) * 100 + 0.5)
			if progress ~= run.progress then
				run.progress = progress
				run.dirty = true
			end
		end,
		stop = function(_player: Player, run: ActivityCore.Run, _reason: string, deps: Drivers.Deps)
			local machine = run.machine :: Machine?
			if machine and machine.incidentId then
				deps.cancelScripted(machine.incidentId :: number)
			end
		end,
		incidentClosed = function(player: Player, run: ActivityCore.Run, id: number, _outcome: any, deps: Drivers.Deps)
			local machine = run.machine :: Machine
			if machine.incidentId == id and machine.record then
				finish(player, run, deps)
			end
		end,
	}
end

return PursuitScenario
