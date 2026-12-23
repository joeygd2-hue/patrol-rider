--!strict
--[[
	TrafficStep — one fixed step of TrafficModel (see that module's header):
	awareness → buckets → lane changes → longitudinal + movement → lateral,
	flags and positions. Operates on the model's flat arrays.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local TrafficLaneChange = require(script.Parent.TrafficLaneChange)
local TrafficLeaders = require(script.Parent.TrafficLeaders)
local TrafficManeuver = require(script.Parent.TrafficManeuver)
local TrafficRouting = require(script.Parent.TrafficRouting)

local MODEL = TrafficConfig.Model
local EMERGENCY = TrafficConfig.Emergency
local FLEE = TrafficConfig.Flee

local TrafficStep = {}

local fleeX: { number } = {}
local fleeZ: { number } = {}
local fleeSlot: { number } = {}
local fleeReach: { number } = {} -- studs ahead of the suspect where traffic holds its lane

-- A car that wants to pull over from an inner lane: drivers on its right who
-- are beside or behind it drop back until it is across. Without this a police
-- car behind the group slows everybody to one speed and nobody ever gets in.
local function letItOver(M: any, i: number)
	if M.lanes[M.laneId[i]].right == nil then
		return
	end
	local px, py, pz, dx, dz = M.posX[i], M.posY[i], M.posZ[i], M.dirX[i], M.dirZ[i]
	for _, k in M.slots do
		if k ~= i and M.pullState[k] == 0 and not M.fleeing[k] then
			local ox, oz = M.posX[k] - px, M.posZ[k] - pz
			local along = ox * dx + oz * dz
			local side = oz * dx - ox * dz
			if
				along > -EMERGENCY.GiveWayBehind
				and along < EMERGENCY.GiveWayAhead
				and side > 4
				and side < EMERGENCY.GiveWaySide
				and math.abs(M.posY[k] - py) < 12
			then
				M.giveWay[k] = 0.8
			end
		end
	end
end

local function awareness(M: any, dt: number)
	local slots = M.slots
	for k = 1, #slots do
		local i = slots[k]
		if M.giveWay[i] > 0 then
			M.giveWay[i] = math.max(0, M.giveWay[i] - dt)
		end
	end
	for k = 1, #slots do
		if M.pullState[slots[k]] == 1 then
			letItOver(M, slots[k])
		end
	end
	local fleeCount = 0
	for k = 1, #slots do
		local i = slots[k]
		if M.fleeing[i] then
			fleeCount += 1
			fleeX[fleeCount], fleeZ[fleeCount], fleeSlot[fleeCount] = M.posX[i], M.posZ[i], i
			fleeReach[fleeCount] = EMERGENCY.FleeAwareness + M.speed[i] * EMERGENCY.FleeHoldTime
		end
	end
	local aware2 = EMERGENCY.FleeAwareness * EMERGENCY.FleeAwareness
	local obstacleCount = M.obstacleCount
	local obStage, obX, obY, obZ, obDX, obDZ = M.obStage, M.obX, M.obY, M.obZ, M.obDX, M.obDZ
	local highwayStyle = M.info.highwayStyle
	for k = 1, #slots do
		local i = slots[k]
		local px, pz = M.posX[i], M.posZ[i]
		-- fleeing suspects nearby
		if fleeCount > 0 and not M.fleeing[i] and not M.override[i] then
			for f = 1, fleeCount do
				if fleeSlot[f] ~= i then
					local dx, dz = fleeX[f] - px, fleeZ[f] - pz
					local d2 = dx * dx + dz * dz
					if d2 < aware2 then
						M.fleeNear[i] = 1.0
					elseif d2 < fleeReach[f] * fleeReach[f] then
						local slot = fleeSlot[f]
						if dx * M.dirX[slot] + dz * M.dirZ[slot] < 0 then
							M.lcCooldown[i] = math.max(M.lcCooldown[i], 0.5) -- it comes up from behind: stay put
						end
					end
				end
			end
		end
		if M.fleeNear[i] > 0 then
			M.fleeNear[i] = math.max(0, M.fleeNear[i] - dt)
		end
		-- emergency vehicles approaching from behind
		local active = false
		-- cars steered by an incident (override) ignore unrelated emergency vehicles
		if
			obstacleCount > 0
			and not M.fleeing[i]
			and not M.crashed[i]
			and M.pullState[i] == 0
			and not M.override[i]
		then
			for o = 1, obstacleCount do
				if obStage[o] >= EMERGENCY.MinStage then
					local rx, rz = px - obX[o], pz - obZ[o]
					local along = rx * obDX[o] + rz * obDZ[o]
					if along > 0 and along < EMERGENCY.RangeBehind then
						local side = math.abs(rx * -obDZ[o] + rz * obDX[o])
						local heading = M.dirX[i] * obDX[o] + M.dirZ[i] * obDZ[o]
						if
							side < EMERGENCY.CorridorHalfWidth
							and heading > 0.6
							and math.abs(M.posY[i] - obY[o]) < 12
						then
							active = true
						end
					end
				end
			end
		end
		if active then
			M.emergencyMode[i] = if highwayStyle[M.laneId[i]] then 1 else 2
			M.emergencyTimer[i] = EMERGENCY.ResumeDelay
		elseif M.emergencyMode[i] ~= 0 then
			M.emergencyTimer[i] -= dt
			if M.emergencyTimer[i] <= 0 then
				M.emergencyMode[i] = 0
			end
		end
		M.lcCooldown[i] = math.max(0, M.lcCooldown[i] - dt)
		M.indicatorTimer[i] = math.max(0, M.indicatorTimer[i] - dt)
		M.releaseTimer[i] = math.max(0, M.releaseTimer[i] - dt)
	end
end

-- May car i use the right shoulder here (edge lane that stays the edge)?
local function shoulderOk(M: any, i: number): boolean
	local laneId = M.laneId[i]
	local lane = M.lanes[laneId]
	if lane.right ~= nil or lane.connector or not M.info.highwayStyle[laneId] then
		return false
	end
	-- a fast car has to start back into its lane earlier
	local notice = if M.fleeing[i] then math.max(150, M.speed[i] * FLEE.ShoulderNotice) else 150
	if M.len[laneId] - M.s[i] > notice then
		return true
	end
	local nextLane = M.plan1[i]
	if nextLane == 0 then
		return false
	end
	local nextObj = M.lanes[nextLane]
	return nextObj.right == nil and not nextObj.connector and M.info.highwayStyle[nextLane]
end
TrafficStep.shoulderOk = shoulderOk

-- Situational desired speed of car i on its current lane.
local function situationalV0(M: any, i: number, dt: number): number
	local laneId = M.laneId[i]
	local lane = M.lanes[laneId]
	local v0 = TrafficLeaders.laneDesired(M, i, laneId)
	local p = M.P[M.pers[i]]
	if p.speedWander > 0 and not M.fleeing[i] then
		M.wanderPhase[i] += dt * 0.35
		v0 *= 1 + p.speedWander * math.sin(M.wanderPhase[i])
	end
	if M.fleeNear[i] > 0 then
		v0 *= EMERGENCY.FleeSpeedFactor
	end
	if M.giveWay[i] > 0 then
		v0 *= EMERGENCY.GiveWayFactor
	end
	local edge = lane.right == nil and not lane.connector
	local mode = M.emergencyMode[i]
	if mode == 1 then
		v0 *= EMERGENCY.HighwaySpeedFactor
	elseif mode == 2 then
		if not edge or math.abs(M.lateral[i] - MODEL.KerbOffset) < 1.5 then
			v0 = 0
		else
			v0 = math.min(v0, lane.speedLimit * 0.5)
		end
	end
	if M.pullState[i] >= 1 then
		if edge then
			local hw = M.info.highwayStyle[laneId]
			local offset = if hw then M.info.shoulder[laneId] else MODEL.KerbOffset
			if hw and not shoulderOk(M, i) then
				offset = math.huge -- not here: keep rolling
			end
			if math.abs(M.lateral[i] - offset) < 2 then
				v0 = 0
			else
				v0 = math.min(v0, lane.speedLimit * 0.55)
			end
		else
			local blocked = M.fromLane[i] == 0 and M.lcCooldown[i] <= 0
			local share = if blocked then EMERGENCY.BlockedFactor else EMERGENCY.CrossFactor
			v0 = math.min(v0, lane.speedLimit * share)
		end
	end
	if M.crashed[i] then
		v0 = 0
	end
	return v0
end

-- Leaving the shoulder: is the lane clear around car i (cars already in it,
-- which cannot see a car this far out)?
local function laneClearForMerge(M: any, i: number): boolean
	local entry = M.myEntry[i]
	if entry == 0 then
		return true
	end
	local laneId = M.laneId[i]
	local len = M.length[i]
	local speed = M.speed[i]
	local origin = -M.eS[entry] -- from the car to the start of `laneId`
	-- this section and the next one
	for _ = 1, 2 do
		local bucket = M.buckets[laneId]
		if bucket then
			for _, e in bucket do
				if M.eRef[e] ~= i and math.abs(M.eLat[e]) < 4 then
					local ds = origin + M.eS[e]
					local behind = len + 20 + M.eSpeed[e] * 1.2
					-- room to slow down behind a car in front that is slower
					local closing = math.max(0, speed - M.eSpeed[e])
					local ahead = len + 10 + closing * 0.4 + closing * closing / (2 * FLEE.Decel)
					if ds > -behind and ds < ahead then
						return false
					end
				end
			end
		end
		origin += M.len[laneId]
		laneId = M.plan1[i]
		if laneId == 0 then
			break
		end
	end
	return true
end

-- Is there a car in the lane (not on the shoulder) within `distance` ahead?
local function laneBusyAhead(M: any, i: number, distance: number): boolean
	local bucket = M.buckets[M.laneId[i]]
	local entry = M.myEntry[i]
	if not bucket or entry == 0 then
		return false
	end
	local myS = M.eS[entry]
	for k = M.posInBucket[entry] + 1, #bucket do
		local e = bucket[k]
		local ds = M.eS[e] - myS
		if ds > distance then
			return false
		end
		if M.eRef[e] ~= i and math.abs(M.eLat[e]) < 5 then
			return true
		end
	end
	return false
end

-- May a suspect run along the shoulder? Not when somebody stands on it.
local function shoulderFree(M: any, i: number): boolean
	local entry = M.myEntry[i]
	if entry == 0 then
		return false
	end
	local speed = M.speed[i]
	local reach = 60 + speed * 1.2 + speed * speed / (2 * FLEE.Decel)
	local laneId = M.laneId[i]
	local origin = -M.eS[entry]
	for step = 1, 3 do
		local bucket = M.buckets[laneId]
		if bucket then
			for _, e in bucket do
				local ds = origin + M.eS[e]
				if M.eRef[e] ~= i and M.eLat[e] > 5 and ds > -M.length[i] and ds < reach then
					return false
				end
			end
		end
		origin += M.len[laneId]
		laneId = if step == 1 then M.plan1[i] else M.plan2[i]
		if laneId == 0 or origin > reach then
			break
		end
	end
	return true
end

-- Does a car at the kerb stand right next to car i?
local function besideKerbCar(M: any, i: number): boolean
	local bucket = M.buckets[M.laneId[i]]
	local entry = M.myEntry[i]
	if not bucket or entry == 0 then
		return false
	end
	for _, e in bucket do
		if M.eRef[e] ~= i and M.eLat[e] > M.lateral[i] + 1 and M.eLat[e] >= 1.5 then
			if math.abs(M.eS[e] - M.eS[entry]) < (M.length[i] + M.eLen[e]) * 0.5 + 3 then
				return true
			end
		end
	end
	return false
end

local function laneTarget(M: any, i: number): number
	local laneId = M.laneId[i]
	local lane = M.lanes[laneId]
	local edge = lane.right == nil and not lane.connector
	local hw = M.info.highwayStyle[laneId]
	if (M.pullState[i] >= 1 or M.crashed[i]) and edge then
		if not hw then
			return MODEL.KerbOffset
		elseif shoulderOk(M, i) then
			return M.info.shoulder[laneId]
		end
		return 0 -- the shoulder ends here (ramp joins): keep going until it is clear
	end
	if M.crashed[i] then
		return M.lateral[i]
	end
	local shoulderLook = if M.lateral[i] > 6 then 450 else 220 -- hysteresis once on the shoulder
	if M.fleeing[i] and shoulderOk(M, i) and laneBusyAhead(M, i, shoulderLook) and shoulderFree(M, i) then
		return M.info.shoulder[laneId] -- suspects use the shoulder to pass
	end
	if M.nudging[i] then
		return MODEL.NudgeOffset
	end
	if M.emergencyMode[i] == 2 and edge then
		-- not into a car that stands at the kerb already
		return if besideKerbCar(M, i) then math.min(M.lateral[i], 0) else MODEL.KerbOffset
	end
	local override = M.override[i]
	local weave = M.P[M.pers[i]].weave
	if override and override.weave then
		weave = override.weave
	end
	if weave > 0 then
		return weave * 1.4 * math.sin(M.weavePhase[i])
	end
	return 0
end

local function targetLateral(M: any, i: number): number
	local target = laneTarget(M, i)
	local lateral = M.lateral[i]
	M.headingBack[i] = false
	if M.fromLane[i] == 0 and math.abs(lateral) > 6 and math.abs(target) < math.abs(lateral) - 1 then
		-- a suspect whose shoulder is ending cannot wait for a gap: it brakes
		-- behind the car in its lane (TrafficLeaders sees where it is headed)
		if not laneClearForMerge(M, i) and (not M.fleeing[i] or shoulderOk(M, i)) then
			return lateral
		end
		M.headingBack[i] = M.fleeing[i]
	end
	return target
end

-- Is a stopped kerbside car next to (or just ahead of) car i in its lane?
local function kerbNear(M: any, i: number): boolean
	local entry = M.myEntry[i]
	local bucket = M.buckets[M.laneId[i]]
	if entry == 0 or not bucket then
		return false
	end
	local position = M.posInBucket[entry]
	local myS = M.eS[entry]
	for k = math.max(1, position - 3), math.min(#bucket, position + 3) do
		local e = bucket[k]
		local ref = M.eRef[e]
		if ref ~= i and ref > 0 and M.eSpeed[e] < 1 and M.eLat[e] >= 3.5 then
			local ds = M.eS[e] - myS
			if ds > -(M.length[i] + 4) and ds < 40 then
				return true
			end
		end
	end
	return false
end

local function advance(M: any, i: number, travel: number)
	local laneLength = M.len
	local lanes = M.lanes
	local laneId = M.laneId[i]
	local s = M.s[i] + travel
	local guard = 0
	while s > laneLength[laneId] and guard < 8 do
		guard += 1
		s -= laneLength[laneId]
		TrafficRouting.fill(M, i)
		local nextLane = M.plan1[i]
		local lane = lanes[laneId]
		if lane.control == "signal" and M.committed[i] ~= laneId then
			local override = M.override[i]
			local ignores = M.fleeing[i] or (override and override.runSignals)
			if not ignores and M.graph:laneSignal(laneId, M.now) == "red" then
				M.stats.redViolations += 1
			end
		end
		if M.reserved[i] == laneId then
			M.resHold[i] = true -- keep it until the rear clears the intersection
		elseif M.reserved[i] ~= 0 and M.reserved[i] ~= nextLane then
			M.releaseReservation(i)
		end
		M.committed[i], M.stopServed[i], M.stopTimer[i] = 0, 0, 0
		M.plan1[i], M.plan2[i], M.plan3[i] = M.plan2[i], M.plan3[i], 0
		M.fromLane[i] = 0
		M.ghostEntry[i] = 0
		laneId = nextLane
		TrafficRouting.onEnterLane(M, i, laneId)
		if guard > 1 and M.resHold[i] then
			M.releaseReservation(i)
		end
	end
	if s > laneLength[laneId] then
		s = laneLength[laneId]
	end
	M.laneId[i] = laneId
	M.s[i] = s
	if M.resHold[i] and s >= M.length[i] * 0.5 + 3 then
		M.releaseReservation(i)
	end
end

local function computeFlags(M: any, i: number): number
	local flags = 0
	local speed = M.speed[i]
	if M.acc[i] < -2.5 or (speed < 0.3 and M.pullState[i] ~= 2) then
		flags += 1
	end
	local side = 0
	if M.fromLane[i] ~= 0 or M.indicatorTimer[i] > 0 then
		side = M.lcSide[i]
	end
	local lanes = M.lanes
	local lane = lanes[M.laneId[i]]
	if lane.connector and (lane.turn == "left" or lane.turn == "right") then
		side = if lane.turn == "left" then -1 else 1
	elseif side == 0 then
		local nextLane = M.plan1[i]
		if nextLane ~= 0 then
			local nextObj = lanes[nextLane]
			if nextObj.connector and (nextObj.turn == "left" or nextObj.turn == "right") then
				if M.len[M.laneId[i]] - M.s[i] < MODEL.IndicatorTurnDistance then
					side = if nextObj.turn == "left" then -1 else 1
				end
			end
		end
	end
	if M.pullState[i] == 1 then
		side = 1
	elseif M.releaseTimer[i] > 0 then
		side = -1
	end
	if side < 0 then
		flags += 2
	elseif side > 0 then
		flags += 4
	end
	if M.pullState[i] == 2 or M.crashed[i] then
		flags += 8
	end
	if M.crashed[i] then
		flags += 16
	end
	if M.pullState[i] == 2 then
		flags += 32
	end
	if M.fleeing[i] then
		flags += 64
	end
	if M.headlights then
		flags += 128
	end
	return flags
end

-- Advances the whole model by dt seconds (fixed step recommended: 1/20).
function TrafficStep.run(M: any, dt: number, now: number)
	M.dt = dt
	M.now = now
	local slots = M.slots
	awareness(M, dt)
	M.buildBuckets()

	-- lane changes (positions are current; changes update the buckets)
	for k = 1, #slots do
		local i = slots[k]
		if M.maneuver[i] then
			TrafficManeuver.step(M, i, dt)
		end
		M.lcTimer[i] -= dt
		if M.lcTimer[i] <= 0 then
			M.lcTimer[i] += if M.fleeing[i] then FLEE.Check else MODEL.LaneChangeCheck
			TrafficLaneChange.evaluate(M, i)
		end
	end

	-- longitudinal + movement
	for k = 1, #slots do
		local i = slots[k]
		local v0 = situationalV0(M, i, dt)
		M.v0Now[i] = v0
		local acc, maxAdvance = TrafficLeaders.compute(M, i, v0)
		if M.crashed[i] then
			acc = math.min(acc, -MODEL.CrashDecel)
		end
		local maneuver = M.maneuver[i]
		if maneuver then
			acc = TrafficManeuver.accel(M, i, acc)
		end
		local v = M.speed[i]
		local newV = v + acc * dt
		local travel
		if newV <= 0 then
			newV = 0
			travel = if acc < 0 then v * v / (-2 * acc) else 0
		else
			travel = (v + newV) * 0.5 * dt
		end
		if travel > maxAdvance then
			M.stats.clampEvents += 1
			travel = math.max(0, maxAdvance)
			newV = math.min(newV, travel / dt)
		end
		M.speed[i] = newV
		M.acc[i] = acc
		if travel > 0 then
			advance(M, i, travel)
		end

		-- lateral
		if M.kerbBlocked[i] then
			M.nudgeTimer[i] += dt
		end
		local near = kerbNear(M, i)
		if not near then
			M.nudgeTimer[i] = 0
			M.nudging[i] = false
		elseif M.nudgeTimer[i] > MODEL.NudgeDelay then
			M.nudging[i] = true
		end
		M.weavePhase[i] += dt * 0.5
		local target = targetLateral(M, i)
		local lateral = M.lateral[i]
		local rate = if M.fromLane[i] ~= 0
			then M.lcRate[i]
			elseif M.pullState[i] ~= 0 then MODEL.PullOverLateralRate
			elseif M.fleeing[i] and (target > 6 or lateral > 6) then FLEE.ShoulderRate
			else MODEL.LateralRate
		if maneuver then
			local wanted, wantedRate = TrafficManeuver.lateral(M, i)
			if wanted then
				target, rate = wanted, wantedRate
			end
		end
		local delta = target - lateral
		local stepSize = rate * dt
		if delta > stepSize then
			lateral += stepSize
		elseif delta < -stepSize then
			lateral -= stepSize
		else
			lateral = target
		end
		M.lateral[i] = lateral
		if M.fromLane[i] ~= 0 and math.abs(lateral) < MODEL.GhostClear then
			M.fromLane[i] = 0
			M.ghostEntry[i] = 0
		end
		if M.pullState[i] == 1 and newV < 0.3 then
			local lane = M.lanes[M.laneId[i]]
			if lane.right == nil and not lane.connector then
				local id = M.laneId[i]
				local offset = if M.info.highwayStyle[id] then M.info.shoulder[id] else MODEL.KerbOffset
				if math.abs(lateral - offset) < 0.5 then
					M.pullState[i] = 2
				end
			end
		end
	end

	for k = 1, #slots do
		local i = slots[k]
		M.updatePosition(i)
		M.flags[i] = computeFlags(M, i)
	end
end

return TrafficStep
