--[[
	PursuitSim — drives PursuitLogic with synthetic officer observations.
	Test helper (not a spec). Load with t.load("specs/pursuit/PursuitSim").

	The suspect is a point on a straight road whose speed follows
	topSpeed * state.speedFactor with the same accelerate / brake limits as
	the lane agents (30 / 60 studs/s^2). Officers are "policies": functions
	returning the observation the server would have measured this step, or
	nil for "no pose" (not driving).

		local sim = PursuitSim.new(PursuitLogic, Rng, Vector3, { difficulty = 1, topSpeed = 190, seed = 3 })
		sim:officer(1, PursuitSim.tail(40))
		sim:start(1)                -- suspect flees
		sim:run(120)                -- until 120 s have passed or the incident ends
]]

local PursuitSim = {}
PursuitSim.__index = PursuitSim

local ACCELERATION = 30
local BRAKING = 60

-- Policy: sit `along` studs behind (and `lateral` to the side), matching speed.
function PursuitSim.tail(along: number, lateral: number?): (sim: any) -> any
	return function(sim: any): any
		return {
			along = along,
			lateral = lateral or 0,
			relativeSpeed = 0,
			speed = sim.suspectSpeed,
			lineOfSight = true,
		}
	end
end

-- Policy: in view but with no line of sight (behind a building).
function PursuitSim.hidden(along: number): (sim: any) -> any
	return function(sim: any): any
		return { along = along, lateral = 0, relativeSpeed = 0, speed = sim.suspectSpeed, lineOfSight = false }
	end
end

function PursuitSim.new(PursuitLogic: any, Rng: any, Vector3: any, options: any): any
	local self = setmetatable({}, PursuitSim)
	self.PursuitLogic = PursuitLogic
	self.Vector3 = Vector3
	self.state = PursuitLogic.new({
		difficulty = options.difficulty or 1,
		topSpeed = options.topSpeed or 190,
		rng = Rng.new(options.seed or 1),
		stopFleeChance = options.stopFleeChance,
		config = options.config,
		style = options.style,
	})
	self.road = options.road -- what the suspect's driver sees (nil: open road)
	if options.tactics == false then
		self.state.driver.pause = math.huge -- no evasive moves: exact arithmetic
		self.state.driver.exitPause = math.huge
		self.state.driver.breakPause = math.huge
	end
	self.time = 0
	self.suspectX = 0
	self.suspectSpeed = options.suspectSpeed or 0
	self.fixedSpeed = nil -- set to pin the suspect's speed
	self.covered = false
	self.policies = {}
	self.order = {}
	self.log = {} -- { time, event }
	self.pressSecure = options.pressSecure ~= false
	return self
end

function PursuitSim:officer(id: number, policy: any)
	if self.policies[id] == nil then
		table.insert(self.order, id)
	end
	self.policies[id] = policy
end

function PursuitSim:record(events: { any })
	for _, event in events do
		table.insert(self.log, { time = self.time, event = event })
	end
end

-- Attaches every officer and starts the pursuit (no compliance roll).
function PursuitSim:start(startLevel: number?)
	for _, id in self.order do
		self.PursuitLogic.attach(self.state, id)
	end
	self.suspectSpeed = self.state.topSpeed * 0.9
	self:record(self.PursuitLogic.engage(self.state, self.order[1], startLevel))
end

function PursuitSim:step(dt: number)
	local state = self.state
	local target = if state.mode == "pursuit" then state.topSpeed * state.speedFactor else self.suspectSpeed
	if state.mode == "stop" then
		target = 0
	end
	if self.fixedSpeed then
		self.suspectSpeed = self.fixedSpeed
	elseif target > self.suspectSpeed then
		self.suspectSpeed = math.min(target, self.suspectSpeed + ACCELERATION * dt)
	else
		self.suspectSpeed = math.max(target, self.suspectSpeed - BRAKING * dt)
	end
	self.suspectX += self.suspectSpeed * dt
	self.time += dt

	local observations = {}
	for _, id in self.order do
		local policy = self.policies[id]
		local sample = policy and policy(self)
		if sample then
			sample.id = id
			if sample.distance == nil then
				sample.distance = math.sqrt(sample.along * sample.along + sample.lateral * sample.lateral)
			end
			table.insert(observations, sample)
		end
	end
	local suspect = {
		position = self.Vector3.new(self.suspectX, 0, 0),
		speed = self.suspectSpeed,
		covered = self.covered,
		road = self.road,
	}
	local events = self.PursuitLogic.step(state, dt, suspect, observations)
	self:record(events)
	if self.pressSecure and state.mode == "pursuit" and state.phase == "Stopping" then
		for _, id in self.order do
			self.PursuitLogic.secure(state, id)
		end
	end
	return events
end

-- Runs until `seconds` have passed or the incident ended. Returns true when it ended.
function PursuitSim:run(seconds: number, dt: number?): boolean
	local stepDt = dt or 0.1
	local steps = math.floor(seconds / stepDt + 0.5)
	for _ = 1, steps do
		if not self.PursuitLogic.isActive(self.state) then
			return true
		end
		self:step(stepDt)
	end
	return not self.PursuitLogic.isActive(self.state)
end

-- Times at which events of `kind` (optionally with a matching field) happened.
function PursuitSim:times(kind: string, field: string?, value: any): { number }
	local found = {}
	for _, entry in self.log do
		if entry.event.kind == kind and (field == nil or entry.event[field] == value) then
			table.insert(found, entry.time)
		end
	end
	return found
end

function PursuitSim:count(kind: string, field: string?, value: any): number
	return #self:times(kind, field, value)
end

-- A compact, comparable transcript of everything that happened.
function PursuitSim:transcript(): string
	local lines = {}
	for _, entry in self.log do
		local event = entry.event
		table.insert(
			lines,
			string.format(
				"%.1f %s %s %s %s %s",
				entry.time,
				event.kind,
				tostring(event.officer),
				tostring(event.level or event.value),
				tostring(event.asset or event.label),
				tostring(event.phase)
			)
		)
	end
	return table.concat(lines, "\n")
end

return PursuitSim
