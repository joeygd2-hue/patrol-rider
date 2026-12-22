--!strict
--[[
	PursuitAssets — pursuit levels L1..L5 and the dispatch assets they bring
	(GAME_DESIGN §2.3). Helper of PursuitLogic; pure.

	Assets are abstract effects on the state plus events for radio lines:
	  L2  AI unit      extra (partial) pressure while an officer is near
	  L3  air unit     keeps visual for a while without a ground unit, halves
	                   the search and re-acquires the suspect once
	  L4  roadblock    Resolve chunk + short slowdown, repeating
	  L5  tyre strip   Resolve chunk + large slowdown + lasting speed cut
	No asset can finish a pursuit: chunks stop at Assets.resolveFloor.
]]

local PursuitTypes = require(script.Parent.PursuitTypes)
local SuspectDriver = require(script.Parent.SuspectDriver)

type State = PursuitTypes.State
type Event = PursuitTypes.Event

local PursuitAssets = {}

-- A fresh asset record (nothing deployed).
function PursuitAssets.new(): PursuitTypes.Assets
	return {
		aiUnitAt = nil,
		aiUnit = false,
		airAt = nil,
		air = false,
		airHold = 0,
		airHolding = false,
		airReacquired = false,
		roadblockSetAt = nil,
		roadblockHitAt = nil,
		roadblocks = 0,
		stripSetAt = nil,
		stripHitAt = nil,
		strips = 0,
	}
end

-- Schedules the assets that level `level` unlocks, counted from pursuit time `at`.
function PursuitAssets.schedule(state: State, level: number, at: number, events: { Event })
	local config = state.config.Assets
	local assets = state.assets
	if level == config.aiUnit.level and not assets.aiUnit and not assets.aiUnitAt then
		assets.aiUnitAt = at + config.aiUnit.arrival
		table.insert(events, { kind = "asset", asset = "ai_unit_enroute", level = level })
	end
	if level == config.air.level and not assets.air and not assets.airAt then
		assets.airAt = at + config.air.arrival
		table.insert(events, { kind = "asset", asset = "air_enroute", level = level })
	end
	if level == config.roadblock.level and not assets.roadblockSetAt and not assets.roadblockHitAt then
		assets.roadblockSetAt = at + config.roadblock.setup
	end
	if level == config.strip.level and not assets.stripSetAt and not assets.stripHitAt then
		assets.stripSetAt = at + config.strip.setup
	end
end

-- Takes `chunk` Resolve points, but never below the asset floor.
local function takeChunk(state: State, chunk: number)
	local floor = state.config.Assets.resolveFloor * state.config.Resolve.max
	state.resolve = math.max(state.resolve - chunk, math.min(state.resolve, floor))
	state.worn += chunk
end

local function slow(state: State, factor: number, seconds: number)
	local effects = state.effects
	if effects.slowLeft > 0 then
		effects.slowFactor = math.min(effects.slowFactor, factor)
	else
		effects.slowFactor = factor
	end
	effects.slowLeft = math.max(effects.slowLeft, seconds)
end

local function raiseLevel(state: State, events: { Event })
	local levels = state.config.Levels
	state.level += 1
	state.peakLevel = math.max(state.peakLevel, state.level)
	state.levelUps += 1
	state.lastLevelAt = state.pursuitTime
	state.escalate = false
	table.insert(events, { kind = "level", level = state.level })
	if state.level >= levels.escalatedFrom and state.phase == "Pursuit" then
		state.phase = "Escalated"
		table.insert(events, { kind = "phase", phase = state.phase })
	end
	PursuitAssets.schedule(state, state.level, state.pursuitTime, events)
end

