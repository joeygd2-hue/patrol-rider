-- CameraController and RemoteVehicleController.

return function(t)
	local ClientScene = t.load("sim/ClientScene")
	local expect = t.expect

	local function scene(fps: number?)
		local s = ClientScene.new(
			t,
			{ controllers = { "ProfileController", "InputController", "VehicleController", "CameraController" } }
		)
		s.Camera = s.controllers.CameraController
		s.dt = 1 / (fps or 60)
		return s
	end

	t.it("takes over the camera behind the car on entry and restores it on exit", function()
		local s = scene()
		local camera = s.env.workspace.CurrentCamera
		local Enum = s.env.roblox.Enum
		s:sit()
		s.env.advance(s.dt, 30)
		expect(camera.CameraType).toBe(Enum.CameraType.Scriptable)
		local car = s.root.CFrame
		local offset = car:PointToObjectSpace(camera.CFrame.Position)
		expect(offset.Z).toBeGreaterThan(8) -- behind (+Z is back)
		expect(offset.Y).toBeGreaterThan(2) -- above
		expect(camera.CFrame.LookVector.Z).toBeLessThan(0) -- looking forward
		expect(s.Camera.getMode()).toBe("near")
		s.controllers.InputController.press("ExitVehicle", true)
		s.env.flush()
		expect(camera.CameraType).toBe(Enum.CameraType.Custom)
		expect(camera.CameraSubject).toBe(s.humanoid)
		expect(camera.FieldOfView).toBe(70)
	end)

	t.it("widens the field of view with speed", function()
		local s = scene()
		local camera = s.env.workspace.CurrentCamera
		s:sit()
		local Chase = s.env.require("ReplicatedStorage/Shared/Vehicle/ChaseCamera")
		local Looks = s.env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
		local Units = s.env.require("ReplicatedStorage/Shared/Core/Units")
		local top = Units.toMph(s.def.topSpeed)
		-- the two chase views widen as their tables say (the far one little: the
		-- car keeps its size on the screen there, see ChaseCamera.spec)
		local function widening(keys: any): number
			return Chase.frame(s.def.body, top, keys).fov - Chase.frame(s.def.body, 0, keys).fov
		end
		local expected = { near = widening(Looks.Camera.near), chase = widening(Looks.Camera.chase) }
		expect(expected.near).toBeGreaterThan(4)
		expect(expected.chase).toBeGreaterThan(1)
		for mode, more in { near = expected.near - 0.2, chase = expected.chase - 0.2, bumper = 10 } do
			s.Camera.setMode(mode)
			s.root.AssemblyLinearVelocity = s.env.roblox.Vector3.zero
			s.env.advance(s.dt, 180)
			local slow = camera.FieldOfView
			s.root.AssemblyLinearVelocity = s.env.roblox.Vector3.new(0, 0, -s.def.topSpeed)
			s.env.advance(s.dt, 180)
			expect(camera.FieldOfView).toBeGreaterThan(slow + more)
		end
	end)

	t.it("lags behind a turn the same way at 30 and 240 FPS", function()
		local positions = {}
		for _, fps in { 30, 240 } do
			local s = scene(fps)
			s:sit()
			s.env.advance(s.dt, math.floor(fps * 0.5 + 0.5))
			-- the car snaps 45 degrees left; the camera swings round with a lag
			s.root.CFrame = s.root.CFrame * s.env.roblox.CFrame.Angles(0, math.rad(45), 0)
			s.env.advance(s.dt, math.floor(fps * 0.3 + 0.5))
			positions[fps] = s.env.workspace.CurrentCamera.CFrame.Position
			local offset = s.root.CFrame:PointToObjectSpace(positions[fps])
			expect(math.abs(offset.X)).toBeGreaterThan(1) -- still lagging
		end
		expect((positions[30] - positions[240]).Magnitude).toBeLessThan(0.05)
	end)

	t.it("does not pass road seams on to the view, and keeps up on a ramp", function()
		for _, fps in { 30, 144 } do
			local s = scene(fps)
			local camera = s.env.workspace.CurrentCamera
			local Vector3 = s.env.roblox.Vector3
			s:sit()
			s.env.advance(s.dt, fps)
			local base = s.root.CFrame
			local eye = camera.CFrame.Position.Y
			-- the car's height rattles by 0.2 studs, 15 times a second
			local worst = 0
			for frame = 1, fps do
				local up = if (frame * s.dt * 15) % 1 < 0.5 then 0.2 else 0
				s.root.CFrame = base + Vector3.new(0, up, 0)
				s.env.advance(s.dt)
				if frame > fps / 2 then
					worst = math.max(worst, math.abs(camera.CFrame.Position.Y - (eye + 0.1)))
				end
			end
			expect(worst).toBeLessThan(0.05) -- 0.1 without the spring
			-- a 5 % ramp at 300 studs/s: 15 studs/s of climb
			local start = camera.CFrame.Position.Y
			for frame = 1, fps * 2 do
				s.root.CFrame = base + Vector3.new(0, 15 * frame * s.dt, 0)
				s.env.advance(s.dt)
			end
			expect(camera.CFrame.Position.Y - start).toBeBetween(28, 30.2)
			-- a recover far away does not leave the camera behind
			s.root.CFrame = base + Vector3.new(0, 80, 0)
			s.env.advance(s.dt)
			expect(camera.CFrame.Position.Y).toBeNear(eye + 80, 0.2)
		end
	end)

	t.it("looks back while LookBack is held; cycles modes", function()
		local s = scene()
		local camera = s.env.workspace.CurrentCamera
		local Input = s.controllers.InputController
		s:sit()
		s.env.advance(s.dt, 30)
		Input.press("LookBack", true)
		s.env.advance(s.dt, 2)
		local offset = s.root.CFrame:PointToObjectSpace(camera.CFrame.Position)
		expect(offset.Z).toBeLessThan(-8) -- in front of the car, looking back
		expect(camera.CFrame.LookVector.Z).toBeGreaterThan(0)
		Input.press("LookBack", false)
		local Notes = s.env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/NotificationController")
		local titles = {}
		Notes.toast = function(toast)
			expect(toast.slot).toBe("camera")
			table.insert(titles, toast.title)
		end
		for index, mode in { "chase", "cockpit", "hood", "bumper", "wheel", "cinematic", "near" } do
			Input.press("CameraCycle", true)
			s.env.advance(s.dt, 2)
			expect(s.Camera.getMode()).toBe(mode)
			expect(#titles).toBe(index)
		end
		expect(titles[1]).toBe("FAR CHASE VIEW")
		s.Camera.setMode("bogus")
		expect(s.Camera.getMode()).toBe("near")
	end)

	t.it("rides beside the bumper, the wheel and on the bonnet, outside the body and above the road", function()
		local s = scene()
		local camera = s.env.workspace.CurrentCamera
		local Input = s.controllers.InputController
		local Geometry = s.env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		local ground = Geometry.chassisCentreHeight(s.def.body)
		local body = s.def.body
		s:sit()
		for _, back in { false, true } do
			Input.press("LookBack", back)
			for _, mode in { "bumper", "wheel" } do
				s.Camera.setMode(mode)
				s.env.advance(s.dt, 2)
				local at = s.root.CFrame:PointToObjectSpace(camera.CFrame.Position)
				local look = camera.CFrame.LookVector.Z * if back then -1 else 1
				expect(look).toBeLessThan(-0.95) -- along the car, the way asked for
				expect(at.Y + ground).toBeBetween(1.2, 2.6)
				local beside = math.abs(at.X) - body.width / 2
				local beyond = math.abs(at.Z) - body.length / 2
				expect(math.max(beside, beyond)).toBeBetween(0.2, 2.5)
			end
		end
	end)

	t.it("lets the car grow back slowly after a dead stop, and follows full braking", function()
		local Vector3, CFrame = nil, nil
		-- distance from the car over time while its speed falls by `fall` mph a second
		local function run(fall: number): ({ number }, number)
			local s = scene()
			Vector3, CFrame = s.env.roblox.Vector3, s.env.roblox.CFrame
			local Units = s.env.require("ReplicatedStorage/Shared/Core/Units")
			local perMph = 1 / Units.toMph(1)
			s:sit()
			s.Camera.setMode("chase")
			local car = CFrame.new(0, 3, 0)
			local mph, dt = 140, 1 / 60
			local distances = {}
			for frame = -240, 240 do
				if frame > 0 then
					mph = math.max(mph - fall * dt, 0)
				end
				local pose = s.Camera.computePose(car, mph * perMph, dt, false, Vector3.new(0, 0, -1))
				if frame >= 0 then
					table.insert(distances, (pose.Position - car.Position).Magnitude)
				end
			end
			return distances, math.abs(distances[#distances] / distances[1])
		end
		local crash, settled = run(1e6)
		local brake = run(35)
		expect(settled).toBeLessThan(0.8) -- it does come closer in the end
		local function at(list: { number }, seconds: number): number
			return list[1 + math.floor(seconds * 60)] / list[1]
		end
		print(
			string.format(
				"[measure] far view after a dead stop from 140 mph: %.2f at 0.5 s, %.2f at 1 s, %.2f at 2 s, %.2f at 4 s; full braking %.2f at 2 s",
				at(crash, 0.5),
				at(crash, 1),
				at(crash, 2),
				at(crash, 4),
				at(brake, 2)
			)
		)
		expect(at(crash, 0.5)).toBeGreaterThan(0.93)
		local most = 0
		for index = 2, #crash do
			most = math.max(most, (crash[index - 1] - crash[index]) / crash[1] * 60)
		end
		expect(most).toBeLessThan(0.6) -- never rushes at the player
	end)

	t.it("shakes on impact and settles", function()
		local s = scene()
		local camera = s.env.workspace.CurrentCamera
		s:sit()
		s.env.advance(s.dt, 60)
		local steady = camera.CFrame.Position
		s.Camera.shake(1)
		s.env.advance(s.dt, 2)
		expect((camera.CFrame.Position - steady).Magnitude).toBeGreaterThan(0.05)
		s.env.advance(s.dt, 180)
		expect((camera.CFrame.Position - steady).Magnitude).toBeLessThan(0.01)
	end)

	t.it("animates other players' wheels from replicated velocity", function()
		local s = ClientScene.new(t, { ownerId = 4242, controllers = { "RemoteVehicleController" } })
		local Remote = s.controllers.RemoteVehicleController
		local CollectionService = s.env.game:GetService("CollectionService")
		s.model:AddTag(s.GameConfig.Tags.PlayerVehicle)
		CollectionService:GetInstanceAddedSignal(s.GameConfig.Tags.PlayerVehicle):Fire(s.model)
		expect(Remote.count()).toBe(1)
		local Vector3 = s.env.roblox.Vector3
		s.root.AssemblyLinearVelocity = Vector3.new(0, 0, -60)
		s.root.AssemblyAngularVelocity = Vector3.new(0, 0.5, 0) -- turning left
		s.env.advance(1 / 60, 60)
		local wheels = s.model:FindFirstChild(s.GameConfig.VehicleParts.Wheels)
		local front = wheels.FL.Hub.Mount.C0
		-- the axle shows the steering whatever the wheel's rolling angle is
		expect(front.RightVector.Z).toBeLessThan(-0.02) -- steered left
		local rear = wheels.RL.Hub.Mount.C0
		expect(math.abs(rear.LookVector.X)).toBeLessThan(1e-6)
		expect(rear.UpVector:Dot(Vector3.new(0, 1, 0))).toBeLessThan(0.9999) -- spun
		s.model.Parent = nil
		s.env.advance(1 / 60)
		expect(Remote.count()).toBe(0)
	end)

	t.it("leaves the local player's own vehicle to VehicleController", function()
		local s = ClientScene.new(t, { controllers = { "RemoteVehicleController" } })
		s.model:AddTag(s.GameConfig.Tags.PlayerVehicle)
		s.env.game:GetService("CollectionService"):GetInstanceAddedSignal(s.GameConfig.Tags.PlayerVehicle):Fire(s.model)
		expect(s.controllers.RemoteVehicleController.count()).toBe(0)
	end)
end
