-- The working cockpit: gauge maths (Instruments), lever paths (Lever), the
-- drawn cluster and console, and CockpitController / CockpitCamera driving a
-- part-built and a mesh-pack car from the simulation state.

return function(t)
	local expect = t.expect
	local ClientScene = t.load("sim/ClientScene")
	local Packs = t.load("specs/vehicle/support/PackFixture")
	local ready = Packs.load()
	local roblox = require("@lune/roblox")
	local CFrame, Vector2, Vector3, Instance = roblox.CFrame, roblox.Vector2, roblox.Vector3, roblox.Instance
	local SHARED = "ReplicatedStorage/Shared/"
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	local function input(values)
		local out = { speed = 0, rpm = 800, gear = 1, throttle = 0, brake = 0, handbrake = false, manual = false }
		for key, value in values or {} do
			out[key] = value
		end
		return out
	end

	t.describe("instruments", function()
		local Instruments, Config, Units
		t.beforeEach(function()
			local env = t.newEnv({ side = "client" })
			Instruments = env.require(SHARED .. "Vehicle/Cockpit/Instruments")
			Config = env.require(SHARED .. "Config/CockpitConfig")
			Units = env.require(SHARED .. "Core/Units")
		end)

		local function run(state, values, seconds, fps)
			local reading
			for _ = 1, math.floor(seconds * (fps or 60) + 0.5) do
				reading = Instruments.step(state, input(values), 1 / (fps or 60))
			end
			return reading
		end

		t.it("scales the dials past the redline and the top speed", function()
			local scale = Instruments.scale(6800, Units.fromMph(155))
			expect(scale.rpmMax).toBe(8000)
			expect(scale.speedMax).toBe(180)
			expect(scale.redline / scale.rpmMax).toBeLessThan(1)
		end)

		t.it("sweeps the needles to the end and back when the driver gets in", function()
			local state = Instruments.new(Instruments.scale(7000, 250), "classic", 100, 0.5)
			local start = Config.Startup
			local top = run(state, {}, start.up + start.hold / 2)
			expect(top.rpmFraction).toBeNear(1, 0.02)
			expect(top.speedFraction).toBeNear(1, 0.02)
			expect(top.lampTest).toBe(true)
			local last = top.rpm
			for _ = 1, 120 do
				local now = run(state, { rpm = 800 }, 1 / 60)
				expect(math.abs(now.rpm - last)).toBeLessThan(700) -- no jump when the sweep hands over
				last = now.rpm
			end
			expect(last).toBeNear(800, 5)
			expect(run(state, {}, 1).lampTest).toBe(false)
		end)

		t.it("reads the same at 20 and 240 FPS", function()
			local results = {}
			for _, fps in { 20, 240 } do
				local state = Instruments.new(Instruments.scale(7000, 250), "classic", 0, 0.5)
				run(state, { rpm = 1000 }, 3, fps)
				local reading = run(state, { rpm = 6000, speed = 100, throttle = 1 }, 0.1, fps)
				results[fps] = { reading.rpm, reading.speed, reading.trip }
			end
			for index = 1, 3 do
				expect(results[20][index]).toBeNear(results[240][index], math.max(results[240][index] * 0.002, 1e-6))
			end
		end)

		t.it("a classic needle has more inertia than a digital bar", function()
			local after = {}
			for _, kind in { "classic", "digital" } do
				local state = Instruments.new(Instruments.scale(7000, 250), kind, 0, 0.5)
				run(state, { rpm = 1000 }, 3)
				after[kind] = run(state, { rpm = 6000 }, 0.03).rpm
			end
			expect(after.classic).toBeLessThan(after.digital - 300)
		end)

		t.it("flutters at the rev limiter and only there", function()
			local state = Instruments.new(Instruments.scale(7000, 250), "digital", 0, 0.5)
			run(state, { rpm = 6990, throttle = 1 }, 3)
			local low, high = math.huge, 0
			for _ = 1, 60 do
				local reading = run(state, { rpm = 6990, throttle = 1 }, 1 / 60)
				expect(reading.limiter).toBe(true)
				low, high = math.min(low, reading.rpm), math.max(high, reading.rpm)
			end
			expect(high - low).toBeGreaterThan(80)
			expect(high).toBeLessThan(7200)
			expect(run(state, { rpm = 6990, throttle = 0 }, 0.5).limiter).toBe(false)
		end)

		t.it("the odometer adds the distance driven to the attribute and never runs back", function()
			local state = Instruments.new(Instruments.scale(7000, 250), "digital", 1000, 0.5)
			local sixty = Units.fromMph(60)
			local reading = run(state, { speed = sixty }, 60)
			expect(reading.trip).toBeNear(1, 0.001)
			expect(reading.odometer).toBeNear(1001, 0.001)
			Instruments.setOdometer(state, 1000.9) -- the server lags a little behind
			expect(run(state, { speed = 0 }, 0.1).odometer).toBeNear(1001, 0.001)
			Instruments.setOdometer(state, 1200)
			expect(run(state, { speed = 0 }, 0.1).odometer).toBeNear(1200, 0.001)
			Instruments.setOdometer(state, 0 / 0)
			expect(run(state, { speed = -sixty }, 60).odometer).toBeNear(1201, 0.001) -- reversing counts too
			expect(Instruments.odometerText(48213.9)).toBe("048213")
		end)

		t.it("shows P R N D M and a 12-hour clock", function()
			local gear, selector = Instruments.gearText(0, true, false)
			expect(gear .. selector).toBe("PP")
			expect(select(2, Instruments.gearText(-1, false, false))).toBe("R")
			expect(select(2, Instruments.gearText(3, false, false))).toBe("D")
			expect(select(2, Instruments.gearText(3, false, true))).toBe("M")
			expect(Instruments.clockText(0)).toBe("12:00 AM")
			expect(Instruments.clockText(12.5)).toBe("12:30 PM")
			expect(Instruments.clockText(22.75)).toBe("10:45 PM")
		end)
	end)

	t.describe("lever", function()
		local Lever, Config
		t.beforeEach(function()
			local env = t.newEnv({ side = "client" })
			Lever = env.require(SHARED .. "Vehicle/Cockpit/Lever")
			Config = env.require(SHARED .. "Config/CockpitConfig")
		end)

		t.it("an automatic moves P to D and stays there through the gears", function()
			local lever = Lever.new("auto")
			for _ = 1, 60 do
				Lever.step(lever, "D", 1, 1 / 60)
			end
			local fore = Lever.step(lever, "D", 4, 1 / 60)
			expect(fore).toBeNear(Config.Moving.auto.D, 1e-6)
			expect(select(3, Lever.step(lever, "D", 5, 1 / 60))).toBe(false)
		end)

		t.it("an H pattern crosses in the neutral plane", function()
			local lever = Lever.new("manual")
			for _ = 1, 60 do
				Lever.step(lever, "D", 2, 1 / 60)
			end
			-- 2nd (left, back) to 3rd (middle, forward)
			for _ = 1, 60 do
				local fore, side = Lever.step(lever, "D", 3, 1 / 120)
				local between = side > -Config.Moving.gateSide + 0.5 and side < -0.5
				if between then
					expect(math.abs(fore)).toBeLessThan(Config.Moving.gateFore * 0.35)
				end
			end
			local fore, side = Lever.step(lever, "D", 3, 1 / 60)
			expect(fore).toBeNear(-Config.Moving.gateFore, 1e-6)
			expect(side).toBeNear(0, 1e-6)
			-- every gate is its own place
			local seen = {}
			for gear = -1, 7 do
				local f, s = Lever.gate(gear, false)
				local key = f .. "/" .. s
				expect(seen[key]).toBeNil()
				seen[key] = true
			end
		end)

		t.it("a sequential lever is pulled for up, pushed for down, and returns", function()
			local lever = Lever.new("sequential")
			for _ = 1, 30 do
				Lever.step(lever, "D", 2, 1 / 60)
			end
			local rest = Lever.step(lever, "D", 2, 1 / 60)
			local up, down = rest, rest
			for _ = 1, 20 do
				up = math.max(up, (Lever.step(lever, "D", 3, 1 / 60)))
			end
			expect(up).toBeGreaterThan(rest + 5)
			for _ = 1, 20 do
				down = math.min(down, (Lever.step(lever, "D", 2, 1 / 60)))
			end
			expect(down).toBeLessThan(rest - 5)
			expect((Lever.step(lever, "D", 2, 1 / 60))).toBeNear(rest, 1e-6)
		end)
	end)

	t.it("every catalog car has a cockpit kit the code knows", function()
		local env = t.newEnv({ side = "client" })
		local Config = env.require(SHARED .. "Config/CockpitConfig")
		local Catalog = env.require(SHARED .. "Config/VehicleCatalog")
		local clusters, shifters = {}, {}
		for _, def in Catalog.all() do
			local kit = Config.get(def.id, def.body.style, def.tier)
			clusters[kit.cluster] = true
			shifters[kit.shifter] = true
			expect(table.find({ "classic", "digital", "exotic" }, kit.cluster)).never.toBeNil()
			expect(table.find({ "auto", "sequential", "manual" }, kit.shifter)).never.toBeNil()
			expect(kit.wheelTurn * 2).toBeGreaterThan(300)
		end
		expect(clusters.classic and clusters.digital and clusters.exotic).toBe(true)
		expect(shifters.auto and shifters.sequential and shifters.manual).toBe(true)
	end)

	----------------------------------------------------------------------
	-- Driving
	----------------------------------------------------------------------

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"VehicleController",
		"CameraController",
		"CockpitController",
	}

	-- `rig`: give the character R15 limbs, a head and a hat
	local function scene(options)
		options = options or {}
		local names = table.clone(CONTROLLERS)
		if options.mesh then
			table.insert(names, "CarMeshController")
		end
		local s = ClientScene.new(t, { controllers = names, vehicleId = options.id })
		s.dt = 1 / (options.fps or 60)
		s.Cockpit = s.controllers.CockpitController
		s.camera = s.env.workspace.CurrentCamera
		s.model:AddTag("VehicleModel")
		if options.mesh then
			Packs.install(s.env, options.pack or "demo", s.def.id)
			s.env.game:GetService("CollectionService"):GetInstanceAddedSignal("VehicleModel"):Fire(s.model)
		end
		if options.rig then
			local character = s.player.Character
			for _, name in { "Head", "LeftHand", "RightHand", "LeftUpperArm", "RightUpperArm" } do
				local part = Instance.new("Part")
				part.Name = name
				part.LocalTransparencyModifier = 0
				part.Parent = character
			end
			local hat = Instance.new("Accessory")
			local handle = Instance.new("Part")
			handle.Name = "Handle"
			handle.Parent = hat
			hat.Parent = character
		end
		function s.find(name)
			return s.model:FindFirstChild(name, true)
		end
		-- lets the frames pass with the simulation showing `values`
		function s.drive(values, seconds)
			for _ = 1, math.max(math.floor((seconds or 0) / s.dt + 0.5), 1) do
				local state = s.controllers.VehicleController.getState()
				for key, value in values do
					state[key] = value
				end
				s.Cockpit.update(s.dt)
			end
		end
		-- turns the front wheels like the chassis sim does
		function s.steer(degrees)
			for _, name in { "FL", "FR" } do
				local mount = s.model.Wheels[name].Hub.Mount
				mount.C0 = CFrame.new(mount.C0.Position) * CFrame.Angles(0, -math.rad(degrees), 0)
			end
		end
		return s
	end

	-- joint turn away from rest about its axis, degrees
	local function turned(part)
		local weld = part.Motion
		local offset = weld:GetAttribute("MotionRest"):Inverse() * weld.C0
		return math.deg(math.atan2(offset.UpVector.Z, offset.UpVector.Y)), offset
	end

	local function label(gui, name)
		return gui:FindFirstChild(name, true)
	end

	t.it("part-built car: wheel, lever, pedals, gauges and console follow the state", function()
		local s = scene({ id = "sentinel" })
		s:sit()
		s.Cockpit.update(s.dt)
		local cluster = s.find("ClusterScreen"):FindFirstChild("Cluster")
		local console = s.find("DashScreen"):FindFirstChild("Console")
		expect(cluster).never.toBeNil()
		expect(console).never.toBeNil()
		expect(cluster.Face).toBe(roblox.Enum.NormalId.Back)
		-- the gauges are drawn only for a camera that can read them
		s.camera.CFrame = s.root.CFrame * CFrame.new(-1.4, 1.5, 1)

		s.model:SetAttribute("OdometerMiles", 48213.2)
		s.model:SetAttribute("LightStage", 3)
		s.model:SetAttribute("SirenTone", "yelp")
		local lock = s.def.chassis.steering.lock
		s.steer(lock)
		s.drive({ rpm = 4000, speed = 0, gear = 1, throttle = 1, brake = 0 }, 3)
		local wheel = turned(s.find("SteeringWheel"))
		expect(wheel).never.toBeNil()
		-- right lock is clockwise for the driver: a negative turn about the joint axis
		local _, offset = turned(s.find("SteeringWheel"))
		local full = CFrame.Angles(-math.rad(225), 0, 0)
		expect((offset.UpVector - full.UpVector).Magnitude).toBeLessThan(0.03)
		expect((offset.Position).Magnitude).toBeLessThan(1e-4)
		expect((turned(s.find("PedalThrottle")))).toBeGreaterThan(10)
		expect(math.abs((turned(s.find("PedalBrake"))))).toBeLessThan(0.01)
		s.drive({ throttle = 0, brake = 1 }, 1)
		expect((turned(s.find("PedalBrake")))).toBeGreaterThan(8)
		expect(math.abs((turned(s.find("PedalThrottle"))))).toBeLessThan(0.05)
		expect((turned(s.find("Shifter")))).toBeNear(10, 0.05)

		expect(label(cluster, "Odometer").Text).toBe("048213")
		expect(label(cluster, "Gear").Text).toBe("1")
		expect(string.find(label(cluster, "Selector").Text, "[D]", 1, true)).never.toBeNil()
		expect(label(console, "Status").Text).toBe("CODE 3")
		expect(label(console, "yelp").BackgroundColor3).never.toBe(label(console, "wail").BackgroundColor3)
		expect(s.Cockpit.getReading().rpm).toBeNear(4000, 5)
	end)

	t.it("rim and spokes hang on the steering wheel, so one joint turns it", function()
		local s = scene()
		local hub = s.find("SteeringWheel")
		local hanging = 0
		for _, part in s.model.Body:GetChildren() do
			if part.Name == "SteeringRim" or part.Name == "SteeringSpoke" then
				hanging += 1
				expect(part:FindFirstChildOfClass("WeldConstraint").Part0).toBe(hub)
			end
		end
		expect(hanging).toBe(10)
	end)

	t.it("mesh car: draws around the 3D needles and moves the mesh parts", function()
		expect(ready).toBe(true)
		local s = scene({ mesh = true })
		s:sit()
		s.env.advance(s.dt, 60)
		local container = s.model.MeshCar
		local screen = container.ClusterScreen
		local cluster = screen:FindFirstChild("Cluster")
		expect(cluster).never.toBeNil()
		expect(cluster.Face).toBe(roblox.Enum.NormalId.Front)
		-- the dials are drawn at the needles' pivots: left and right of the middle, no drawn needles
		expect(label(cluster, "RpmDial").Position.X.Offset).toBeLessThan(400)
		expect(label(cluster, "SpeedDial").Position.X.Offset).toBeGreaterThan(600)
		expect(label(cluster, "RpmNeedle")).toBeNil()
		s.drive({ rpm = 0, speed = 0, throttle = 0 }, 3)
		expect((turned(container.NeedleRpm))).toBeNear(135, 0.2) -- zero is at lower left
		s.drive({ rpm = 4000 }, 2)
		local reading = s.Cockpit.getReading()
		local _, offset = turned(container.NeedleRpm)
		local want = CFrame.Angles(-math.rad(-135 + 270 * reading.rpmFraction), 0, 0)
		expect((offset.UpVector - want.UpVector).Magnitude).toBeLessThan(0.01)
		-- on the mesh, not on the hidden part-built wheel
		s.steer(10)
		s.drive({}, 1)
		expect((turned(container.SteeringWheel))).toBeLessThan(-30)
		-- stays with the car when it drives off
		s.root.CFrame = CFrame.new(300, 3, -80) * CFrame.Angles(0, 1, 0)
		local joint = container.SteeringWheel.Motion
		expect(joint.Part0).toBe(s.root)
	end)

	t.it("rebuilds the screens when the theme or the body changes, removes them on exit", function()
		local s = scene()
		s:sit()
		s.Cockpit.update(s.dt)
		local part = s.find("ClusterScreen")
		local first = part.Cluster
		s.model:SetAttribute("DashTheme", "amber")
		s.drive({}, 0.5)
		expect(first.Parent).toBeNil()
		expect(part:FindFirstChild("Cluster")).never.toBeNil()
		s.controllers.InputController.press("ExitVehicle", true)
		s.env.flush()
		expect(part:FindFirstChild("Cluster")).toBeNil()
		expect(s.Cockpit.getReading()).toBeNil()
	end)

	t.it("screens take their width from the quad's own proportions", function()
		local env = t.newEnv({ side = "client" })
		local Cluster = env.require(CLIENT .. "Cockpit/Cluster")
		local Console = env.require(CLIENT .. "Cockpit/Console")
		local Instruments = env.require(SHARED .. "Vehicle/Cockpit/Instruments")
		local scale = Instruments.scale(7200, 255)
		local function quad(width, height)
			local part = Instance.new("Part")
			part.Size = Vector3.new(width / 280, height / 280, 0.05)
			return part
		end
		-- square pixels, everything inside the design area
		local function check(gui, part, height)
			local canvas, root = gui.CanvasSize, gui.Background.Root
			expect(canvas.X / canvas.Y).toBeNear(part.Size.X / part.Size.Y, 0.01)
			expect(root.Size.X.Offset).toBe(canvas.X)
			expect(root.Size.Y.Offset).toBe(height)
			for _, child in root:GetChildren() do
				local halfX = if child:IsA("TextLabel") then 0 else child.Size.X.Offset / 2
				expect(child.Position.X.Offset - halfX).toBeGreaterOrEqual(-1)
				expect(child.Position.X.Offset + halfX).toBeLessOrEqual(canvas.X + 1)
			end
			return canvas
		end
		for _, kind in { "classic", "digital", "exotic" } do
			local part = quad(300, 112) -- the M4-class cluster
			local canvas = check(Cluster.build(part, kind, scale, Cluster.theme("patrol")).gui, part, 380)
			expect(canvas.X).toBe(1018)
			part = quad(250, 150) -- too narrow: the smallest layout, bars above and below
			canvas = check(Cluster.build(part, kind, scale, Cluster.theme("patrol")).gui, part, 380)
			expect(canvas.X).toBe(Cluster.MIN_WIDTH)
			expect(canvas.Y).toBeGreaterThan(380)
		end
		for _, size in { { 268, 108 }, { 238, 146 }, { 120, 160 } } do
			local part = quad(size[1], size[2])
			local view = Console.build(part, roblox.Color3.new(0, 0, 1))
			local canvas = check(view.gui, part, 400)
			local edge = 0
			for _, name in { "stage1", "stage2", "stage3", "wail", "yelp", "phaser", "hilo", "horn" } do
				local key = view.keys[name].frame
				expect(key.Position.X.Offset - key.Size.X.Offset / 2).toBeGreaterThan(edge) -- no overlap
				edge = key.Position.X.Offset + key.Size.X.Offset / 2
			end
			expect(edge).toBeLessThan(canvas.X)
		end
	end)

	t.it("the sign of a pivot's axis decides the direction (floor-hinged throttle)", function()
		expect(ready).toBe(true)
		local s = scene({ mesh = true, pack = "detailed" })
		s:sit()
		s.env.advance(s.dt, 60)
		local container = s.model.MeshCar
		local function centre(name)
			local weld = container[name].Motion
			return (weld.C0 * weld.C1:Inverse()).Position
		end
		s.drive({ throttle = 0, brake = 0 }, 1)
		local throttle, brake = centre("PedalThrottle"), centre("PedalBrake")
		s.drive({ throttle = 1, brake = 1 }, 1)
		-- the throttle stands on its hinge (axis -1 0 0), the brake hangs (axis 1 0 0):
		-- the same positive press moves both pads forward
		expect(centre("PedalThrottle").Z).toBeLessThan(throttle.Z - 0.04)
		expect(centre("PedalBrake").Z).toBeLessThan(brake.Z - 0.03)
		expect(centre("PedalThrottle").Y).toBeLessThan(throttle.Y) -- tips over the top
		expect(centre("PedalThrottle").X).toBeNear(throttle.X, 1e-4)
	end)

	t.it("creates nothing per frame and few instances per screen", function()
		for _, id in { "sentinel", "stratos", "vantor" } do
			local s = scene({ id = id })
			s:sit()
			s.Cockpit.update(s.dt)
			local before = #s.model:GetDescendants()
			local cluster = #s.find("ClusterScreen").Cluster:GetDescendants()
			local console = #s.find("DashScreen").Console:GetDescendants()
			s.drive({ rpm = 5000, speed = 90, throttle = 1 }, 2)
			expect(#s.model:GetDescendants()).toBe(before)
			expect(cluster).toBeLessOrEqual(130)
			expect(console).toBeLessOrEqual(60)
			print(string.format("[measure] %s cockpit: cluster %d, console %d instances", id, cluster, console))
		end
	end)

	t.it("the cockpit view sits at the driver's eyes, hides the own head and clears the windows", function()
		local s = scene({ rig = true })
		s:sit()
		s.controllers.CameraController.setMode("cockpit")
		s.env.advance(s.dt, 30)
		local seat = s.model.DriveSeat
		local at = s.root.CFrame:PointToObjectSpace(s.camera.CFrame.Position)
		local seatAt = s.root.CFrame:PointToObjectSpace(seat.CFrame.Position)
		expect(at.X).toBeNear(seatAt.X, 0.2)
		expect(at.Y).toBeGreaterThan(seatAt.Y + 2)
		expect(at.Z).toBeLessThan(seatAt.Z)
		-- below the roof, behind the wheel, looking ahead
		expect(s.camera.CFrame.LookVector.Z).toBeLessThan(-0.95)
		local wheel = s.root.CFrame:PointToObjectSpace(s.find("SteeringWheel").CFrame.Position)
		expect(at.Z).toBeGreaterThan(wheel.Z + 0.5)
		-- the default camera scripts measure from the focus: far from the head
		expect((s.camera.Focus.Position - s.camera.CFrame.Position).Magnitude).toBeGreaterThan(8)

		local character = s.player.Character
		expect(character.Head.LocalTransparencyModifier).toBe(1)
		expect(character:FindFirstChildOfClass("Accessory").Handle.LocalTransparencyModifier).toBe(1)
		local glass
		for _, part in s.model.Body:GetChildren() do
			if part:GetAttribute("Skin") == "glass" then
				glass = part
			end
		end
		expect(glass.LocalTransparencyModifier).toBeGreaterThan(0.5)
		-- the dashboard is lit at night: one light by the driver's head, gone with the view
		local lamp = s.root:FindFirstChild("CabinLight")
		expect(lamp ~= nil).toBe(true)
		expect((lamp.Position - at).Magnitude).toBeLessThan(1.2)
		expect(lamp.PointLight.Range).toBeGreaterOrEqual(5)

		s.controllers.CameraController.setMode("chase")
		s.env.advance(s.dt, 5)
		expect(s.root:FindFirstChild("CabinLight")).toBe(nil)
		expect(character.Head.LocalTransparencyModifier).toBe(0)
		expect(glass.LocalTransparencyModifier).toBe(0)
	end)

	t.it("cockpit view: looks over the shoulder, leans with g, same at 30 and 240 FPS", function()
		local poses = {}
		for _, fps in { 30, 240 } do
			local s = scene({ fps = fps })
			s:sit()
			s.controllers.CameraController.setMode("cockpit")
			s.env.advance(s.dt, fps)
			s.controllers.InputController.press("LookBack", true)
			s.env.advance(s.dt, math.floor(fps * 0.1))
			poses[fps] = s.camera.CFrame
			s.env.advance(s.dt, fps)
			expect(s.camera.CFrame.LookVector.Z).toBeGreaterThan(0.8)
			s.controllers.InputController.press("LookBack", false)
			s.env.advance(s.dt, fps)
			expect(s.camera.CFrame.LookVector.Z).toBeLessThan(-0.95)
		end
		expect((poses[30].LookVector - poses[240].LookVector).Magnitude).toBeLessThan(0.02)

		local env = t.newEnv({ side = "client" })
		local Camera = env.require(CLIENT .. "Cockpit/CockpitCamera")
		local eye = Vector3.new(-1.4, 1, 0)
		local still = Camera.headPose(eye, Vector3.zero, 0, 0, Vector3.zero)
		local braking = Camera.headPose(eye, Vector3.new(0, 0, 1), 0, 0, Vector3.zero) -- deceleration points back
		expect(braking.Position.Z).toBeLessThan(still.Position.Z) -- the head moves forward
		local crash = Camera.headPose(eye, Vector3.new(0, 0, 50), 0, 0, Vector3.zero)
		expect((crash.Position - still.Position).Magnitude).toBeLessThan(0.17)
		local yaw = Camera.lookTarget(1, false, Vector2.zero, Vector2.zero)
		expect(yaw).toBeLessThan(0) -- into a right-hand bend
	end)

	t.it("hands hold the wheel and the right one goes to the lever for a change", function()
		local s = scene({ id = "fury", rig = true })
		s:sit()
		s.drive({ gear = 1, throttle = 0.5, transmission = "manual" }, 3)
		local grips = { s.root:FindFirstChild("GripLeft"), s.root:FindFirstChild("GripRight") }
		local controls = 0
		for _, child in s.humanoid:GetChildren() do
			if child:IsA("IKControl") then
				controls += 1
				expect(child.EndEffector.Parent).toBe(s.player.Character)
				expect(table.find(grips, child.Target)).never.toBeNil()
			end
		end
		expect(controls).toBe(2)
		local hub = s.find("SteeringWheel").Motion.C0.Position
		local left, right = grips[1].CFrame.Position, grips[2].CFrame.Position
		expect(left.X).toBeLessThan(hub.X - 0.3)
		expect(right.X).toBeGreaterThan(hub.X + 0.3)
		expect((left - hub).Magnitude).toBeNear(0.56 * 0.9, 0.02)
		-- fingers forward, thumbs up
		expect(grips[1].CFrame.LookVector.Y).toBeGreaterThan(0.8)
		expect(grips[1].CFrame.UpVector.Z).toBeGreaterThan(0.8)

		local lever = s.find("Shifter")
		s.drive({ gear = 2, throttle = 0.5 }, 0.25)
		local knob = lever.Motion.C0 * lever.Motion.C1:Inverse() * CFrame.new(0, lever.Size.Y / 2, 0)
		expect((grips[2].CFrame.Position - knob.Position).Magnitude).toBeLessThan(0.1)
		expect((grips[1].CFrame.Position - left).Magnitude).toBeLessThan(0.01)
		s.drive({ gear = 2, throttle = 0.5 }, 1)
		expect((grips[2].CFrame.Position - right).Magnitude).toBeLessThan(0.01)

		s.controllers.InputController.press("ExitVehicle", true)
		s.env.flush()
		expect(s.humanoid:FindFirstChildOfClass("IKControl")).toBeNil()
		expect(s.root:FindFirstChild("GripLeft")).toBeNil()
	end)

	-- pose of the driver's arm part `name`, chassis space
	local function limb(s, name)
		local folder = s.model:FindFirstChild("DriverArms")
		local part = folder and folder:FindFirstChild(name)
		return part and part.Arm.C0, part
	end

	t.it("cockpit view: slim driver's arms hold the rim instead of the avatar", function()
		for _, id in { "sentinel", "fury" } do
			local s = scene({ id = id, rig = true })
			local Arms = s.env.require(CLIENT .. "Cockpit/Arms")
			local character = s.player.Character
			s:sit()
			s.env.advance(s.dt, 30)
			expect(s.model:FindFirstChild("DriverArms")).toBeNil() -- chase view: the avatar
			expect(character.LeftHand.LocalTransparencyModifier).toBe(0)

			s.controllers.CameraController.setMode("cockpit")
			s.env.advance(s.dt, 60)
			for _, name in { "Head", "LeftHand", "RightUpperArm" } do
				expect(character[name].LocalTransparencyModifier).toBe(1)
			end
			local wheel = s.find("SteeringWheel")
			local hub = wheel.Motion.C0.Position
			for _, side in { "L", "R" } do
				local sign = if side == "L" then -1 else 1
				local glove, hand = limb(s, "Glove" .. side)
				local fore, sleeve = limb(s, "Forearm" .. side)
				local upper = limb(s, "UpperArm" .. side)
				-- each hand on its own side of the rim, both parts far slimmer than the wheel
				expect(sign * (glove.Position.X - hub.X)).toBeBetween(0.4, 0.9)
				expect(math.max(hand.Size.X, hand.Size.Y)).toBeLessThan(0.5)
				expect(math.min(sleeve.Size.Y, sleeve.Size.Z)).toBeLessThan(0.4)
				-- the arm comes from the driver, below the eye
				expect(upper.Position.Z).toBeGreaterThan(fore.Position.Z)
				expect(fore.Position.Z).toBeGreaterThan(hub.Z)
				local eye = s.root.CFrame:PointToObjectSpace(s.camera.CFrame.Position)
				expect(upper.Position.Y).toBeLessThan(eye.Y - 0.6)
				expect(hand.CanCollide or hand.CanQuery or not hand.Massless).toBe(false)
			end
			expect(#s.model.DriverArms:GetChildren()).toBe(6)
			expect(Arms.FOREARM + Arms.UPPER).toBeLessThan(2)

			s.controllers.CameraController.setMode("chase")
			s.env.advance(s.dt, 5)
			expect(s.model:FindFirstChild("DriverArms")).toBeNil()
			expect(character.LeftHand.LocalTransparencyModifier).toBe(0)

			-- leaving the car from the cockpit view gives the avatar back too
			s.controllers.CameraController.setMode("cockpit")
			s.env.advance(s.dt, 60)
			expect(s.model:FindFirstChild("DriverArms")).never.toBeNil()
			s.controllers.InputController.press("ExitVehicle", true)
			s.env.flush()
			s.env.advance(s.dt, 5)
			expect(s.model:FindFirstChild("DriverArms")).toBeNil()
			expect(character.RightUpperArm.LocalTransparencyModifier).toBe(0)
			expect(s.env.errors()).toEqual({})
		end
	end)

	t.it("driver's arms: hands follow the rim, the right one shifts, joints never come apart", function()
		local s = scene({ id = "fury" }) -- no avatar limbs needed
		s:sit()
		s.controllers.CameraController.setMode("cockpit")
		s.env.advance(s.dt, 30)
		local start = limb(s, "GloveR")
		s.steer(12)
		s.drive({ gear = 1, throttle = 0.5, transmission = "manual" }, 2)
		local turned = limb(s, "GloveR")
		expect(turned.Position.Y).toBeLessThan(start.Position.Y - 0.1) -- right turn: down on the right
		s.steer(0)
		s.drive({ gear = 1 }, 2)
		s.drive({ gear = 2, throttle = 0.5 }, 0.25)
		local lever = s.find("Shifter")
		local knob = lever.Motion.C0 * lever.Motion.C1:Inverse() * CFrame.new(0, lever.Size.Y / 2, 0)
		expect((limb(s, "GloveR").Position - knob.Position).Magnitude).toBeLessThan(0.2)

		local Arms = s.env.require(CLIENT .. "Cockpit/Arms")
		for _, wrist in
			{
				Vector3.new(0.6, -1, -2.2),
				Vector3.new(0.6, -1, -4),
				Vector3.new(0.3, -0.9, -0.4),
				Vector3.new(0.68, -0.85, 0.2),
			}
		do
			local elbow, shoulder = Arms.elbow(Vector3.new(0.68, -0.85, 0.2), wrist, 1)
			expect((elbow - wrist).Magnitude).toBeNear(Arms.FOREARM, 1e-3)
			expect((elbow - shoulder).Magnitude).toBeNear(Arms.UPPER, 1e-3)
			expect(elbow.Y).toBeLessThan(math.max(wrist.Y, shoulder.Y) + 1e-3) -- elbows hang down
		end
	end)

	t.it("ships modelled arms that open and decode", function()
		local env = t.newEnv({ side = "client" })
		local pack = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_driver")
		local MeshPack = env.require(SHARED .. "Vehicle/Mesh/MeshPack")
		expect(#pack.data.parts).toBe(4)
		local PartRoles = env.require(SHARED .. "Vehicle/Mesh/PartRoles")
		expect(pack.data.triangles).toBeLessThan(12000)
		for _, info in pack.data.parts do
			expect(table.find({ "GloveL", "GloveR", "Forearm", "UpperArm" }, info.name)).never.toBeNil()
			-- cloth and leather in their own colours, not lamp glass
			expect(PartRoles.equipment(info.name).skin).toBe("vertex")
			expect(PartRoles.equipment(info.name).material).toBe(roblox.Enum.Material.SmoothPlastic)
			local _, size = MeshPack.centre(MeshPack.read(pack, info.name))
			expect(size.Magnitude).toBeLessThan(1.4)
		end
	end)

	t.it("a character without R15 limbs simply has no hands on the wheel", function()
		local s = scene()
		s:sit()
		s.drive({}, 0.5)
		expect(s.humanoid:FindFirstChildOfClass("IKControl")).toBeNil()
		expect(s.root:FindFirstChild("GripLeft")).toBeNil()
		expect(#s.env.warnings()).toBe(0)
	end)

	t.it("other cars turn their steering wheel only nearby", function()
		local s = scene()
		local Builder = s.env.require(SHARED .. "Vehicle/VehicleBuilder")
		local other = Builder.build(s.def, {}, { plate = "OTHER" })
		other:PivotTo(CFrame.new(20, 3, 0))
		other.Parent = s.env.workspace
		s.camera.CFrame = CFrame.new(0, 5, 0)
		s.model:RemoveTag("VehicleModel")
		local mount = other.Wheels.FR.Hub.Mount
		mount.C0 = CFrame.new(mount.C0.Position) * CFrame.Angles(0, -math.rad(15), 0)
		s.env.advance(s.dt, 60)
		expect(s.Cockpit.countOthers()).toBe(1)
		local wheel = other:FindFirstChild("SteeringWheel", true)
		expect((turned(wheel))).toBeLessThan(-30)
		expect(wheel.Parent:FindFirstChild("Cluster", true)).toBeNil()
		s.camera.CFrame = CFrame.new(0, 5, 400)
		s.env.advance(s.dt, 30)
		expect(s.Cockpit.countOthers()).toBe(0)
	end)
end
