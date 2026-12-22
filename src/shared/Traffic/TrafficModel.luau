--!strict
--[[
	TrafficModel — pure lane-agent traffic simulation over a RoadGraph.

	Cars are (laneId, s, lateral, speed) agents stored in flat arrays indexed
	by slot (no physics bodies, no per-step table allocation). One step:

	  1. awareness: emergency vehicles behind (move right / pull to the kerb),
	     fleeing cars nearby (brake, hold lane), timers;
	  2. lane buckets: every car (plus a "ghost" in its old lane while it
	     changes lanes, plus player obstacles) sorted by s per lane;
	  3. lane changes (Traffic/TrafficLaneChange, MOBIL with safety);
	  4. longitudinal (Traffic/TrafficLeaders, IDM over all leaders, signal /
	     stop / reservation rules) with a hard advance limit that keeps every
	     bumper-to-bumper gap ≥ TrafficConfig.Model.HardGap;
	  5. movement along the planned path (Traffic/TrafficRouting), lateral
	     motion, flags, world positions.

		local model = TrafficModel.new(graph, { seed = 7 })
		local slot = model.add({ laneId = 3, s = 100 })
		model.addObstacle(laneId, s, lateral, speed, lightStage)   -- per step
		model.step(1 / 20, serverTime)
		local cframe = model.pose(slot)

	Flags bit field (TrafficCodec / Types.TrafficFlags): 1 braking,
	2 indicator left, 4 indicator right, 8 hazards, 16 crashed, 32 pulled over,
	64 fleeing, 128 headlights.
]]

local Rng = require(script.Parent.Parent.Core.Rng)
local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local TrafficLanes = require(script.Parent.TrafficLanes)
local TrafficLeaders = require(script.Parent.TrafficLeaders)
local TrafficManeuver = require(script.Parent.TrafficManeuver)
local TrafficRouting = require(script.Parent.TrafficRouting)
local TrafficStep = require(script.Parent.TrafficStep)
local TrafficTypes = require(script.Parent.TrafficTypes)

local MODEL = TrafficConfig.Model

local TrafficModel = {}

TrafficModel.Flag = {
	Braking = 1,
	IndicatorLeft = 2,
	IndicatorRight = 4,
	Hazards = 8,
	Crashed = 16,
	PulledOver = 32,
	Fleeing = 64,
	Headlights = 128,
}

export type AddSpec = {
	laneId: number,
	s: number,
	lateral: number?,
	speed: number?, -- default: 90 % of the desired speed
	personality: (string | number)?, -- name or index; default: weighted random
	length: number?,
}

export type Stats = {
	laneChanges: number,
	minChangeGapLeader: number,
	minChangeGapFollower: number,
	redViolations: number,
	stopsServed: number,
	clampEvents: number,
}

export type Model = {
	graph: any,
	info: TrafficLanes.LaneInfo,
	capacity: number,
	slots: { number }, -- active slots, iterate 1..count()
	laneId: { number },
	s: { number },
	lateral: { number },
	speed: { number },
	acc: { number },
	length: { number },
	pers: { number },
	flags: { number },
	posX: { number },
	posY: { number },
	posZ: { number },
	dirX: { number },
	dirZ: { number },
	fleeing: { boolean },
	crashed: { boolean },
	pullState: { number }, -- 0 none, 1 pulling over, 2 stopped on the shoulder
	override: { TrafficTypes.DrivingOverride | false },
	speedScale: { number },
	maneuver: { any },
	emergencyMode: { number }, -- 0 none, 1 highway: move right and slow, 2 street: kerb and stop
	stats: Stats,
	headlights: boolean,
	P: { TrafficConfig.Personality },
	count: () -> number,
	add: (spec: AddSpec) -> number?,
	remove: (slot: number) -> (),
	step: (dt: number, now: number) -> (),
	addObstacle: (laneId: number, s: number, lateral: number, speed: number, stage: number, length: number?) -> (),
	clearObstacles: () -> (),
	setOverride: (slot: number, override: TrafficTypes.DrivingOverride?) -> (),
	setTopSpeed: (slot: number, topSpeed: number) -> TrafficTypes.DrivingOverride,
	begin: (slot: number, spec: TrafficTypes.Maneuver) -> boolean,
	road: (slot: number) -> TrafficTypes.Road,
	setFleeing: (slot: number, fleeing: boolean) -> (),
	setSpeedScale: (slot: number, factor: number) -> (),
	pullOver: (slot: number) -> (),
	release: (slot: number) -> (),
	crash: (slot: number) -> (),
	pose: (slot: number) -> CFrame,
	position: (slot: number) -> Vector3,
	isFree: (position: Vector3, clearance: number) -> boolean,
	personalityName: (slot: number) -> string,
	desiredSpeed: (slot: number) -> number,
}

