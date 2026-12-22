-- SpeedFeel: the camera's reaction to a speed change. A launch, an upshift,
-- the boost and braking move the eye and the lens; cruising does not; the
-- result does not depend on the frame rate.

return function(t)
	local expect = t.expect
	local ClientScene = t.load("sim/ClientScene")

	local env, SpeedFeel, FEEL, ChaseCamera, VehicleCatalog, Units

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		SpeedFeel = env.require("ReplicatedStorage/Shared/Vehicle/SpeedFeel")
		FEEL = env.require("ReplicatedStorage/Shared/Config/VehicleLooks").Camera.feel
		ChaseCamera = env.require("ReplicatedStorage/Shared/Vehicle/ChaseCamera")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
	end)

	-- Runs `seconds` with speed(t), gear(t), boosting(t); returns the kicks.
	local function run(fps, seconds, speed, gear, boosting)
		local feel = SpeedFeel.new()
		local kicks = {}
		for frame = 0, math.floor(seconds * fps + 0.5) do
			local now = frame / fps
			local kick = feel:step(
				speed(now),
				if gear then gear(now) else 3,
				1,
				if boosting then boosting(now) else false,
				1 / fps
			)
			table.insert(kicks, kick)
		end
		return kicks
	end

	local function peak(kicks, field)
		local best = -math.huge
		for _, kick in kicks do
			best = math.max(best, kick[field])
		end
		return best
	end

	t.it("lets the car run away on a launch and widens the view within half a second", function()
		local kicks = run(60, 2, function(now)
			return 34 * now
		end)
		expect(kicks[1].distance).toBeNear(0, 0.05)
		expect(kicks[31].distance).toBeGreaterThan(FEEL.launchDistance * 0.6)
		expect(peak(kicks, "distance")).toBeGreaterThan(FEEL.launchDistance) -- swings past once
		expect(peak(kicks, "distance")).toBeLessOrEqual(FEEL.launchDistance * FEEL.limit + 1e-6)
		expect(kicks[#kicks].fov).toBeNear(FEEL.launchFov, 0.6)
	end)

	t.it("stays still at a steady speed and calm on small throttle changes", function()
		local still = run(60, 2, function()
			return 250
		end)
		expect(peak(still, "distance")).toBeNear(0, 1e-9)
		local gentle = run(60, 2, function(now)
			return 200 + 5 * now
		end)
		expect(peak(gentle, "distance")).toBeLessThan(FEEL.launchDistance * 0.1)
	end)

	t.it("shoves at an upshift and when the boost cuts in, not on a downshift or in neutral", function()
		local function speed()
			return 200
		end
		local up = run(60, 1, speed, function(now)
			return if now < 0.2 then 3 else 4
		end)
		expect(peak(up, "distance")).toBeGreaterThan(0.5)
		local down = run(60, 1, speed, function(now)
			return if now < 0.2 then 4 else 3
		end)
		expect(peak(down, "distance")).toBeNear(0, 1e-9)
		local first = run(60, 1, speed, function(now)
			return if now < 0.2 then 0 else 1
		end)
		expect(peak(first, "distance")).toBeNear(0, 1e-9)
		local boost = run(60, 1, speed, nil, function(now)
			return now > 0.2
		end)
		expect(peak(boost, "distance")).toBeGreaterThan(peak(up, "distance"))
	end)

	t.it("pulls in under braking and ignores crashes and recovers", function()
		local braking = run(60, 1, function(now)
			return 250 - 45 * now
		end)
		expect(braking[#braking].distance).toBeLessThan(-FEEL.brakeDistance * 0.8)
		expect(braking[#braking].fov).toBeLessThan(-FEEL.brakeFov * 0.8)
		local crash = run(60, 1, function(now)
			return if now < 0.5 then 250 else 20
		end)
		expect(peak(crash, "distance")).toBeNear(0, 1e-9)
		expect(crash[#crash].distance).toBeNear(0, 1e-9)
	end)

	t.it("is the same at 30, 60 and 240 FPS", function()
		local function speed(now)
			return 34 * math.min(now, 0.8)
		end
		local at = {}
		for _, fps in { 30, 60, 240 } do
			local kicks = run(fps, 1.5, speed)
			at[fps] = { kicks[math.floor(0.5 * fps) + 1].distance, kicks[math.floor(1.2 * fps) + 1].distance }
		end
		for index = 1, 2 do
			expect(at[30][index]).toBeNear(at[240][index], 0.3)
			expect(at[60][index]).toBeNear(at[240][index], 0.15)
		end
	end)

	t.it("lets every catalog car kick on its own launch, faster cars harder", function()
		local last = nil
		local defs = table.clone(VehicleCatalog.all())
		table.sort(defs, function(a, b)
			return a.zeroToSixty > b.zeroToSixty
		end)
		for _, def in defs do
			local own = Units.fromMph(60) / def.zeroToSixty * FEEL.launchPeak
			local surge = SpeedFeel.target(own, SpeedFeel.fullFor(def.zeroToSixty))
			expect(surge).toBeBetween(0.6, 1)
			expect(surge).toBeGreaterOrEqual(last or 0)
			last = surge
		end
	end)

	t.it("trembles only at the top end", function()
		expect(SpeedFeel.tremble(90)).toBe(0)
		expect(SpeedFeel.tremble(170)).toBeBetween(0.01, FEEL.trembleStuds)
		expect(SpeedFeel.tremble(400)).toBe(FEEL.trembleStuds)
	end)

	t.it("in the game: a launch makes the car clearly smaller, then the steady framing returns", function()
		local s = ClientScene.new(
			t,
			{ controllers = { "ProfileController", "InputController", "VehicleController", "CameraController" } }
		)
		local camera = s.env.workspace.CurrentCamera
		local Vector3 = s.env.roblox.Vector3
		local Vehicle = s.controllers.VehicleController
		local body = s.def.body
		s:sit()
		s.controllers.CameraController.setMode("chase")
		s.env.advance(1 / 60, 30)
		local function behind()
			return s.root.CFrame:PointToObjectSpace(camera.CFrame.Position).Z
		end
		-- 34 studs/s^2 for two seconds, then a steady speed
		local far, widest = 0, 0
		for frame = 1, 120 do
			s.root.AssemblyLinearVelocity = Vector3.new(0, 0, -34 * frame / 60)
			s.env.advance(1 / 60)
			local steady = ChaseCamera.frame(body, Units.toMph(Vehicle.getState().speed))
			far = math.max(far, behind() - steady.distance)
			widest = math.max(widest, camera.FieldOfView - steady.fov)
		end
		print(string.format("[measure] launch: %.1f studs further back, %.1f degrees wider than steady", far, widest))
		expect(far).toBeGreaterThan(1.5)
		expect(widest).toBeGreaterThan(5)
		s.env.advance(1 / 60, 300)
		local steady = ChaseCamera.frame(body, Units.toMph(Vehicle.getState().speed))
		expect(behind()).toBeNear(steady.distance, 0.1)
		expect(camera.FieldOfView).toBeNear(steady.fov, 0.1)
		-- the near view opens the lens but keeps the car where it is
		s.controllers.CameraController.setMode("near")
		s.root.AssemblyLinearVelocity = Vector3.zero
		s.env.advance(1 / 60, 300)
		local start = behind()
		local furthest = 0
		for frame = 1, 120 do
			s.root.AssemblyLinearVelocity = Vector3.new(0, 0, -34 * frame / 60)
			s.env.advance(1 / 60)
			furthest = math.max(furthest, behind() - start)
		end
		expect(furthest).toBeBetween(0.4, 2)
	end)
end
