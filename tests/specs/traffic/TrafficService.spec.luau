-- TrafficService in the harness: population bounds around players,
-- relevancy-filtered and split snapshots, ReportContact validation, the
-- steering API used by incidents, density zones, step cost.

return function(t)
	local expect = t.expect
	local env, TrafficService, VehicleService, ProgressService, TrafficConfig, TrafficCodec, WorldData
	local CFrame, Vector3
	local poses, stages, events

	local function setup()
		env = t.newEnv({ side = "server" })
		CFrame, Vector3 = env.roblox.CFrame, env.roblox.Vector3
		env.require("ReplicatedStorage/Shared/Core/Net").setup()
		TrafficConfig = env.require("ReplicatedStorage/Shared/Config/TrafficConfig")
		TrafficCodec = env.require("ReplicatedStorage/Shared/Traffic/TrafficCodec")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		VehicleService = env.require("ServerScriptService/Server/Services/VehicleService")
		ProgressService = env.require("ServerScriptService/Server/Services/ProgressService")
		TrafficService = env.require("ServerScriptService/Server/Services/TrafficService")
		poses, stages, events = {}, {}, {}
		-- officer cars are placed by the test (no physics offline)
		VehicleService.getPose = function(player)
			local pose = poses[player]
			if pose then
				return pose.cframe, pose.velocity
			end
			return nil, nil
		end
		VehicleService.getEmergency = function(player)
			return stages[player] or 0, "off"
		end
		ProgressService.event = function(player, name, amount)
			table.insert(events, { player = player, name = name, amount = amount })
		end
		TrafficService:Init()
	end

	-- 1: the wide bay straight; 2 and 3: far from it and from each other
	local function highwaySpawn(index: number?): any
		local id = ({ "bay_straight", "loop_north", "bay_south" })[index or 1]
		for _, spawn in WorldData.get().plan.spawns do
			if spawn.id == id then
				return spawn
			end
		end
		return nil
	end

	local function place(player, cframe, velocity)
		poses[player] = { cframe = cframe, velocity = velocity or Vector3.zero }
	end

	local function steps(n: number)
		for _ = 1, n do
			env.advance(1 / 20, 1)
			TrafficService.step(1 / 20)
		end
	end

	local function distanceToCar(id: number, position): number
		local cframe = TrafficService.getPose(id)
		local d = cframe.Position - position
		return math.sqrt(d.X * d.X + d.Z * d.Z)
	end

	t.describe("population", function()
		t.it("fills densely around a player, out of sight, within the cap, and follows the player", function()
			setup()
			local player = env.addPlayer("Unit", 11)
			local spawn = highwaySpawn(1)
			place(player, spawn.cframe)
			local closest = math.huge
			TrafficService.CarAdded:Connect(function(id)
				closest = math.min(closest, distanceToCar(id, spawn.cframe.Position))
			end)
			local maxCars = 0
			for _ = 1, 20 do
				steps(10)
				maxCars = math.max(maxCars, TrafficService.getStats().cars)
			end
			local count = TrafficService.getStats().cars
			print(string.format("population after 10 s: %d cars, closest spawn %.0f studs", count, closest))
			expect(count).toBeGreaterOrEqual(30)
			expect(maxCars).toBeLessOrEqual(TrafficConfig.Service.MaxCars)
			expect(closest).toBeGreaterOrEqual(TrafficConfig.Service.SpawnMinDistance - 1)
			-- the model is overlap-free with the population manager running
			local TrafficCheck = env.require("ReplicatedStorage/Shared/Traffic/TrafficCheck")
			expect((TrafficCheck.overlaps(TrafficService.getModel()))).toBe(0)

			-- the player teleports across the map: old cars go, new ones come
			local far = highwaySpawn(3)
			place(player, far.cframe)
			steps(60)
			for _, car in TrafficService.getCarsNear(spawn.cframe.Position, 600) do
				expect(car).toBeNil() -- nothing left at the old place
			end
			steps(140)
			local near = #TrafficService.getCarsNear(far.cframe.Position, TrafficConfig.Service.DespawnDistance)
			expect(near).toBe(TrafficService.getStats().cars)
			expect(near).toBeGreaterOrEqual(30)

			-- nobody left: the ambient population drains
			poses[player] = nil
			env.removePlayer(player)
			steps(2)
			expect(TrafficService.getStats().cars).toBe(0)
		end)

		t.it("shares the cap between two distant players and honours density zones", function()
			setup()
			local a, b = env.addPlayer("A", 21), env.addPlayer("B", 22)
			local spawnA, spawnB = highwaySpawn(1), highwaySpawn(3)
			place(a, spawnA.cframe)
			place(b, spawnB.cframe)
			local zone = TrafficService.setDensityScale(spawnB.cframe.Position, 3000, 0)
			steps(200)
			local nearA = #TrafficService.getCarsNear(spawnA.cframe.Position, 2200)
			local nearB = #TrafficService.getCarsNear(spawnB.cframe.Position, 2200)
			expect(nearA).toBeGreaterOrEqual(25)
			expect(nearB).toBe(0)
			TrafficService.clearDensityScale(zone)
			steps(200)
			-- cars drive in and out of the circle all the time: the mean of six looks
			nearB = 0
			for _ = 1, 6 do
				nearB += #TrafficService.getCarsNear(spawnB.cframe.Position, 2200) / 6
				steps(50)
			end
			print(
				string.format(
					"two players: %d / %.1f cars",
					#TrafficService.getCarsNear(spawnA.cframe.Position, 2200),
					nearB
				)
			)
			expect(nearB).toBeGreaterOrEqual(20)
			expect(TrafficService.getStats().cars).toBeLessOrEqual(TrafficConfig.Service.MaxCars)
		end)

		t.it("measures the server step cost with 70 cars (harness hint, not engine truth)", function()
			setup()
			local players = {}
			for index = 1, 3 do
				local p = env.addPlayer("U" .. index, 30 + index)
				place(p, highwaySpawn(index).cframe)
				table.insert(players, p)
			end
			steps(300)
			expect(TrafficService.getStats().cars).toBe(TrafficConfig.Service.MaxCars)
			local started = os.clock()
			local n = 200
			steps(n)
			local average = (os.clock() - started) / n * 1000
			print(
				string.format(
					"server step with %d cars: %.3f ms average over %d steps (Lune, interpreted)",
					TrafficService.getStats().cars,
					average,
					n
				)
			)
			expect(average).toBeLessThan(25)
		end)
	end)

	t.describe("replication", function()
		t.it("sends init, spawns, despawns and relevancy-filtered snapshots", function()
			setup()
			local a, b = env.addPlayer("A", 41), env.addPlayer("B", 42)
			local spawnA, spawnB = highwaySpawn(1), highwaySpawn(3)
			place(a, spawnA.cframe)
			place(b, spawnB.cframe)
			steps(100)
			env.fireRemote("ClientReady", a)
			local init = env.lastSent("TrafficInit", a)
			expect(init).toBeTruthy()
			expect(#init.args[1]).toBe(TrafficService.getStats().cars)
			local info = init.args[1][1]
			expect(type(info.plate)).toBe("string")
			expect(info.body).toBeGreaterOrEqual(1)
			-- later spawns / despawns reach the ready client
			env.clearSent()
			steps(40)
			place(a, highwaySpawn(2).cframe)
			steps(40)
			expect(#env.sent("TrafficSpawn", a)).toBeGreaterThan(0)
			expect(#env.sent("TrafficDespawn", a)).toBeGreaterThan(0)
			expect(#env.sent("TrafficSpawn", b)).toBe(0) -- not ready yet

			env.clearSent()
			TrafficService.sendSnapshot(a)
			local packets = env.sent("TrafficSnapshot", a)
			expect(#packets).toBeGreaterOrEqual(1)
			local radius = TrafficConfig.Service.RelevanceRadius
			local seen = 0
			for _, record in packets do
				expect(buffer.len(record.args[1])).toBeLessOrEqual(TrafficConfig.Codec.MaxPacketBytes)
				local packet = TrafficCodec.decode(record.args[1])
				for _, car in packet.cars do
					seen += 1
					expect(distanceToCar(car.id, highwaySpawn(2).cframe.Position)).toBeLessOrEqual(radius + 1)
					local server = TrafficService.getCar(car.id)
					expect(car.laneId).toBe(server.laneId)
					expect(car.s).toBeNear(server.s, 0.2)
				end
			end
			expect(seen).toBeGreaterThan(10)
			-- B's cars (far away) are not in A's snapshot
			for _, car in TrafficService.getCarsNear(spawnB.cframe.Position, 1200) do
				for _, record in packets do
					for _, sent in TrafficCodec.decode(record.args[1]).cars do
						expect(sent.id).never.toBe(car.id)
					end
				end
			end
		end)

		t.it("splits a crowded snapshot into several packets under the budget", function()
			setup()
			TrafficConfig.Service.MaxCars = 120
			TrafficConfig.Service.TargetPerPlayer = 120
			TrafficConfig.Service.RelevanceRadius = 2400
			local a = env.addPlayer("A", 51)
			place(a, highwaySpawn(1).cframe)
			steps(400)
			local count = TrafficService.getStats().cars
			expect(count).toBeGreaterThan(TrafficCodec.MAX_PER_PACKET)
			env.fireRemote("ClientReady", a)
			env.clearSent()
			TrafficService.sendSnapshot(a)
			local packets = env.sent("TrafficSnapshot", a)
			expect(#packets).toBeGreaterOrEqual(2)
			local ids = {}
			local seq = nil
			for index, record in packets do
				expect(buffer.len(record.args[1])).toBeLessOrEqual(TrafficConfig.Codec.MaxPacketBytes)
				local packet = TrafficCodec.decode(record.args[1])
				expect(packet.part).toBe(index)
				expect(packet.parts).toBe(#packets)
				seq = seq or packet.seq
				expect(packet.seq).toBe(seq)
				for _, car in packet.cars do
					expect(ids[car.id]).toBeNil()
					ids[car.id] = true
				end
			end
			print(string.format("crowded snapshot: %d cars in %d packets", count, #packets))
		end)
	end)

	t.describe("contacts", function()
		t.it("crashes a civilian only on a server-validated contact and reports civilian_hit", function()
			setup()
			local player = env.addPlayer("Unit", 61)
			place(player, highwaySpawn(1).cframe)
			steps(100)
			env.fireRemote("ClientReady", player)
			local target = nil
			for id = 1, 65535 do
				local car = TrafficService.getCar(id)
				if car and not car.info.suspect then
					target = car
					break
				end
			end
			expect(target).toBeTruthy()
			local cframe, velocity = TrafficService.getPose(target.id)
			-- far away: rejected
			place(player, cframe * CFrame.new(0, 0, 200), velocity + cframe.LookVector * 40)
			env.fireRemote("ReportContact", player, "traffic", target.id, 40)
			expect(TrafficService.getCar(target.id).crashed).toBe(false)
			-- close but no relative speed on the server: rejected (client lied)
			place(player, cframe * CFrame.new(0, 0, 18), velocity)
			env.fireRemote("ReportContact", player, "traffic", target.id, 60)
			expect(TrafficService.getCar(target.id).crashed).toBe(false)
			-- bogus ids and kinds are ignored
			env.fireRemote("ReportContact", player, "traffic", 65000, 60)
			env.fireRemote("ReportContact", player, "world", nil, 60)
			expect(#events).toBe(0)
			-- a real rear-end at 40 studs/s
			env.advance(1, 1) -- rate limit refill
			place(player, cframe * CFrame.new(0, 0, 18), velocity + cframe.LookVector * 40)
			env.clearSent()
			env.fireRemote("ReportContact", player, "traffic", target.id, 40)
			expect(TrafficService.getCar(target.id).crashed).toBe(true)
			expect(#events).toBe(1)
			expect(events[1].name).toBe("civilian_hit")
			-- reported once, and the flag change is replicated reliably
			env.fireRemote("ReportContact", player, "traffic", target.id, 40)
			expect(#events).toBe(1)
			steps(2)
			local flagsSent = env.lastSent("TrafficFlags", player)
			expect(flagsSent).toBeTruthy()
			expect(flagsSent.args[1]).toBe(target.id)
			expect(bit32.band(flagsSent.args[2], 16)).toBe(16)
			-- it stops and is cleared after its lifetime
			steps(200)
			expect(TrafficService.getCar(target.id).speed).toBeLessThan(0.5)
			env.advance(TrafficConfig.Service.CrashedLifetime + 1, 1)
			steps(1)
			expect(TrafficService.getCar(target.id)).toBeNil()
		end)
	end)

	t.describe("steering API", function()
		t.it("spawns, flees, scales, pulls over, bolts and releases suspects", function()
			setup()
			local player = env.addPlayer("Unit", 71)
			local spawn = highwaySpawn(1)
			place(player, spawn.cframe)
			steps(20)
			local removed = {}
			TrafficService.CarRemoved:Connect(function(id)
				table.insert(removed, id)
			end)
			local id =
				TrafficService.spawnSuspect({ near = spawn.cframe.Position, minDistance = 300, maxDistance = 700 })
			expect(id).toBeTruthy()
			local car = TrafficService.getCar(id)
			expect(car.info.suspect).toBe(true)
			local d = distanceToCar(id, spawn.cframe.Position)
			expect(d).toBeBetween(240, 900)

			-- fleeing at a top speed; setSpeedFactor scales that top speed
			local model = TrafficService.getModel()
			TrafficService.setFleeing(id, true, { maxSpeed = 200, aggression = 1, routeBias = "highway" })
			steps(2)
			expect(car.fleeing).toBe(true)
			local slot = nil
			for s = 1, model.capacity do
				if model.active[s] and model.laneId[s] == car.laneId and model.s[s] == car.s then
					slot = s
				end
			end
			expect(slot).toBeTruthy()
			expect(model.desiredSpeed(slot)).toBeNear(200, 25) -- turn connectors may cap it
			TrafficService.setSpeedFactor(id, 0.5)
			steps(1)
			expect(model.desiredSpeed(slot)).toBeLessOrEqual(100 + 1e-6)
			TrafficService.setSpeedFactor(id, 1)
			-- the incident workaround path: resending the profile keeps working
			TrafficService.setFleeing(id, true, { maxSpeed = 150, aggression = 1 })
			steps(1)
			expect(model.desiredSpeed(slot)).toBeLessOrEqual(150 + 1e-6)

			-- a new top speed alone keeps the route and a move under way
			TrafficService.setFleeing(id, true, { maxSpeed = 150, aggression = 1, routeBias = "highway" })
			steps(1)
			expect(TrafficService.maneuver(id, { kind = "run", seconds = 3, side = 0, power = 30 })).toBe(true)
			TrafficService.setTopSpeed(id, 170)
			steps(3)
			expect(model.override[slot].maxSpeed).toBe(170)
			expect(model.override[slot].routeBias).toBe("highway")
			expect(car.override).toBe(model.override[slot])
			expect(model.maneuver[slot]).toBeTruthy()
			local road = TrafficService.getRoad(id)
			expect(type(road.exitCuts)).toBe("number")
			-- unknown cars are ignored
			TrafficService.setTopSpeed(999999, 100)
			expect(TrafficService.maneuver(999999, { kind = "run", seconds = 1, side = 0 })).toBe(false)
			expect(TrafficService.getRoad(999999)).toBeNil()

			-- pull over: indicator, shoulder, stop, hazards
			TrafficService.pullOver(id)
			local sawIndicator = false
			for _ = 1, 400 do
				steps(1)
				if bit32.band(model.flags[slot], 4) ~= 0 then
					sawIndicator = true
				end
				if car.pulledOver then
					break
				end
			end
			expect(sawIndicator).toBe(true)
			expect(car.pulledOver).toBe(true)
			expect(car.fleeing).toBe(false)
			expect(car.speed).toBeLessThan(0.5)
			expect(car.lateral).toBeGreaterThan(4)
			expect(bit32.band(model.flags[slot], 8 + 32)).toBe(8 + 32)

			-- a stopped driver who bolts
			TrafficService.setFleeing(id, true, { maxSpeed = 180 })
			steps(1)
			expect(car.pulledOver).toBe(false)
			expect(bit32.band(model.flags[slot], 8)).toBe(0)
			steps(100)
			expect(car.speed).toBeGreaterThan(20)

			-- pulled over again, then released: a spawned suspect leaves the world
			TrafficService.pullOver(id)
			steps(300)
			TrafficService.release(id)
			expect(TrafficService.getCar(id)).toBeNil()
			expect(removed[#removed]).toBe(id)

			-- a converted ambient car returns to traffic
			local ambient = nil
			for other = 1, 65535 do
				local c = TrafficService.getCar(other)
				if c and not c.info.suspect then
					ambient = c
					break
				end
			end
			local converted = TrafficService.spawnSuspect({ convert = ambient.id, override = { speedFactor = 1.5 } })
			expect(converted).toBe(ambient.id)
			expect(ambient.info.suspect).toBe(true)
			TrafficService.setDriving(ambient.id, { speedFactor = 1.3, weave = 0.5 })
			expect(ambient.override.speedFactor).toBe(1.3)
			TrafficService.pullOver(ambient.id)
			steps(5)
			TrafficService.release(ambient.id)
			expect(TrafficService.getCar(ambient.id)).toBe(ambient)
			expect(ambient.info.suspect).toBe(false)
			expect(ambient.override).toBeNil()
			steps(1)
			expect(ambient.pulledOver).toBe(false)
			expect(env.errors()).toEqual({})
		end)

		t.it("reuses ids first-in first-out and answers radius queries", function()
			setup()
			local player = env.addPlayer("Unit", 81)
			local spawn = highwaySpawn(1)
			place(player, spawn.cframe)
			local first = TrafficService.spawnSuspect({ near = spawn.cframe.Position, minDistance = 300 })
			TrafficService.release(first)
			local second = TrafficService.spawnSuspect({ near = spawn.cframe.Position, minDistance = 300 })
			expect(second).never.toBe(first)
			steps(60)
			local near = TrafficService.getCarsNear(spawn.cframe.Position, 1000)
			for _, car in near do
				expect(distanceToCar(car.id, spawn.cframe.Position)).toBeLessOrEqual(1000)
			end
			local total = 0
			for id = 1, 65535 do
				local car = TrafficService.getCar(id)
				if car and distanceToCar(id, spawn.cframe.Position) <= 1000 then
					total += 1
				end
			end
			expect(#near).toBe(total)
		end)
	end)
end
