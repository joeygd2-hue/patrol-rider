--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.
-- Minimal behaviour: suspects created through spawnSuspect follow lanes at
-- their desired speed. No ambient traffic, no car following, no replication.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Core.Signal)
local TrafficTypes = require(Shared.Traffic.TrafficTypes)
local WorldData = require(Shared.World.WorldData)

type ServerCar = TrafficTypes.ServerCar

local TrafficService = {
	Priority = 40,
	CarRemoved = Signal.new() :: Signal.Signal<number>,
}

local cars: { [number]: ServerCar } = {}
local nextId = 1

function TrafficService.getCar(id: number): ServerCar?
	return cars[id]
end

-- World pose (on the road surface, facing travel direction) and velocity.
function TrafficService.getPose(id: number): (CFrame?, Vector3?)
	local car = cars[id]
	if not car then
		return nil, nil
	end
	local graph = WorldData.get().graph
	local cframe = graph:sampleCFrame(car.laneId, car.s, car.lateral)
	return cframe, cframe.LookVector * car.speed
end

function TrafficService.getCarsNear(position: Vector3, radius: number): { ServerCar }
	local found: { ServerCar } = {}
	for id, car in cars do
		local cframe = TrafficService.getPose(id)
		if cframe and (cframe.Position - position).Magnitude <= radius then
			table.insert(found, car)
		end
	end
	return found
end

-- Creates (or converts) a suspect car. Returns its id, or nil when no
-- suitable lane was found.
function TrafficService.spawnSuspect(params: TrafficTypes.SuspectParams): number?
	if params.convert and cars[params.convert] then
		local existing = cars[params.convert]
		existing.info.suspect = true
		existing.override = params.override
		return existing.id
	end
	local graph = WorldData.get().graph
	local laneId = graph:randomLane(0.123)
	if not laneId then
		return nil
	end
	local s = graph:length(laneId) * 0.5
	if params.near then
		local hit = graph:nearest(params.near, 4000)
		if hit then
			laneId, s = graph:advance(hit.laneId, hit.s, params.minDistance or 300)
		end
	end
	local id = nextId
	nextId += 1
	local lane = graph:lane(laneId)
	cars[id] = {
		id = id,
		info = {
			id = id,
			body = params.body or 1,
			color = params.color or 1,
			plate = string.format("MC%04d", id),
			personality = "normal",
			suspect = true,
		},
		laneId = laneId,
		s = s,
		lateral = 0,
		speed = lane.speedLimit,
		speedLimit = lane.speedLimit,
		fleeing = false,
		pulledOver = false,
		crashed = false,
		override = params.override,
	}
	return id
end

-- Replaces the behaviour override of a car (nil restores its personality).
function TrafficService.setDriving(id: number, override: TrafficTypes.DrivingOverride?)
	local car = cars[id]
	if car then
		car.override = override
	end
end

-- Starts / stops fleeing. While fleeing the car uses `override` (top speed,
-- aggression, routing) and never yields to signals.
function TrafficService.setFleeing(id: number, fleeing: boolean, override: TrafficTypes.DrivingOverride?)
	local car = cars[id]
	if car then
		car.fleeing = fleeing
		if override then
			car.override = override
		end
	end
end

-- Scales the car's current top speed (pursuit: resolve steps, gadgets). 1 = normal.
function TrafficService.setSpeedFactor(id: number, factor: number)
	local car = cars[id]
	if car then
		local override: TrafficTypes.DrivingOverride = car.override or {}
		override.speedFactor = factor
		car.override = override
	end
end

-- Signals, moves to the shoulder and stops.
function TrafficService.pullOver(id: number)
	local car = cars[id]
	if car then
		car.fleeing = false
		car.pulledOver = true
	end
end

-- Returns a car to ordinary traffic (or removes a spawned suspect).
function TrafficService.release(id: number)
	if cars[id] then
		cars[id] = nil
		TrafficService.CarRemoved:Fire(id)
	end
end

-- Advances the simulation by dt seconds.
function TrafficService.step(dt: number)
	local graph = WorldData.get().graph
	for _, car in cars do
		local lane = graph:lane(car.laneId)
		car.speedLimit = lane.speedLimit
		local desired = lane.speedLimit
		local override = car.override
		if override then
			desired *= override.speedFactor or 1
			if override.maxSpeed then
				desired = math.min(desired, override.maxSpeed)
			end
		end
		if car.pulledOver or car.crashed then
			desired = 0
		end
		local rate = if desired > car.speed then 30 else 60
		car.speed += math.clamp(desired - car.speed, -rate * dt, rate * dt)
		car.laneId, car.s = graph:advance(car.laneId, car.s, car.speed * dt)
	end
end

function TrafficService.Start(_self: any)
	RunService.Heartbeat:Connect(function(dt: number)
		TrafficService.step(math.min(dt, 0.1))
	end)
end

return TrafficService
