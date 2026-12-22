--!strict
--[[
	IncidentService — incidents, traffic stops and pursuits on the server.

	  * schedules dispatch calls and ambient violators per officer
	    (Pursuit/IncidentScheduler, research/02 §4.7) under server-wide limits,
	  * spawns / converts suspects through TrafficService and steers them
	    with flee profiles (Config/Incidents) scaled by PursuitLogic's speed factor,
	  * validates InitiateStop (car exists and is a violator, the officer is
	    close behind it with lights at stage >= 2) and rolls compliance — an
	    officer's first stop always flees,
	  * runs Pursuit/PursuitLogic at PursuitConfig.TickRate from poses the
	    server observed itself (VehicleService / TrafficService), never from
	    client claims; ReportContact is re-validated by proximity and can only
	    cost the reporter,
	  * talks on the radio through DispatchService, pays through
	    EconomyService.grant and ProgressService.event,
	  * replicates IncidentSync / IncidentUpdate / IncidentClosed (reliable),
	    PursuitHud (unreliable buffer, PursuitConfig.HudRate) and RewardSummary.

	Public API
		IncidentService.getIncident(id): Types.IncidentPublic?
		IncidentService.getActiveFor(player): Types.IncidentPublic?    -- the incident the player is attached to
		IncidentService.createScripted(params): number?                 -- modes / tutorial; returns the incident id
		IncidentService.cancelScripted(id)                              -- (modes) end an activity incident, no outcome
		IncidentService.setSquadResolver(fn)                            -- (modes) squadmates on the incident -> grant.squadmates
		IncidentService.Closed: Signal<number, Types.IncidentOutcome, { Player }>   -- id, outcome, participants
		IncidentService.step(dt)                                        -- driven from Heartbeat; does not yield
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Incidents = require(Shared.Config.Incidents)
local PursuitConfig = require(Shared.Config.PursuitConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Rng = require(Shared.Core.Rng)
local Signal = require(Shared.Core.Signal)
local IncidentScheduler = require(Shared.Pursuit.IncidentScheduler)
local IncidentView = require(Shared.Pursuit.IncidentView)
local PursuitHudCodec = require(Shared.Pursuit.PursuitHudCodec)
local PursuitLogic = require(Shared.Pursuit.PursuitLogic)
local PursuitObserver = require(Shared.Pursuit.PursuitObserver)
local PursuitPasses = require(Shared.Pursuit.PursuitPasses)
local PursuitRewards = require(Shared.Pursuit.PursuitRewards)
local PursuitTypes = require(Shared.Pursuit.PursuitTypes)
local SuspectDriver = require(Shared.Pursuit.SuspectDriver)
local Types = require(Shared.Types)
local CivilianBuilder = require(Shared.Vehicle.CivilianBuilder)
local WorldData = require(Shared.World.WorldData)
local DataService = require(script.Parent.DataService)
local DispatchService = require(script.Parent.DispatchService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressService = require(script.Parent.ProgressService)
local RadarService = require(script.Parent.RadarService)
local TrafficService = require(script.Parent.TrafficService)
local VehicleService = require(script.Parent.VehicleService)

type Incident = IncidentView.Incident

export type ScriptedParams = {
	kind: string, -- Config/Incidents id
	player: Player?, -- attached as the first unit
	difficulty: number?,
	near: Vector3?, -- spawn the suspect relative to this (default: the player)
	minDistance: number?,
	maxDistance: number?,
	carId: number?, -- use an existing car instead of spawning
	flee: boolean?, -- start the pursuit at once
	startLevel: number?,
	-- (added by modes) a stop initiated on this suspect always flees
	forceFlee: boolean?,
	-- (added by modes) false: closing pays nothing and records no duty
	-- events; the activity that created it pays instead (default true)
	rewards: boolean?,
}

local log = Log.scope("Incident")

local Service = PursuitConfig.Service
local Schedule = PursuitConfig.Schedule
local Stop = PursuitConfig.Stop

local IncidentService = {
	Closed = Signal.new() :: Signal.Signal<number, Types.IncidentOutcome, { Player }>,
}

local incidents: { [number]: Incident } = {}
local byCar: { [number]: Incident } = {}
local activeOf: { [Player]: Incident } = {}
local ambientOf: { [number]: Incident } = {} -- user id -> the ambient violation using their slot
local rolled: { [number]: boolean } = {} -- car ids already rolled for ambient violations
local initiated: { [Player]: boolean } = {} -- started a stop this session
local lastContact: { [Player]: number } = {}
local forceFleeIds: { [number]: boolean } = {} -- (modes) scripted: stops always flee
local unpaidIds: { [number]: boolean } = {} -- (modes) scripted: the activity pays
-- (modes) squadmates of a participant on the same incident (SquadService)
local squadResolver: ((player: Player, participants: { Player }) -> number)? = nil
local nextId = 1
local rng = Rng.new(Rng.hashString("incidents"))
local scheduler = IncidentScheduler.new(Schedule, rng:Fork("schedule"))
local tickAccumulator, hudAccumulator, scheduleAccumulator = 0, 0, 0
local rayParams: RaycastParams? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

local function graph()
	return WorldData.get().graph
end

local function countActive(): (number, number)
	local active, open = 0, 0
	for _, incident in incidents do
		active += 1
		if incident.offeredTo and incident.state.phase == "Reported" then
			open += 1
		end
	end
	return active, open
end

-- Incidents somebody is working on. A call nobody has taken never blocks an
-- officer's own stop.
local function countTaken(): number
	local taken = 0
	for _, incident in incidents do
		if #incident.units > 0 or incident.state.mode ~= "call" then
			taken += 1
		end
	end
	return taken
end

local function pursuerTop(player: Player?): (number?, number)
	local id = if player then VehicleService.getVehicleId(player) else nil
	local def = if id then VehicleCatalog.get(id) else nil
	if def then
		return def.topSpeed, def.tier
	end
	return nil, 1
end

-- Whether the server can see a straight line between two points (world geometry only).
local function lineOfSight(from: Vector3, to: Vector3): boolean
	local params = rayParams
	if not params then
		local created = RaycastParams.new()
		created.FilterType = Enum.RaycastFilterType.Exclude
		local filter: { Instance } = {}
		for _, name in { GameConfig.Folders.Vehicles, GameConfig.Folders.Traffic } do
			local folder = workspace:FindFirstChild(name)
			if folder then
				table.insert(filter, folder)
			end
		end
		created.FilterDescendantsInstances = filter
		rayParams = created
		params = created
	end
	local lift = Vector3.new(0, 3, 0)
	return workspace:Raycast(from + lift, (to - from), params) == nil
end

--------------------------------------------------------------------------
-- Replication
--------------------------------------------------------------------------

local function publish(incident: Incident, force: boolean?)
	local time = now()
	if not force and time - incident.publicAt < Service.publicInterval then
		incident.dirty = true
		return
	end
	incident.dirty = false
	incident.publicAt = time
	Net.broadcast("IncidentUpdate", IncidentView.public(incident))
end

local function findUnit(incident: Incident, userId: number?): Player?
	for _, player in incident.units do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end

local function info(incident: Incident, player: Player?): any
	return IncidentView.info(incident, if player then DispatchService.getCallSign(player) else nil)
end

local function refreshPosition(incident: Incident, position: Vector3, speed: number?)
	incident.position = position
	incident.location = graph():describe(position)
	incident.positionAt = now()
	if speed and incident.state.mode == "call" then
		incident.reportedSpeed = speed
	end
	incident.dirty = true
end

--------------------------------------------------------------------------
-- Radio
--------------------------------------------------------------------------

local function say(incident: Incident, radio: IncidentView.Radio, event: PursuitTypes.Event)
	local targets: { Player } = {}
	if radio.to == "officer" then
		local player = findUnit(incident, event.officer)
		if player then
			table.insert(targets, player)
		end
	else
		targets = incident.units
	end
	local kind = radio.kind
	if kind == "position" then
		incident.updateFlip = not incident.updateFlip
		kind = if incident.updateFlip then "direction" else "speeds"
	end
	local primary = incident.units[1]
	for _, player in targets do
		local data = info(incident, player)
		if event.level then
			data.level = event.level
		end
		if kind == "pursuit_start" and primary then
			data.callsign = DispatchService.getCallSign(primary)
		end
		if radio.form == "update" then
			DispatchService.update(player, kind, data)
		elseif radio.form == "stop" then
			DispatchService.stopOutcome(player, kind, data)
		else
			DispatchService.ack(player, kind, data)
		end
	end
end

local function pushToast(incident: Incident, event: PursuitTypes.Event)
	local userId = event.officer
	if not userId then
		return
	end
	local list = incident.toasts[userId]
	if not list then
		list = {}
		incident.toasts[userId] = list
	end
	incident.toastSeq += 1
	table.insert(list, {
		seq = incident.toastSeq,
		label = event.label or "",
		credits = event.credits or 0,
		xp = event.xp or 0,
		expires = now() + Service.toastSeconds,
	})
end

local function handleEvents(incident: Incident, events: { PursuitTypes.Event })
	for _, event in events do
		local radio = IncidentView.radio(event)
		if radio then
			say(incident, radio, event)
		end
		local kind = event.kind
		if kind == "phase" or kind == "level" then
			incident.dirty = true
		elseif kind == "toast" then
			pushToast(incident, event)
		elseif kind == "on_scene" then
			local player = findUnit(incident, event.officer)
			if player then
				DispatchService.setStatus(player, "OnScene")
			end
		elseif kind == "pursuit_started" or kind == "stop_complied" then
			for _, player in incident.units do
				DispatchService.setStatus(player, "OnScene")
			end
			incident.dirty = true
		elseif kind == "visual_lost" and event.position then
			refreshPosition(incident, event.position)
		end
	end
end

--------------------------------------------------------------------------
-- Suspect control
--------------------------------------------------------------------------

local function applyTraffic(incident: Incident)
	local carId = incident.carId
	if not carId then
		return
	end
	local state = incident.state
	if state.mode == "pursuit" and PursuitLogic.isActive(state) and state.phase ~= "Stopping" then
		local factor = state.speedFactor
		if incident.pulled or state.level ~= incident.appliedLevel then
			local profile =
				Incidents.fleeProfile(incident.def, state.level, incident.topSpeed * factor, incident.difficulty)
			if incident.pulled or incident.appliedLevel == 0 then
				TrafficService.setFleeing(carId, true, profile)
			else
				TrafficService.setDriving(carId, profile) -- keeps a manoeuvre going
			end
			incident.pulled = false
			incident.appliedLevel = state.level
			incident.appliedFactor = factor
		elseif math.abs(factor - incident.appliedFactor) > 1e-3 then
			incident.appliedFactor = factor
			TrafficService.setTopSpeed(carId, incident.topSpeed * factor)
		end
		local driver = state.driver
		if driver.commandSeq ~= incident.appliedCommand then
			incident.appliedCommand = driver.commandSeq
			if driver.command then
				TrafficService.maneuver(carId, driver.command)
			end
		end
	elseif state.mode ~= "call" and not incident.pulled then
		incident.pulled = true
		TrafficService.pullOver(carId)
	end
end

--------------------------------------------------------------------------
-- Creation, membership, closing
--------------------------------------------------------------------------

local function newIncident(
	def: Incidents.IncidentDef,
	origin: "dispatch" | "radar" | "activity",
	carId: number,
	difficulty: number,
	topSpeed: number
): Incident?
	local car = TrafficService.getCar(carId)
	local cframe, velocity = TrafficService.getPose(carId)
	if not car or not cframe then
		return nil
	end
	local look = CivilianBuilder.describe(car.info.body, car.info.color)
	local time = now()
	local id = nextId
	nextId += 1
	local incident: Incident = {
		id = id,
		def = def,
		state = PursuitLogic.new({
			difficulty = difficulty,
			topSpeed = topSpeed,
			rng = rng:Fork("incident" .. id),
			stopFleeChance = def.stopFleeChance,
			style = SuspectDriver.pickStyle(rng:Fork("driver" .. id), difficulty, def.id),
		}),
		origin = origin,
		carId = carId,
		createdAt = time,
		expiresAt = nil,
		offeredTo = nil,
		declined = {},
		units = {},
		position = cframe.Position,
		location = graph():describe(cframe.Position),
		color = look.color,
		class = look.class,
		plate = car.info.plate,
		reportedSpeed = if velocity then velocity.Magnitude else nil,
		speedLimit = car.speedLimit,
		difficulty = difficulty,
		topSpeed = topSpeed,
		dirty = false,
		publicAt = -math.huge,
		positionAt = time,
		appliedLevel = 0,
		appliedFactor = -1,
		appliedCommand = 0,
		pulled = false,
		emptyFor = 0,
		acceptedAt = nil,
		ambientFor = nil,
		behind = {},
		toasts = {},
		toastSeq = 0,
		hudSeq = 0,
		updateFlip = false,
		passes = PursuitPasses.new(PursuitConfig.Precision),
		scripted = origin == "activity",
		closed = false,
	}
	incidents[id] = incident
	byCar[carId] = incident
	return incident
end

local function attach(incident: Incident, player: Player)
	if not findUnit(incident, player.UserId) then
		table.insert(incident.units, player)
	end
	activeOf[player] = incident
	incident.emptyFor = 0
	handleEvents(incident, PursuitLogic.respond(incident.state, player.UserId))
	incident.dirty = true
end

local function close(incident: Incident, override: string?)
	if incident.closed then
		return
	end
	incident.closed = true
	local state = incident.state
	local result, phrase = IncidentView.result(state.outcome)
	if override then
		result = override
	end
	local outcome: Types.IncidentOutcome = { result = result :: any, duration = now() - incident.createdAt }
	local participants = table.clone(incident.units)
	local context = IncidentView.rewardContext(incident.def, nil)
	for _, player in participants do
		activeOf[player] = nil
		if player.Parent == nil then
			continue
		end
		if result ~= "cancelled" and not unpaidIds[incident.id] then
			local summary = PursuitRewards.summary(state, player.UserId, context)
			local resolver = squadResolver
			EconomyService.grant(player, {
				credits = summary.totalCredits,
				xp = summary.totalXp,
				reason = "incident_" .. incident.def.id,
				summary = summary,
				squadmates = if resolver then resolver(player, participants) else nil,
			})
			for _, progress in IncidentView.progress(incident, player.UserId, summary) do
				ProgressService.event(player, progress.name, progress.amount, { incident = incident.def.id })
			end
		end
		DispatchService.clear(player, phrase, info(incident, player))
		DispatchService.setStatus(player, "Busy", Service.quietSeconds)
	end
	local carId = incident.carId
	if carId then
		byCar[carId] = nil
		if state.outcome == "arrested" then
			TrafficService.pullOver(carId)
			task.delay(Stop.arrestHoldSeconds, TrafficService.release, carId)
		elseif state.outcome == "warning" or state.outcome == "citation" then
			task.delay(Stop.releaseDelay, TrafficService.release, carId)
		else
			TrafficService.release(carId)
		end
	end
	if incident.ambientFor then
		ambientOf[incident.ambientFor] = nil
		scheduler:ambientEnded(incident.ambientFor, now())
	end
	incidents[incident.id] = nil
	forceFleeIds[incident.id] = nil
	unpaidIds[incident.id] = nil
	Net.broadcast("IncidentClosed", incident.id, outcome)
	log.debug("incident %d (%s) closed: %s after %.1fs", incident.id, incident.def.id, result, outcome.duration)
	IncidentService.Closed:Fire(incident.id, outcome, participants)
end

local function cancel(incident: Incident, override: string?)
	handleEvents(incident, PursuitLogic.cancel(incident.state))
	close(incident, override)
end

local function detach(incident: Incident, player: Player)
	local index = table.find(incident.units, player)
	if index then
		table.remove(incident.units, index)
	end
	if activeOf[player] == incident then
		activeOf[player] = nil
	end
	PursuitLogic.detach(incident.state, player.UserId)
	incident.passes:forget(player.UserId)
	incident.behind[player.UserId] = nil
	incident.dirty = true
	if player.Parent ~= nil then
		DispatchService.setStatus(player, "Available")
	end
end

--------------------------------------------------------------------------
-- Offers
--------------------------------------------------------------------------

local function offer(incident: Incident, player: Player)
	incident.offeredTo = player
	incident.expiresAt = now() + Schedule.acceptWindow
	DispatchService.call(player, info(incident, player), { ttl = Schedule.acceptWindow })
	publish(incident, true)
end

local function isFree(player: Player): boolean
	return player.Parent ~= nil and activeOf[player] == nil and DispatchService.isAvailable(player)
end

-- Offers a declined / lapsed call to the nearest other free officer; with
-- nobody left an AI unit takes it and the call closes as expired.
local function passOn(incident: Incident)
	incident.offeredTo = nil
	local best: Player? = nil
	local bestDistance = math.huge
	for _, player in Players:GetPlayers() do
		if isFree(player) and not incident.declined[player.UserId] then
			local cframe = VehicleService.getPose(player)
			if cframe then
				local distance = (cframe.Position - incident.position).Magnitude
				if distance < bestDistance then
					best, bestDistance = player, distance
				end
			end
		end
	end
	if best then
		offer(incident, best)
	else
		cancel(incident, "expired")
	end
end

local function decline(incident: Incident, player: Player)
	incident.declined[player.UserId] = true
	DispatchService.decline(player, info(incident, player))
	passOn(incident)
end

local function accept(incident: Incident, player: Player)
	local current = activeOf[player]
	if (current and current ~= incident) or not PursuitLogic.isActive(incident.state) then
		return
	end
	local reported = incident.state.phase == "Reported"
	if reported and incident.offeredTo ~= nil and incident.offeredTo ~= player then
		return -- someone else's card
	end
	if current == nil and #incident.units >= Service.maxUnits then
		return
	end
	local others = table.clone(incident.units)
	if reported then
		incident.offeredTo = nil
		incident.expiresAt = nil
		incident.acceptedAt = now()
	end
	attach(incident, player)
	local status = if incident.state.mode == "call" then "EnRoute" else "OnScene"
	DispatchService.setStatus(player, status)
	DispatchService.ack(player, "enroute", info(incident, player))
	for _, other in others do
		if other ~= player then
			local data = info(incident, other)
			data.other = DispatchService.getCallSign(player)
			DispatchService.update(other, "attach", data)
		end
	end
	publish(incident, true)
end

--------------------------------------------------------------------------
-- Stops
--------------------------------------------------------------------------

local function rankBandOf(player: Player): number
	return Incidents.rankBand(EconomyService.getRank(player))
end

-- An officer's first stop ever (and of this session) always flees.
local function isFirstStop(player: Player): boolean
	if initiated[player] then
		return false
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return true
	end
	local stats = profile.stats
	return (stats.stop or 0) + (stats.arrest or 0) + (stats.escape or 0) == 0
end

local function initiate(incident: Incident, player: Player)
	if not findUnit(incident, player.UserId) then
		attach(incident, player)
	end
	local first = isFirstStop(player)
	initiated[player] = true
	local result, events = PursuitLogic.initiate(incident.state, player.UserId, {
		odds = Incidents.complianceOdds(incident.def, rankBandOf(player)),
		forceFlee = first or incident.def.startsFleeing or forceFleeIds[incident.id] == true,
	})
	if not result then
		return
	end
	DispatchService.ack(player, if result == "flee" then "pursuit" else "stop", info(incident, player))
	DispatchService.setStatus(player, "OnScene")
	handleEvents(incident, events)
	applyTraffic(incident)
	publish(incident, true)
end

local function createAt(
	def: Incidents.IncidentDef,
	origin: "dispatch" | "radar" | "activity",
	carId: number,
	player: Player?,
	difficulty: number?
): Incident?
	local top, tier = pursuerTop(player)
	local band = if player then rankBandOf(player) else 1
	local chosen = difficulty or Incidents.pickDifficulty(def, band, tier, rng:NextNumber())
	return newIncident(def, origin, carId, chosen, Incidents.fleeTopSpeed(chosen, top))
end

-- True when the officer locked this car's speed as a violation a moment ago:
-- drivers brake when a patrol car closes in, the reading still counts.
local function radarEvidence(player: Player, carId: number): boolean
	local lock = RadarService.getLock(player)
	return lock ~= nil
		and lock.carId == carId
		and lock.overLimit > Service.speedingMargin
		and workspace:GetServerTimeNow() - lock.time <= Service.evidenceSeconds
end

-- InitiateStop(carId) -> (true, incidentId) | (false, errorCode)
local function onInitiateStop(player: Player, carId: number): (boolean, any)
	local car = TrafficService.getCar(carId)
	if not car then
		return false, "no_car"
	end
	local cframe = VehicleService.getPose(player)
	if not cframe then
		return false, "not_driving"
	end
	if VehicleService.getEmergency(player) < Stop.minLightStage then
		return false, "lights"
	end
	local targetCFrame, targetVelocity = TrafficService.getPose(carId)
	if
		not targetCFrame
		or not PursuitObserver.isBehind(
			cframe,
			targetCFrame,
			targetVelocity or Vector3.zero,
			Stop.range,
			Stop.minAlignment
		)
	then
		return false, "position"
	end
	local current = activeOf[player]
	local incident = byCar[carId]
	if incident then
		if incident.state.mode ~= "call" then
			return false, "in_progress"
		end
		if current and current ~= incident then
			return false, "busy"
		end
		if not findUnit(incident, player.UserId) and #incident.units >= Service.maxUnits then
			return false, "full"
		end
	else
		if current then
			return false, "busy"
		end
		if car.speed <= car.speedLimit + Service.speedingMargin and not radarEvidence(player, carId) then
			return false, "not_violator"
		end
		if countTaken() >= IncidentScheduler.maxActive(#Players:GetPlayers()) then
			return false, "limit"
		end
		local def = Incidents.get("speeding") :: Incidents.IncidentDef
		local carIdUsed = TrafficService.spawnSuspect({ convert = carId })
		incident = if carIdUsed then createAt(def, "radar", carIdUsed, player, nil) else nil
		if not incident then
			return false, "no_car"
		end
	end
	local target = incident :: Incident
	if target.offeredTo then
		target.offeredTo = nil
		target.expiresAt = nil
	end
	initiate(target, player)
	return true, target.id
end

--------------------------------------------------------------------------
-- The 10 Hz pursuit tick
--------------------------------------------------------------------------

local function nearestUnitDistance(position: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local cframe = VehicleService.getPose(player)
		if cframe then
			best = math.min(best, (cframe.Position - position).Magnitude)
		end
	end
	return best
end

local function tickIncident(incident: Incident, dt: number)
	local state = incident.state
	local time = now()
	local carId = incident.carId
	local poseCFrame: CFrame?, poseVelocity: Vector3? = nil, nil
	if carId then
		poseCFrame, poseVelocity = TrafficService.getPose(carId)
	end
	if not poseCFrame or not poseVelocity then
		cancel(incident)
		return
	end
	local suspectCFrame = poseCFrame :: CFrame
	local suspectVelocity = poseVelocity :: Vector3
	local suspectPosition = suspectCFrame.Position
	local fleeing = PursuitLogic.isFleeing(state)

	local observations: { PursuitTypes.Observation } = {}
	local requireCode3 = PursuitConfig.Precision.requireCode3
	for _, player in incident.units do
		local cframe, velocity = VehicleService.getPose(player)
		if cframe and velocity then
			local sight = (cframe.Position - suspectPosition).Magnitude <= PursuitConfig.Visual.range
				and lineOfSight(cframe.Position, suspectPosition)
			local observation =
				PursuitObserver.observe(player.UserId, cframe, velocity, suspectCFrame, suspectVelocity, sight)
			table.insert(observations, observation)
			if fleeing and (not requireCode3 or VehicleService.getEmergency(player) >= GameConfig.LightStage.Code3) then
				local cars = {}
				for _, near in TrafficService.getCarsNear(cframe.Position, PursuitConfig.Precision.scanRadius) do
					if near.id ~= carId then
						local nearCFrame, nearVelocity = TrafficService.getPose(near.id)
						if nearCFrame and nearVelocity then
							table.insert(
								cars,
								{ id = near.id, position = nearCFrame.Position, velocity = nearVelocity }
							)
						end
					end
				end
				incident.passes:update(player.UserId, time, cframe, velocity, cars)
			end
			-- a responding unit in position starts the stop (or the pursuit) by itself
			if state.mode == "call" then
				if incident.def.startsFleeing then
					if observation.distance <= Stop.engageRange then
						handleEvents(incident, PursuitLogic.engage(state, player.UserId))
					end
				elseif
					VehicleService.getEmergency(player) >= Stop.minLightStage
					and PursuitObserver.isBehind(cframe, suspectCFrame, suspectVelocity, Stop.range, Stop.minAlignment)
				then
					local held = (incident.behind[player.UserId] or 0) + dt
					incident.behind[player.UserId] = held
					if held >= Stop.autoInitiateSeconds then
						initiate(incident, player)
					end
				else
					incident.behind[player.UserId] = 0
				end
			end
		end
	end

	local events = PursuitLogic.step(state, dt, {
		position = suspectPosition,
		speed = suspectVelocity.Magnitude,
		covered = false,
		road = if fleeing and carId then TrafficService.getRoad(carId) else nil,
	}, observations)
	for _, pass in incident.passes:settle(time) do
		for _, event in PursuitLogic.pass(state, pass.officer, pass.kind) do
			table.insert(events, event)
		end
	end
	handleEvents(incident, events)
	applyTraffic(incident)

	if state.mode ~= "pursuit" or state.visual ~= "search" then
		if time - incident.positionAt >= Service.positionInterval then
			refreshPosition(incident, suspectPosition, suspectVelocity.Magnitude)
		end
	end

	if not PursuitLogic.isActive(state) then
		close(incident)
		return
	end
	-- nobody on it
	if #incident.units == 0 then
		if state.mode ~= "call" or incident.acceptedAt then
			incident.emptyFor += dt
			if incident.emptyFor >= Service.emptyGrace then
				cancel(incident)
				return
			end
		elseif
			incident.origin ~= "dispatch"
			and not incident.scripted
			and nearestUnitDistance(suspectPosition) > Schedule.violatorLoseRange
		then
			cancel(incident)
			return
		end
	end
	if state.mode == "call" and incident.acceptedAt and time - incident.acceptedAt > Service.respondTimeout then
		cancel(incident)
		return
	end
	if state.phase == "Reported" and incident.offeredTo and incident.expiresAt and time >= incident.expiresAt then
		decline(incident, incident.offeredTo)
		return
	end
	if incident.dirty then
		publish(incident)
	end
end

--------------------------------------------------------------------------
-- HUD packets
--------------------------------------------------------------------------

local function sendHud()
	local time = now()
	for id, incident in incidents do
		if incident.state.mode == "call" then
			continue
		end
		for _, player in incident.units do
			local hud = PursuitLogic.hud(incident.state, player.UserId, id)
			if hud then
				incident.hudSeq += 1
				hud.seq = incident.hudSeq
				local list = incident.toasts[player.UserId]
				if list then
					for index = #list, 1, -1 do
						if list[index].expires < time then
							table.remove(list, index)
						end
					end
					local toasts = {}
					for _, toast in list do
						table.insert(
							toasts,
							{ seq = toast.seq, label = toast.label, credits = toast.credits, xp = toast.xp }
						)
					end
					hud.toasts = toasts
				end
				Net.send(player, "PursuitHud", PursuitHudCodec.encode(hud))
			end
		end
	end
end

--------------------------------------------------------------------------
-- Scheduling: dispatch calls and ambient violators
--------------------------------------------------------------------------

local function classOf(body: number): string
	return CivilianBuilder.describe(body, 1).class
end

local function tryCall(player: Player): boolean
	local time = now()
	local active, open = countActive()
	local count = #Players:GetPlayers()
	local cframe = VehicleService.getPose(player)
	local def = Incidents.pickDispatch(EconomyService.getRank(player), rng:NextNumber())
	if
		not cframe
		or not def
		or active >= IncidentScheduler.maxActive(count)
		or open >= IncidentScheduler.maxOpenCalls(count)
	then
		scheduler:retry(player.UserId, time)
		return false
	end
	local chosen = def :: Incidents.IncidentDef
	local top, tier = pursuerTop(player)
	local difficulty = Incidents.pickDifficulty(chosen, rankBandOf(player), tier, rng:NextNumber())
	local topSpeed = Incidents.fleeTopSpeed(difficulty, top)
	local override = if chosen.startsFleeing
		then Incidents.fleeProfile(chosen, 1, topSpeed, difficulty)
		else chosen.behaviour
	local carId = TrafficService.spawnSuspect({
		near = cframe.Position,
		minDistance = Schedule.spawnDistance[1],
		maxDistance = Schedule.spawnDistance[2],
		body = Incidents.pickBody(chosen, CivilianBuilder.bodyCount, classOf, rng:NextNumber()),
		color = rng:NextInteger(1, CivilianBuilder.colorCount),
		override = override,
	})
	local incident = if carId then newIncident(chosen, "dispatch", carId, difficulty, topSpeed) else nil
	if not incident then
		if carId then
			TrafficService.release(carId)
		end
		scheduler:retry(player.UserId, time)
		return false
	end
	if chosen.startsFleeing and carId then
		TrafficService.setFleeing(carId, true, override)
	end
	scheduler:offered(player.UserId, time)
	offer(incident, player)
	return true
end

local function needsAid(player: Player): boolean
	local profile = DataService.getProfile(player)
	local stats: Types.CareerStats = if profile then profile.stats else {}
	return (stats.stop or 0) + (stats.arrest or 0) < Schedule.rookieAidStops
end

local function ambientScan(player: Player)
	local cframe = VehicleService.getPose(player)
	if not cframe then
		return
	end
	local rank = EconomyService.getRank(player)
	local rolls = 0
	for _, car in TrafficService.getCarsNear(cframe.Position, Schedule.ambientRadius) do
		if rolls >= Schedule.ambientMaxCars then
			break
		end
		if rolled[car.id] or car.info.suspect or byCar[car.id] then
			continue
		end
		rolled[car.id] = true
		rolls += 1
		local def = Incidents.rollAmbient(rank, function(): number
			return rng:NextNumber()
		end)
		if def then
			local active = countActive()
			if active >= IncidentScheduler.maxActive(#Players:GetPlayers()) then
				return
			end
			local carId = TrafficService.spawnSuspect({ convert = car.id, override = def.behaviour })
			local incident = if carId then createAt(def, "radar", carId, player, nil) else nil
			if incident then
				incident.ambientFor = player.UserId
				ambientOf[player.UserId] = incident
				if needsAid(player) then
					DispatchService.update(player, "target_ahead", info(incident, player))
				end
				publish(incident, true)
			end
			return
		end
	end
end

local function schedulePass()
	local time = now()
	for _, player in Players:GetPlayers() do
		local userId = player.UserId
		if not scheduler:has(userId) then
			scheduler:add(userId, time)
		end
		local free = isFree(player)
		local offered = false
		for _, incident in incidents do
			if incident.offeredTo == player then
				offered = true
				break
			end
		end
		if free and not offered then
			if scheduler:callDue(userId, time) then
				tryCall(player)
			elseif ambientOf[userId] == nil and scheduler:ambientReady(userId, time) then
				ambientScan(player)
			end
		end
	end
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- The replicated snapshot of an incident, or nil when it is closed.
function IncidentService.getIncident(id: number): Types.IncidentPublic?
	local incident = incidents[id]
	return if incident then IncidentView.public(incident) else nil
end

-- The incident the player is attached to, if any.
function IncidentService.getActiveFor(player: Player): Types.IncidentPublic?
	local incident = activeOf[player]
	return if incident then IncidentView.public(incident) else nil
end

-- Server-side record (tests, diagnostics). Treat as read-only.
function IncidentService.getRecord(id: number): Incident?
	return incidents[id]
end

-- Creates an incident for a mode or the tutorial. The player (if any) is
-- attached; `flee` starts the pursuit at once. Returns the id, or nil when
-- no suspect could be placed. Does not yield.
function IncidentService.createScripted(params: ScriptedParams): number?
	local def = Incidents.get(params.kind)
	if not def then
		return nil
	end
	local player = params.player
	local carId = params.carId
	if not carId then
		local near = params.near
		if not near and player then
			local cframe = VehicleService.getPose(player)
			near = if cframe then cframe.Position else nil
		end
		carId = TrafficService.spawnSuspect({
			near = near,
			minDistance = params.minDistance or 250,
			maxDistance = params.maxDistance or 600,
			override = def.behaviour,
		})
	else
		carId = TrafficService.spawnSuspect({ convert = carId, override = def.behaviour })
	end
	local incident = if carId then createAt(def, "activity", carId, player, params.difficulty) else nil
	if not incident then
		return nil
	end
	if params.forceFlee then
		forceFleeIds[incident.id] = true
	end
	if params.rewards == false then
		unpaidIds[incident.id] = true
	end
	if player then
		local current = activeOf[player]
		if current then
			detach(current, player)
		end
		attach(incident, player)
		incident.acceptedAt = now()
		DispatchService.setStatus(player, if params.flee then "OnScene" else "EnRoute")
		if not params.flee then
			DispatchService.call(player, info(incident, player))
		end
	end
	if params.flee then
		handleEvents(
			incident,
			PursuitLogic.engage(incident.state, if player then player.UserId else nil, params.startLevel)
		)
		applyTraffic(incident)
	end
	publish(incident, true)
	return incident.id
end

-- (added by modes) Installs the squad bonus hook: how many squadmates of a
-- participant worked the same incident. Passed to EconomyService.grant as
-- `squadmates` (the bonus is applied there, once).
function IncidentService.setSquadResolver(resolver: ((player: Player, participants: { Player }) -> number)?)
	squadResolver = resolver
end

-- (added by modes) Ends an activity incident without an outcome for anyone
-- (the mode was left, failed or timed out). No-op for other incidents.
function IncidentService.cancelScripted(id: number)
	local incident = incidents[id]
	if incident and incident.scripted and not incident.closed then
		cancel(incident)
	end
end

-- Advances every incident; driven from Heartbeat. Does not yield.
function IncidentService.step(dt: number)
	tickAccumulator += dt
	hudAccumulator += dt
	scheduleAccumulator += dt
	local tick = 1 / PursuitConfig.TickRate
	if tickAccumulator >= tick then
		local elapsed = math.min(tickAccumulator, 0.5)
		tickAccumulator = 0
		local list: { Incident } = {}
		for _, incident in incidents do
			table.insert(list, incident)
		end
		table.sort(list, function(a: Incident, b: Incident): boolean
			return a.id < b.id
		end)
		for _, incident in list do
			if not incident.closed then
				tickIncident(incident, elapsed)
			end
		end
	end
	if hudAccumulator >= 1 / PursuitConfig.HudRate then
		hudAccumulator = 0
		sendHud()
	end
	if scheduleAccumulator >= Schedule.interval then
		scheduleAccumulator = 0
		schedulePass()
	end
end

--------------------------------------------------------------------------
-- Remotes and lifecycle
--------------------------------------------------------------------------

local function onRespond(player: Player, id: number, accepted: boolean)
	local incident = incidents[id]
	if not incident then
		return
	end
	if accepted then
		accept(incident, player)
	elseif incident.offeredTo == player then
		decline(incident, player)
	end
end

local function onLeave(player: Player, id: number)
	local incident = activeOf[player]
	if incident and incident.id == id then
		detach(incident, player)
		publish(incident, true)
	end
end

local function onAction(player: Player, id: number, action: string)
	local incident = activeOf[player]
	if not incident or incident.id ~= id then
		return
	end
	local state = incident.state
	local userId = player.UserId
	local events: { PursuitTypes.Event } = {}
	local _done: boolean
	if action == "pulse" then
		_done, events = PursuitLogic.pulse(state, userId)
	elseif action == "dart" then
		_done, events = PursuitLogic.dart(state, userId)
	elseif action == "boost" then
		_done, events = PursuitLogic.boost(state, userId)
	elseif action == "secure" then
		if PursuitLogic.secure(state, userId) then
			DispatchService.ack(player, "secure", info(incident, player))
		end
	elseif action == "warning" or action == "citation" then
		_done, events = PursuitLogic.concludeStop(state, userId, action)
	end
	handleEvents(incident, events)
	applyTraffic(incident)
	if not PursuitLogic.isActive(state) then
		close(incident)
	end
end

local function onContact(player: Player, kind: string, targetCarId: number?, _relativeSpeed: number)
	local incident = activeOf[player]
	if not incident or incident.state.mode ~= "pursuit" then
		return
	end
	local time = os.clock()
	if time - (lastContact[player] or -math.huge) < PursuitConfig.Clean.contactCooldown then
		return
	end
	local cframe = VehicleService.getPose(player)
	if not cframe then
		return
	end
	local clean = PursuitConfig.Clean
	local valid = false
	if kind == "world" then
		valid = true
	elseif kind == "suspect" then
		local carId = incident.carId
		local target = if carId and targetCarId == carId then TrafficService.getPose(carId) else nil
		valid = target ~= nil and (target.Position - cframe.Position).Magnitude <= clean.suspectRange
	elseif kind == "traffic" then
		valid = #TrafficService.getCarsNear(cframe.Position, clean.trafficRange) > 0
	end
	if not valid then
		return
	end
	lastContact[player] = time
	incident.passes:cancel(player.UserId)
	handleEvents(incident, PursuitLogic.contact(incident.state, player.UserId, kind))
end

local function onRequestCall(player: Player)
	if not isFree(player) then
		return
	end
	if not scheduler:has(player.UserId) then
		scheduler:add(player.UserId, now())
	end
	local ok = scheduler:request(player.UserId, now())
	if ok then
		DispatchService.ack(player, "request", { callsign = DispatchService.getCallSign(player) })
		tryCall(player)
	end
end

local function onPlayerRemoving(player: Player)
	local incident = activeOf[player]
	if incident then
		detach(incident, player)
		publish(incident, true)
	end
	for _, other in incidents do
		if other.offeredTo == player and not other.closed then
			passOn(other)
		end
	end
	scheduler:remove(player.UserId)
	initiated[player] = nil
	lastContact[player] = nil
end

function IncidentService.Init(_self: any)
	Net.handle("InitiateStop", onInitiateStop)
	Net.on("RespondIncident", onRespond)
	Net.on("LeaveIncident", onLeave)
	Net.on("PursuitAction", onAction)
	Net.on("ReportContact", onContact)
	Net.on("RequestCall", onRequestCall)
	Net.on("ClientReady", function(player: Player)
		local list: { Types.IncidentPublic } = {}
		for _, incident in incidents do
			table.insert(list, IncidentView.public(incident))
		end
		Net.send(player, "IncidentSync", list)
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		scheduler:add(player.UserId, now())
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	TrafficService.CarRemoved:Connect(function(carId: number)
		rolled[carId] = nil
	end)
end

function IncidentService.Start(_self: any)
	for _, player in Players:GetPlayers() do
		scheduler:add(player.UserId, now())
	end
	RunService.Heartbeat:Connect(function(dt: number)
		IncidentService.step(dt)
	end)
end

return IncidentService
