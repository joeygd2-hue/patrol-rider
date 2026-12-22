-- VehicleController (client) and ChassisBridge: enter/exit, force instruments,
-- casts, wheel visuals, DriveState, Impact, actions.

return function(t)
	local expect = t.expect
	local env, Controller, Input, Builder, Catalog, GameConfig, Enum, Vector3, CFrame
	local player, humanoid, model, root, def

	local function sphereGround(radius: number)
		-- the harness casts a ray; a sphere of `radius` touches the y = 0
		-- plane `radius` earlier along a downward cast
		return function(origin, direction)
			if direction.Y >= 0 then
				return nil
			end
			local travel = (origin.Y - radius) / -direction.Unit.Y
			if travel < 0 or travel > direction.Magnitude then
				return nil
			end
			return {
				Distance = travel,
				Normal = Vector3.new(0, 1, 0),
				Position = origin + direction.Unit * travel,
				Material = Enum.Material.Asphalt,
				Instance = env.workspace,
			}
		end
	end

	local function setup(vehicleId: string?, ownerId: number?)
		env = t.newEnv({ side = "client" })
		player = env.addPlayer("Driver", 900)
		Enum = env.roblox.Enum
		Vector3 = env.roblox.Vector3
		CFrame = env.roblox.CFrame
		GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
		-- the server would have created the remotes before the client runs
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = env.roblox.Instance.new("Folder")
		folder.Name = "Remotes"
		for name, remoteDef in RemoteDefs.defs do
			local className = if remoteDef.kind == "Function"
				then "RemoteFunction"
				elseif remoteDef.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = env.roblox.Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
		Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Builder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Input = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/InputController")
		Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/VehicleController")
		Input:Init()
		Input:Start()
		Controller:Init()
		Controller:Start()
		player:LoadCharacter()
		env.flush()
		humanoid = player.Character:FindFirstChild("Humanoid")

		def = Catalog.get(vehicleId or "sentinel")
		model = Builder.build(def, {}, { plate = "TEST" })
		model:SetAttribute(GameConfig.VehicleAttributes.OwnerUserId, ownerId or 900)
		model:SetAttribute(GameConfig.VehicleAttributes.VehicleId, def.id)
		model.Parent = env.workspace
		root = model.PrimaryPart
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		env.setRaycast(sphereGround(def.body.wheelRadius))
	end

	local function sit()
		model:FindFirstChild(GameConfig.VehicleParts.Seat):Sit(humanoid)
		env.flush()
	end

	t.it("enters the local player's own vehicle and creates world-space force instruments", function()
		setup()
		local entered
		Controller.Entered:Connect(function(m, id)
			entered = { m, id }
		end)
		sit()
		expect(entered and entered[1]).toBe(model)
		expect(entered[2]).toBe("sentinel")
		expect(Controller.getModel()).toBe(model)
		local force = root:FindFirstChild("ChassisForce")
		expect(force and force.ClassName).toBe("VectorForce")
		expect(force.RelativeTo).toBe(Enum.ActuatorRelativeTo.World)
		expect(force.ApplyAtCenterOfMass).toBe(true)
		expect(root:FindFirstChild("ChassisTorque").ClassName).toBe("Torque")
		expect(Input.isDriving()).toBe(true)
		local state = Controller.getState()
		expect(state.vehicleId).toBe("sentinel")
		expect(state.transmission).toBe("auto")
		expect(state.gearCount).toBe(#def.chassis.gearbox.ratios)
	end)

	t.it("ignores somebody else's vehicle", function()
		setup("sentinel", 12345)
		sit()
		expect(Controller.getState()).toBeNil()
		expect(root:FindFirstChild("ChassisForce")).toBeNil()
	end)

	t.it("holds the car up at ride height: force = weight, no torque", function()
		setup()
		sit()
		env.advance(1 / 60)
		local force = root:FindFirstChild("ChassisForce").Force
		local mass = root:GetMass()
		expect(force.Y).toBeNear(mass * env.workspace.Gravity, mass * 0.5)
		expect(math.abs(force.X) + math.abs(force.Z)).toBeLessThan(mass * 0.05)
		expect(root:FindFirstChild("ChassisTorque").Torque.Magnitude).toBeLessThan(mass * 0.5)
		expect(Controller.getState().grounded).toBe(true)
	end)

	t.it("fits performance parts at once, also while driving", function()
		setup("stratos")
		t.load("sim/TuningStub").install(env)
		sit()
		local function pull(): number
			-- full throttle at 100 mph: forward force per unit mass
			Input.setTouchDrive(1, 0, 0, false)
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 160
			for _ = 1, 180 do -- long enough to work up through the gears
				root.AssemblyLinearVelocity = root.CFrame.LookVector * 160
				env.advance(1 / 60)
			end
			return root:FindFirstChild("ChassisForce").Force:Dot(root.CFrame.LookVector) / root:GetMass()
		end
		local stock = pull()
		expect(stock).toBeGreaterThan(5)
		model:SetAttribute("Tune_engine", 1)
		model.AttributeChanged:Fire("Tune_engine") -- the harness raises no attribute signals
		local tuned = pull()
		expect(tuned).toBeGreaterThan(stock * 1.15)
		model:SetAttribute("Tune_engine", 0)
		model.AttributeChanged:Fire("Tune_engine")
		expect(pull()).toBeNear(stock, stock * 0.05)
	end)

	t.it("casts excluding the vehicle and every character", function()
		setup()
		local seen
		local ground = sphereGround(def.body.wheelRadius)
		env.setRaycast(function(origin, direction, params)
			seen = params
			return ground(origin, direction)
		end)
		sit()
		env.advance(1 / 60)
		local filter = seen.FilterDescendantsInstances
		expect(table.find(filter, model)).toBeTruthy()
		expect(table.find(filter, player.Character)).toBeTruthy()
		expect(seen.FilterType).toBe(Enum.RaycastFilterType.Exclude)
	end)

	t.it("throttle pushes forward; steering turns the front wheel mounts", function()
		setup()
		sit()
		Input.setTouchDrive(1, 0, 1, false)
		env.advance(1 / 60, 20)
		local force = root:FindFirstChild("ChassisForce").Force
		expect(force.Z).toBeLessThan(0) -- forward is -Z
		local state = Controller.getState()
		expect(state.throttle).toBeGreaterThan(0.5)
		expect(state.steer).toBeGreaterThan(0.5)
		local wheels = model:FindFirstChild(GameConfig.VehicleParts.Wheels)
		local front = wheels.FL.Hub.Mount.C0
		local rear = wheels.RL.Hub.Mount.C0
		expect(front.LookVector.X).toBeGreaterThan(0.05) -- steered right
		expect(math.abs(rear.LookVector.X)).toBeLessThan(1e-6)
		local anchors = Builder.wheelAnchors(def)
		expect((rear.Position - anchors.RL).Magnitude).toBeLessThan(0.2)
	end)

	t.it("fires Impact on a velocity discontinuity", function()
		setup()
		sit()
		env.advance(1 / 60, 5)
		local impacts = {}
		Controller.Impact:Connect(function(speed, position)
			table.insert(impacts, { speed, position })
		end)
		-- a collision during the physics step: velocity jumps 40 studs/s
		local RunService = env.game:GetService("RunService")
		local hit = true
		RunService.PreSimulation:Connect(function()
			if hit then
				hit = false
				root.AssemblyLinearVelocity = Vector3.new(0, 0, 40)
			end
		end)
		env.advance(1 / 60)
		env.flush()
		expect(#impacts).toBe(1)
		expect(impacts[1][1]).toBeNear(40, 3)
		-- steady motion afterwards is not an impact
		env.advance(1 / 60, 10)
		env.flush()
		expect(#impacts).toBe(1)
	end)

	t.it("key 4 switches traction control off and on, and the chassis feels it", function()
		setup()
		Input.press("Traction", true) -- on foot: nothing
		local Profile = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
		expect(Profile.getSetting("tractionControl")).toBe(true)
		-- no server here, so no profile: keep the setting in a table
		local toasts = {}
		env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/NotificationController").toast = function(
			toast
		)
			table.insert(toasts, toast.title)
		end
		local chosen = {}
		local real = Profile.getSetting
		Profile.getSetting = function(key)
			return if chosen[key] ~= nil then chosen[key] else real(key)
		end
		Profile.setSetting = function(key, value)
			chosen[key] = value
			return true
		end
		sit()
		env.advance(1 / 60, 3)
		local Sim = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSim")
		local seen
		local step = Sim.step
		Sim.step = function(spec, state, input, ...)
			seen = { input.tcs, input.stability }
			return step(spec, state, input, ...)
		end
		env.advance(1 / 60, 1)
		expect(seen[1]).toBeNil()
		for _, on in { false, true } do
			Input.press("Traction", true)
			Input.press("Traction", false)
			env.advance(1 / 60, 1)
			expect(Profile.getSetting("tractionControl")).toBe(on)
			expect(seen[1]).toBe(if on then nil else false)
			expect(seen[2]).toBe(if on then nil else false)
		end
		Sim.step = step
		expect(toasts).toEqual({ "TRACTION CONTROL OFF", "TRACTION CONTROL ON" })
	end)

	t.it("Recover and ExitVehicle actions; exit tears everything down", function()
		setup()
		sit()
		env.advance(1 / 60, 3)
		Input.press("Recover", true)
		env.flush()
		expect(#env.fired("RequestRecover")).toBe(1)
		local exited = false
		Controller.Exited:Connect(function()
			exited = true
		end)
		Input.press("ExitVehicle", true)
		env.flush()
		expect(exited).toBe(true)
		expect(Controller.getState()).toBeNil()
		expect(root:FindFirstChild("ChassisForce")).toBeNil()
		expect(root:FindFirstChild("ChassisTorque")).toBeNil()
		expect(Input.isDriving()).toBe(false)
		local anchors = Builder.wheelAnchors(def)
		local wheels = model:FindFirstChild(GameConfig.VehicleParts.Wheels)
		local restored = wheels.FL.Hub.Mount.C0
		expect((restored.Position - anchors.FL).Magnitude).toBeLessThan(1e-4)
		expect(restored.LookVector.Z).toBeNear(-1, 1e-6)
	end)

	t.it("exits when the character leaves the seat or the model is removed", function()
		setup()
		sit()
		env.signal(humanoid, "Seated"):Fire(false, nil)
		env.flush()
		expect(Controller.getState()).toBeNil()
		sit()
		expect(Controller.getState()).toBeTruthy()
		model.Parent = nil
		env.signal(model, "AncestryChanged"):Fire(model, nil)
		env.flush()
		expect(Controller.getState()).toBeNil()
		-- no stray handlers keep running afterwards
		env.advance(1 / 60, 3)
	end)

	t.it("drives every catalog vehicle built by VehicleBuilder", function()
		for _, entry in ipairs({ "dart", "outrider", "vantor", "apex" }) do
			setup(entry)
			sit()
			env.advance(1 / 60, 2)
			local force = root:FindFirstChild("ChassisForce").Force
			expect(force.Y).toBeNear(root:GetMass() * env.workspace.Gravity, root:GetMass())
		end
	end)

	t.describe("ChassisBridge", function()
		t.it("converts poses, contacts and wheel frames", function()
			setup()
			local Bridge = env.require("ReplicatedStorage/Shared/Vehicle/ChassisBridge")
			local body = Bridge.newBody()
			local cf = CFrame.new(1, 2, 3) * CFrame.Angles(0, math.rad(30), 0)
			Bridge.writeBody(body, cf, Vector3.new(4, 5, 6), Vector3.new(0, 1, 0), 12, Vector3.new(2, 3, 4), 196.2)
			expect(body.px).toBe(1)
			expect(body.vz).toBe(6)
			expect(body.wy).toBe(1)
			expect(body.r00).toBeNear(math.cos(math.rad(30)), 1e-6)
			expect(body.inertiaY).toBeNear(12 / 12 * (4 + 16), 1e-9)

			local seen
			local answer: any = nil
			env.setRaycast(function(origin, direction, params)
				seen = { origin = origin, direction = direction, params = params }
				return answer
			end)
			local filter = { FilterDescendantsInstances = {} }
			local cast = Bridge.caster(filter)
			expect((cast(1, 2, 3, 0, -4, 0, 1.2))).toBe(false)
			expect(seen.origin).toEqual(Vector3.new(1, 2, 3))
			expect(seen.direction).toEqual(Vector3.new(0, -4, 0))
			expect(seen.params).toBe(filter)
			answer = { Distance = 1.5, Normal = Vector3.new(0, 1, 0), Material = Enum.Material.Ice }
			local hit, distance, nx, ny, nz, grip = cast(1, 2, 3, 0, -4, 0, 1.2)
			expect(hit).toBe(true)
			expect(distance).toBe(1.5)
			expect(Vector3.new(nx, ny, nz)).toEqual(Vector3.new(0, 1, 0))
			expect(grip).toBe(0.25)
			expect(Bridge.surfaceGrip(Enum.Material.Asphalt)).toBe(1)

			local anchor = Vector3.new(-2, -1, -5)
			local c0 = Bridge.wheelC0(anchor, 0.3, math.rad(10), 0)
			expect(c0.Position).toEqual(Vector3.new(-2, -1.3, -5))
			expect(c0.LookVector.X).toBeNear(math.sin(math.rad(10)), 1e-6)
			-- rolling forward turns the top of the wheel forward (-Z)
			local rolled = Bridge.wheelC0(anchor, 0, 0, 0.3)
			expect(rolled.UpVector.Z).toBeLessThan(0)

			expect(
				Bridge.impactSpeed(
					Vector3.new(0, 0, 0),
					Vector3.new(0, -196.2 / 60, 0),
					Vector3.new(0, 0, 0),
					1,
					196.2,
					1 / 60
				)
			).toBeNear(0, 1e-6)
		end)
	end)
end
