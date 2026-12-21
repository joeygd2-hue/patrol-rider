--!strict
--[[
	RadarService — the authoritative radar reading.

	RadarLock(carId, antenna) is answered from SERVER state only: the
	officer's car pose (VehicleService.getPose) and the traffic car's pose and
	lane limit (TrafficService). A car outside the beam, behind the wrong
	antenna, cross traffic or parked is rejected, whatever the client showed.
	The verified lock is remembered as the evidence record for stops.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local RadarConfig = require(Shared.Config.RadarConfig)
local RadarMath = require(Shared.Radar.RadarMath)
local TrafficService = require(script.Parent.TrafficService)
local VehicleService = require(script.Parent.VehicleService)

export type LockRecord = {
	carId: number,
	antenna: string,
	speed: number, -- studs/s, server measured
	overLimit: number, -- studs/s over the lane limit
	time: number, -- workspace:GetServerTimeNow()
	position: Vector3, -- where the car was
}

local RadarService = {
	Priority = 100,
}

local locks: { [Player]: LockRecord } = {}

-- Recomputes a radar reading of `carId` from the officer's `antenna` on
-- server state. Returns ok, measured speed (studs/s), over-limit (studs/s).
-- Does not yield.
function RadarService.verify(player: Player, carId: number, antenna: string): (boolean, number?, number?)
	if antenna ~= "front" and antenna ~= "rear" then
		return false, nil, nil
	end
	local patrol, patrolVelocity = VehicleService.getPose(player)
	local car = TrafficService.getCar(carId)
	local cframe, velocity = TrafficService.getPose(carId)
	if not patrol or not car or not cframe or not velocity then
		return false, nil, nil
	end
	local contact = RadarMath.measure(patrol, patrolVelocity or Vector3.zero, antenna, {
		id = carId,
		position = cframe.Position,
		velocity = velocity,
		speedLimit = car.speedLimit,
	}, { rangeFactor = RadarConfig.Server.RangeFactor, widthPadding = RadarConfig.Server.WidthPadding })
	if not contact then
		return false, nil, nil
	end
	locks[player] = {
		carId = carId,
		antenna = antenna,
		speed = contact.speed,
		overLimit = contact.overLimit,
		time = workspace:GetServerTimeNow(),
		position = cframe.Position,
	}
	return true, contact.speed, contact.overLimit
end

-- The last verified lock of a player (evidence for a stop), or nil.
function RadarService.getLock(player: Player): LockRecord?
	return locks[player]
end

function RadarService.Init(_self: any)
	Net.handle("RadarLock", function(player: Player, carId: number, antenna: string)
		return RadarService.verify(player, carId, antenna)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		locks[player] = nil
	end)
end

function RadarService.Start(_self: any)
	TrafficService.CarRemoved:Connect(function(carId: number)
		for player, record in locks do
			if record.carId == carId then
				locks[player] = nil
			end
		end
	end)
end

return RadarService
