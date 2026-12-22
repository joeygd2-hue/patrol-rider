-- Odometer (pure) and the distance VehicleService adds up on the server.

return function(t)
	local expect = t.expect
	local TuningStub = t.load("sim/TuningStub")

	t.describe("Odometer", function()
		local env = t.newEnv({ side = "server" })
		local Odometer = env.require("ReplicatedStorage/Shared/Vehicle/Odometer")

		t.it("converts studs to miles at the world scale", function()
			expect(Odometer.miles(Odometer.STUDS_PER_MILE)).toBe(1)
			expect(Odometer.STUDS_PER_MILE).toBeNear(1609.344 / 0.28, 1e-9)
			-- a minute at 60 mph is a mile
			local Units = env.require("ReplicatedStorage/Shared/Core/Units")
			expect(Odometer.miles(Units.fromMph(60) * 60)).toBeNear(1, 1e-6)
		end)

		t.it("keeps the total, and a trip that can be reset", function()
			local state = Odometer.new(1000)
			expect(Odometer.add(state, 250)).toBe(250)
			expect(state.total).toBe(1250)
			expect(state.trip).toBe(250)
			Odometer.resetTrip(state)
			Odometer.add(state, 10)
			expect(state.total).toBe(1260)
			expect(state.trip).toBe(10)
		end)

		t.it("ignores a parked car's noise and bad numbers", function()
			local state = Odometer.new(0 / 0)
			for _, studs in { 0.01, 0, -50, 0 / 0, math.huge } do
				expect(Odometer.add(state, studs)).toBe(0)
			end
			expect(state.total).toBe(0)
			expect(Odometer.new(-5).total).toBe(0)
		end)

		t.it("the attribute has hundredths and never runs ahead", function()
			expect(Odometer.attribute(Odometer.STUDS_PER_MILE * 12.3499)).toBe(12.34)
			expect(Odometer.attribute(Odometer.STUDS_PER_MILE * 12.35)).toBe(12.35)
		end)
	end)

	t.describe("distance on the server", function()
		local env, Service, Data, Vector3, CFrame, player, model, root
		local position

		local function boot(stub: boolean?)
			env = t.newEnv({ side = "server" })
			if stub then
				TuningStub.install(env)
			end
			local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			GameConfig.Debug.AutoDeploy = false
			Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
			env.boot()
			Service = env.require("ServerScriptService/Server/Services/VehicleService")
			Data = env.require("ServerScriptService/Server/Services/DataService")
			player = env.addPlayer("Rookie", 502)
			env.advance(0.1, 2)
			expect((Service.deploy(player, "sentinel", nil))).toBe(true)
			model = Service.getVehicle(player)
			root = model.PrimaryPart
			position = root.CFrame.Position
			env.advance(0.1, 20) -- past the grace period after the spawn
		end

		-- `speed` as reported, `moves` as it really moves, 10 Hz
		local function drive(seconds: number, speed: number, moves: number?)
			for _ = 1, math.floor(seconds * 10 + 0.5) do
				position += Vector3.new(0, 0, -(moves or speed) * 0.1)
				root.CFrame = CFrame.new(position.X, position.Y, position.Z)
				root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
				env.advance(0.1, 1)
			end
		end

		-- the harness does not raise attribute signals by itself
		local function fit(stage: number)
			model:SetAttribute("Tune_engine", stage)
			model.AttributeChanged:Fire("Tune_engine")
		end

		local function odometer(): number
			return Data.getProfile(player).vehicles.sentinel.odometer
		end

		t.it("adds the driven distance to the car, its attribute and the career stats", function()
			boot()
			expect(model:GetAttribute("OdometerMiles")).toBe(0)
			drive(21, 100)
			local studs = odometer()
			expect(studs).toBeBetween(1500, 2110) -- reported every 5 s
			expect(model:GetAttribute("OdometerMiles")).toBeNear(studs / (1609.344 / 0.28), 0.011)
			Service.despawn(player) -- the rest goes in when the car leaves
			expect(odometer()).toBeNear(2100, 25)
			expect(Data.getProfile(player).stats.distance).toBeNear(odometer(), 1e-6)
			-- the next deployment carries on from there
			expect((Service.deploy(player, "sentinel", nil))).toBe(true)
			expect(Service.getVehicle(player):GetAttribute("OdometerMiles")).toBeNear(2100 / (1609.344 / 0.28), 0.02)
		end)

		t.it("records the top speed held for a second, not a spike or a false reading", function()
			boot()
			drive(6, 150)
			drive(0.3, 200) -- a moment downhill
			drive(3, 120)
			drive(3, 180, 90) -- claims 180, covers 90
			Service.despawn(player)
			local best = Data.getProfile(player).stats.top_speed
			expect(best).toBeBetween(140, 151)
		end)

		t.it("saves the last metres when the player leaves", function()
			boot()
			drive(2, 100)
			expect(odometer()).toBe(0) -- not reported yet
			local profile = Data.getProfile(player)
			env.removePlayer(player)
			env.advance(0.1, 5)
			expect(profile.vehicles.sentinel.odometer).toBeNear(200, 25)
		end)

		t.it("pays nothing for standing still, shaking the car or being moved by the server", function()
			boot()
			drive(6, 0)
			expect(odometer()).toBe(0)
			-- 20 studs to and fro every sample with no speed to explain it
			for i = 1, 60 do
				local shift = if i % 2 == 0 then 0 else 20
				root.CFrame = CFrame.new(position.X + shift, position.Y, position.Z)
				root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				env.advance(0.1, 1)
			end
			expect(odometer()).toBe(0)
			Service.recover(player)
			env.advance(0.1, 60)
			expect(odometer()).toBe(0)
		end)

		t.it("a claimed speed the car does not travel at adds only the real distance", function()
			boot()
			drive(11, 150, 40)
			Service.despawn(player)
			expect(odometer()).toBeLessThan(11 * 40 + 20)
		end)

		t.it("accepts the higher speed of a tuned car, also when the part is fitted later", function()
			boot(true)
			local violations = 0
			Service.Violation:Connect(function()
				violations += 1
			end)
			local top = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog").get("sentinel").topSpeed
			fit(4) -- +120 % power: 1.30 x the top speed
			position = root.CFrame.Position
			for speed = 0, top * 1.3, 15 do
				drive(0.1, speed)
			end
			drive(10, top * 1.3)
			expect(violations).toBe(0)
			fit(0)
			drive(10, top * 1.45)
			expect(violations).toBeGreaterThan(0)
		end)

		t.it("the solid chassis does not bounce", function()
			boot()
			expect(root.CustomPhysicalProperties.Elasticity).toBe(0)
			expect(root.CustomPhysicalProperties.Density).toBeNear(0.7, 1e-4)
		end)
	end)
end
