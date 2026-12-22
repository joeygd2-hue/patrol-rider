--!strict
--[[
	ActivityCore — the lifecycle every mode shares, as pure functions over a
	Run record (explicit `now`, no Instances, no services):

		countdown ──(startedAt)──► running ──(finish / endsAt)──► finished

	plus start gates, grades, base rewards with the per-mode reward cooldown,
	personal-best comparison and the replicated Types.ActivityState.

	Mode machines (Enforcement, TimeAttack, PursuitScenario, TutorialScript)
	keep their own state in `run.machine`; ActivityService owns the Instances,
	remotes and services and calls these functions.
]]

local Activities = require(script.Parent.Parent.Config.Activities)
local Rewards = require(script.Parent.Parent.Progression.Rewards)
local Types = require(script.Parent.Parent.Types)

export type Phase = "countdown" | "running" | "finished"

export type Run = {
	mode: Activities.ModeDef,
	variant: Activities.VariantDef,
	userId: number,
	phase: Phase,
	createdAt: number, -- server time the run was created
	startedAt: number, -- server time of GO (end of the countdown)
	endsAt: number?, -- server time limit, nil = untimed
	finishedAt: number?,
	objective: string,
	progress: number,
	goal: number,
	score: number,
	checkpoints: { Vector3 }?,
	nextCheckpoint: number?,
	best: number?,
	step: string?,
	target: Vector3?,
	result: string?,
	grade: string?,
	newBest: boolean?,
	boardId: string?,
	boardRank: number?,
	reward: Types.RewardSummary?,
	practiceFor: number?,
	stats: { { label: string, value: string } }?,
	startPosition: Vector3?, -- false-start check
	dirty: boolean, -- the replicated state changed since it was last sent
	machine: any, -- the mode's own state
}

-- What a mode reports when a run ends.
export type Outcome = {
	result: "completed" | "failed" | "timeout" | "false_start" | "rejected" | "abandoned",
	value: number?, -- board value: points, or seconds for time modes
	par: number?, -- time modes: the S time (grades compare value / par)
	stats: { { label: string, value: string } }?,
}

local ActivityCore = {}

-- Whether `rank` may start `mode`; ok plus an error code
-- ("unknown_variant" | "rank").
function ActivityCore.canStart(
	mode: Activities.ModeDef,
	variant: Activities.VariantDef?,
	rank: number
): (boolean, string?)
	if not variant then
		return false, "unknown_variant"
	end
	if rank < mode.rankGate then
		return false, "rank"
	end
	return true, nil
end

-- A new run in its countdown. `countdown` seconds (default Activities.CountdownSeconds).
function ActivityCore.newRun(
	mode: Activities.ModeDef,
	variant: Activities.VariantDef,
	userId: number,
	now: number,
	countdown: number?
): Run
	local wait = if countdown == nil then Activities.CountdownSeconds else math.max(0, countdown)
	return {
		mode = mode,
		variant = variant,
		userId = userId,
		phase = if wait > 0 then "countdown" else "running",
		createdAt = now,
		startedAt = now + wait,
		endsAt = nil,
		finishedAt = nil,
		objective = mode.short,
		progress = 0,
		goal = 0,
		score = 0,
		checkpoints = nil,
		nextCheckpoint = nil,
		best = nil,
		step = nil,
		target = nil,
		result = nil,
		grade = nil,
		newBest = nil,
		boardId = Activities.boardId(mode, variant),
		boardRank = nil,
		reward = nil,
		practiceFor = nil,
		stats = nil,
		startPosition = nil,
		dirty = true,
		machine = nil,
	}
end

-- Moves the run along the clock. Returns "go" on the tick the countdown
-- ends, "expired" on the tick the time limit passes, else nil.
function ActivityCore.advance(run: Run, now: number): string?
	if run.phase == "countdown" and now >= run.startedAt then
		run.phase = "running"
		run.dirty = true
		return "go"
	end
	if run.phase == "running" and run.endsAt ~= nil and now >= run.endsAt then
		return "expired"
	end
	return nil
end

-- Seconds since GO (0 during the countdown).
function ActivityCore.elapsed(run: Run, now: number): number
	return math.max(0, now - run.startedAt)
