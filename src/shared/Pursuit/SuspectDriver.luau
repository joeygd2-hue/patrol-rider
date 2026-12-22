--!strict
--[[
	SuspectDriver — the head of a fleeing suspect: a temperament and a series
	of evasive moves. Helper of PursuitLogic; pure and deterministic.

		idle   drives on; `pause` runs down while police are near
		tell   the move is announced (HUD, body language of the car)
		act    the car does it (`command`, carried out by TrafficManeuver)
		judge  a moment later: who is still in position?

	Beaten moves cost the suspect Resolve and nerve; when nobody kept up it
	recovers a little. The next move of a nervous driver may be a mistake
	("slip"): it slides, slows down, and pressure counts more for a while.

	Fairness: no move without a tell; none while the suspect is out of sight,
	already slowed by a gadget or dispatch asset, or with nobody near; "run"
	never exceeds the flee top speed the incident was created with.
]]

local PursuitTypes = require(script.Parent.PursuitTypes)
local SuspectConfig = require(script.Parent.Parent.Config.SuspectConfig)
local Rng = require(script.Parent.Parent.Core.Rng)

type State = PursuitTypes.State
type Event = PursuitTypes.Event
type Driver = PursuitTypes.Driver
type Road = PursuitTypes.Road

local SuspectDriver = {}

local Moves = SuspectConfig.Moves
local MOVE_ORDER = { "run", "brake", "cut", "juke", "swipe" } -- fixed: same seed, same chase

local function ranged(rng: Rng.Rng, range: { number }): number
	return range[1] + (range[2] - range[1]) * rng:NextNumber()
end

-- A temperament for an incident of this type and difficulty.
function SuspectDriver.pickStyle(rng: Rng.Rng, difficulty: number, kind: string?): string
	local roll = rng:NextNumber()
	local known = if kind then SuspectConfig.ByIncident[kind] else nil
	if known then
		return known
	end
	local total = 0
	for _, id in SuspectConfig.StyleOrder do
		total += SuspectConfig.Styles[id].odds[difficulty]
	end
	local left = roll * total
	for _, id in SuspectConfig.StyleOrder do
		left -= SuspectConfig.Styles[id].odds[difficulty]
		if left < 0 then
			return id
		end
	end
	return SuspectConfig.StyleOrder[1]
end

function SuspectDriver.new(style: string): Driver
	return {
		style = if SuspectConfig.Styles[style] then style else SuspectConfig.StyleOrder[1],
		move = nil,
		stage = "idle",
		side = 0,
		left = 0,
		pause = SuspectConfig.FirstMove,
		exitPause = 0,
		breakPause = 0,
		opening = 0,
		nerve = 0,
		moves = 0,
		beaten = 0,
		watched = {},
		command = nil,
		commandSeq = 0,
	}
end

-- HUD name of the temperament.
function SuspectDriver.label(driver: Driver): string
	return SuspectConfig.Styles[driver.style].label
end

-- What the driver is up to right now, for the HUD: the announced or running
-- move, or "slip" for as long as the opening lasts.
function SuspectDriver.current(driver: Driver): string?
	if driver.stage == "tell" or driver.stage == "act" then
		return driver.move
	elseif driver.opening > 0 then
		return "slip"
	end
	return nil
end

local function pauseAfter(state: State): number
	local range = SuspectConfig.Pause[state.difficulty]
	return ranged(state.rng, range)
		* SuspectConfig.Styles[state.driver.style].pause
		* SuspectConfig.PausePerLevel ^ (state.level - 1)
end

-- Drops whatever was going on (the suspect yielded, was lost, was hit).
function SuspectDriver.reset(state: State)
	local driver = state.driver
	driver.stage = "idle"
	driver.move = nil
	driver.opening = 0
	driver.command = nil
	driver.pause = math.max(driver.pause, 2)
end

-- The officer the suspect watches in its mirror: closest with line of sight.
local function audience(state: State): PursuitTypes.Officer?
	local best: PursuitTypes.Officer? = nil
	for _, id in state.order do
		local officer = state.officers[id]
		if
			officer.attached
			and officer.observed
			and officer.lineOfSight
			and officer.distance <= SuspectConfig.Audience
			and (best == nil or officer.distance < (best :: PursuitTypes.Officer).distance)
		then
			best = officer
		end
	end
	return best
end

-- Studs to the closest attached officer.
local function nearest(state: State): number
	local best = math.huge
	for _, officer in state.officers do
		if officer.attached and officer.observed then
			best = math.min(best, officer.distance)
		end
	end
	return best
end

