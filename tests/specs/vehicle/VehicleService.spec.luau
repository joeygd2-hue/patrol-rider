-- VehicleService (server) and the pure MotionValidator.

return function(t)
	local expect = t.expect

	t.describe("MotionValidator", function()
		local env = t.newEnv({ side = "server" })
		local V = env.require("ReplicatedStorage/Shared/Vehicle/MotionValidator")
		local TOP = 250

		-- drives a straight line at `speed` for `seconds` sampled at 10 Hz;
		-- `tweak(i, sample)` may alter a sample. Returns the first reason.
		local function drive(speed: number, seconds: number, tweak: ((number, any) -> ())?): string?
			local track = V.newTrack()
			local config = V.config(TOP)
			local z = 0
			for i = 0, math.floor(seconds * 10) do
				local sample = { now = i * 0.1, x = 0, y = 5, z = z, vx = 0, vy = 0, vz = -speed, spin = 0 }
				if tweak then
					tweak(i, sample)
				end
				local reason = V.check(
					track,
					config,
					sample.now,
					sample.x,
					sample.y,
					sample.z,
					sample.vx,
					sample.vy,
					sample.vz,
					sample.spin
				)
				if reason then
					return reason
				end
				z -= speed * 0.1
			end
			return nil
		end

		t.it("accepts honest driving up to the governed speed plus margin", function()
			expect(drive(TOP, 30)).toBeNil()
			expect(drive(TOP * 1.15 + 15, 30)).toBeNil()
		end)

		t.it("tolerates single spikes (a ram, a kerb launch)", function()
			expect(drive(150, 20, function(i, s)
				if i % 40 == 20 then
					s.vz = -TOP * 1.6 -- one over-speed sample every 4 s
					s.spin = 50
				end
			end)).toBeNil()
		end)

		t.it("trips on sustained over-speed", function()
			expect(drive(TOP * 1.5, 5)).toBe("overspeed")
		end)

		t.it("trips on a teleport", function()
			expect(drive(100, 5, function(i, s)
				if i == 20 then
					s.x = 3000
				end
			end)).toBe("teleport")
		end)

		t.it("trips at once on NaN or infinity", function()
			expect(drive(100, 1, function(i, s)
				if i == 3 then
					s.vx = 0 / 0
				end
			end)).toBe("nonfinite")
			expect(drive(100, 1, function(i, s)
				if i == 3 then
					s.y = math.huge
				end
			end)).toBe("nonfinite")
		end)

		-- What the server sees of a client at `speed`: the true position,
		-- except that replication stalls (position and velocity stay as they
		-- were) for `stall` seconds every `every` seconds. 60 s at 10 Hz.
		local function stalls(speed: number, stall: number, every: number): string?
			local track = V.newTrack()
			local config = V.config(speed)
			for i = 0, 600 do
				local now = i * 0.1
				local phase = now % every
				local seen = if phase < stall then now - phase else now
				local reason = V.check(track, config, now, 0, 5, -speed * seen, 0, 0, -speed, 0)
				if reason then
					return reason
				end
			end
			return nil
		end

		t.it("does not mistake replication stalls at very high speed for teleports", function()
			-- before 2026-12-22 a 0.3 s stall every second reset an honest car at
			-- 400 studs/s; the travel the stall held back is now credited
			for _, speed in { 250, 330, 420, 470 } do
				for _, stall in { 0.2, 0.3, 0.5, 0.9 } do
					expect(stalls(speed, stall, 1.1)).toBeNil()
				end
			end
		end)

		t.it("credits a stall once: repeated jumps ahead of the reported speed still trip", function()
			local jump = 0
			expect(drive(200, 10, function(i, s)
				if i > 0 and i % 3 == 0 then
					jump += 160 -- 160 extra studs every 0.3 s = 530 studs/s too fast
				end
				s.z -= jump
			end)).toBe("teleport")
			-- a parked car that claims a speed cannot save up more than a second of travel
			local track, config = V.newTrack(), V.config(TOP)
			for i = 0, 100 do
				expect(V.check(track, config, i * 0.1, 0, 5, 0, 0, 0, -TOP, 0)).toBeNil()
			end
			expect(V.check(track, config, 10.1, 0, 5, -2000, 0, 0, -TOP, 0)).toBe("teleport")
		end)

		t.it("trips on impossible repeated acceleration", function()
			local speed = 0
			expect(drive(0, 5, function(_, s)
				speed += 40 -- 400 studs/s² of horizontal gain, but under top speed
				speed = math.min(speed, 150)
				if speed >= 150 then
					speed = 0
				end
				s.vz = -speed
			end)).toBe("acceleration")
		end)

		t.it("ignores samples during a grace period", function()
			local track = V.newTrack()
			local config = V.config(TOP)
			V.check(track, config, 0, 0, 0, 0, 0, 0, 0, 0)
			V.grace(track, 0, 1)
			expect(V.check(track, config, 0.1, 5000, 0, 0, 0, 0, 0, 0)).toBeNil()
			expect(V.check(track, config, 1.2, 5000, 0, 0, 0, 0, 0, 0)).toBeNil()
		end)
	end)

	t.describe("VehicleService", function()
		local env, Service, GameConfig, Vector3, CFrame, player

		local function boot(autoDeploy: boolean?)
			env = t.newEnv({ side = "server" })
			GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			GameConfig.Debug.AutoDeploy = autoDeploy == true
			Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
			env.boot()
			Service = env.require("ServerScriptService/Server/Services/VehicleService")
			player = env.addPlayer("Rookie", 502)
			env.advance(0.1, 2)
		end

		local function deploy(): any
			local ok, errorCode = Service.deploy(player, "sentinel", nil)
			expect(errorCode).toBeNil()
			expect(ok).toBe(true)
			return Service.getVehicle(player)
		end

		t.it("deploys after the world is ready, seats the character and assigns ownership", function()
			boot()
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			player:LoadCharacter()
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			local seated
			humanoid.Seated:Connect(function(active, seat)
				seated = active and seat
			end)
			local model = deploy()
			expect(WorldService.isReady()).toBe(true)
			env.flush()
			expect(seated).toBe(model:FindFirstChild(GameConfig.VehicleParts.Seat))
			expect(model.PrimaryPart:GetNetworkOwner()).toBe(player)
			expect(Service.getVehicleId(player)).toBe("sentinel")
			-- at ride height above the first start bay, facing its direction
			local spawn = WorldService.getSpawn(nil).cframe
			local catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local pivot = model:GetPivot()
			local comHeight = catalog.get("sentinel").chassis.geometry.comHeight
			expect((pivot.Position - (spawn * CFrame.new(0, comHeight, 0)).Position).Magnitude).toBeLessThan(0.01)
			expect(pivot.LookVector:Dot(spawn.LookVector)).toBeGreaterThan(0.999)
			local pose, velocity = Service.getPose(player)
			expect(pose).toBeTruthy()
			expect(velocity.Magnitude).toBe(0)
		end)

		t.it("gives every player their own spot: 14 deploys at once never overlap", function()
			boot()
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local first = env.require("ServerScriptService/Server/Services/WorldService").getSpawn(nil).cframe
			local players = { player }
			for i = 1, 13 do
				table.insert(players, env.addPlayer("Unit" .. i, 600 + i))
			end
			env.advance(0.1, 2)
			local roots = {}
			for _, p in players do
				local ok, errorCode = Service.deploy(p, "sentinel", nil)
				expect(errorCode).toBeNil()
				expect(ok).toBe(true)
				table.insert(roots, Service.getVehicle(p).PrimaryPart)
			end
			local block
			for _, candidate in WorldData.get().plan.blocks do
				block = if candidate.kind == "Staging" then candidate else block
			end
			local pad = CFrame.new(block.center) * CFrame.Angles(0, block.rotation, 0)
			local size = env.require("ReplicatedStorage/Shared/Config/WorldConfig").Staging
			size = Vector3.new(size.width, 0, size.depth)
			for i, a in roots do
				expect(a.CFrame.LookVector:Dot(first.LookVector)).toBeGreaterThan(0.999)
				-- on the start lot
				local spot = pad:PointToObjectSpace(a.CFrame.Position)
				expect(math.abs(spot.X) < size.X / 2 and math.abs(spot.Z) < size.Z / 2).toBe(true)
				for j = i + 1, #roots do
					local offset = a.CFrame:PointToObjectSpace(roots[j].CFrame.Position)
					-- clear by more than a car's width or a car's length
					expect(math.abs(offset.X) > 7.5 or math.abs(offset.Z) > 20).toBe(true)
				end
			end
		end)

		t.it("queues behind a named spawn and next to a car already on the recovery spot", function()
			boot()
			local a = deploy()
			local other = env.addPlayer("Second", 777)
			env.advance(0.1, 2)
			local id = "bay_straight"
			expect((Service.deploy(player, "sentinel", id))).toBe(true)
			expect((Service.deploy(other, "sentinel", id))).toBe(true)
			a = Service.getVehicle(player).PrimaryPart
			local b = Service.getVehicle(other).PrimaryPart
			expect(a.CFrame:PointToObjectSpace(b.CFrame.Position).Z).toBeNear(25, 0.1) -- behind
			b.Parent:PivotTo(a.CFrame * CFrame.new(3, 6, 0))
			env.fireRemote("RequestRecover", other)
			-- clear by more than a car's width or a car's length
			local offset = a.CFrame:PointToObjectSpace(b.CFrame.Position)
			expect(math.abs(offset.X) > 7.5 or math.abs(offset.Z) > 20).toBe(true)
		end)

		t.it("puts the officer back on the staging area when they leave the road", function()
			boot()
			player:LoadCharacter()
			deploy()
			local plan = env.require("ReplicatedStorage/Shared/World/WorldData").get().plan
			local home = env.require("ReplicatedStorage/Shared/World/Build/Staging").home(plan)
			player.Character:PivotTo(env.roblox.CFrame.new(3000, 5, 3000))
			env.fireRemote("RequestDespawn", player)
			expect(Service.getVehicle(player)).toBeNil()
			expect((player.Character:GetPivot().Position - home.Position).Magnitude).toBeLessThan(6)
		end)

		t.it("refuses unknown and unowned vehicles", function()
			boot()
			expect(select(2, Service.deploy(player, "nope", nil))).toBe("unknown_vehicle")
			expect(select(2, Service.deploy(player, "apex", nil))).toBe("not_owned")
		end)

		t.it("auto-deploys the active vehicle once profile and character are ready", function()
			boot(true)
			expect(Service.getVehicle(player)).toBeNil()
			player:LoadCharacter()
			env.advance(1 / 60, 120) -- the world builds over ~45 frames first
			local model = Service.getVehicle(player)
			expect(model).toBeTruthy()
			expect(model:GetAttribute(GameConfig.VehicleAttributes.VehicleId)).toBe("sentinel")
		end)

		t.it("sets emergency lights, siren tones and horn from validated remotes", function()
			boot()
			local model = deploy()
			env.fireRemote("SetEmergency", player, 3, "yelp")
			expect(Service.getEmergency(player)).toBe(3)
			expect(select(2, Service.getEmergency(player))).toBe("yelp")
			env.fireRemote("SetEmergency", player, 2, "yelp")
			expect(select(2, Service.getEmergency(player))).toBe("off")
			env.fireRemote("SetEmergency", player, 3, "airraid")
			expect(Service.getEmergency(player)).toBe(2) -- unknown tone rejected
			env.fireRemote("SetHorn", player, true)
			expect(model:GetAttribute(GameConfig.VehicleAttributes.Horn)).toBe(true)
			expect(model:GetAttribute(GameConfig.VehicleAttributes.TurnSignal)).toBe("off")
			env.fireRemote("SetTurnSignal", player, "left")
			expect(model:GetAttribute(GameConfig.VehicleAttributes.TurnSignal)).toBe("left")
			for _, bad in { "both", 1, true } do
				env.fireRemote("SetTurnSignal", player, bad)
				expect(model:GetAttribute(GameConfig.VehicleAttributes.TurnSignal)).toBe("left")
			end
		end)

		t.it("recovers onto the nearest lane, upright and at rest", function()
			boot()
			local model = deploy()
			local root = model.PrimaryPart
			local start = root.CFrame
			model:PivotTo(start * CFrame.new(9, 6, 0) * CFrame.Angles(0, 0, math.rad(170)))
			root.AssemblyLinearVelocity = Vector3.new(30, 0, 0)
			env.fireRemote("RequestRecover", player)
			local frame = root.CFrame
			expect(frame.UpVector.Y).toBeGreaterThan(0.95)
			expect(root.AssemblyLinearVelocity.Magnitude).toBe(0)
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local hit = WorldData.get().graph:nearest(frame.Position, 20)
			expect(hit).toBeTruthy()
			expect(hit.distance).toBeLessThan(0.5)
		end)

		t.it("validates motion: honest cruising passes, over-speed and teleports are reset", function()
			boot()
			local model = deploy()
			local root = model.PrimaryPart
			local violations = {}
			Service.Violation:Connect(function(p, reason)
				table.insert(violations, reason)
			end)
			env.advance(0.1, 20) -- spawn grace
			-- honest: moves as fast as its velocity says, at the governed speed
			local speed = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog").get("sentinel").topSpeed
			for _ = 1, 100 do
				root.AssemblyLinearVelocity = root.CFrame.LookVector * speed
				root.CFrame = root.CFrame + root.CFrame.LookVector * speed * 0.1
				env.advance(0.1)
			end
			expect(#violations).toBe(0)
			-- cheat: 3x top speed
			for _ = 1, 20 do
				if #violations > 0 then
					break
				end
				root.AssemblyLinearVelocity = root.CFrame.LookVector * speed * 3
				root.CFrame = root.CFrame + root.CFrame.LookVector * speed * 0.3
				env.advance(0.1)
			end
			env.flush()
			expect(violations[1]).toBe("overspeed")
			expect(root:GetNetworkOwner()).toBeNil()
			expect(root.AssemblyLinearVelocity.Magnitude).toBe(0)
		end)

		t.it("trips at once on a NaN velocity", function()
			boot()
			local model = deploy()
			local reasons = {}
			Service.Violation:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			env.advance(0.1, 20)
			model.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0 / 0, 0, 0)
			env.advance(0.1, 2)
			env.flush()
			expect(reasons[1]).toBe("nonfinite")
		end)

		t.it("cleans up when the player leaves or dies", function()
			boot()
			local removed = 0
			Service.Removed:Connect(function()
				removed += 1
			end)
			player:LoadCharacter()
			local model = deploy()
			env.signal(player.Character:FindFirstChildOfClass("Humanoid"), "Died"):Fire()
			env.flush()
			expect(Service.getVehicle(player)).toBeNil()
			expect(model.Parent).toBeNil()
			deploy()
			env.removePlayer(player)
			env.flush()
			expect(Service.getVehicle(player)).toBeNil()
			expect(removed).toBe(2)
		end)
	end)
end
