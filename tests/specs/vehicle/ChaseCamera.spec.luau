-- ChaseCamera: the chase framing from Config/VehicleLooks.Camera meets the
-- owner-recording targets (car share of the view width, pitch, horizon), and
-- CameraController actually flies those numbers.

return function(t)
	local expect = t.expect
	local ClientScene = t.load("sim/ClientScene")

	local env, ChaseCamera, VehicleLooks, VehicleCatalog, Units

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		ChaseCamera = env.require("ReplicatedStorage/Shared/Vehicle/ChaseCamera")
		VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
	end)

	t.it("the Sentinel fills 35 % of the view parked, 14 % at 55 mph, 9-10 % at 150 mph", function()
		local body = VehicleCatalog.get("sentinel").body
		local cam = VehicleLooks.Camera
		for _, target in cam.targets do
			local framing = ChaseCamera.frame(body, target.mph)
			local share = ChaseCamera.viewShare(body, framing)
			print(
				string.format(
					"[measure] sentinel %3d mph: share %.3f (target %.3f), 16:9 %.3f, distance %.1f, height %.1f, fov %.0f",
					target.mph,
					share,
					target.share,
					ChaseCamera.viewShare(body, framing, 16 / 9),
					framing.distance,
					framing.height,
					framing.fov
				)
			)
			expect(share).toBeNear(target.share, target.tolerance)
		end
		local top = ChaseCamera.viewShare(body, ChaseCamera.frame(body, 150))
		expect(top).toBeBetween(0.09, 0.10)
	end)

	t.it("looks down 15-20 degrees with the horizon about a third from the top and the car above the HUD", function()
		local body = VehicleCatalog.get("sentinel").body
		local cam = VehicleLooks.Camera
		for mph = 0, 220, 5 do
			local framing = ChaseCamera.frame(body, mph)
			local pitch = math.deg(framing.pitch)
			local horizon = ChaseCamera.horizon(framing)
			local bumper = ChaseCamera.screenY(framing, body.length / 2, body.rideHeight)
			local roof = ChaseCamera.screenY(framing, 0, body.height)
			if mph % 50 == 0 then
				print(
					string.format(
						"[measure] %3d mph: pitch %.1f, horizon %.3f, car from %.3f to %.3f of the screen height",
						mph,
						pitch,
						horizon,
						roof,
						bumper
					)
				)
			end
			expect(pitch).toBeBetween(cam.pitchRange[1] - 1e-9, cam.pitchRange[2] + 1e-9)
			expect(horizon).toBeBetween(cam.horizonRange[1], cam.horizonRange[2])
			-- the rear bumper stays above the radar panel, the roof below the horizon
			expect(bumper).toBeLessOrEqual(cam.carBottomMax)
			expect(roof).toBeGreaterThan(horizon)
		end
	end)

	t.it("pulls back and widens monotonically with speed, never fish-eye", function()
		local body = VehicleCatalog.get("sentinel").body
		local last = ChaseCamera.frame(body, 0)
		local lastShare = ChaseCamera.viewShare(body, last)
		for mph = 1, 240 do
			local framing = ChaseCamera.frame(body, mph)
			local share = ChaseCamera.viewShare(body, framing)
			expect(framing.distance).toBeGreaterOrEqual(last.distance - 1e-9)
			expect(framing.fov).toBeGreaterOrEqual(last.fov - 1e-9)
			expect(framing.fov).toBeLessOrEqual(100)
			expect(share).toBeLessOrEqual(lastShare + 1e-9)
			last, lastShare = framing, share
		end
	end)

	t.it("the near view keeps every car at 20-33 % of a 16:9 picture, low, above the HUD's band", function()
		local keys = VehicleLooks.Camera.near
		for _, def in VehicleCatalog.all() do
			local body = def.body
			for mph = 0, 280, 20 do
				local framing = ChaseCamera.frame(body, mph, keys)
				local share = ChaseCamera.viewShare(body, framing, 16 / 9)
				local horizon = ChaseCamera.horizon(framing)
				local bumper = ChaseCamera.screenY(framing, body.length / 2, body.rideHeight)
				local roof = ChaseCamera.screenY(framing, 0, body.height)
				if def.id == "sentinel" and mph % 80 == 0 then
					print(
						string.format(
							"[measure] near %3d mph: share %.3f, horizon %.3f, car %.3f to %.3f, fov %.0f",
							mph,
							share,
							horizon,
							roof,
							bumper,
							framing.fov
						)
					)
				end
				expect(share).toBeBetween(0.2, 0.33)
				expect(horizon).toBeBetween(0.36, 0.42)
				expect(bumper).toBeLessOrEqual(0.92) -- 0.89 to 0.94 in the recording
				expect(roof).toBeGreaterThan(horizon) -- the road ahead shows over the roof
			end
		end
	end)

	t.it("every catalog car gets about the same framing", function()
		local cam = VehicleLooks.Camera
		local rows = {}
		for _, def in VehicleCatalog.all() do
			local cells = {}
			for _, target in cam.targets do
				local share = ChaseCamera.viewShare(def.body, ChaseCamera.frame(def.body, target.mph))
				expect(share).toBeNear(target.share, target.share * 0.2)
				table.insert(cells, string.format("%.3f", share))
			end
			table.insert(rows, def.id .. " " .. table.concat(cells, "/"))
		end
		print("[measure] share at 0/55/150/188 mph: " .. table.concat(rows, ", "))
	end)

	t.it("CameraController flies the configured framing parked and at 55 mph", function()
		local s = ClientScene.new(
			t,
			{ controllers = { "ProfileController", "InputController", "VehicleController", "CameraController" } }
		)
		local camera = s.env.workspace.CurrentCamera
		local Chase = s.env.require("ReplicatedStorage/Shared/Vehicle/ChaseCamera")
		local Geometry = s.env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		local centre = Geometry.chassisCentreHeight(s.def.body)
		local forward = s.env.roblox.Vector3.new(0, 0, -1)
		s:sit()
		s.controllers.CameraController.setMode("chase")
		s.env.advance(1 / 60, 60)
		local want = Chase.pose(s.root.CFrame.Position, centre, forward, Chase.frame(s.def.body, 0))
		expect((camera.CFrame.Position - want.Position).Magnitude).toBeLessThan(1e-3)
		expect(camera.CFrame.LookVector:Dot(want.LookVector)).toBeGreaterThan(0.99999)
		expect(camera.FieldOfView).toBeNear(70, 1e-3)

		local speed = Units.fromMph(55)
		s.root.AssemblyLinearVelocity = s.env.roblox.Vector3.new(0, 0, -speed)
		s.env.advance(1 / 60, 360)
		want = Chase.pose(s.root.CFrame.Position, centre, forward, Chase.frame(s.def.body, 55))
		local offset = s.root.CFrame:PointToObjectSpace(camera.CFrame.Position)
		print(
			string.format(
				"[measure] in-controller at 55 mph: %.2f behind, %.2f above the chassis centre, fov %.2f",
				offset.Z,
				offset.Y,
				camera.FieldOfView
			)
		)
		expect((camera.CFrame.Position - want.Position).Magnitude).toBeLessThan(0.05)
		expect(camera.FieldOfView).toBeNear(Chase.frame(s.def.body, 55).fov, 0.05)
	end)

	t.it("looks along the travel in a held slide and along the nose otherwise", function()
		local env = t.newEnv({ side = "client" })
		local Chase = env.require("ReplicatedStorage/Shared/Vehicle/ChaseCamera")
		local V = env.roblox.Vector3
		local nose = V.new(0, 0, -1)
		local travel = V.new(-60, 4, -104) -- 30 degrees to the left of the nose
		local function degrees(v)
			return math.deg(math.atan2(-v.X, -v.Z))
		end
		expect(degrees(Chase.direction(nose, travel, 0))).toBeNear(0, 1e-3)
		expect(degrees(Chase.direction(nose, travel, 1))).toBeBetween(15, 21)
		expect(Chase.direction(nose, travel, 1).Y).toBeNear(0, 1e-6)
		expect(degrees(Chase.direction(nose, V.new(0, 0, 60), 1))).toBeNear(0, 1e-3) -- rolling backwards
	end)

	t.it("leaves the camera alone while the Studio DebugFreeCamera attribute is set", function()
		local s = ClientScene.new(
			t,
			{ controllers = { "ProfileController", "InputController", "VehicleController", "CameraController" } }
		)
		local camera = s.env.workspace.CurrentCamera
		local name = s.env.require("ReplicatedStorage/Shared/Config/GameConfig").DebugAttributes.FreeCamera
		s:sit()
		s.env.advance(1 / 60, 5)
		s.env.workspace:SetAttribute(name, true)
		local placed = s.env.roblox.CFrame.new(500, 120, -300)
		camera.CFrame = placed
		camera.FieldOfView = 42
		s.env.advance(1 / 60, 30)
		expect((camera.CFrame.Position - placed.Position).Magnitude).toBeLessThan(1e-6)
		expect(camera.FieldOfView).toBe(42)
		s.env.workspace:SetAttribute(name, nil)
		s.env.advance(1 / 60, 5)
		expect((camera.CFrame.Position - s.root.CFrame.Position).Magnitude).toBeLessThan(40)
	end)
end
