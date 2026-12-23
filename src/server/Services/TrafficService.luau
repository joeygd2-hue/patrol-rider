--!strict
--[[
	TrafficService — server-simulated civilian traffic and suspects.

	  * Runs Traffic/TrafficModel at a fixed 20 Hz (Heartbeat accumulator)
	    over the city lane graph; player vehicles are projected onto lanes as
	    obstacles (with their emergency light stage).
	  * Keeps the population dense around players and along their heading:
	    spawns out of sight in a ring, despawns far away, total cap
	    TrafficConfig.Service.MaxCars, ids from a 16-bit pool (FIFO reuse).
	  * Replicates: reliable TrafficInit / TrafficSpawn / TrafficDespawn /
	    TrafficFlags; TrafficSnapshot (unreliable buffer, Traffic/TrafficCodec)
	    at 10 Hz, relevancy-filtered per player, split to ≤ 900-byte packets.
	  * Handles ReportContact kind "traffic": re-validated against server
	    poses, marks the car crashed, ProgressService "civilian_hit".
	  * Steering API for incidents / pursuit (docs/ARCHITECTURE.md §6.3).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianBuilder = require(Shared.Vehicle.CivilianBuilder)
local CivilianVehicles = require(Shared.Config.CivilianVehicles)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Rng = require(Shared.Core.Rng)
local Signal = require(Shared.Core.Signal)
local TrafficCodec = require(Shared.Traffic.TrafficCodec)
local TrafficConfig = require(Shared.Config.TrafficConfig)
local TrafficModel = require(Shared.Traffic.TrafficModel)
local TrafficPopulation = require(Shared.Traffic.TrafficPopulation)
local TrafficTypes = require(Shared.Traffic.TrafficTypes)
local Types = require(Shared.Types)
local WorldData = require(Shared.World.WorldData)
local ProgressService = require(script.Parent.ProgressService)
local VehicleService = require(script.Parent.VehicleService)

type ServerCar = TrafficTypes.ServerCar
type Viewer = TrafficPopulation.Viewer

local SERVICE = TrafficConfig.Service
local STEP = 1 / SERVICE.StepRate
local FLAG_RELIABLE = 8 + 16 + 32 -- hazards, crashed, pulled over

local log = Log.scope("Traffic")

local TrafficService = {
	Priority = 40,
	CarRemoved = Signal.new() :: Signal.Signal<number>,
	-- (carId, info) a car entered the simulation
	CarAdded = Signal.new() :: Signal.Signal<number, Types.TrafficCarInfo>,
	-- (carId, player?) a car was marked crashed (player = validated reporter)
	CarCrashed = Signal.new() :: Signal.Signal<number, Player?>,
}

local model: TrafficModel.Model? = nil
local graph: any = nil
local rng = Rng.new(0x7A1F)
local cars: { [number]: ServerCar } = {}
local slotOf: { [number]: number } = {}
local idOf: { [number]: number } = {}
local spawnedSuspect: { [number]: boolean } = {}
local crashedAt: { [number]: number } = {}
local sentFlags: { [number]: number } = {}
local prevLateral: { [number]: number } = {}
local lateralVelocity: { [number]: number } = {}
local freeIds: { number } = {}
local freeHead = 1
local zones: { TrafficPopulation.Zone } = {}
local nextZoneId = 1
local ready: { [Player]: boolean } = {}
local seqOf: { [Player]: number } = {}
local grid = TrafficPopulation.newGrid()
local accumulator = 0
local snapshotAccumulator = 0
local carCount = 0
local stats = { stepTime = 0, steps = 0, spawned = 0, despawned = 0, packets = 0, maxPacket = 0 }

local freeTail = 65535
for id = 1, 65535 do
	freeIds[id] = id
end

-- 16-bit id pool, FIFO: a freed id is reused last, so a late snapshot can
-- never be mistaken for a newer car with the same id.
local function allocateId(): number?
	if freeHead > freeTail then
		return nil
	end
	local id = freeIds[freeHead]
	freeIds[freeHead] = nil
	freeHead += 1
	return id
end

local function releaseId(id: number)
	freeTail += 1
	freeIds[freeTail] = id
end

local function getModel(): TrafficModel.Model
	if model then
		return model
	end
	graph = WorldData.get().graph
	local created = TrafficModel.new(graph, { seed = 20261221 })
	model = created
	return created
end

-- The simulation model (tests and diagnostics; treat as read-only).
function TrafficService.getModel(): TrafficModel.Model
	return getModel()
end

-- Step / population / network counters (diagnostics and tests).
function TrafficService.getStats(): { [string]: number }
	return {
		cars = carCount,
		stepTime = stats.stepTime,
		steps = stats.steps,
		spawned = stats.spawned,
		despawned = stats.despawned,
		packets = stats.packets,
		maxPacket = stats.maxPacket,
	}
end

-- Server state of a car (read-only for other systems), nil when gone.
function TrafficService.getCar(id: number): ServerCar?
	return cars[id]
end

-- World pose (road surface, facing travel) and velocity (studs/s) of a car.
function TrafficService.getPose(id: number): (CFrame?, Vector3?)
	local slot = slotOf[id]
	if not slot then
		return nil, nil
	end
	local m = getModel()
	local cframe = m.pose(slot)
	return cframe, cframe.LookVector * m.speed[slot]
end

-- Cars whose centre is within `radius` studs (horizontal) of `position`.
function TrafficService.getCarsNear(position: Vector3, radius: number): { ServerCar }
	local found: { ServerCar } = {}
	local m = getModel()
	local r2 = radius * radius
	TrafficPopulation.query(grid, position.X, position.Z, radius, function(id: number)
		local slot = slotOf[id]
		if slot then
			local dx, dz = m.posX[slot] - position.X, m.posZ[slot] - position.Z
			if dx * dx + dz * dz <= r2 and math.abs(m.posY[slot] - position.Y) < 60 then
				table.insert(found, cars[id])
			end
		end
	end)
	return found
end

local function rebuildGrid()
	local m = getModel()
	TrafficPopulation.clearGrid(grid)
	for id, slot in slotOf do
		TrafficPopulation.insert(grid, id, m.posX[slot], m.posZ[slot])
	end
end

local function readyList(): { Player }
	local list: { Player } = {}
	for player in ready do
		if player.Parent then
			table.insert(list, player)
		end
	end
	return list
end

local function addCar(
	laneId: number,
	s: number,
	options: { body: number?, color: number?, personality: string?, suspect: boolean? }
): number?
	local m = getModel()
	local id = allocateId()
	if not id then
		return nil
	end
	local body = options.body or CivilianVehicles.pickBody(rng:NextNumber())
	local color = options.color or CivilianVehicles.pickColor(rng:NextNumber())
	local look = CivilianBuilder.describe(body, color)
	local slot = m.add({ laneId = laneId, s = s, personality = options.personality, length = look.length })
	if not slot then
		releaseId(id)
		return nil
	end
	local info: Types.TrafficCarInfo = {
		id = id,
		body = body,
		color = color,
		plate = TrafficPopulation.plate(rng),
		personality = m.personalityName(slot),
		suspect = options.suspect == true,
	}
	local lane = graph:lane(laneId)
	cars[id] = {
		id = id,
		info = info,
		laneId = laneId,
		s = m.s[slot],
		lateral = 0,
		speed = m.speed[slot],
		speedLimit = lane.speedLimit,
		fleeing = false,
		pulledOver = false,
		crashed = false,
		override = nil,
	}
	slotOf[id] = slot
	idOf[slot] = id
	sentFlags[id] = 0
	prevLateral[id] = 0
	lateralVelocity[id] = 0
	carCount += 1
	stats.spawned += 1
	TrafficPopulation.insert(grid, id, m.posX[slot], m.posZ[slot])
	Net.sendList(readyList(), "TrafficSpawn", info)
	TrafficService.CarAdded:Fire(id, info)
	return id
end

local function removeCar(id: number)
	local slot = slotOf[id]
	if not slot then
		return
	end
	getModel().remove(slot)
	slotOf[id] = nil
	idOf[slot] = nil
	cars[id] = nil
	spawnedSuspect[id] = nil
	crashedAt[id] = nil
	sentFlags[id] = nil
	prevLateral[id] = nil
	lateralVelocity[id] = nil
	carCount -= 1
	stats.despawned += 1
	releaseId(id)
	Net.sendList(readyList(), "TrafficDespawn", id)
	TrafficService.CarRemoved:Fire(id)
end

--------------------------------------------------------------------------
-- Steering API (incidents, pursuit, activities)
--------------------------------------------------------------------------

local function findSpawn(near: Vector3?, minDistance: number, maxDistance: number, ahead: Vector3?): (number?, number)
	local m = getModel()
	local spawnable = m.info.spawnable
	if near then
		local heading = if ahead and ahead.Magnitude > 1e-3 then Vector3.new(ahead.X, 0, ahead.Z).Unit else Vector3.zero
		local viewer: Viewer = { position = near, heading = heading }
		for attempt = 1, 60 do
			local clearance = if attempt > 40 then 25 else SERVICE.SpawnClearance
			local laneId, s, position =
				TrafficPopulation.candidate(graph, spawnable, viewer, rng, minDistance, maxDistance, 0.8)
			-- prefer an open road ahead (no ramp, no queue, no junction right away) for the first tries
			local open = attempt > 30
				or (
					laneId ~= nil
					and graph:lane(laneId).class ~= "Ramp"
					and graph:length(laneId) - s >= 320
					and m.isFree(graph:sample(laneId, s + 120), 70)
					and m.isFree(graph:sample(laneId, s + 240), 70)
				)
			if laneId and open and m.isFree(position, clearance) then
				local d = (position - near).Magnitude
				if d >= minDistance * 0.8 and d <= maxDistance * 1.25 then
					return laneId, s
				end
			end
		end
	end
	for _ = 1, 60 do
		local laneId = graph:randomLane(rng:NextNumber(), function(lane: any): boolean
			return spawnable[lane.id]
		end)
		if laneId then
			local s = rng:Range(15, math.max(16, graph:length(laneId) - 15))
			if m.isFree(graph:sample(laneId, s), SERVICE.SpawnClearance) then
				return laneId, s
			end
		end
	end
	return nil, 0
end

-- Despawns the ambient car farthest from every player (to make room).
local function evictFarthest(viewers: { Viewer }): boolean
	local m = getModel()
	local worstId, worstDistance = nil, -1
	for id, slot in slotOf do
		local car = cars[id]
		if not car.info.suspect then
			local d = TrafficPopulation.nearestViewer(viewers, Vector3.new(m.posX[slot], m.posY[slot], m.posZ[slot]))
			if d > worstDistance then
				worstId, worstDistance = id, d
			end
		end
	end
	if worstId then
		removeCar(worstId)
		return true
	end
	return false
end

local function viewers(): { Viewer }
	local list: { Viewer } = {}
	for _, player in Players:GetPlayers() do
		local cframe, velocity = VehicleService.getPose(player)
		if not cframe then
			local character = player.Character
			if character and character.PrimaryPart then
				cframe = character:GetPivot()
			end
		end
		if cframe then
			local heading = cframe.LookVector
			if velocity and velocity.Magnitude > 5 then
				heading = velocity
			end
			local flat = Vector3.new(heading.X, 0, heading.Z)
			table.insert(list, {
				position = cframe.Position,
				heading = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero,
			})
		end
	end
	return list
end

-- Creates (or converts) a suspect car. Returns its id, or nil when no lane
-- was found. A spawned suspect is removed by `release`; a converted one
-- returns to ordinary traffic.
function TrafficService.spawnSuspect(params: TrafficTypes.SuspectParams): number?
	local m = getModel()
	if params.convert and cars[params.convert] then
		local existing = cars[params.convert]
		local slot = slotOf[existing.id]
		existing.info.suspect = true
		existing.override = params.override
		m.setOverride(slot, params.override)
		return existing.id
	end
	if carCount >= SERVICE.MaxCars then
		evictFarthest(viewers())
	end
	local minDistance = params.minDistance or 300
	local maxDistance = params.maxDistance or (minDistance + 900)
	local laneId, s = findSpawn(params.near, minDistance, maxDistance, params.ahead)
	if not laneId then
		return nil
	end
	local id =
		addCar(laneId, s, { body = params.body, color = params.color, personality = "aggressive", suspect = true })
	if not id then
		return nil
	end
	spawnedSuspect[id] = true
	local car = cars[id]
	car.override = params.override
	m.setOverride(slotOf[id], params.override)
	m.speed[slotOf[id]] = graph:lane(laneId).speedLimit
	return id
end

-- Replaces the behaviour override of a car (nil restores its personality).
function TrafficService.setDriving(id: number, override: TrafficTypes.DrivingOverride?)
	local car = cars[id]
	if car then
		car.override = override
		getModel().setOverride(slotOf[id], override)
	end
end

-- Starts / stops fleeing. While fleeing the car uses `override` (top speed,
-- aggression, routing) and ignores signals. A pulled-over car that starts
-- fleeing bolts: hazards off, back into the lane.
function TrafficService.setFleeing(id: number, fleeing: boolean, override: TrafficTypes.DrivingOverride?)
	local car = cars[id]
	if not car then
		return
	end
	local m = getModel()
	local slot = slotOf[id]
	if override then
		car.override = override
		m.setOverride(slot, override)
	end
	m.setFleeing(slot, fleeing)
	car.fleeing = fleeing
	car.pulledOver = m.pullState[slot] == 2
end

-- Changes only the top speed of a fleeing car: its route and a manoeuvre
-- under way are kept.
function TrafficService.setTopSpeed(id: number, topSpeed: number)
	local slot = slotOf[id]
	if slot then
		cars[id].override = getModel().setTopSpeed(slot, topSpeed)
	end
end

-- Starts an evasive manoeuvre of a fleeing car (TrafficManeuver). False when
-- the traffic around it does not allow it.
function TrafficService.maneuver(id: number, spec: TrafficTypes.Maneuver): boolean
	local slot = slotOf[id]
	return slot ~= nil and getModel().begin(slot, spec)
end

-- What the driver of a car sees around it: open lanes and the next exit.
function TrafficService.getRoad(id: number): TrafficTypes.Road?
	local slot = slotOf[id]
	return if slot then getModel().road(slot) else nil
end

-- Scales the car's current top speed: a fleeing car's maxSpeed, otherwise
-- its personality's desired speed. 1 = normal (pursuit resolve, gadgets).
function TrafficService.setSpeedFactor(id: number, factor: number)
	local slot = slotOf[id]
	if slot then
		getModel().setSpeedScale(slot, factor)
	end
end

-- Signals, moves to the shoulder / kerb and stops (hazards once stopped).
function TrafficService.pullOver(id: number)
	local slot = slotOf[id]
	if slot then
		getModel().pullOver(slot)
		cars[id].fleeing = false
	end
end

-- Returns a car to ordinary traffic (a spawned suspect is removed).
function TrafficService.release(id: number)
	local car = cars[id]
	if not car then
		return
	end
	if spawnedSuspect[id] then
		removeCar(id)
		return
	end
	getModel().release(slotOf[id])
	car.info.suspect = false
	car.override = nil
	car.fleeing = false
	car.pulledOver = false
end

-- Thins (factor < 1) or thickens spawning inside a circle. Returns a zone id
-- for clearDensityScale.
function TrafficService.setDensityScale(center: Vector3, radius: number, factor: number): number
	local id = nextZoneId
	nextZoneId += 1
	table.insert(zones, { id = id, center = center, radius = radius, factor = math.max(0, factor) })
	return id
end

-- Removes a density zone created by setDensityScale.
function TrafficService.clearDensityScale(zoneId: number)
	for index, zone in zones do
		if zone.id == zoneId then
			table.remove(zones, index)
			return
		end
	end
end

-- Marks a car crashed (stops, hazards, removed after CrashedLifetime).
function TrafficService.crash(id: number, by: Player?)
	local slot = slotOf[id]
	if not slot or cars[id].crashed then
		return
	end
	getModel().crash(slot)
	cars[id].crashed = true
	cars[id].fleeing = false
	crashedAt[id] = workspace:GetServerTimeNow()
	TrafficService.CarCrashed:Fire(id, by)
end

--------------------------------------------------------------------------
-- Simulation
--------------------------------------------------------------------------

local function projectPlayers(m: TrafficModel.Model)
	m.clearObstacles()
	for _, player in Players:GetPlayers() do
		local cframe, velocity = VehicleService.getPose(player)
		if cframe then
			local look = cframe.LookVector
			local hit = graph:nearest(cframe.Position, SERVICE.PlayerProbeDistance, look)
			if hit then
				local _, direction = graph:sample(hit.laneId, hit.s)
				local along = if velocity then velocity:Dot(direction) else 0
				local stage = VehicleService.getEmergency(player)
				m.addObstacle(hit.laneId, hit.s, hit.lateral, math.max(0, along), stage, 18)
			end
		end
	end
end

local function populate(m: TrafficModel.Model, list: { Viewer })
	local now = workspace:GetServerTimeNow()
	-- despawn: far from everyone, or crashed long enough
	for id, slot in slotOf do
		local car = cars[id]
		local crashTime = crashedAt[id]
		if crashTime and now - crashTime > SERVICE.CrashedLifetime and not car.info.suspect then
			removeCar(id)
		elseif not car.info.suspect then
			local d = TrafficPopulation.nearestViewer(list, Vector3.new(m.posX[slot], m.posY[slot], m.posZ[slot]))
			if d > SERVICE.DespawnDistance then
				removeCar(id)
			end
		end
	end
	if #list == 0 then
		return
	end
	local share = math.min(SERVICE.TargetPerPlayer, math.floor(SERVICE.MaxCars / #list) + 8)
	local spawnable = m.info.spawnable
	local reach = SERVICE.SpawnMaxDistance + 150
	for _, viewer in list do
		if carCount >= SERVICE.MaxCars then
			return
		end
		local around = 0
		local vx, vz = viewer.position.X, viewer.position.Z
		TrafficPopulation.query(grid, vx, vz, reach, function(id: number)
			local slot = slotOf[id]
			if slot then
				local dx, dz = m.posX[slot] - vx, m.posZ[slot] - vz
				if dx * dx + dz * dz <= reach * reach then
					around += 1
				end
			end
		end)
		local attempts = 0
		while around < share and attempts < SERVICE.SpawnAttemptsPerStep and carCount < SERVICE.MaxCars do
			attempts += 1
			local laneId, s, position = TrafficPopulation.candidate(
				graph,
				spawnable,
				viewer,
				rng,
				SERVICE.SpawnMinDistance,
				SERVICE.SpawnMaxDistance,
				SERVICE.SpawnAheadBias
			)
			if
				laneId
				and TrafficPopulation.nearestViewer(list, position) >= SERVICE.SpawnMinDistance
				and rng:NextNumber() < TrafficPopulation.densityAt(zones, position)
				and m.isFree(position, SERVICE.SpawnClearance)
			then
				if addCar(laneId, s, {}) then
					around += 1
				end
			end
		end
	end
end

-- Other systems may assign `car.override` directly (it is part of the
-- ServerCar contract): push such changes into the model.
local function pushOverrides(m: TrafficModel.Model)
	for id, slot in slotOf do
		local wanted = cars[id].override or false
		if m.override[slot] ~= wanted then
			m.setOverride(slot, cars[id].override)
		end
	end
end

local function syncCars(m: TrafficModel.Model, dt: number)
	local changed: { [number]: number } = {}
	local any = false
	for id, slot in slotOf do
		local car = cars[id]
		local laneId = m.laneId[slot]
		car.laneId = laneId
		car.s = m.s[slot]
		car.lateral = m.lateral[slot]
		car.speed = m.speed[slot]
		car.speedLimit = graph:lane(laneId).speedLimit
		car.fleeing = m.fleeing[slot]
		car.pulledOver = m.pullState[slot] == 2
		car.crashed = m.crashed[slot]
		lateralVelocity[id] = (m.lateral[slot] - (prevLateral[id] or m.lateral[slot])) / dt
		prevLateral[id] = m.lateral[slot]
		local reliable = bit32.band(m.flags[slot], FLAG_RELIABLE)
		if reliable ~= sentFlags[id] then
			sentFlags[id] = reliable
			changed[id] = m.flags[slot]
			any = true
		end
	end
	if any then
		local list = readyList()
		for id, flags in changed do
			Net.sendList(list, "TrafficFlags", id, flags)
		end
	end
end

-- Advances the simulation by one fixed step of `dt` seconds (default 1/20)
-- including population management. Does not yield.
function TrafficService.step(dt: number?)
	local stepDt = dt or STEP
	local started = os.clock()
	local m = getModel()
	local clock = workspace:GetAttribute("ClockTime")
	m.headlights = type(clock) == "number" and (clock < 6.6 or clock > 18.2)
	projectPlayers(m)
	pushOverrides(m)
	m.step(stepDt, workspace:GetServerTimeNow())
	syncCars(m, stepDt)
	rebuildGrid()
	populate(m, viewers())
	stats.stepTime = os.clock() - started
	stats.steps += 1
end

--------------------------------------------------------------------------
-- Replication
--------------------------------------------------------------------------

local records: { TrafficCodec.CarRecord } = {}

local function recordAt(index: number): TrafficCodec.CarRecord
	local r = records[index]
	if not r then
		r = { id = 0, laneId = 0, s = 0, lateral = 0, speed = 0, accel = 0, flags = 0, lateralVelocity = 0 }
		records[index] = r
	end
	return r
end

-- Sends the relevancy-filtered snapshot to one player now.
function TrafficService.sendSnapshot(player: Player)
	local cframe = VehicleService.getPose(player)
	if not cframe then
		local character = player.Character
		if character and character.PrimaryPart then
			cframe = character:GetPivot()
		end
	end
	if not cframe then
		return
	end
	local m = getModel()
	local count = 0
	local center = cframe.Position
	TrafficPopulation.query(grid, center.X, center.Z, SERVICE.RelevanceRadius, function(id: number)
		local slot = slotOf[id]
		if not slot then
			return
		end
		local dx, dz = m.posX[slot] - center.X, m.posZ[slot] - center.Z
		if dx * dx + dz * dz <= SERVICE.RelevanceRadius * SERVICE.RelevanceRadius then
			count += 1
			local r = recordAt(count)
			r.id = id
			r.laneId = m.laneId[slot]
			r.s = m.s[slot]
			r.lateral = m.lateral[slot]
			r.speed = m.speed[slot]
			r.accel = m.acc[slot]
			r.flags = m.flags[slot]
			r.lateralVelocity = lateralVelocity[id] or 0
		end
	end)
	local seq = (seqOf[player] or 0) + 1
	seqOf[player] = seq
	for _, packet in TrafficCodec.encode(records, count, workspace:GetServerTimeNow(), seq) do
		stats.packets += 1
		stats.maxPacket = math.max(stats.maxPacket, buffer.len(packet))
		Net.send(player, "TrafficSnapshot", packet)
	end
end

local function sendInit(player: Player)
	local list: { Types.TrafficCarInfo } = {}
	for _, car in cars do
		table.insert(list, car.info)
	end
	Net.send(player, "TrafficInit", list)
	for id, flags in sentFlags do
		if flags ~= 0 then
			Net.send(player, "TrafficFlags", id, getModel().flags[slotOf[id]])
		end
	end
	ready[player] = true
end

--------------------------------------------------------------------------
-- Contacts
--------------------------------------------------------------------------

-- Validates a client "traffic" contact report against server poses.
-- Returns true when it marked the car crashed.
function TrafficService.handleContact(player: Player, kind: string, carId: number?, relativeSpeed: number): boolean
	if kind ~= "traffic" or not carId then
		return false
	end
	local car = cars[carId]
	if not car or car.crashed or car.info.suspect then
		return false
	end
	local playerCFrame, playerVelocity = VehicleService.getPose(player)
	local carCFrame, carVelocity = TrafficService.getPose(carId)
	if not playerCFrame or not carCFrame then
		return false
	end
	local offset = playerCFrame.Position - carCFrame.Position
	if offset.Magnitude > SERVICE.ContactMaxDistance then
		return false
	end
	local serverRelative = ((playerVelocity or Vector3.zero) - (carVelocity or Vector3.zero)).Magnitude
	if serverRelative < SERVICE.ContactMinSpeed or relativeSpeed < SERVICE.ContactMinSpeed * 0.5 then
		return false
	end
	TrafficService.crash(carId, player)
	ProgressService.event(player, "civilian_hit", 1, { carId = carId, speed = serverRelative })
	return true
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

function TrafficService.Init(_self: any)
	Net.on("ClientReady", function(player: Player)
		sendInit(player)
	end)
	Net.on("ReportContact", function(player: Player, kind: string, carId: number?, relativeSpeed: number)
		TrafficService.handleContact(player, kind, carId, relativeSpeed)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
		seqOf[player] = nil
	end)
end

function TrafficService.Start(_self: any)
	getModel()
	log.info("traffic model ready (%d lanes)", graph.laneCount)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator = math.min(accumulator + dt, STEP * 5)
		while accumulator >= STEP do
			accumulator -= STEP
			TrafficService.step(STEP)
		end
		snapshotAccumulator += dt
		local interval = 1 / SERVICE.SnapshotRate
		if snapshotAccumulator >= interval then
			snapshotAccumulator = math.min(snapshotAccumulator - interval, interval)
			for _, player in readyList() do
				TrafficService.sendSnapshot(player)
			end
		end
	end)
end

return TrafficService
