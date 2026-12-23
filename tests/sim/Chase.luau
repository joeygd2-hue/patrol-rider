--[[
	Chase — a whole pursuit offline: the real map, the real TrafficModel with
	traffic around, the real PursuitLogic, and an officer made of a few numbers
	(reaction, following gap, concentration, the car's speed / acceleration /
	braking). Used by tools/pursuit/chase.luau and the pursuit specs to see how
	hard a suspect is to catch.

	Not a driving simulator: the officer follows the line the suspect drove,
	late by its reaction time, slows for corners, dodges traffic and can miss
	an exit. Compare results with each other, not with a real lap time.
]]

local Chase = {}
Chase.__index = Chase

local DT = 1 / 20
local NETWORK = 0.15 -- what a player sees of the suspect is this old, seconds
local CAR_LENGTH = 17.5
local CAR_WIDTH = 7
local CORNER_GRIP = 66 -- studs/s²: an officer uses 1.9 g of the car's 2.1 to 3 in a bend
local BRAKING = 70 -- studs/s²: 2 g of the car's 2.3 or more
local CRASH = 0.4 -- share of the speed left after running into a civilian car
local ACT_LATE = 0.35 -- seconds a warned driver still needs

-- reaction: seconds; gap: studs centre to centre the driver aims for;
-- drift: how far that aim wanders; lapse: chance per second of half a second
-- of not looking; cues: how much of a warning on the HUD this driver uses.
Chase.Skills = {
	expert = { reaction = 0.22, gap = 42, drift = 4, lapse = 0.0, cues = 1.0 },
	good = { reaction = 0.32, gap = 50, drift = 10, lapse = 0.02, cues = 0.9 },
	average = { reaction = 0.45, gap = 62, drift = 18, lapse = 0.05, cues = 0.6 },
	beginner = { reaction = 0.65, gap = 80, drift = 28, lapse = 0.09, cues = 0.3 },
}

