--!strict
--[[
	TrafficLeaders — longitudinal decision for one agent of TrafficModel
	(Intelligent Driver Model over every relevant "leader").

	Leaders considered, each giving an IDM acceleration (the minimum wins)
	and, when `hard`, a distance the car may not exceed this step:
	  * the next car (or player obstacle) ahead in the same lane, laterally
	    overlapping; also in the old lane while a lane change is under way;
	    a car still moving into this lane counts from the moment it starts
	    (soft), so nobody closes on it while it crosses the line;
	  * along the planned path (up to three lanes, LookaheadTime seconds):
	    the first car of each lane, cars that just took a sibling branch of a
	    diverge, cars closer to a merge on the other branch (ranked by priority),
	    stop lines (red / committed-yellow signals, unserved stop signs,
	    connector reservations refused), and slower lanes ahead (curve and
	    ramp speeds, soft).
	Crossing conflicts at intersections use reservations: a car may only enter
	a connector when no conflicting connector is occupied or reserved and the
	exit has room ("don't block the box").
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local TrafficRouting = require(script.Parent.TrafficRouting)

local MODEL = TrafficConfig.Model
local FLEE = TrafficConfig.Flee
local RUN_HEADWAY = TrafficConfig.Maneuver.RunHeadway
local HARD = MODEL.HardGap
local LAT_CLEAR = TrafficConfig.LateralClear

local TrafficLeaders = {}

-- Registers for the car being evaluated (single-threaded; avoids closures).
local cv, cT, cS0, cA, cB, cSqrtAB, cFree = 0, 0, 0, 0, 0, 1, 0
local accMin, maxAdv = 0, math.huge
local selfIndex = 0
local M: any = nil
local cLate = false -- a suspect: stays on the throttle until it has to brake

-- Extra distance wanted behind a leader that is `dv` slower. Ordinary
-- drivers ease off early (IDM); a suspect needs its braking distance.
local function approach(v: number, dv: number): number
	if cLate then
		return v * cT + (if dv > 0 then dv * dv / (2 * cB) else 0)
	end
	return v * cT + v * dv / (2 * cSqrtAB)
end

local function consider(gap: number, vLeader: number, hard: boolean, hardGap: number?)
	local dynamic = approach(cv, cv - vLeader)
	local sStar = cS0 + (if dynamic > 0 then dynamic else 0)
	local g = if gap > 0.1 then gap else 0.1
	local r = sStar / g
	local acc = cFree - cA * r * r
	if acc < accMin then
		accMin = acc
	end
	if hard then
		local limit = (hardGap or gap) - HARD
		if limit < maxAdv then
			maxAdv = limit
		end
	end
end

-- IDM parameters of car i into the registers.
function TrafficLeaders.loadParams(model: any, i: number)
	local p = model.P[model.pers[i]]
	cT, cS0, cA, cB = p.headway, p.minGap, p.accel, p.decel
	local override = model.override[i]
	cLate = model.fleeing[i]
	if model.fleeing[i] then
		cT, cS0, cA, cB = FLEE.Headway, FLEE.MinGap, (override and override.accel) or FLEE.Accel, FLEE.Decel
		local move = model.maneuver[i]
		if move and move.kind == "run" then
			cT, cA = RUN_HEADWAY, math.max(cA, move.power)
		end
	elseif override and override.aggression then
		local x = math.clamp(override.aggression, 0, 1)
		cT = cT + (0.6 - cT) * x
		cS0 = cS0 + (3 - cS0) * x
		cA = cA + (12 - cA) * x
		cB = cB + (13 - cB) * x
	end
	cSqrtAB = math.sqrt(cA * cB)
end

-- Desired speed (studs/s) of car i on lane `laneId`, before situational
-- modifiers (emergency, pull-over, ...).
function TrafficLeaders.laneDesired(model: any, i: number, laneId: number): number
	local lane = model.lanes[laneId]
	local limit = lane.speedLimit
	local override = model.override[i]
	local v
	if model.fleeing[i] then
		if override and override.maxSpeed then
			v = override.maxSpeed
		else
			v = limit * FLEE.SpeedFactor
		end
		if lane.connector and (lane.turn == "left" or lane.turn == "right") then
			v = math.min(v, limit * FLEE.TurnFactor)
		elseif lane.class ~= "Highway" then
			v = math.min(v, limit * FLEE.SpeedFactor * 1.4)
		end
		-- no suspect corners harder than the police car behind it could
		v = math.min(v, math.sqrt(FLEE.CornerGrip * model.info.bend[laneId]))
	else
		local factor = (override and override.speedFactor) or model.v0Scale[i]
		v = limit * factor + model.v0Offset[i]
		if override and override.maxSpeed then
			v = math.min(v, override.maxSpeed)
		end
	end
	return math.max(v, 0) * model.speedScale[i]
end

-- IDM acceleration of car `slot` behind a leader at `gap` moving at
-- `vLeader` (used by the lane-change safety check). Restores nothing.
function TrafficLeaders.accelFor(model: any, slot: number, gap: number, vLeader: number, v0: number): number
	TrafficLeaders.loadParams(model, slot)
	local v = model.speed[slot]
	local free = if v0 > 0.5 then cA * (1 - (v / v0) ^ 4) else -cB
	if free < -1.5 * cB then
		free = -1.5 * cB
	end
	if gap == math.huge then
		return free
	end
	local dynamic = approach(v, v - vLeader)
	local sStar = cS0 + (if dynamic > 0 then dynamic else 0)
	local g = if gap > 0.1 then gap else 0.1
	return free - cA * (sStar / g) ^ 2
end

local function canReserve(i: number, connector: number): boolean
	local buckets = M.buckets
	local resCount = M.resCount
	for _, other in M.info.conflicts[connector] do
		if resCount[other] > 0 then
			return false
		end
		local b = buckets[other]
		if b and #b > 0 then
			return false
		end
	end
	local lane = M.lanes[connector]
	local exitId = lane.next[1]
	if exitId then
		local b = buckets[exitId]
		if b and #b > 0 then
			local e = b[1]
			if M.eS[e] - M.eLen[e] * 0.5 < M.length[i] + 4 and M.eSpeed[e] < 3 then
				return false
			end
		end
	end
	return true
end

-- Must car i stop at the end of lane `laneE` (whose successor on its path
-- is `nextLane`)? `dist` is from the car centre to the lane end.
local function mustStop(
	i: number,
	laneE: number,
	nextLane: number,
	dist: number,
	isCurrent: boolean,
	behind: boolean
): boolean
	local lanes = M.lanes
	local lane = lanes[laneE]
	local nextIsConnector = lanes[nextLane].connector
	local control = lane.control
	if control == nil and not nextIsConnector then
		return false
	end
	local override = M.override[i]
	local ignoreControls = M.fleeing[i] or (override and override.runSignals == true)
	local gapLine = dist - M.length[i] * 0.5 - MODEL.StopLineSetback
	local brakingDistance = cv * cv / (2 * cB)
	-- at a yellow, drivers brake harder than comfortable before running it
	local firmStop = cv * cv / (2 * cB * MODEL.YellowDecelFactor)
	local holds = M.reserved[i] == nextLane

	local function stopHere(): boolean
		-- stopping after all: free the intersection for the cross traffic
		if holds then
			M.releaseReservation(i)
		end
		return true
	end

	if not ignoreControls then
		if control == "signal" then
			local committed = M.committed[i] == laneE
			local state = M.graph:laneSignal(laneE, M.now)
			if state == "red" then
				-- even a committed driver stops if it still can (it slowed in a queue)
				if not committed or gapLine > firmStop + 2 then
					return stopHere()
				end
			elseif state == "yellow" then
				if not committed then
					if gapLine > firmStop + 2 then
						return stopHere()
					end
					M.committed[i] = laneE
				end
			end
		elseif control == "stop" and not holds then
			if M.stopServed[i] ~= laneE then
				if isCurrent and gapLine < 4 and cv < 0.6 then
					M.stopTimer[i] += M.dt
					if M.stopTimer[i] >= MODEL.StopServeTime then
						M.stopServed[i] = laneE
						M.stats.stopsServed += 1
					end
				end
				if M.stopServed[i] ~= laneE then
					return true
				end
			end
		end
	end

	if holds or behind then
		-- a car ahead in the lane goes first; only the first car reserves
		return false
	end
	if nextIsConnector then
		local horizon = brakingDistance + 20
		if gapLine > horizon then
			return false
		end
		if canReserve(i, nextLane) then
			if M.reserved[i] ~= 0 then
				M.releaseReservation(i)
			end
			M.reserved[i] = nextLane
			M.resCount[nextLane] += 1
			if control ~= "signal" then
				M.committed[i] = laneE
			end
			return false
		end
		return true
	end
	return false
end

-- Is entry `e` a car on its way into the lane of that entry (mid lane change)?
function TrafficLeaders.arriving(model: any, e: number): boolean
	local ref = model.eRef[e]
	return ref > 0 and model.fromLane[ref] ~= 0 and model.myEntry[ref] == e
end

-- The hard limit behind entry `e`. A police car that pushes in right next to
-- a suspect slows it to that car's speed; it does not freeze it on the spot.
local function hardGapTo(e: number, gap: number): number
	if M.eRef[e] < 0 and M.fleeing[selfIndex] then
		return math.max(gap, HARD + M.eSpeed[e] * M.dt)
	end
	return gap
end

-- First laterally overlapping entry ahead of `entry` in `lane`.
-- (`soft`: only brake for it, the car is not in its way yet.)
local function scanLane(lane: number, entry: number, myLat: number, soft: boolean?): boolean
	local bucket = M.buckets[lane]
	if not bucket then
		return false
	end
	local eRef, eS, eLat, eLen, eSpeed = M.eRef, M.eS, M.eLat, M.eLen, M.eSpeed
	local myS = eS[entry]
	local len = M.length[selfIndex]
	local yields = not M.fleeing[selfIndex]
	for k = M.posInBucket[entry] + 1, #bucket do
		local e = bucket[k]
		if eRef[e] == selfIndex then
			continue
		end
		if math.abs(eLat[e] - myLat) >= LAT_CLEAR then
			if yields and TrafficLeaders.arriving(M, e) then
				yields = false
				consider(eS[e] - myS - (len + eLen[e]) * 0.5, eSpeed[e], false)
			end
		else
			local gap = eS[e] - myS - (len + eLen[e]) * 0.5
			consider(gap, eSpeed[e], not soft, hardGapTo(e, gap))
			local ref = eRef[e]
			if ref > 0 and eSpeed[e] < 1 and eLat[e] >= 3.5 and gap < 40 then
				M.kerbBlocked[selfIndex] = true
			end
			return true
		end
	end
	return false
end

local function firstInLane(lane: number, dist: number, myLat: number, soft: boolean?): boolean
	local bucket = M.buckets[lane]
	if not bucket then
		return false
	end
	local eRef, eS, eLat, eLen, eSpeed = M.eRef, M.eS, M.eLat, M.eLen, M.eSpeed
	local len = M.length[selfIndex]
	for k = 1, #bucket do
		local e = bucket[k]
		if eRef[e] ~= selfIndex and math.abs(eLat[e] - myLat) < LAT_CLEAR then
			local gap = dist + eS[e] - (len + eLen[e]) * 0.5
			consider(gap, eSpeed[e], not soft, hardGapTo(e, gap))
			return true
		end
	end
	return false
end

-- Cars on the other branches of a diverge while those still share the road.
-- `dist`: distance to the start of `nextLane` (negative when already on it).
local function siblings(nextLane: number, dist: number)
	local info = M.info
	local list = info.siblings[nextLane]
	if #list == 0 then
		return
	end
	local prefix = info.siblingPrefix[nextLane]
	local eRef, eS, eLen, eSpeed = M.eRef, M.eS, M.eLen, M.eSpeed
	local len = M.length[selfIndex]
	for index, other in list do
		local bucket = M.buckets[other]
		if bucket then
			local shared = prefix[index]
			for k = 1, #bucket do
				local e = bucket[k]
				if eS[e] - eLen[e] * 0.5 > shared + len * 0.5 + 2 then
					break
				end
				if eRef[e] ~= selfIndex and dist + eS[e] > 0 then
					consider(dist + eS[e] - (len + eLen[e]) * 0.5, eSpeed[e], true)
					break
				end
			end
		end
	end
end

local function merges(prev: number, nextLane: number, dist: number)
	local info = M.info
	local others = info.mergeOthers[nextLane]
	if #others == 0 then
		return
	end
	local eRef, eS, eLen, eSpeed = M.eRef, M.eS, M.eLen, M.eSpeed
	local laneLength = M.len
	local rank = info.rank
	local myRank = rank[prev]
	local len = M.length[selfIndex]
	local myTail = info.mergeTail[prev] or 0
	local margin = MODEL.MergePriorityMargin
	for _, other in others do
		if other ~= prev then
			local bucket = M.buckets[other]
			if bucket then
				local tail = info.mergeTail[other] or 0
				local otherRank = rank[other]
				local otherLength = laneLength[other]
				for k = #bucket, 1, -1 do
					local e = bucket[k]
					local dOther = otherLength - eS[e]
					if dOther > tail + MODEL.MergeHorizon then
						break
					end
					local ref = eRef[e]
					if ref ~= selfIndex then
						local leads
						if otherRank == myRank then
							leads = dOther < dist or (dOther == dist and ref < selfIndex)
						elseif myRank > otherRank then
							leads = dOther < dist + margin
						else
							leads = dOther < dist - margin
						end
						if leads then
							local gap = dist - dOther - (len + eLen[e]) * 0.5
							-- may roll on until its front reaches the converging tail
							local untilTail = dist - myTail - len * 0.5
							consider(gap, eSpeed[e], true, math.max(gap, untilTail))
						end
					end
				end
			end
		end
	end
end

-- Computes the acceleration and the hard advance limit of car i for this
-- step. `freeV0` is the situational desired speed on the current lane.
function TrafficLeaders.compute(model: any, i: number, freeV0: number): (number, number)
	M = model
	selfIndex = i
	TrafficLeaders.loadParams(model, i)
	cv = model.speed[i]
	if freeV0 > 0.5 then
		cFree = cA * (1 - (cv / freeV0) ^ 4)
		if cFree < -1.5 * cB then
			cFree = -1.5 * cB
		end
	else
		local firm = if model.pullState[i] ~= 0 then MODEL.PullOverDecel else 1
		cFree = -cB * firm * math.clamp(cv / 3, 0.3, 1)
	end
	accMin = cFree
	maxAdv = math.huge
	model.kerbBlocked[i] = false

	local laneId = model.laneId[i]
	local lat = model.lateral[i]
	local found = scanLane(laneId, model.myEntry[i], lat)
	-- steering back from the shoulder: the cars in the lane count already
	local back = model.headingBack[i]
	if back and scanLane(laneId, model.myEntry[i], 0, true) then
		back = false
	end
	local from = model.fromLane[i]
	local ghost = model.ghostEntry[i]
	if from ~= 0 and ghost ~= 0 then
		scanLane(from, ghost, model.eLat[ghost])
	end

	siblings(laneId, -model.s[i])

	local laneLength = model.len
	local dist = laneLength[laneId] - model.s[i]
	local look = math.clamp(MODEL.LookaheadMin + cv * MODEL.LookaheadTime, MODEL.LookaheadMin, MODEL.LookaheadMax)
	TrafficRouting.fill(model, i)
	local prev = laneId
	for k = 1, 3 do
		local nextLane = if k == 1 then model.plan1[i] elseif k == 2 then model.plan2[i] else model.plan3[i]
		if mustStop(i, prev, nextLane, dist, k == 1, found) then
			-- IDM stops s0 short of a leader: place the virtual one s0 past the line
			local toLine = dist - model.length[i] * 0.5 - MODEL.StopLineSetback
			consider(toLine + cS0, 0, true, toLine + HARD)
			break
		end
		local v0Next = TrafficLeaders.laneDesired(model, i, nextLane)
		if v0Next < cv - 0.5 then
			consider(dist + 5, v0Next, false)
		end
		siblings(nextLane, dist)
		merges(prev, nextLane, dist)
		if not found then
			found = firstInLane(nextLane, dist, lat)
		end
		if back and k == 1 then
			firstInLane(nextLane, dist, 0, true)
		end
		dist += laneLength[nextLane]
		prev = nextLane
		if dist > look then
			break
		end
	end

	local acc = accMin
	local hardest = if model.fleeing[i] then FLEE.MaxDecel else MODEL.MaxDecel
	if acc < -hardest then
		acc = -hardest
	end
	if acc > cA then
		acc = cA
	end
	return acc, maxAdv
end

return TrafficLeaders