local function announce(state: State, move: string, side: number, events: { Event })
	local driver = state.driver
	driver.move = move
	driver.side = side
	driver.stage = "tell"
	driver.left = SuspectConfig.Tell[state.difficulty]
	driver.moves += 1
	driver.watched = {}
	for _, id in state.order do
		local officer = state.officers[id]
		if officer.attached and officer.weight > 0 then
			driver.watched[id] = { held = 0, seen = 0, contacts = officer.contacts + officer.worldHits }
		end
	end
	table.insert(events, { kind = "move", label = move, value = side })
end

-- Can the suspect dive into the coming exit, and is this the moment?
local function exitNow(state: State, road: Road, speed: number): boolean
	local exitIn = road.exitIn
	if not exitIn or speed < 1 then
		return false
	end
	local exit = Moves.exit
	local cuts = (road.exitCuts - 1) * exit.changeTime[state.difficulty]
	local lead = SuspectConfig.Tell[state.difficulty] + cuts + exit.spare[state.difficulty]
	-- the window is a little wider than one decision step
	return exitIn <= speed * lead and exitIn >= speed * (lead - 0.25)
end

local function choose(state: State, road: Road, officer: PursuitTypes.Officer, speed: number): (string?, number)
	local rng = state.rng
	local driver = state.driver
	local style = SuspectConfig.Styles[driver.style]
	local slip = SuspectConfig.Slip
	local tired = 1 - state.resolve / state.config.Resolve.max
	local chance = (slip.base[state.difficulty] + slip.perBeaten * driver.nerve + slip.tired * tired) * style.slip
	if rng:NextNumber() < math.min(chance, slip.max) then
		return "slip", if rng:NextNumber() < 0.5 then -1 else 1
	end

	local weights: { [string]: number } = {}
	local brake, swipe = SuspectConfig.Brake, SuspectConfig.Swipe
	weights.run = style.weights.run
	if
		officer.along >= brake.near
		and officer.along <= brake.far
		and math.abs(officer.lateral) <= brake.lateral
		and speed >= brake.minSpeed
	then
		weights.brake = style.weights.brake
	end
	if road.left or road.right then
		weights.cut = style.weights.cut
		weights.juke = style.weights.juke
	end
	local beside = math.abs(officer.lateral)
	local toward = if officer.lateral < 0 then -1 else 1
	local open = if toward < 0 then road.leftClear else road.rightClear
	if
		math.abs(officer.along) <= swipe.along
		and beside >= swipe.lateralNear
		and beside <= swipe.lateralFar
		and open
	then
		weights.swipe = style.weights.swipe * 3 -- the chance does not come often
	end

	local total = 0
	for _, move in MOVE_ORDER do
		total += weights[move] or 0
	end
	local left = rng:NextNumber() * total
	local sideRoll = rng:NextNumber()
	for _, move in MOVE_ORDER do
		local weight = weights[move] or 0
		left -= weight
		if weight > 0 and left < 0 then
			if move == "swipe" then
				return move, toward
			elseif move == "cut" or move == "juke" then
				-- away from the officer when both sides are open
				if road.left and road.right then
					return move, if beside > 5 then -toward elseif sideRoll < 0.5 then -1 else 1
				end
				return move, if road.left then -1 else 1
			end
			return move, 0
		end
	end
	return nil, 0
end

local function command(state: State)
	local driver = state.driver
	local d = state.difficulty
	local move = driver.move :: string
	local order: PursuitTypes.Command = { kind = "slip", seconds = Moves.slip.seconds, side = driver.side }
	if move == "run" then
		order.kind, order.seconds = "run", Moves.run.seconds[d]
		order.power = Moves.run.power[d]
	elseif move == "brake" then
		order.kind, order.seconds = "brake", Moves.brake.seconds[d]
		order.power, order.floor = Moves.brake.power[d], Moves.brake.floor[d]
	elseif move == "cut" then
		order.kind, order.seconds = "cut", Moves.cut.seconds
		order.changeTime = Moves.cut.changeTime[d]
	elseif move == "juke" then
		order.kind, order.seconds = "juke", Moves.juke.seconds
		order.changeTime = Moves.juke.changeTime[d]
	elseif move == "swipe" then
		order.kind, order.seconds = "swipe", Moves.swipe.seconds
	elseif move == "exit" then
		order.kind, order.seconds = "exit", Moves.exit.seconds
		order.changeTime = Moves.exit.changeTime[d]
	else
		order.power, order.floor = Moves.slip.power, Moves.slip.floor
	end
	driver.command = order
	driver.commandSeq += 1
	driver.stage = "act"
	driver.left = order.seconds
end