local function flat(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

-- options: seed, difficulty, car (catalog id), skill (name), kind (incident
-- id), traffic (cars), startLevel
function Chase.new(env: any, options: any): any
	local r = function(path: string): any
		return env.require("ReplicatedStorage/Shared/" .. path)
	end
	local self = setmetatable({}, Chase)
	self.env = env
	self.Vector3 = env.roblox.Vector3
	self.CFrame = env.roblox.CFrame
	self.PursuitLogic = r("Pursuit/PursuitLogic")
	self.PursuitObserver = r("Pursuit/PursuitObserver")
	self.SuspectDriver = r("Pursuit/SuspectDriver")
	self.Incidents = r("Config/Incidents")
	self.graph = r("World/WorldData").get().graph
	local TrafficModel = r("Traffic/TrafficModel")
	local Rng = r("Core/Rng")

	local seed = options.seed or 1
	self.rng = Rng.new(seed * 7919 + 13)
	self.skill = Chase.Skills[options.skill or "good"]
	self.def = self.Incidents.get(options.kind or "speeding")
	self.difficulty = options.difficulty or 1
	local car = r("Config/VehicleCatalog").get(options.car or "sentinel")
	self.topSpeed = car.topSpeed
	-- a(v) = a0 * (1 - (v / vmax)^2) reaches 60 mph in the card's time
	local sixty = 95.8 / car.topSpeed
	self.launch = car.topSpeed * 0.5 * math.log((1 + sixty) / (1 - sixty)) / car.zeroToSixty
	self.braking = BRAKING

	self.fleeTop = self.Incidents.fleeTopSpeed(self.difficulty, car.topSpeed)
	self.state = self.PursuitLogic.new({
		difficulty = self.difficulty,
		topSpeed = self.fleeTop,
		rng = Rng.new(seed * 31 + 5),
		style = options.style or self.SuspectDriver.pickStyle(Rng.new(seed * 101 + 3), self.difficulty, self.def.id),
	})
	self.tactics = options.tactics ~= false
	self.appliedLevel = 0
	self.appliedFactor = -1
	self.appliedCommand = 0

	if not self.tactics then
		self.state.driver.pause = math.huge -- just drives, as before
		self.state.driver.exitPause = math.huge
	end

	-- traffic: the suspect on the main road, others around it
	local model = TrafficModel.new(self.graph, { seed = seed })
	self.model = model
	local info = model.info
	local start
	repeat
		start = self.graph:randomLane(self.rng:NextNumber(), function(lane: any): boolean
			return info.spawnable[lane.id] and lane.class == "Highway"
		end)
	until start and self.graph:length(start) > 700
	local s = self.rng:Range(300, self.graph:length(start) - 300)
	self.slot = model.add({ laneId = start, s = s, personality = "aggressive" })
	self.wanted = options.traffic or 42
	self:fillTraffic(300, 1400)

	self.wrongWay = false
	self.trail = {} -- { u, x, y, z, dx, dz, lane, s, lat }
	self.trailFirst = 1
	self.trailLength = 0
	self.time = 0
	self.officer = {
		u = 0,
		v = model.speed[self.slot],
		offset = 0,
		side = 0,
		wander = 0,
		blind = 0,
		stuck = 0,
		sawMove = 0,
		warned = false,
		warnedAt = 0,
		contactAt = -10,
	}
	self.history = {}
	self.log = {}
	self.stats = { contacts = 0, traffic = 0, missed = 0, exits = 0, pressure = 0, maxGap = 0 }
	return self
end

function Chase:fillTraffic(near: number, far: number)
	local model, graph = self.model, self.graph
	local info = model.info
	local px, pz = model.posX[self.slot], model.posZ[self.slot]
	-- cars far away disappear, new ones come (like TrafficService)
	local gone = {}
	for k = 1, model.count() do
		local i = model.slots[k]
		if i ~= self.slot and flat(model.posX[i] - px, model.posZ[i] - pz) > 2100 then
			table.insert(gone, i)
		end
	end
	for _, i in gone do
		model.remove(i)
	end
	for _ = 1, 40 do
		if model.count() > self.wanted then
			break
		end
		local laneId = graph:randomLane(self.rng:NextNumber(), function(lane: any): boolean
			local p = lane.points[1]
			return info.spawnable[lane.id] and flat(p.X - px, p.Z - pz) < far + graph:length(lane.id)
		end)
		if laneId then
			local s = self.rng:Range(20, graph:length(laneId) - 20)
			local position = graph:sample(laneId, s)
			local distance = flat(position.X - px, position.Z - pz)
			if distance > near and distance < far and model.isFree(position, 45) then
				model.add({ laneId = laneId, s = s })
			end
		end
	end
end

-- Position, direction and lane of the driven line at distance u.
function Chase:at(u: number): any
	local trail = self.trail
	local low, high = self.trailFirst, #trail
	if u <= trail[low].u then
		return trail[low]
	end
	while high - low > 1 do
		local mid = (low + high) // 2
		if trail[mid].u <= u then
			low = mid
		else
			high = mid
		end
	end
	local a, b = trail[low], trail[high]
	local t = if b.u > a.u then math.clamp((u - a.u) / (b.u - a.u), 0, 1) else 0
	return {
		u = u,
		x = a.x + (b.x - a.x) * t,
		y = a.y + (b.y - a.y) * t,
		z = a.z + (b.z - a.z) * t,
		dx = a.dx,
		dz = a.dz,
		lane = a.lane,
		s = a.s + (u - a.u),
		lat = a.lat,
	}
end

-- Highest speed for the bends of the next `look` studs.
function Chase:cornerSpeed(u: number, v: number): number
	local best = math.huge
	local last = self.trail[#self.trail].u
	for step = 0, 5 do
		local ahead = step * 25
		local a = u + ahead
		if a + 25 > last then
			break
		end
		local p, q = self:at(a), self:at(a + 25)
		local turn = math.abs(math.atan2(p.dx * q.dz - p.dz * q.dx, p.dx * q.dx + p.dz * q.dz))
		if turn > 0.01 then
			local corner = math.sqrt(CORNER_GRIP * 25 / turn)
			-- still time to brake for it
			best = math.min(best, math.sqrt(corner * corner + 2 * self.braking * 0.8 * ahead))
		end
	end
	return best
end

function Chase:stepOfficer(suspectU: number, suspectV: number)
	local o, skill, rng, model = self.officer, self.skill, self.rng, self.model
	if o.stuck > 0 then
		o.stuck -= DT
		o.v = 0
		return
	end
	if o.blind > 0 then
		o.blind -= DT
	elseif rng:NextNumber() < skill.lapse * DT then
		o.blind = 0.5
	end
	o.wander += (rng:Range(-1, 1) * skill.drift * 2 - o.wander) * DT * 0.8

	-- what the driver knows is old by the network plus the reaction
	-- (less for a move the HUD announced and this driver noticed)
	local lag = NETWORK + skill.reaction
	local driver = self.state.driver
	if driver.moves ~= o.sawMove then
		o.sawMove = driver.moves
		o.warned = rng:NextNumber() < skill.cues
		o.warnedAt = self.time
	end
	local warned = o.warned and driver.stage ~= "idle" and self.time - o.warnedAt > ACT_LATE
	if warned then
		lag = NETWORK + 0.1
	end
	local delay = math.floor(lag / DT + 0.5)
	local seen = self.history[math.max(1, #self.history - delay)]
	local seenGap = seen.u + seen.v * lag * 0.9 - o.u
	local wanted = skill.gap + o.wander
	if self.state.arrestOpen then
		wanted = math.min(wanted, 52) -- closing in to finish it
	end
	if warned and driver.move == "brake" then
		wanted += 15 -- off the throttle
	end
	local acc
	if o.blind > 0 then
		acc = 0
	else
		acc = 1.1 * (seenGap - wanted) + 2.2 * (seen.v - o.v)
		if seen.braking then
			acc -= 25 -- brake lights
		end
	end
	local best = self.launch * (1 - (o.v / self.topSpeed) ^ 2)
	acc = math.clamp(acc, -self.braking, best)
	local corner = self:cornerSpeed(o.u, o.v)
	if o.v > corner then
		acc = -self.braking
	end

	-- traffic on the line: go around it, else brake
	local here = self:at(o.u)
	local rx, rz = -here.dz, here.dx
	local px, pz = here.x + rx * o.offset, here.z + rz * o.offset
	local blocked, blockedLeft, blockedRight = false, false, false
	local hit = false
	for k = 1, model.count() do
		local i = model.slots[k]
		if i ~= self.slot then
			local ox, oz = model.posX[i] - px, model.posZ[i] - pz
			local along = ox * here.dx + oz * here.dz
			if along > -30 and along < 260 and math.abs(model.posY[i] - here.y) < 12 then
				local side = ox * rx + oz * rz
				local sameWay = model.dirX[i] * here.dx + model.dirZ[i] * here.dz
				local closing = o.v - model.speed[i] * sameWay
				if math.abs(along) < CAR_LENGTH and math.abs(side) < CAR_WIDTH - 1 then
					hit = true
				end
				local look = math.max(24, closing * (skill.reaction + 0.75) + 20)
				if along < look and along > -20 then
					if math.abs(side) < CAR_WIDTH + 1.5 and along > 0 then
						blocked = true
					elseif side < 0 and side > -21 then
						blockedLeft = true
					elseif side > 0 and side < 21 then
						blockedRight = true
					end
				end
			end
		end
	end
	local target = 0
	if o.blind <= 0 then
		if blocked then
			if not blockedLeft then
				target = o.offset - 9
			elseif not blockedRight then
				target = o.offset + 9
			else
				target = o.offset
				acc = -self.braking
			end
		elseif blockedLeft and o.offset > 0 or blockedRight and o.offset < 0 then
			target = o.offset -- still beside a car: stay out
		end
	else
		target = o.offset
	end
	target = math.clamp(target, -16, 16)
	o.offset += math.clamp(target - o.offset, -18 * DT, 18 * DT)

	self:watchExit(lag)
	o.v = math.max(0, o.v + acc * DT)
	o.u += o.v * DT
	if hit and self.time - o.contactAt > 1.5 then
		o.contactAt = self.time
		o.v *= CRASH
		self.stats.traffic += 1
		self:record(self.PursuitLogic.contact(self.state, 1, "traffic"))
	end
	if o.u > suspectU - CAR_LENGTH and o.u < suspectU + CAR_LENGTH and math.abs(o.offset) < CAR_WIDTH then
		if self.time - o.contactAt > 0.6 then
			self.stats.contacts += 1
			self:record(self.PursuitLogic.contact(self.state, 1, "suspect"))
		end
		o.contactAt = self.time
		o.u = suspectU - CAR_LENGTH
		o.v = math.min(o.v, suspectV * 0.92)
	end
end

-- The suspect just crossed into an exit lane: can this officer still make it?
-- Decided once, from where the officer is when it reacts.
function Chase:watchExit(lag: number)
	local o, model = self.officer, self.model
	local lane = model.laneId[self.slot]
	local onExit = model.info.exitLane[lane]
	if onExit and not self.onExit then
		self.stats.exits += 1
		if self.state.visual ~= "solid" and self.rng:NextNumber() < 0.5 then
			self.wrongWay = true -- it left the road while nobody saw it
		end
		local gore = self.trailLength + self.graph:length(lane) - model.s[self.slot]
		self.exitAt = { time = self.time + lag, gore = gore }
	end
	self.onExit = onExit
	local exit = self.exitAt
	if exit and self.wrongWay and o.u > exit.gore then
		self.exitAt, self.wrongWay = nil, false
		self.stats.missed += 1
		o.stuck = 15 -- drives on along the highway, then thinks again
		o.u = exit.gore
	elseif exit and not self.wrongWay and self.time >= exit.time then
		self.exitAt = nil
		-- it takes 0.6 s to get across, and a driver on the brakes gains room
		if o.u + o.v * 0.6 - 0.5 * self.braking * 0.36 > exit.gore then
			self.stats.missed += 1
			o.stuck = 5 -- stopping, backing up
			o.u = exit.gore
		end
	end
end

function Chase:record(events: { any })
	for _, event in events do
		table.insert(self.log, { time = self.time, event = event })
	end
end

function Chase:count(kind: string, label: string?): number
	local n = 0
	for _, entry in self.log do
		if entry.event.kind == kind and (label == nil or entry.event.label == label) then
			n += 1
		end
	end
	return n
end

-- What IncidentService.applyTraffic does.
function Chase:applyTraffic()
	local state, model = self.state, self.model
	if state.phase == "Stopping" or not self.PursuitLogic.isActive(state) then
		if not self.pulled then
			self.pulled = true
			model.pullOver(self.slot)
		end
		return
	end
	local factor = state.speedFactor
	if self.pulled or state.level ~= self.appliedLevel then
		local fresh = self.pulled or self.appliedLevel == 0
		self.pulled = false
		self.appliedLevel, self.appliedFactor = state.level, factor
		model.setOverride(
			self.slot,
			self.Incidents.fleeProfile(self.def, state.level, self.fleeTop * factor, self.difficulty)
		)
		if fresh then
			model.setFleeing(self.slot, true)
		end
	elseif math.abs(factor - self.appliedFactor) > 1e-3 then
		self.appliedFactor = factor
		model.setTopSpeed(self.slot, self.fleeTop * factor)
	end
	local driver = state.driver
	if driver.commandSeq ~= self.appliedCommand then
		self.appliedCommand = driver.commandSeq
		local started = model.begin(self.slot, driver.command)
		self.stats.begun = (self.stats.begun or 0) + (if started then 1 else 0)
	end
end

function Chase:step(index: number)
	local model, slot, trail, state = self.model, self.slot, self.trail, self.state
	local officer = self.officer
	-- the officer as traffic sees it
	model.clearObstacles()
	-- (one that missed an exit is somewhere else, not on the suspect's line)
	if #trail > 1 and officer.stuck <= 0 then
		local here = self:at(officer.u)
		model.addObstacle(here.lane, here.s, here.lat + officer.offset, officer.v, 3, CAR_LENGTH)
	end
	self.time += DT
	model.step(DT, 1000 + self.time)

	local x, y, z = model.posX[slot], model.posY[slot], model.posZ[slot]
	local last = trail[#trail]
	self.trailLength += if last then flat(x - last.x, z - last.z) else 0
	table.insert(trail, {
		u = self.trailLength,
		x = x,
		y = y,
		z = z,
		dx = model.dirX[slot],
		dz = model.dirZ[slot],
		lane = model.laneId[slot],
		s = model.s[slot],
		lat = model.lateral[slot],
	})
	table.insert(self.history, { u = self.trailLength, v = model.speed[slot], braking = model.acc[slot] < -8 })
	if #trail < 3 then
		officer.u = self.trailLength - self.skill.gap
		return
	end
	self:stepOfficer(self.trailLength, model.speed[slot])
	if index % 40 == 0 then
		self:fillTraffic(650, 1400)
	end
	if index % 2 ~= 0 then
		return
	end

	-- 10 Hz: the server's pursuit tick
	local here = self:at(officer.u)
	local V, C = self.Vector3, self.CFrame
	local offset = officer.offset
	local officerPosition = V.new(here.x - here.dz * offset, here.y, here.z + here.dx * offset)
	local officerDirection = V.new(here.dx, 0, here.dz)
	local suspectPosition = V.new(x, y, z)
	local suspectDirection = V.new(model.dirX[slot], 0, model.dirZ[slot])
	local gap = (officerPosition - suspectPosition).Magnitude
	-- city blocks hide a suspect that is more than a corner away
	local straight = officerDirection:Dot(suspectDirection)
	local sight = gap < 520 and (straight > 0.35 or gap < 180)
	local observation = self.PursuitObserver.observe(
		1,
		C.lookAt(officerPosition, officerPosition + officerDirection),
		officerDirection * officer.v,
		C.lookAt(suspectPosition, suspectPosition + suspectDirection),
		suspectDirection * model.speed[slot],
		sight
	)
	self:record(self.PursuitLogic.step(state, DT * 2, {
		position = suspectPosition,
		speed = model.speed[slot],
		covered = false,
		road = if self.tactics then model.road(slot) else nil,
	}, { observation }))
	if state.phase == "Stopping" then
		self.PursuitLogic.secure(state, 1)
	end
	local me = state.officers[1]
	if me.weight > 0 then
		self.stats.pressure += DT * 2
	end
	self.stats.maxGap = math.max(self.stats.maxGap, gap)
	self:applyTraffic()
end

-- Runs the pursuit until it ends or `seconds` have passed.
function Chase:run(seconds: number?): any
	local state = self.state
	self.PursuitLogic.attach(state, 1)
	self:record(self.PursuitLogic.engage(state, 1, nil))
	self:applyTraffic()
	for index = 1, math.floor((seconds or 420) / DT) do
		self:step(index)
		if not self.PursuitLogic.isActive(state) then
			break
		end
	end
	return {
		outcome = state.outcome or "running",
		time = self.time,
		pressure = self.stats.pressure / self.time,
		contacts = self.stats.contacts,
		traffic = self.stats.traffic,
		missed = self.stats.missed,
		maxGap = self.stats.maxGap,
		losses = state.visualLosses,
		exits = self.stats.exits,
		moves = state.driver.moves,
		beaten = state.driver.beaten,
		slips = self:count("slip"),
		style = state.driver.style,
		level = state.peakLevel,
	}
end

return Chase
