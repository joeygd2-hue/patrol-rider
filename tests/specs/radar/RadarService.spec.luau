-- RadarService: RadarLock is recomputed from server state and rejects cars
-- outside the beam, behind the wrong antenna, unknown ids and officers who
-- are not driving.

return function(t)
	local expect = t.expect

	t.it("verifies locks from server poses and rejects out-of-beam cars", function()
		local env = t.newEnv({ side = "server" })
		local CFrame, Vector3 = env.roblox.CFrame, env.roblox.Vector3
		env.require("ReplicatedStorage/Shared/Core/Net").setup()
		local VehicleService = env.require("ServerScriptService/Server/Services/VehicleService")
		local TrafficService = env.require("ServerScriptService/Server/Services/TrafficService")
		local RadarService = env.require("ServerScriptService/Server/Services/RadarService")
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local poses = {}
		VehicleService.getPose = function(player)
			local pose = poses[player]
			if pose then
				return pose.cframe, pose.velocity
			end
			return nil, nil
		end
		TrafficService:Init()
		RadarService:Init()
		RadarService:Start()
		local officer = env.addPlayer("Unit", 5)
		local walker = env.addPlayer("Walker", 6)
		local spawnPoint = nil
		for _, spawn in WorldData.get().plan.spawns do
			if spawn.kind == "Highway" then
				spawnPoint = spawn
				break
			end
		end
		poses[officer] = { cframe = spawnPoint.cframe, velocity = Vector3.zero }
		local carId =
			TrafficService.spawnSuspect({ near = spawnPoint.cframe.Position, minDistance = 300, maxDistance = 600 })
		TrafficService.setDriving(carId, { speedFactor = 1.4 })
		for _ = 1, 60 do
			TrafficService.step(1 / 20)
		end
		local car = TrafficService.getCar(carId)
		local function placeBehind(along: number, lateral: number?)
			local cframe, velocity = TrafficService.getPose(carId)
			poses[officer] = { cframe = cframe * CFrame.new(lateral or 0, 0, along), velocity = velocity }
		end
		local function lock(player, id, antenna)
			env.advance(0.5, 1) -- under the remote's rate limit
			return env.invokeRemote("RadarLock", player, id, antenna)
		end

		-- 200 studs behind, same lane: front antenna confirms the server speed
		placeBehind(200)
		local ok, accepted, speed, overLimit = lock(officer, carId, "front")
		expect(ok).toBe(true)
		expect(accepted).toBe(true)
		expect(speed).toBeNear(car.speed, 1)
		expect(overLimit).toBeNear(car.speed - car.speedLimit, 1)
		local record = RadarService.getLock(officer)
		expect(record.carId).toBe(carId)
		expect(record.antenna).toBe("front")

		-- the same car is behind the rear antenna only when the officer is ahead
		placeBehind(-200)
		ok, accepted = lock(officer, carId, "front")
		expect(accepted).toBe(false)
		ok, accepted, speed = lock(officer, carId, "rear")
		expect(accepted).toBe(true)
		expect(speed).toBeNear(car.speed, 1)

		-- far beyond the range (with the server's tolerance) and far to the side
		placeBehind(1200)
		ok, accepted = lock(officer, carId, "front")
		expect(accepted).toBe(false)
		placeBehind(150, 120)
		ok, accepted = lock(officer, carId, "front")
		expect(accepted).toBe(false)

		-- unknown car, officer not driving, malformed antenna
		placeBehind(200)
		ok, accepted = lock(officer, 4321, "front")
		expect(accepted).toBe(false)
		ok, accepted = lock(walker, carId, "front")
		expect(accepted).toBe(false)
		ok = lock(officer, carId, "sideways")
		expect(ok).toBe(false) -- rejected by the remote validator
		expect(RadarService.verify(officer, carId, "sideways")).toBe(false)

		-- a removed car clears the evidence record
		TrafficService.release(carId)
		expect(RadarService.getLock(officer)).toBeNil()
		expect(env.errors()).toEqual({})
	end)
end
