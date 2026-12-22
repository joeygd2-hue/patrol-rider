--!strict
--[[
	TrafficLaneChange — MOBIL-style lane changes for TrafficModel agents.

	A change to a neighbour lane happens when
	  * it is safe: both new gaps exceed the jam distance plus a margin and
	    neither the changer nor its new follower would have to brake harder
	    than TrafficConfig.Model.SafeDecel;
	  * it pays: own acceleration gain + biases - politeness × follower loss
	    exceeds the personality's threshold.
	Biases: keep right (highway), planned exit, moving right for an
	emergency vehicle, pulling over, leaving an acceleration lane. Cars never
	change into an acceleration lane, only into a deceleration lane when they
	take that exit, and hold their lane near fleeing suspects.

	The change is then executed laterally over `changeTime` seconds by the
	model; during it the car also occupies its old lane (a "ghost" entry).

	A fleeing suspect's maneuver (TrafficManeuver) may ask for one side with
	`force`: the same safety rules, no waiting and no question whether it pays.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local TrafficLanes = require(script.Parent.TrafficLanes)
local TrafficLeaders = require(script.Parent.TrafficLeaders)

local MODEL = TrafficConfig.Model
local FLEE = TrafficConfig.Flee
local LAT_CLEAR = TrafficConfig.LateralClear

local TrafficLaneChange = {}

local OBSTACLE_MIN_GAP = 8

-- Finds the leader and follower entries in `lane` around `sAt`
-- (laterally relevant, or on their way into the lane from its other side).
-- Returns entry indices (0 = none) and, for a follower found on a
-- predecessor lane, the distance to add to its gap.
local function neighbours(M: any, lane: number, sAt: number, selfIndex: number): (number, number, number)
	local bucket = M.buckets[lane]
	local eRef, eS, eLat = M.eRef, M.eS, M.eLat
	local leader, follower = 0, 0
	if bucket then
		for k = 1, #bucket do
			local e = bucket[k]
			if eRef[e] ~= selfIndex and (math.abs(eLat[e]) < LAT_CLEAR + 3 or TrafficLeaders.arriving(M, e)) then
				if eS[e] > sAt then
					leader = e
					break
				end
				follower = e
			end
		end
	end
	if follower ~= 0 then
		return leader, follower, 0
	end
	-- nobody behind on this lane: the closest car still on a predecessor
	local bestExtra, bestGap = 0, math.huge
	for _, pred in M.info.preds[lane] do
		local predBucket = M.buckets[pred]
		if predBucket then
			for k = #predBucket, 1, -1 do
				local e = predBucket[k]
				if eRef[e] ~= selfIndex and (math.abs(eLat[e]) < LAT_CLEAR + 3 or TrafficLeaders.arriving(M, e)) then
					local extra = M.len[pred]
					local gap = sAt + extra - eS[e]
					if gap < bestGap then
						bestGap, bestExtra, follower = gap, extra, e
					end
					break
				end
			end
		end
	end
	return leader, follower, bestExtra
end

-- Does another branch still share the road with `target` at `sT`? Its cars
-- are not in the target's own list, so nobody merges in from the side there.
local function stillSplitting(info: any, laneId: number, target: number, sT: number): boolean
	for index, other in info.siblings[target] do
		if other ~= laneId and sT < info.siblingPrefix[target][index] then
			return true
		end
	end
	return false
end

local function bias(M: any, i: number, laneId: number, side: number): number
	local info = M.info
	local p = M.P[M.pers[i]]
	local b = 0
	local hw = info.highwayStyle[laneId]
	if hw and not M.fleeing[i] then
		b += p.keepRight * side
		if M.wantsExit[i] then
			local ahead = info.divergeAhead[laneId] - M.s[i]
			if ahead < MODEL.ExitPlanDistance then
				b += 6 * side
			end
		end
	end
	if M.emergencyMode[i] == 1 then
		b += 8 * side
	end
	if M.pullState[i] == 1 then
		b += 10 * side
	end
	if info.mergeLane[laneId] then
		local remaining = M.len[laneId] - M.s[i]
		b += -side * (6 + 12 * (1 - math.clamp(remaining / M.len[laneId], 0, 1)))
	end
	return b
end

-- May car i leave its lane at all right now?
local function mayChange(M: any, i: number): boolean
	local laneId = M.laneId[i]
	if M.lanes[laneId].connector or M.fromLane[i] ~= 0 or M.crashed[i] or M.pullState[i] == 2 then
		return false
	end
	if M.reserved[i] ~= 0 or M.emergencyMode[i] == 2 then
		return false
	end
	if math.abs(M.lateral[i]) > MODEL.LaneChangeOffset then
		return false -- on the shoulder: back into its own lane first
	end
	return M.len[laneId] - M.s[i] >= MODEL.LaneChangeMinRemaining or M.info.mergeLane[laneId]
end

-- The lane on one side of car i, if a change into it is allowed and safe:
-- lane id (0 = no), its s there, both gaps, the acceleration the car would
-- have there and what the new follower loses.
local function openSide(M: any, i: number, side: number): (number, number, number, number, number, number)
	local laneId = M.laneId[i]
	local lanes = M.lanes
	local lane = lanes[laneId]
	local info = M.info
	local s = M.s[i]
	local length = M.length[i]
	local speed = M.speed[i]

	local target: number? = if side < 0 then lane.left else lane.right
	if target == nil then
		return 0, 0, 0, 0, 0, 0
	end
	local targetLane = lanes[target]
	if targetLane.connector or info.mergeLane[target] then
		return 0, 0, 0, 0, 0, 0
	end
	if info.exitLane[target] and not M.wantsExit[i] then
		return 0, 0, 0, 0, 0, 0
	end
	if info.mergeLane[laneId] and side > 0 then
		return 0, 0, 0, 0, 0, 0
	end
	-- nobody swerves back out of an exit lane (`wantsExit` may already be
	-- about the next exit by then)
	if info.exitLane[laneId] and side < 0 and not M.fleeing[i] then
		return 0, 0, 0, 0, 0, 0
	end
	local sT = M.graph:mapToNeighbour(laneId, s, target)
	local targetLength = M.len[target]
	if sT < 8 or targetLength - sT < MODEL.LaneChangeMinRemaining * 0.6 then
		return 0, 0, 0, 0, 0, 0
	end
	if stillSplitting(info, laneId, target, sT) then
		return 0, 0, 0, 0, 0, 0
	end

	local leader, follower, followerExtra = neighbours(M, target, sT, i)
	local eS, eLen, eSpeed, eRef = M.eS, M.eLen, M.eSpeed, M.eRef
	local gapLeader, vLeader = math.huge, 0
	if leader ~= 0 then
		gapLeader = eS[leader] - sT - (length + eLen[leader]) * 0.5
		vLeader = eSpeed[leader]
	else
		-- the first car beyond the end of the target lane
		local beyond = M.buckets[targetLane.next[1]]
		if beyond and #beyond > 0 then
			local e = beyond[1]
			gapLeader = targetLength - sT + eS[e] - (length + eLen[e]) * 0.5
			vLeader = eSpeed[e]
		end
	end
	local minGap = M.P[M.pers[i]].minGap
	if M.fleeing[i] then
		minGap = FLEE.MinGap
	end
	if gapLeader < minGap + MODEL.LaneChangeMargin then
		return 0, 0, 0, 0, 0, 0
	end
	local newAcc = TrafficLeaders.accelFor(M, i, gapLeader, vLeader, M.v0Now[i])
	local ownLimit = if M.fleeing[i] then FLEE.Decel * 0.8 else MODEL.SafeDecel
	if newAcc < -ownLimit then
		return 0, 0, 0, 0, 0, 0
	end

	local followerLoss = 0
	local gapFollower = math.huge
	if follower ~= 0 then
		gapFollower = sT + followerExtra - eS[follower] - (length + eLen[follower]) * 0.5
		local ref = eRef[follower]
		if ref > 0 then
			local fGap = M.P[M.pers[ref]].minGap
			if gapFollower < fGap + MODEL.LaneChangeMargin then
				return 0, 0, 0, 0, 0, 0
			end
			local fAcc = TrafficLeaders.accelFor(M, ref, gapFollower, speed, M.v0Now[ref])
			-- a fleeing driver cuts in and makes others brake hard (never beyond the physical limit)
			local imposeLimit = if M.fleeing[i] then MODEL.MaxDecel * 0.7 else MODEL.SafeDecel
			if fAcc < -imposeLimit then
				return 0, 0, 0, 0, 0, 0
			end
			followerLoss = math.max(0, M.acc[ref] - fAcc)
		else
			-- a player vehicle: keep a generous gap, more when it is faster
			local closing = math.max(0, eSpeed[follower] - speed)
			if gapFollower < OBSTACLE_MIN_GAP + closing * 1.5 then
				return 0, 0, 0, 0, 0, 0
			end
		end
	end
	return target, sT, gapLeader, gapFollower, newAcc, followerLoss
end

-- Changes to `side` now if that is safe, over `changeTime` seconds.
function TrafficLaneChange.force(M: any, i: number, side: number, changeTime: number): boolean
	if not mayChange(M, i) then
		return false
	end
	local target, sT = openSide(M, i, side)
	if target == 0 then
		return false
	end
	TrafficLaneChange.execute(M, i, target, side, sT, changeTime)
	return true
end

-- Seconds a suspect can stay flat out in `lane` from
-- `s` on before it has to brake for somebody (FLEE.Clear = nobody in reach).
local function runway(M: any, lane: number, s: number, i: number): number
	-- the speed it could be doing: stuck behind a car it does as little as that car
	local v = math.clamp(M.v0Now[i], M.speed[i], M.speed[i] + FLEE.Eagerness)
	local eRef, eS, eLat, eLen, eSpeed = M.eRef, M.eS, M.eLat, M.eLen, M.eSpeed
	local ahead, from = 0, s
	for _ = 1, 6 do
		local bucket = M.buckets[lane]
		if bucket then
			for _, e in bucket do
				if
					eS[e] > from
					and eRef[e] ~= i
					and (math.abs(eLat[e]) < LAT_CLEAR or TrafficLeaders.arriving(M, e))
				then
					local closing = v - eSpeed[e]
					if closing > 8 then
						local gap = ahead + eS[e] - from - (M.length[i] + eLen[e]) * 0.5
						local braking = closing * closing / (2 * FLEE.Decel)
						return math.clamp((gap - braking) / closing, 0, FLEE.Clear)
					end
				end
			end
		end
		ahead += M.len[lane] - from
		from = -1
		if ahead > FLEE.Horizon then
			break
		end
		local onward = M.lanes[lane].next[1]
		if not onward then
			break
		end
		lane = onward
	end
	return FLEE.Clear
end

-- A suspect threads through traffic: it looks a long way up every lane of its
-- carriageway and starts across early enough to reach the emptiest one.
local function evade(M: any, i: number): boolean
	local laneId, s = M.laneId[i], M.s[i]
	local override = M.override[i]
	local changeTime = (override and override.changeTime) or FLEE.ChangeTime
	local own = runway(M, laneId, s, i)
	if own >= FLEE.Content and not M.info.mergeLane[laneId] then
		return false
	end
	local bestGain, bestSide = FLEE.Worthwhile, 0
	for side = -1, 1, 2 do
		local lane, at, spent = laneId, s, 0
		for _ = 1, 3 do
			local target: number? = if side < 0 then M.lanes[lane].left else M.lanes[lane].right
			if not target or M.info.mergeLane[target] or M.info.exitLane[target] or M.lanes[target].connector then
				break
			end
			at = M.graph:mapToNeighbour(lane, at, target)
			lane = target
			spent += changeTime
			local room = runway(M, lane, at, i)
			if room - spent - own > bestGain then
				bestGain, bestSide = room - spent - own, side
			end
			if room < spent then
				break -- somebody is in the way before the car could get further over
			end
		end
	end
	if bestSide == 0 and own < FLEE.Blocked and M.info.highwayStyle[laneId] then
		bestSide = 1 -- a wall of cars: the shoulder is the way through
	end
	return bestSide ~= 0 and TrafficLaneChange.force(M, i, bestSide, changeTime)
end

-- Evaluates (and executes) a lane change for car i. Returns true when the
-- car changed lanes.
function TrafficLaneChange.evaluate(M: any, i: number): boolean
	if not mayChange(M, i) then
		return false
	end
	if M.fleeing[i] and not M.wantsExit[i] then
		return M.lcCooldown[i] <= 0 and evade(M, i)
	end
	if M.fleeNear[i] > 0 or (M.lcCooldown[i] > 0 and M.pullState[i] == 0) then
		return false
	end
	local laneId = M.laneId[i]
	local p = M.P[M.pers[i]]
	local override = M.override[i]
	local threshold = p.changeThreshold
	local politeness = p.politeness
	if M.fleeing[i] then
		threshold, politeness = FLEE.ChangeThreshold, 0
	elseif override and override.aggression then
		threshold *= 1 - 0.8 * math.clamp(override.aggression, 0, 1)
	end
	if M.pullState[i] == 1 or M.emergencyMode[i] == 1 then
		threshold = math.min(threshold, 0.2)
	end

	local currentAcc = M.acc[i]
	local bestGain, bestLane, bestSide, bestS = threshold, 0, 0, 0
	local bestGapLeader, bestGapFollower = math.huge, math.huge
	for side = -1, 1, 2 do
		local target, sT, gapLeader, gapFollower, newAcc, followerLoss = openSide(M, i, side)
		if target ~= 0 then
			local gain = newAcc - currentAcc + bias(M, i, laneId, side) - politeness * followerLoss
			if gain > bestGain then
				bestGain, bestLane, bestSide, bestS = gain, target, side, sT
				bestGapLeader, bestGapFollower = gapLeader, gapFollower
			end
		end
	end

	if bestLane == 0 then
		return false
	end
	local stats = M.stats
	stats.minChangeGapLeader = math.min(stats.minChangeGapLeader, bestGapLeader)
	stats.minChangeGapFollower = math.min(stats.minChangeGapFollower, bestGapFollower)
	TrafficLaneChange.execute(M, i, bestLane, bestSide, bestS)
	return true
end

-- Could car i change to `side` this moment? (Reads the current buckets.)
function TrafficLaneChange.isOpen(M: any, i: number, side: number): boolean
	return mayChange(M, i) and (openSide(M, i, side)) ~= 0
end

-- Moves car i into `target` (side -1 left, +1 right) keeping its world
-- position: the lateral offset then decays to zero over the change time.
function TrafficLaneChange.execute(M: any, i: number, target: number, side: number, sT: number, time: number?)
	local from, s = M.laneId[i], M.s[i]
	local width = (M.lanes[from].width + M.lanes[target].width) * 0.5
	local p = M.P[M.pers[i]]
	local changeTime = time or (if M.fleeing[i] then FLEE.ChangeTime else p.changeTime)
	local cooldown = if M.fleeing[i] then FLEE.ChangeCooldown else p.changeCooldown

	-- the old entry stays in the old lane as the ghost; add a new entry
	local oldEntry = M.myEntry[i]
	M.ghostEntry[i] = oldEntry
	M.fromLane[i] = from
	M.lcSide[i] = side
	M.laneId[i] = target
	M.s[i] = sT
	M.lateral[i] -= TrafficLanes.sideGap(M.graph, from, s, target, sT)
	M.lcRate[i] = width / changeTime
	M.lcCooldown[i] = cooldown
	M.indicatorTimer[i] = 1.0
	M.plan1[i], M.plan2[i], M.plan3[i] = 0, 0, 0
	M.committed[i] = 0
	M.stopServed[i] = 0
	M.stats.laneChanges += 1

	local entry = M.addEntry(i, target, sT, M.lateral[i], M.speed[i], M.length[i])
	M.myEntry[i] = entry
	M.insertSorted(target, entry)
end

return TrafficLaneChange