end

-- True when the run is past its countdown and not finished.
function ActivityCore.isRunning(run: Run): boolean
	return run.phase == "running"
end

-- Grade for a finished run, or nil when the mode is not graded or the run
-- did not complete. Time modes grade `value / par` (lower is better).
function ActivityCore.grade(mode: Activities.ModeDef, outcome: Outcome): string?
	local grades = mode.grades
	if not grades or outcome.result ~= "completed" or outcome.value == nil then
		return nil
	end
	local value = outcome.value :: number
	if value ~= value then
		return nil
	end
	if mode.scoreKind == "time" then
		local par = outcome.par
		if not par or par <= 0 then
			return nil
		end
		local ratio = value / par
		if ratio <= grades.S then
			return "S"
		elseif ratio <= grades.A then
			return "A"
		elseif ratio <= grades.B then
			return "B"
		end
		return "C"
	end
	if value >= grades.S then
		return "S"
	elseif value >= grades.A then
		return "A"
	elseif value >= grades.B then
		return "B"
	end
	return "C"
end

-- Base reward (before rank pay / Conduct) of a graded finish. Zero for
-- ungraded or failed runs.
function ActivityCore.reward(mode: Activities.ModeDef, variant: Activities.VariantDef?, grade: string?): Rewards.Amount
	if not grade then
		return { credits = 0, xp = 0, lines = {} }
	end
	local base = Activities.rewardOf(mode, variant)
	return Rewards.activity(grade, base.credits, base.xp)
end

-- Seconds until a finish of this mode pays again (0 = it pays now).
function ActivityCore.rewardWait(lastPaidAt: number?, cooldown: number, now: number): number
	if lastPaidAt == nil or cooldown <= 0 then
		return 0
	end
	return math.max(0, lastPaidAt + cooldown - now)
end

-- True when `value` beats `best` for this score kind (lower times win).
function ActivityCore.isBetter(scoreKind: string, value: number, best: number?): boolean
	if value ~= value then
		return false
	end
	if best == nil or best <= 0 then
		return value > 0
	end
	if scoreKind == "time" then
		return value < best
	end
	return value > best
end

-- Marks the run finished with an outcome and its grade.
function ActivityCore.finish(run: Run, outcome: Outcome, now: number)
	run.phase = "finished"
	run.finishedAt = now
	run.result = outcome.result
	run.grade = ActivityCore.grade(run.mode, outcome)
	run.stats = outcome.stats
	if outcome.value ~= nil and outcome.result == "completed" then
		run.score = outcome.value :: number
	end
end

-- The replicated snapshot of a run.
function ActivityCore.toState(run: Run): Types.ActivityState
	local variant = run.variant
	local title = run.mode.title
	if #run.mode.variants > 1 then
		title = title .. " - " .. variant.title
	end
	return {
		modeId = run.mode.id,
		variantId = variant.id,
		title = title,
		phase = run.phase,
		startedAt = run.startedAt,
		endsAt = run.endsAt,
		objective = run.objective,
		progress = run.progress,
		goal = run.goal,
		score = run.score,
		checkpoints = run.checkpoints,
		nextCheckpoint = run.nextCheckpoint,
		best = run.best,
		scoreKind = run.mode.scoreKind,
		step = run.step,
		target = run.target,
		result = run.result,
		grade = run.grade,
		newBest = run.newBest,
		boardId = run.boardId,
		boardRank = run.boardRank,
		reward = run.reward,
		practiceFor = run.practiceFor,
		stats = run.stats,
	}
end

-- Provisional weekly position of `value` among board entries (sorted best
-- first), ignoring the player's own older entry. nil when outside the list.
function ActivityCore.boardPosition(
	entries: { Types.LeaderboardEntry },
	userId: number,
	value: number,
	ascending: boolean
): number?
	local better = 0
	local others = 0
	for _, entry in entries do
		if entry.userId ~= userId then
			others += 1
			if (ascending and entry.value < value) or (not ascending and entry.value > value) then
				better += 1
			end
		end
	end
	if better >= others and others >= 50 then
		return nil
	end
	return better + 1
end

return ActivityCore
