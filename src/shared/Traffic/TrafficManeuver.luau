--!strict
--[[
	TrafficManeuver — evasive moves of a fleeing car in TrafficModel. The
	pursuit decides when (Pursuit/SuspectDriver); this module carries a move
	out inside the traffic rules: every lane change goes through the normal
	safety checks and the car still brakes for whatever is in front of it.

		run    flat out: harder acceleration, closer to the car in front
		brake  brake check: a hard stab at the brakes, then away again
		cut    one quick lane change to `side`
		juke   a jump to the wrong side first, then the lane change
		swipe  a lunge at the officer alongside, and back
		exit   across the lanes into the exit at the last moment
		slip   the driver loses the car for a moment: slides and slows

	`begin` returns false when a move cannot start here. A move ends by itself.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local TrafficLaneChange = require(script.Parent.TrafficLaneChange)
local TrafficTypes = require(script.Parent.TrafficTypes)

local CONFIG = TrafficConfig.Maneuver
local MODEL = TrafficConfig.Model

local TrafficManeuver = {}

-- A move under way.
type Move = {
	kind: string,
	side: number,
	power: number,
	floor: number,
	changeTime: number,
	age: number,
	seconds: number,
	entry: number, -- speed when it began
	done: boolean, -- the lane change happened
}

-- Is the lane on `side` free of other traffic next to car i? (Police cars
-- do not count: they are who a swipe is meant for.)
local function besideClear(M: any, i: number, side: number): boolean
	local laneId = M.laneId[i]
	local lane = M.lanes[laneId]
	local target: number? = if side < 0 then lane.left else lane.right
	if not target then
		return false
	end
	local s = M.graph:mapToNeighbour(laneId, M.s[i], target)
	local bucket = M.buckets[target]
	if bucket then
		for _, e in bucket do
			local ref = M.eRef[e]
			if ref > 0 and ref ~= i and math.abs(M.eS[e] - s) < CONFIG.SwipeClear then
				return false
			end
		end
	end
	return true
end

-- Studs car i can still drive before its last chance at the next exit, and
-- the lane changes it needs; nil when that exit is out of reach.
local function exitAhead(M: any, i: number): (number?, number)
	local info, lanes = M.info, M.lanes
	local laneId, s = M.laneId[i], M.s[i]
	if not info.highwayStyle[laneId] or info.exitLane[laneId] or info.mergeLane[laneId] then
		return nil, 0
	end
	local outer = laneId
	local cuts = 1
	local right = lanes[laneId].right
	if right and not info.exitLane[right] and not info.mergeLane[right] then
		outer = right
		cuts = 2
		right = lanes[right].right
	end
	if right and info.exitLane[right] and not lanes[right].private then
		-- beside the exit lane already
		return M.len[right] - M.graph:mapToNeighbour(laneId, s, right) - CONFIG.ExitReach, cuts
	end
	if right then
		return nil, 0 -- too far left (or an acceleration lane in the way)
	end
	local diverge = info.divergeLane[outer]
	if diverge == 0 then
		return nil, 0
	end
	for _, option in lanes[diverge].next do
		if info.exitLane[option] then
			return info.divergeAhead[outer] - s + M.len[option] - CONFIG.ExitReach, cuts
		end
	end
	return nil, 0
end

-- What the driver of car i sees around it.
function TrafficManeuver.road(M: any, i: number): TrafficTypes.Road
	local exitIn, cuts = exitAhead(M, i)
	return {
		highway = M.info.highwayStyle[M.laneId[i]],
		left = TrafficLaneChange.isOpen(M, i, -1),
		right = TrafficLaneChange.isOpen(M, i, 1),
		leftClear = besideClear(M, i, -1),
		rightClear = besideClear(M, i, 1),
		exitIn = exitIn,
		exitCuts = cuts,
	}
end

-- Starts a move. False when car i cannot do it here.
function TrafficManeuver.begin(M: any, i: number, spec: TrafficTypes.Maneuver): boolean
	if not M.fleeing[i] or M.crashed[i] or M.pullState[i] ~= 0 then
		return false
	end
	local side = if (spec.side or 1) < 0 then -1 else 1
	local kind = spec.kind
	if (kind == "cut" or kind == "juke") and M.lanes[M.laneId[i]].connector then
		return false
	elseif kind == "swipe" and not besideClear(M, i, side) then
		return false
	elseif kind == "exit" and exitAhead(M, i) == nil then
		return false
	end
	local move: Move = {
		kind = kind,
		side = side,
		power = spec.power or 0,
		floor = spec.floor or 0,
		changeTime = spec.changeTime or TrafficConfig.Flee.ChangeTime,
		age = 0,
		seconds = spec.seconds,
		entry = M.speed[i],
		done = false,
	}
	M.maneuver[i] = move
	return true
end

-- Ends the move of car i.
function TrafficManeuver.stop(M: any, i: number)
	M.maneuver[i] = false
end

-- Once per step, before the ordinary lane changes: ages the move and does
-- its lane changes. Buckets must be current.
function TrafficManeuver.step(M: any, i: number, dt: number)
	local move: Move = M.maneuver[i]
	move.age += dt
	if not M.fleeing[i] or M.crashed[i] or move.age > move.seconds then
		if move.kind == "exit" and not M.info.exitLane[M.laneId[i]] then
			M.wantsExit[i] = false -- missed it: stay on the highway
		end
		M.maneuver[i] = false
		return
	end
	local kind = move.kind
	if kind == "cut" or (kind == "juke" and move.age >= CONFIG.JukeTime) then
		if not move.done and TrafficLaneChange.force(M, i, move.side, move.changeTime) then
			move.done = true
		end
	elseif kind == "exit" then
		if M.info.exitLane[M.laneId[i]] then
			M.maneuver[i] = false
			return
		end
		M.wantsExit[i] = true
		TrafficLaneChange.force(M, i, 1, move.changeTime)
	end
	-- the driver is busy: no ordinary lane change in between
	if kind ~= "run" then
		M.lcCooldown[i] = math.max(M.lcCooldown[i], 0.3)
	end
end

-- The acceleration after the move has had its say.
function TrafficManeuver.accel(M: any, i: number, acc: number): number
	local move: Move = M.maneuver[i]
	if (move.kind == "brake" or move.kind == "slip") and M.speed[i] > move.entry * move.floor then
		return math.min(acc, -move.power)
	end
	return acc
end

-- Sideways target (studs from the lane centre) and rate (studs/s) of the
-- move, or nil when it leaves the steering alone.
function TrafficManeuver.lateral(M: any, i: number): (number?, number)
	local move: Move = M.maneuver[i]
	if M.fromLane[i] ~= 0 then
		return nil, 0 -- a lane change is under way
	end
	local kind = move.kind
	if kind == "juke" and move.age < CONFIG.JukeTime then
		return -move.side * CONFIG.JukeOffset, CONFIG.JukeRate
	elseif kind == "juke" and not move.done then
		return 0, CONFIG.JukeRate
	elseif kind == "swipe" then
		return if move.age < CONFIG.SwipeTime then move.side * CONFIG.SwipeOffset else 0, CONFIG.SwipeRate
	elseif kind == "slip" then
		local fade = 1 - math.clamp(move.age / move.seconds, 0, 1)
		return math.sin(move.age * CONFIG.SlipSwing) * CONFIG.SlipOffset * fade, CONFIG.SlipRate
	end
	return nil, MODEL.LateralRate
end

return TrafficManeuver