local infoCache: { [any]: TrafficLanes.LaneInfo } = setmetatable({}, { __mode = "k" }) :: any

-- Static lane facts for a graph (memoised per graph object).
function TrafficModel.laneInfo(graph: any): TrafficLanes.LaneInfo
	local cached = infoCache[graph]
	if cached then
		return cached
	end
	local info = TrafficLanes.build(graph)
	infoCache[graph] = info
	return info
end

local function personalityIndex(P: { TrafficConfig.Personality }, value: (string | number)?, rng: Rng.Rng): number
	if type(value) == "number" then
		return math.clamp(math.floor(value), 1, #P)
	elseif type(value) == "string" then
		for index, p in P do
			if p.name == value then
				return index
			end
		end
	end
	local total = 0
	for _, p in P do
		total += p.weight
	end
	local roll = rng:NextNumber() * total
	for index, p in P do
		roll -= p.weight
		if roll <= 0 then
			return index
		end
	end
	return 1
end

-- Creates an empty model over `graph`. Does not yield.
function TrafficModel.new(graph: any, options: { seed: number?, capacity: number? }?): Model
	local opts: { seed: number?, capacity: number? } = options or {}
	local capacity = opts.capacity or MODEL.Capacity
	local lanes = graph.plan.lanes
	local M: any = {
		graph = graph,
		lanes = lanes,
		info = TrafficModel.laneInfo(graph),
		capacity = capacity,
		rng = Rng.new(opts.seed or 1),
		P = TrafficConfig.Personalities,
		now = 0,
		dt = 0,
		headlights = false,
		stats = {
			laneChanges = 0,
			minChangeGapLeader = math.huge,
			minChangeGapFollower = math.huge,
			redViolations = 0,
			stopsServed = 0,
			clampEvents = 0,
		},
	}
	local len: { number } = {}
	local resCount: { number } = {}
	for id = 1, #lanes do
		len[id] = graph:length(id)
		resCount[id] = 0
	end
	M.len = len
	M.resCount = resCount

	local numberFields = {
		"laneId",
		"s",
		"lateral",
		"speed",
		"acc",
		"length",
		"pers",
		"flags",
		"posX",
		"posY",
		"posZ",
		"dirX",
		"dirZ",
		"v0Scale",
		"v0Offset",
		"v0Now",
		"plan1",
		"plan2",
		"plan3",
		"fromLane",
		"lcSide",
		"lcRate",
		"lcCooldown",
		"lcTimer",
		"stopServed",
		"stopTimer",
		"committed",
		"reserved",
		"exitTarget",
		"emergencyMode",
		"emergencyTimer",
		"fleeNear",
		"giveWay",
		"nudgeTimer",
		"pullState",
		"speedScale",
		"weavePhase",
		"wanderPhase",
		"indicatorTimer",
		"releaseTimer",
		"myEntry",
		"ghostEntry",
	}
	local boolFields = {
		"active",
		"fleeing",
		"crashed",
		"wantsExit",
		"kerbBlocked",
		"nudging",
		"headingBack", -- a suspect steering from the shoulder into its lane
		"resHold",
	}
	for _, name in numberFields do
		local array: { number } = {}
		for slot = 1, capacity do
			array[slot] = 0
		end
		M[name] = array
	end
	for _, name in boolFields do
		local array: { boolean } = {}
		for slot = 1, capacity do
			array[slot] = false
		end
		M[name] = array
	end
	local override: { any } = {}
	for slot = 1, capacity do
		override[slot] = false
		M.speedScale[slot] = 1
	end
	M.override = override
	local maneuver: { any } = {} -- evasive move under way (TrafficManeuver)
	for slot = 1, capacity do
		maneuver[slot] = false
	end
	M.maneuver = maneuver

	local slots: { number } = {}
	local slotIndex: { number } = {}
	local free: { number } = {}
	for slot = capacity, 1, -1 do
		table.insert(free, slot)
		slotIndex[slot] = 0
	end
	M.slots = slots

	-- per-step entries (cars, ghosts, obstacles) and lane buckets
	local eRef: { number } = {}
	local eS: { number } = {}
	local eLat: { number } = {}
	local eSpeed: { number } = {}
	local eLen: { number } = {}
	local posInBucket: { number } = {}
	M.eRef, M.eS, M.eLat, M.eSpeed, M.eLen, M.posInBucket = eRef, eS, eLat, eSpeed, eLen, posInBucket
	local buckets: { [number]: { number } } = {}
	local used: { number } = {}
	local usedFlag: { [number]: boolean } = {}
	M.buckets = buckets
	local entryCount = 0
	local usedCount = 0

	-- obstacles (player vehicles), set before each step
	M.obstacleCount = 0
	M.obLane, M.obS, M.obLat, M.obSpeed, M.obStage, M.obLen = {}, {}, {}, {}, {}, {}
	M.obX, M.obY, M.obZ, M.obDX, M.obDZ = {}, {}, {}, {}, {}

	local function compare(a: number, b: number): boolean
		return eS[a] < eS[b]
	end

	function M.addEntry(
		ref: number,
		lane: number,
		sValue: number,
		lat: number,
		speedValue: number,
		lengthValue: number
	): number
		entryCount += 1
		local e = entryCount
		eRef[e], eS[e], eLat[e], eSpeed[e], eLen[e] = ref, sValue, lat, speedValue, lengthValue
		local bucket = buckets[lane]
		if not bucket then
			bucket = {}
			buckets[lane] = bucket
		end
		if not usedFlag[lane] then
			usedFlag[lane] = true
			usedCount += 1
			used[usedCount] = lane
		end
		table.insert(bucket, e)
		return e
	end

	function M.insertSorted(lane: number, entry: number)
		local bucket = buckets[lane]
		-- addEntry appended it; bubble it into place
		local k = #bucket
		while k > 1 and eS[bucket[k - 1]] > eS[bucket[k]] do
			bucket[k - 1], bucket[k] = bucket[k], bucket[k - 1]
			k -= 1
		end
		for index, e in bucket do
			posInBucket[e] = index
		end
	end

	local function buildBuckets()
		for index = 1, usedCount do
			local lane = used[index]
			table.clear(buckets[lane])
			usedFlag[lane] = false
		end
		usedCount = 0
		entryCount = 0
		local laneId, sArr, lateral, speed, length = M.laneId, M.s, M.lateral, M.speed, M.length
		local fromLane = M.fromLane
		for k = 1, #slots do
			local i = slots[k]
			M.myEntry[i] = M.addEntry(i, laneId[i], sArr[i], lateral[i], speed[i], length[i])
			local from = fromLane[i]
			if from ~= 0 then
				local ghostS = graph:mapToNeighbour(laneId[i], sArr[i], from)
				local gap = TrafficLanes.sideGap(graph, from, ghostS, laneId[i], sArr[i])
				M.ghostEntry[i] = M.addEntry(i, from, ghostS, lateral[i] + gap, speed[i], length[i])
			else
				M.ghostEntry[i] = 0
			end
		end
		for k = 1, M.obstacleCount do
			local lane = M.obLane[k]
			local lat = M.obLat[k]
			M.addEntry(-k, lane, M.obS[k], lat, M.obSpeed[k], M.obLen[k])
			local laneObj = lanes[lane]
			local side: number? = if lat > 4 then laneObj.right elseif lat < -4 then laneObj.left else nil
			if side then
				local width = (laneObj.width + lanes[side].width) * 0.5
				local sign = if lat > 0 then 1 else -1
				M.addEntry(
					-k,
					side,
					graph:mapToNeighbour(lane, M.obS[k], side),
					lat - sign * width,
					M.obSpeed[k],
					M.obLen[k]
				)
			end
		end
		for index = 1, usedCount do
			local bucket = buckets[used[index]]
			table.sort(bucket, compare)
			for position, e in bucket do
				posInBucket[e] = position
			end
		end
	end

	local function updatePosition(i: number)
		local position, direction = graph:sample(M.laneId[i], M.s[i])
		local flat = math.sqrt(direction.X * direction.X + direction.Z * direction.Z)
		local dx, dz = 0, -1
		if flat > 1e-6 then
			dx, dz = direction.X / flat, direction.Z / flat
		end
		local lat = M.lateral[i]
		M.posX[i] = position.X - dz * lat
		M.posY[i] = position.Y
		M.posZ[i] = position.Z + dx * lat
		M.dirX[i], M.dirZ[i] = dx, dz
	end

	local function releaseReservation(i: number)
		local reserved = M.reserved[i]
		if reserved ~= 0 then
			resCount[reserved] = math.max(0, resCount[reserved] - 1)
			M.reserved[i] = 0
		end
		M.resHold[i] = false
	end
	M.releaseReservation = releaseReservation

	function M.count(): number
		return #slots
	end

	function M.add(spec: AddSpec): number?
		local slot = table.remove(free)
		if not slot then
			return nil
		end
		local rng = M.rng
		M.active[slot] = true
		table.insert(slots, slot)
		slotIndex[slot] = #slots
		local p = personalityIndex(M.P, spec.personality, rng)
		local personality = M.P[p]
		M.pers[slot] = p
		M.laneId[slot] = spec.laneId
		M.s[slot] = math.clamp(spec.s, 0, len[spec.laneId])
		M.lateral[slot] = spec.lateral or 0
		M.length[slot] = spec.length or TrafficConfig.CarLength
		M.v0Scale[slot] = personality.speedFactor * (1 + (rng:NextNumber() - 0.5) * 0.06)
		local offsetMax = personality.speedOffsetMax
		M.v0Offset[slot] = if offsetMax then rng:Range(personality.speedOffset, offsetMax) else personality.speedOffset
		M.speedScale[slot] = 1
		M.override[slot] = false
		M.maneuver[slot] = false
		M.fleeing[slot] = false
		M.crashed[slot] = false
		M.pullState[slot] = 0
		M.plan1[slot], M.plan2[slot], M.plan3[slot] = 0, 0, 0
		M.fromLane[slot], M.lcSide[slot], M.lcRate[slot] = 0, 0, 0
		M.lcCooldown[slot] = rng:Range(0, personality.changeCooldown)
		M.lcTimer[slot] = rng:Range(0, MODEL.LaneChangeCheck)
		M.stopServed[slot], M.stopTimer[slot], M.committed[slot] = 0, 0, 0
		M.reserved[slot] = 0
		M.resHold[slot] = false
		M.exitTarget[slot] = 0
		M.wantsExit[slot] = false
		M.emergencyMode[slot], M.emergencyTimer[slot], M.fleeNear[slot], M.giveWay[slot] = 0, 0, 0, 0
		M.nudgeTimer[slot] = 0
		M.nudging[slot] = false
		M.headingBack[slot] = false
		M.kerbBlocked[slot] = false
		M.weavePhase[slot] = rng:Range(0, math.pi * 2)
		M.wanderPhase[slot] = rng:Range(0, math.pi * 2)
		M.indicatorTimer[slot], M.releaseTimer[slot] = 0, 0
		M.acc[slot] = 0
		M.flags[slot] = 0
		M.myEntry[slot], M.ghostEntry[slot] = 0, 0
		local desired = TrafficLeaders.laneDesired(M, slot, spec.laneId)
		M.v0Now[slot] = desired
		M.speed[slot] = spec.speed or desired * 0.9
		TrafficRouting.onEnterLane(M, slot, spec.laneId)
		updatePosition(slot)
		return slot
	end

	function M.remove(slot: number)
		if not M.active[slot] then
			return
		end
		releaseReservation(slot)
		M.active[slot] = false
		local index = slotIndex[slot]
		local last = slots[#slots]
		slots[index] = last
		slotIndex[last] = index
		slots[#slots] = nil
		slotIndex[slot] = 0
		table.insert(free, slot)
	end

	function M.clearObstacles()
		M.obstacleCount = 0
	end

	function M.addObstacle(
		laneId: number,
		sValue: number,
		lat: number,
		speedValue: number,
		stage: number,
		lengthValue: number?
	)
		local k = M.obstacleCount + 1
		M.obstacleCount = k
		M.obLane[k], M.obS[k], M.obLat[k], M.obSpeed[k], M.obStage[k] = laneId, sValue, lat, speedValue, stage
		M.obLen[k] = lengthValue or 18
		local position, direction = graph:sample(laneId, sValue)
		local flat = math.sqrt(direction.X * direction.X + direction.Z * direction.Z)
		local dx, dz = 0, -1
		if flat > 1e-6 then
			dx, dz = direction.X / flat, direction.Z / flat
		end
		M.obX[k], M.obY[k], M.obZ[k] = position.X - dz * lat, position.Y, position.Z + dx * lat
		M.obDX[k], M.obDZ[k] = dx, dz
	end

	function M.setOverride(slot: number, value: TrafficTypes.DrivingOverride?)
		M.override[slot] = value or false
		M.exitTarget[slot] = 0 -- routing preferences changed: decide exits again
	end

	-- Changes only the top speed of the override: its route stays decided.
	function M.setTopSpeed(slot: number, value: number)
		local current = M.override[slot]
		local copy: TrafficTypes.DrivingOverride = if current then table.clone(current) else {}
		copy.maxSpeed = value
		M.override[slot] = copy
		return copy
	end

	function M.begin(slot: number, spec: TrafficTypes.Maneuver): boolean
		return TrafficManeuver.begin(M, slot, spec)
	end

	function M.road(slot: number): TrafficTypes.Road
		return TrafficManeuver.road(M, slot)
	end

	function M.setFleeing(slot: number, value: boolean)
		M.fleeing[slot] = value
		M.maneuver[slot] = false
		if value and M.pullState[slot] ~= 0 then
			-- a stopped driver who bolts: hazards off, indicate and pull back in
			M.pullState[slot] = 0
			M.releaseTimer[slot] = 2.5
		end
		M.plan1[slot], M.plan2[slot], M.plan3[slot] = 0, 0, 0
		M.exitTarget[slot] = 0
	end

	function M.setSpeedScale(slot: number, factor: number)
		M.speedScale[slot] = math.max(0, factor)
	end

	function M.pullOver(slot: number)
		M.fleeing[slot] = false
		M.maneuver[slot] = false
		if M.pullState[slot] == 0 then
			M.pullState[slot] = 1
		end
	end

	function M.release(slot: number)
		if M.pullState[slot] ~= 0 then
			M.releaseTimer[slot] = 2.5
		end
		M.pullState[slot] = 0
		M.fleeing[slot] = false
		M.override[slot] = false
		M.maneuver[slot] = false
		M.speedScale[slot] = 1
		M.plan1[slot], M.plan2[slot], M.plan3[slot] = 0, 0, 0
	end

	function M.crash(slot: number)
		M.crashed[slot] = true
		M.fleeing[slot] = false
	end

	function M.pose(slot: number): CFrame
		return graph:sampleCFrame(M.laneId[slot], M.s[slot], M.lateral[slot])
	end

	function M.position(slot: number): Vector3
		return Vector3.new(M.posX[slot], M.posY[slot], M.posZ[slot])
	end

	function M.personalityName(slot: number): string
		return M.P[M.pers[slot]].name
	end

	function M.desiredSpeed(slot: number): number
		return M.v0Now[slot]
	end

	function M.isFree(position: Vector3, clearance: number): boolean
		local c2 = clearance * clearance
		local px, py, pz = position.X, position.Y, position.Z
		for k = 1, #slots do
			local i = slots[k]
			local dx, dz = M.posX[i] - px, M.posZ[i] - pz
			if dx * dx + dz * dz < c2 and math.abs(M.posY[i] - py) < 12 then
				return false
			end
		end
		for k = 1, M.obstacleCount do
			local dx, dz = M.obX[k] - px, M.obZ[k] - pz
			if dx * dx + dz * dz < c2 and math.abs(M.obY[k] - py) < 12 then
				return false
			end
		end
		return true
	end

	M.updatePosition = updatePosition
	M.buildBuckets = buildBuckets
	M.step = function(dt: number, now: number)
		TrafficStep.run(M, dt, now)
	end
	for slot = 1, capacity do
		M.posX[slot], M.posY[slot], M.posZ[slot] = 0, 0, 0
		M.dirZ[slot] = -1
	end
	return M :: Model
end

return TrafficModel