local function judge(state: State, events: { Event })
	local driver = state.driver
	local config = SuspectConfig.Beaten
	local move = driver.move :: string
	local watched, beaten = 0, 0
	for _, id in state.order do
		local watch = driver.watched[id]
		local officer = state.officers[id]
		if watch and officer.attached then
			watched += 1
			local clean = officer.contacts + officer.worldHits == watch.contacts
			if clean and officer.weight > 0 and watch.held >= config.share * watch.seen then
				beaten += 1
				officer.focus = math.min(1, officer.focus + config.focus)
				officer.contribution += config.resolve[move]
				table.insert(events, { kind = "move_beaten", officer = id, label = move })
				table.insert(events, {
					kind = "toast",
					officer = id,
					label = config.label,
					credits = config.credits,
					xp = config.xp,
				})
			end
		end
	end
	if beaten > 0 then
		driver.beaten += 1
		driver.nerve += 1
		state.resolve = math.max(0, state.resolve - config.resolve[move])
	elseif watched > 0 then
		driver.nerve = 0
		state.resolve = math.min(state.config.Resolve.max, state.resolve + SuspectConfig.Shaken)
		table.insert(events, { kind = "move_won", label = move })
	end
end

local function finish(state: State)
	local driver = state.driver
	driver.stage = "idle"
	driver.move = nil
	driver.pause = pauseAfter(state)
end

-- One step of the driver. Call after the officers' pressure weights are known.
function SuspectDriver.step(state: State, dt: number, speed: number, road: Road, events: { Event })
	local driver = state.driver
	driver.exitPause = math.max(0, driver.exitPause - dt)
	driver.opening = math.max(0, driver.opening - dt)

	if driver.stage ~= "idle" then
		for _, id in state.order do
			local watch = driver.watched[id]
			if watch then
				watch.seen += dt
				if state.officers[id].weight > 0 then
					watch.held += dt
				end
			end
		end
		driver.left -= dt
		if driver.left > 0 then
			return
		end
		if driver.stage == "tell" then
			command(state)
			if driver.move == "slip" then
				driver.opening = SuspectConfig.Slip.opening
				driver.nerve = 0
				table.insert(events, { kind = "slip", value = driver.side })
			end
		elseif driver.stage == "act" then
			if driver.move == "slip" then
				finish(state)
			else
				driver.stage = "judge"
				driver.left = SuspectConfig.Judge
			end
		else
			judge(state, events)
			finish(state)
		end
		return
	end

	if state.visual ~= "solid" then
		-- nobody watches: no tell, it simply takes the exit
		if driver.exitPause <= 0 and exitNow(state, road, speed) then
			driver.exitPause = SuspectConfig.ExitPause
			local chance = SuspectConfig.Styles[driver.style].exit + SuspectConfig.Hiding.exit
			if state.rng:NextNumber() < chance then
				driver.move = "exit"
				driver.side = 1
				command(state)
				driver.stage, driver.move = "idle", nil
			end
		end
		return
	end
	local effects = state.effects
	if effects.cutLeft > 0 or effects.slowLeft > 0 then
		return
	end
	local breakaway = SuspectConfig.Breakaway
	driver.breakPause = math.max(0, driver.breakPause - dt)
	if state.apart > breakaway.after and driver.breakPause <= 0 and nearest(state) > breakaway.gap then
		driver.breakPause = breakaway.pause
		announce(state, "run", 0, events)
		return
	end
	local officer = audience(state)
	if not officer then
		return
	end
	driver.pause -= dt
	-- an exit does not wait for the next move: take it or leave it
	if driver.exitPause <= 0 and driver.moves > 0 and exitNow(state, road, speed) then
		driver.exitPause = SuspectConfig.ExitPause
		if state.rng:NextNumber() < SuspectConfig.Styles[driver.style].exit then
			announce(state, "exit", 1, events)
			return
		end
		driver.exitPause = 2 -- not this one
	end
	if driver.pause <= 0 then
		local move, side = choose(state, road, officer, speed)
		if move then
			announce(state, move, side, events)
		else
			driver.pause = 1
		end
	end
end

-- The move changes how fast the suspect wants to go. `factor` is the normal
-- share of the flee top speed, `limit` the most any move may ask for.
function SuspectDriver.speedFactor(state: State, factor: number, limit: number): number
	local driver = state.driver
	if state.visual == "search" and state.searchElapsed > SuspectConfig.Hiding.after then
		return factor * SuspectConfig.Hiding.speed
	end
	if driver.stage == "act" then
		if driver.move == "run" then
			return math.max(factor, math.min(limit, factor * Moves.run.speed[state.difficulty]))
		elseif driver.move == "slip" then
			return factor * Moves.slip.speed
		end
	end
	return factor
end

-- How many times pressure counts right now.
function SuspectDriver.pressureFactor(driver: Driver): number
	return if driver.opening > 0 then SuspectConfig.Slip.bonus else 1
end

return SuspectDriver
