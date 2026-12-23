-- Client TrafficController: views from reliable remotes, dead reckoning,
-- loss / reorder tolerance, smooth correction, pooled models with culling
-- and a low-graphics cap, bulk moves, lamps, contact reports.

return function(t)
	local expect = t.expect
	local env, TrafficController, TrafficCodec, TrafficConfig, VehicleController, ProfileController, WorldData
	local CFrame, Vector3, Instance
	local graph, laneId
	local settings

	local function setup()
		env = t.newEnv({ side = "client" })
		CFrame, Vector3, Instance = env.roblox.CFrame, env.roblox.Vector3, env.roblox.Instance
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		for name, def in RemoteDefs.defs do
			local className = if def.kind == "Function"
				then "RemoteFunction"
				elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
		env.addPlayer("Driver", 7)
		TrafficCodec = env.require("ReplicatedStorage/Shared/Traffic/TrafficCodec")
		TrafficConfig = env.require("ReplicatedStorage/Shared/Config/TrafficConfig")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		VehicleController = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/VehicleController")
		ProfileController = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
		TrafficController = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/TrafficController")
		settings = {}
		ProfileController.getSetting = function(key)
			return settings[key]
		end
		VehicleController.getModel = function()
			return nil
		end
		TrafficController:Init()
		TrafficController:Start()
		graph = WorldData.get().graph
		laneId = t.load("specs/map/support/Stretch").find(graph, { lanes = 3, length = 4000 })[2]
	end

	local function info(id: number, body: number?, color: number?): any
		return {
			id = id,
			body = body or 1,
			color = color or 1,
			plate = "1AB" .. id,
			personality = "normal",
			suspect = false,
		}
	end

	local function record(id: number, s: number, speed: number, extra: any?): any
		local r =
			{ id = id, laneId = laneId, s = s, lateral = 0, speed = speed, accel = 0, flags = 0, lateralVelocity = 0 }
		for k, v in extra or {} do
			r[k] = v
		end
		return r
	end

	local function send(records: { any }, time: number?)
		for _, packet in TrafficCodec.encode(records, #records, time or env.serverTime(), 1) do
			env.receive("TrafficSnapshot", packet)
		end
	end

	-- A local patrol car model at a lane position.
	local function localCar(s: number, lateral: number?, velocity: any?): any
		local model = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "Chassis"
		root.Size = Vector3.new(6.6, 4, 17.5)
		root.CFrame = graph:sampleCFrame(laneId, s, lateral or 0)
		root.AssemblyLinearVelocity = velocity or Vector3.zero
		root.Parent = model
		model.PrimaryPart = root
		model.Parent = env.workspace
		VehicleController.getModel = function()
			return model
		end
		return model
	end

	local function laneDistance(view, s0: number): number
		local hit = graph:nearest(view.cframe.Position, 30, view.cframe.LookVector)
		return hit.s - s0
	end

	t.describe("mesh traffic (synthetic civ_ pack)", function()
		local Packs = t.load("specs/vehicle/support/PackFixture")
		local ready = Packs.load()

		t.it("near cars swap to the mesh, far ones keep the simple car, lamps and collider keep working", function()
			expect(ready).toBe(true)
			setup()
			local roblox = require("@lune/roblox")
			local Civilian = env.require("ReplicatedStorage/Shared/Config/CivilianVehicles")
			local sedan = Civilian.indexOf("sedan")
			Packs.install(env, "civ_sedan")
			localCar(100, 12)
			env.receive("TrafficInit", { info(1, sedan, 6), info(2, sedan, 2) })
			send({ record(1, 160, 0, { flags = 1 }), record(2, 800, 0) })
			env.advance(1 / 60, 90)
			send({ record(1, 160, 0, { flags = 1 }), record(2, 800, 0) })
			env.advance(1 / 60, 60)
			local near, far = TrafficController.getCar(1), TrafficController.getCar(2)
			local function meshes(model)
				local out = {}
				for _, d in model:GetDescendants() do
					if d:IsA("MeshPart") then
						out[d.Name] = d
						table.insert(out, d)
					end
				end
				return out
			end
			local parts = meshes(near.model)
			expect(#meshes(far.model)).toBe(0)
			expect(#parts).toBeGreaterThan(6)
			expect(#parts).toBeLessOrEqual(10)
			print(string.format("[measure] traffic mesh car: %d mesh parts + collider + plate", #parts))
			-- collider kept, invisible, still the primary part
			expect(near.model.PrimaryPart.CanCollide).toBe(true)
			expect(near.model.PrimaryPart.LocalTransparencyModifier).toBe(1)
			expect(parts.Body.Color).toEqual(Civilian.colors[6].color)
			expect(parts.Body.Anchored).toBe(true)
			-- brake flag lights the mesh lamp
			local Codec = TrafficCodec.flagsToTable(1)
			expect(parts.BrakeL.Material == roblox.Enum.Material.Neon).toBe(Codec.braking == true)
			-- the mesh moves with the car
			local rel = near.cframe:PointToObjectSpace(parts.BrakeR.CFrame.Position)
			expect(rel.Z).toBeNear(9.3, 0.1)
			expect(rel.X).toBeGreaterThan(0.5)
			-- driving away brings the simple car back
			VehicleController.getModel().PrimaryPart.CFrame = graph:sampleCFrame(laneId, 1100, 12)
			env.advance(1 / 60, 60)
			local model = TrafficController.getCar(1).model
			if model then
				expect(#meshes(model)).toBe(0)
				expect(model.PrimaryPart.LocalTransparencyModifier).toBe(0)
			end
		end)
	end)

	t.describe("views", function()
		t.it("tracks init, spawn, despawn and reliable flags", function()
			setup()
			local added, removed = 0, {}
			TrafficController.CarAdded:Connect(function()
				added += 1
			end)
			TrafficController.CarRemoved:Connect(function(id)
				table.insert(removed, id)
			end)
			env.receive("TrafficInit", { info(1), info(2), info(3) })
			expect(#TrafficController.getCars()).toBe(3)
			env.receive("TrafficSpawn", info(4))
			env.receive("TrafficDespawn", 2)
			expect(#TrafficController.getCars()).toBe(3)
			expect(TrafficController.getCar(2)).toBeNil()
			expect(removed[1]).toBe(2)
			expect(added).toBe(4)
			env.receive("TrafficFlags", 3, 8 + 16)
			expect(TrafficController.getCar(3).flags.crashed).toBe(true)
			expect(TrafficController.getCar(3).flags.hazards).toBe(true)
			-- a fresh init replaces the set
			env.receive("TrafficInit", { info(4), info(9) })
			expect(#TrafficController.getCars()).toBe(2)
			expect(TrafficController.getCar(1)).toBeNil()
		end)
	end)

	t.describe("dead reckoning", function()
		t.it("extrapolates along the lane, caps extrapolation, and ignores stale packets", function()
			setup()
			env.receive("TrafficInit", { info(1) })
			send({ record(1, 100, 100) })
			env.advance(1 / 60, 1)
			local view = TrafficController.getCar(1)
			expect(laneDistance(view, 100)).toBeNear(100 / 60, 0.6)
			expect(view.speed).toBeNear(100, 0.01)
			expect(view.laneId).toBe(laneId)
			env.advance(1 / 60, 29) -- 0.5 s
			expect(laneDistance(view, 100)).toBeNear(50, 1)
			-- packets lost for 3 s: it holds after MaxExtrapolation
			env.advance(1 / 60, 150)
			local held = laneDistance(view, 100)
			expect(held).toBeNear(100 * TrafficConfig.Client.MaxExtrapolation, 2)
			env.advance(1 / 60, 30)
			expect(laneDistance(view, 100)).toBeNear(held, 0.01)

			-- a newer state, then a reordered older one: the older is ignored
			local now = env.serverTime()
			send({ record(1, 500, 80) }, now)
			send({ record(1, 300, 80) }, now - 0.3)
			expect(TrafficController.getStats().stale).toBe(1)
			env.advance(1 / 60, 90)
			expect(laneDistance(view, 500)).toBeGreaterThan(0)
		end)

		t.it("blends small corrections smoothly and snaps large ones", function()
			setup()
			env.receive("TrafficInit", { info(1) })
			send({ record(1, 200, 0) })
			env.advance(1 / 60, 10)
			local view = TrafficController.getCar(1)
			local before = view.cframe.Position
			-- the server says it is 6 studs further: no visible jump
			send({ record(1, 206, 0) })
			env.advance(1 / 60, 1)
			local jump = (view.cframe.Position - before).Magnitude
			expect(jump).toBeLessThan(2)
			env.advance(1 / 60, 90)
			expect(laneDistance(view, 206)).toBeNear(0, 0.2)
			-- a large error (teleport) snaps immediately
			send({ record(1, 900, 0) })
			env.advance(1 / 60, 1)
			expect(laneDistance(view, 900)).toBeNear(0, 0.5)
		end)

		t.it("turns smoothly into a lane change", function()
			setup()
			env.receive("TrafficInit", { info(1) })
			send({ record(1, 200, 100, { lateral = -14, lateralVelocity = 4.5 }) })
			env.advance(1 / 60, 30)
			local view = TrafficController.getCar(1)
			local _, direction = graph:sample(laneId, 250)
			local look = view.cframe.LookVector
			local right = Vector3.new(-direction.Z, 0, direction.X)
			-- heading points slightly to the right of the lane while moving right
			expect(look:Dot(right)).toBeGreaterThan(0.01)
			expect(look:Dot(right)).toBeLessThan(0.2)
		end)
	end)

	t.describe("models", function()
		t.it("pools models near the player, caps them, follows graphics settings and moves them in bulk", function()
			setup()
			localCar(600)
			local infos, records = {}, {}
			for id = 1, 60 do
				infos[id] = info(id, 1, 1 + id % 4)
				records[id] = record(id, 40 + id * 25, 90)
			end
			env.receive("TrafficInit", infos)
			send(records)
			env.advance(1 / 60, 2)
			local stats = TrafficController.getStats()
			expect(stats.models).toBe(TrafficConfig.Client.MaxModels)
			local folder = env.workspace:FindFirstChild("Traffic")
			expect(folder).toBeTruthy()
			expect(#folder:GetChildren()).toBe(TrafficConfig.Client.MaxModels)
			-- model pivots follow the views; velocity is set for collisions
			env.advance(1 / 60, 5)
			for _, view in TrafficController.getCars() do
				if view.model then
					local pivot = view.model:GetPivot()
					expect((pivot.Position - view.cframe.Position).Magnitude).toBeLessThan(0.05)
					expect((view.model.PrimaryPart.AssemblyLinearVelocity - view.velocity).Magnitude).toBeLessThan(0.05)
					expect(view.model.PrimaryPart.Anchored).toBe(true)
				end
			end
			-- low graphics
			settings.graphicsLow = true
			env.advance(TrafficConfig.Client.CullInterval + 0.05, 1)
			expect(TrafficController.getStats().models).toBe(TrafficConfig.Client.MaxModelsLow)
			-- despawned cars return their model to the pool and it is reused
			local created = TrafficController.getStats().created
			for id = 1, 60 do
				env.receive("TrafficDespawn", id)
			end
			expect(#folder:GetChildren()).toBe(0)
			for id = 61, 70 do
				env.receive("TrafficSpawn", info(id, 1, 1 + id % 4))
			end
			local again = {}
			for id = 61, 70 do
				table.insert(again, record(id, 400 + (id - 61) * 30, 90))
			end
			send(again)
			env.advance(TrafficConfig.Client.CullInterval + 0.05, 1)
			expect(TrafficController.getStats().models).toBe(10)
			expect(TrafficController.getStats().created).toBe(created)
			-- far away cars get no model
			VehicleController.getModel = function()
				local m = Instance.new("Model")
				local p = Instance.new("Part")
				p.CFrame = CFrame.new(1e5, 0, 1e5)
				p.Parent = m
				m.PrimaryPart = p
				return m
			end
			env.advance(TrafficConfig.Client.CullInterval + 0.05, 1)
			expect(TrafficController.getStats().models).toBe(0)
			expect(env.errors()).toEqual({})
		end)

		t.it("drives both brake lamps of the civilian model", function()
			setup()
			localCar(300)
			env.require("StarterPlayer/StarterPlayerScripts/Client/CarMesh/TrafficMeshes").DISTANCE = 0 -- no mesh cars
			env.receive("TrafficInit", { info(1) })
			send({ record(1, 400, 0, { flags = 1 }) })
			env.advance(TrafficConfig.Client.CullInterval + 0.05, 2)
			local view = TrafficController.getCar(1)
			expect(view.model).toBeTruthy()
			local left = view.model:FindFirstChild("BrakeL", true)
			local right = view.model:FindFirstChild("BrakeR", true)
			expect(left).toBeTruthy()
			expect(right).toBeTruthy()
			expect(left.Material).toBe(env.roblox.Enum.Material.Neon)
			expect(right.Material).toBe(env.roblox.Enum.Material.Neon)
			send({ record(1, 400, 0, { flags = 0 }) })
			env.advance(1 / 60, 1)
			expect(left.Material).toBe(env.roblox.Enum.Material.SmoothPlastic)
			expect(right.Material).toBe(env.roblox.Enum.Material.SmoothPlastic)
		end)

		t.it("reports contact with the local vehicle once per cooldown", function()
			setup()
			env.receive("TrafficInit", { info(5) })
			send({ record(5, 400, 0) })
			local _, direction = graph:sample(laneId, 400)
			localCar(400 - 14, 0, direction * 40) -- overlapping the car's rear at 40 studs/s
			env.advance(TrafficConfig.Client.CullInterval + 0.05, 2)
			env.advance(1 / 60, 3)
			local fired = env.fired("ReportContact")
			expect(#fired).toBe(1)
			expect(fired[1].args[1]).toBe("traffic")
			expect(fired[1].args[2]).toBe(5)
			expect(fired[1].args[3]).toBeNear(40, 1)
			env.advance(1 / 60, 10)
			expect(#env.fired("ReportContact")).toBe(1)
			-- far apart: nothing
			env.clearFired()
			localCar(100)
			env.advance(2, 1)
			expect(#env.fired("ReportContact")).toBe(0)
		end)
	end)
end