-- Advances level timers and asset timers. Call only while the suspect flees.
function PursuitAssets.step(state: State, events: { Event })
	local levels = state.config.Levels
	local config = state.config.Assets
	local assets = state.assets
	local now = state.pursuitTime

	-- Timed escalation. The first level-up follows the schedule; later ones
	-- are additionally at least `minGap` after the previous one.
	if state.level < #levels.times then
		local due = if state.escalate then now else levels.times[state.level + 1]
		if state.levelUps > 0 then
			due = math.max(due, state.lastLevelAt + levels.minGap)
		end
		if now >= due then
			raiseLevel(state, events)
		end
	end

	if assets.aiUnitAt and now >= assets.aiUnitAt then
		assets.aiUnitAt = nil
		assets.aiUnit = true
		table.insert(events, { kind = "asset", asset = "ai_unit" })
	end

	if assets.airAt and now >= assets.airAt then
		assets.airAt = nil
		assets.air = true
		assets.airHold = config.air.holdSeconds
		table.insert(events, { kind = "asset", asset = "air" })
	end

	-- Dispatch can only place something ahead of a suspect it can see.
	if assets.roadblockSetAt and now >= assets.roadblockSetAt and state.visual == "solid" then
		assets.roadblockSetAt = nil
		assets.roadblockHitAt = now + config.roadblock.reach
		table.insert(events, { kind = "asset", asset = "roadblock_set" })
	end
	if assets.roadblockHitAt and now >= assets.roadblockHitAt then
		assets.roadblockSetAt = assets.roadblockHitAt - config.roadblock.reach + config.roadblock.interval
		assets.roadblockHitAt = nil
		assets.roadblocks += 1
		takeChunk(state, config.roadblock.chunk)
		slow(state, config.roadblock.slowFactor, config.roadblock.slowSeconds)
		table.insert(events, { kind = "asset", asset = "roadblock_hit" })
	end

	if assets.stripSetAt and now >= assets.stripSetAt and state.visual == "solid" then
		assets.stripSetAt = nil
		assets.stripHitAt = now + config.strip.reach
		table.insert(events, { kind = "asset", asset = "strip_set" })
	end
	if assets.stripHitAt and now >= assets.stripHitAt then
		assets.stripSetAt = assets.stripHitAt - config.strip.reach + config.strip.interval
		assets.stripHitAt = nil
		assets.strips += 1
		takeChunk(state, config.strip.chunk)
		slow(state, config.strip.slowFactor, config.strip.slowSeconds)
		state.effects.lasting = math.max(config.strip.lastingMin, state.effects.lasting * config.strip.lasting)
		table.insert(events, { kind = "asset", asset = "strip_hit" })
	end
end

-- Counts down the temporary speed effects (pulse cut, roadblock / strip slowdown).
function PursuitAssets.stepEffects(state: State, dt: number)
	local effects = state.effects
	if effects.cutLeft > 0 then
		effects.cutLeft = math.max(0, effects.cutLeft - dt)
		if effects.cutLeft == 0 then
			effects.cutFactor = 1
		end
	end
	if effects.slowLeft > 0 then
		effects.slowLeft = math.max(0, effects.slowLeft - dt)
		if effects.slowLeft == 0 then
			effects.slowFactor = 1
		end
	end
end

-- The multiplier the traffic system should apply to the suspect's top speed.
function PursuitAssets.speedFactor(state: State): number
	if state.phase == "Stopping" or state.phase == "Resolved" then
		return 0
	end
	local config = state.config
	local factor = config.Levels.speedScale[state.level] or 1
	local step = config.Resolve.steps[state.stepIndex]
	if step then
		factor *= step.factor
	end
	local effects = state.effects
	if effects.cutLeft > 0 then
		factor *= effects.cutFactor
	end
	if effects.slowLeft > 0 then
		factor *= effects.slowFactor
	end
	local held = effects.lasting
	if effects.cutLeft > 0 then
		held *= effects.cutFactor
	end
	if effects.slowLeft > 0 then
		held *= effects.slowFactor
	end
	-- a suspect flooring it reaches the flee top speed at most
	return SuspectDriver.speedFactor(state, factor * effects.lasting, held)
end

return PursuitAssets
