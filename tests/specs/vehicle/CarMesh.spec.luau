-- Mesh cars built on the client from packs: CarMeshController + CarMesh/*
-- dress a VehicleBuilder car, follow its loadout and lamps, and leave the
-- part-built car alone whenever anything fails. The packs are synthetic
-- (support/demo_pack.py), the engine's mesh API is the shim in
-- tests/harness/ext/mesh.luau.

return function(t)
	local expect = t.expect
	local Packs = t.load("specs/vehicle/support/PackFixture")
	local ready = Packs.load()
	local roblox = require("@lune/roblox")
	local CFrame, Vector3, Enum, Instance, Color3 =
		roblox.CFrame, roblox.Vector3, roblox.Enum, roblox.Instance, roblox.Color3
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	local env, Controller, Factory, VehicleBuilder, Customization, Catalog, Looks, AssetService

	t.beforeEach(function()
		expect(ready).toBe(true)
		env = t.newEnv({ side = "client" })
		-- only the packs a test installs, whichever cars already have one
		local shipped = env.find("ReplicatedStorage/Shared"):FindFirstChild("CarMeshes")
		if shipped then
			shipped:ClearAllChildren()
		end
		env.addPlayer("Viewer", 1)
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
		Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Looks = env.require("ReplicatedStorage/Shared/Vehicle/Styles/Looks")
		AssetService = env.game:GetService("AssetService")
	end)

	local function start(id, pack)
		Packs.install(env, pack or "demo", id or "sentinel")
		Controller = env.require(CLIENT .. "Controllers/CarMeshController")
		Factory = env.require(CLIENT .. "CarMesh/MeshFactory")
		Controller.Start(Controller)
		workspace_eye(env)
	end

	function workspace_eye(e, position)
		local cam = e.workspace.CurrentCamera
		if not cam then
			cam = Instance.new("Camera")
			cam.Parent = e.workspace
			e.workspace.CurrentCamera = cam
		end
		cam.CFrame = CFrame.new(position or Vector3.new(0, 5, 20))
	end

	local function spawnCar(options, loadout, at)
		options = options or {}
		local def = Catalog.get(options.id or "sentinel")
		local model = VehicleBuilder.build(
			def,
			loadout or Customization.defaultLoadout(def),
			{ plate = "MHP 77", unit = "9", display = options.display }
		)
		model:PivotTo(at or CFrame.new(0, 3, 0))
		model.Parent = options.parent or env.workspace
		return model, def
	end

	local function track(model)
		env.require("ReplicatedStorage/Shared/Core/Log")
		local signal = env.game:GetService("CollectionService"):GetInstanceAddedSignal("VehicleModel")
		signal:Fire(model)
	end

	local function settle(seconds)
		for _ = 1, math.ceil((seconds or 0.5) * 60) do
			env.advance(1 / 60)
			Controller.update(1 / 60)
		end
	end

	-- Lune has no default for LocalTransparencyModifier: unset reads as 0
	local function modifier(part)
		local ok, value = pcall(function()
			return part.LocalTransparencyModifier
		end)
		return if ok then value else 0
	end

	local function meshParts(model)
		local out = {}
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				table.insert(out, d)
			end
		end
		return out
	end

	local function warningsWith(text)
		local n = 0
		for _, line in env.warnings() do
			if string.find(line, text, 1, true) then
				n += 1
			end
		end
		return n
	end

	-- every visible part-built part (Hubs, Chassis and seat are invisible anyway)
	local function visibleBuilt(model, rig)
		local out = {}
		for _, name in { "Body", "Wheels", "Lightbar", "Lamps" } do
			for _, d in model[name]:GetDescendants() do
				if d:IsA("BasePart") and not rig.own[d] and d.Name ~= "Hub" and modifier(d) < 1 then
					table.insert(out, d)
				end
			end
		end
		return out
	end

	t.describe("dressing", function()
		t.it("replaces the part-built car with welded, massless mesh parts", function()
			start()
			local model = spawnCar()
			track(model)
			settle()
			local rig = Controller.get(model)
			expect(rig).never.toBeNil()
			expect(rig.level).toBe("near")
			expect(#visibleBuilt(model, rig)).toBe(0)
			local parts = meshParts(model)
			expect(#parts).toBeGreaterThan(30)
			for _, part in parts do
				expect(part.CanCollide).toBe(false)
				expect(part.CanQuery).toBe(false)
				expect(part.Massless).toBe(true)
				expect(part.Anchored).toBe(false)
				local joints = 0
				for _, child in part:GetChildren() do
					expect(child:IsA("WeldConstraint")).toBe(false)
					if child:IsA("Weld") then
						joints += 1
						expect(child.Part1).toBe(part)
					end
				end
				expect(joints).toBe(1)
				expect(part:GetAttribute("TestNormals")).toBe(true)
			end
			print(
				string.format(
					"[measure] mesh car near: %d mesh parts, %d instances",
					#parts,
					#model.MeshCar:GetDescendants() + 1
				)
			)
		end)

		t.it("puts parts where the pack says, whatever pose the car has", function()
			start()
			local model = spawnCar(nil, nil, CFrame.new(50, 9, -20) * CFrame.Angles(0.1, 1.2, 0))
			track(model)
			settle()
			local chassis = model.PrimaryPart
			local chassisY = Catalog.get("sentinel").body.rideHeight
				+ (Catalog.get("sentinel").body.height - Catalog.get("sentinel").body.rideHeight) / 2
			local head = model.Lamps:FindFirstChild("HeadR")
			local at = chassis.CFrame:PointToObjectSpace(head.CFrame.Position)
			expect(at.X).toBeNear(2.4, 0.01)
			expect(at.Y + chassisY).toBeNear(2.6, 0.01)
			expect(at.Z).toBeNear(-9.3, 0.01)
			expect(head.Joint.C0.Position.X).toBeNear(2.4, 0.01)
		end)

		t.it("keeps names, lamps and light modules unique for the other controllers", function()
			start()
			local model = spawnCar()
			track(model)
			settle()
			for _, name in VehicleBuilder.LAMP_NAMES do
				local lamp = model.Lamps:FindFirstChild(name)
				expect(lamp:IsA("MeshPart")).toBe(true)
				expect(type(lamp:GetAttribute("LampKind"))).toBe("string")
				if lamp.Name == "IndicatorRL" or lamp.Name == "IndicatorRR" then -- flagged red in the demo pack
					expect(lamp:GetAttribute("OnColor")).toBe(Color3.fromRGB(255, 42, 30))
				elseif lamp.Name == "IndicatorFL" then
					expect(lamp:GetAttribute("OnColor")).toBe(Color3.fromRGB(255, 150, 20))
				end
			end
			local kinds, groups = 0, 0
			for _, d in model:GetDescendants() do
				if d:GetAttribute("LampKind") then
					kinds += 1
				end
				if d:GetAttribute("Group") then
					groups += 1
					expect(modifier(d)).toBe(0)
				end
			end
			expect(kinds).toBe(12)
			expect(groups).toBe(4) -- the default "led" bar
			local cluster = model:FindFirstChild("ClusterScreen", true)
			expect(cluster:GetAttribute("Face")).toBe("Front")
			-- the visible side of the screen faces the driver
			local toDriver = model.PrimaryPart.CFrame:VectorToObjectSpace(cluster.CFrame.LookVector)
			expect(toDriver.Z).toBeNear(1, 0.01)
			local Labels = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Labels")
			expect(Labels.getText(model, "PlateFront")).toBe("MHP 77")
			expect(Labels.getText(model, "PlateRear")).toBe("MHP 77")
			expect(Labels.getText(model, "UnitNumber")).toBe("9")
		end)

		t.it("mounts the light bar at the pack's empty and the push bar on its nose", function()
			start()
			local def = Catalog.get("sentinel")
			local loadout = Customization.defaultLoadout(def)
			for _, item in Customization.itemsForSlot("pushbar", def) do
				if item.visual and item.visual.pushbar == "bar" then
					loadout.pushbar = item.id
				end
			end
			local model = spawnCar(nil, loadout)
			track(model)
			settle()
			local chassis = model.PrimaryPart
			local module = model.Lightbar:FindFirstChild("L1")
			expect(module).never.toBeNil()
			local at = chassis.CFrame:PointToObjectSpace(module.CFrame.Position)
			local chassisY = def.body.rideHeight + (def.body.height - def.body.rideHeight) / 2
			expect(at.Y + chassisY - module.Size.Y / 2).toBeNear(5.2, 0.02) -- LightbarMount height
			expect(at.Z).toBeNear(0.2, 0.02)
			local push = model.MeshCar:FindFirstChild("PushBar")
			expect(push).never.toBeNil()
			local nose = Controller.get(model).set.hits.noseMid.Z
			local z = chassis.CFrame:PointToObjectSpace(push.CFrame.Position).Z
			expect(z + push.Size.Z / 2).toBeLessThan(nose)
		end)

		t.it("wheels follow the hubs; left ones face out; calipers do not spin", function()
			start()
			local model = spawnCar()
			track(model)
			settle()
			local rims, calipers = 0, {}
			for _, part in model.MeshCar:GetChildren() do
				if part.Name == "WheelRim" or part.Name == "RearRim" then
					rims += 1
					local hub = part.Joint.Part0
					expect(hub.Name).toBe("Hub")
					local out = part.Joint.C0:VectorToWorldSpace(Vector3.xAxis).X
					expect(out).toBeNear(if string.sub(hub.Parent.Name, 2) == "L" then -1 else 1, 1e-3)
				elseif part.Name == "WheelCaliper" then
					table.insert(calipers, part)
				end
			end
			expect(rims).toBe(4)
			expect(#calipers).toBe(4)
			-- steer and spin the front right wheel: the caliper turns, it never rolls
			local Bridge = env.require("ReplicatedStorage/Shared/Vehicle/ChassisBridge")
			local mount = model.Wheels.FR.Hub.Mount
			local anchor = mount.C0.Position
			mount.C0 = Bridge.wheelC0(anchor, 0.2, 0.4, 2.1)
			Controller.update(1 / 60)
			local front
			for _, part in calipers do
				local c0 = part.Joint.C0.Position
				if c0.X > 0 and c0.Z < 0 then
					front = part.Joint.C0
				end
			end
			expect(front.UpVector.Y).toBeNear(1, 1e-3)
			expect(math.abs(front.RightVector.Z)).toBeNear(math.sin(0.4), 1e-3)
		end)

		t.it("moving parts hang on a Motion joint at their pivot", function()
			start()
			local model = spawnCar()
			track(model)
			settle()
			local Motion = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Motion")
			local wheel = model.MeshCar:FindFirstChild("SteeringWheel")
			local joint = Motion.find(wheel)
			expect(joint).never.toBeNil()
			local rest = joint:GetAttribute("MotionRest")
			expect(rest.Position.X).toBeNear(-1.4, 0.01)
			expect(rest.RightVector.Y).toBeNear(math.sin(math.rad(20)), 0.01)
			expect(rest.RightVector.Z).toBeNear(math.cos(math.rad(20)), 0.01)
			for _, name in { "Shifter", "PedalThrottle", "PedalBrake", "NeedleRpm", "NeedleSpeed" } do
				expect(Motion.find(model.MeshCar:FindFirstChild(name))).never.toBeNil()
			end
		end)
	end)

	t.describe("loadout", function()
		t.it("paint, livery, tint and rims colour the mesh like the part-built car", function()
			start()
			local def = Catalog.get("sentinel")
			local loadout = Customization.defaultLoadout(def)
			loadout.livery = "livery_heritage"
			local model = spawnCar(nil, loadout)
			track(model)
			settle()
			local look = Looks.resolve(loadout)
			local mesh = model.MeshCar
			expect(mesh.Body.Color).toEqual(look.paint)
			expect(mesh.Body_door.Color).toEqual(look.secondary)
			expect(mesh.Body_roof.Color).toEqual(look.secondary)
			expect(mesh.Glass.Transparency).toBeNear(look.glassTransparency, 1e-3)
			expect(mesh.WheelRim.Color).toEqual(look.rim)
			-- the rim keeps its modelled size (the part-built one is rescaled)
			expect(mesh.WheelRim.Size.Y).toBeNear(1.2 * 0.72 * 2, 0.02)
			expect(mesh.Trim.Color).toEqual(Color3.new(1, 1, 1)) -- baked colours show
		end)

		t.it("a loadout change on a deployed car is applied on the next frame", function()
			start()
			local model, def = spawnCar()
			track(model)
			settle()
			local loadout = Customization.defaultLoadout(def)
			loadout.livery = "livery_heritage"
			VehicleBuilder.applyLoadout(model, def, loadout)
			env.signal(model, "AttributeChanged:Loadout"):Fire()
			local ok = pcall(function()
				model:GetAttributeChangedSignal("Loadout"):Fire()
			end)
			expect(ok).toBe(true)
			settle(0.1)
			local rig = Controller.get(model)
			expect(#visibleBuilt(model, rig)).toBe(0)
			expect(model.MeshCar.Body_door.Color).toEqual(Color3.fromRGB(200, 180, 140))
			local groups = 0
			for _, d in model:GetDescendants() do
				if d:GetAttribute("Group") then
					groups += 1
				end
			end
			expect(groups).toBe(4)
		end)

		t.it("display cars are anchored, follow PivotTo and refresh in the same frame", function()
			start()
			local model, def = spawnCar({ display = true })
			track(model)
			settle()
			local body = model.MeshCar.Body
			expect(body.Anchored).toBe(true)
			expect(body:FindFirstChildOfClass("Weld")).toBeNil()
			local rel = model.PrimaryPart.CFrame:ToObjectSpace(body.CFrame)
			model:PivotTo(CFrame.new(5, 3, 1) * CFrame.Angles(0, 1, 0))
			local after = model.PrimaryPart.CFrame:ToObjectSpace(body.CFrame)
			expect((after.Position - rel.Position).Magnitude).toBeLessThan(1e-3)
			local loadout = Customization.defaultLoadout(def)
			loadout.livery = "livery_heritage"
			VehicleBuilder.applyLoadout(model, def, loadout)
			model:GetAttributeChangedSignal("Loadout"):Fire()
			expect(#visibleBuilt(model, Controller.get(model))).toBe(0)
			expect(model.MeshCar.Body_roof.Color).toEqual(Color3.fromRGB(200, 180, 140))
		end)
	end)

	t.it("a garage style colours the mesh and brings its bolt-ons", function()
		start()
		local StyleApply = env.require("ReplicatedStorage/Shared/Vehicle/StyleApply")
		for _, display in { true, false } do
			local model, def = spawnCar({ display = display })
			track(model)
			settle()
			local loadout = Customization.defaultLoadout(def)
			local style = { paint = "12AB34", rimColor = "AA2211", spotlight = "both" }
			StyleApply.dress(model, def, loadout, style, {})
			model:GetAttributeChangedSignal("Dressed"):Fire()
			settle(0.1)
			local painted, rims = 0, 0
			for _, part in model.MeshCar:GetDescendants() do
				if part:IsA("BasePart") and part.Color == Color3.fromHex("#12ab34") then
					painted += 1
				elseif part:IsA("BasePart") and part.Color == Color3.fromHex("#aa2211") then
					rims += 1
				end
			end
			expect(painted).toBeGreaterThan(0)
			expect(#visibleBuilt(model, Controller.get(model))).toBe(0)
		end
	end)

	t.describe("distance levels", function()
		t.it("drops the interior in the middle distance and shows the part-built car far away", function()
			start()
			local model = spawnCar()
			track(model)
			settle()
			local rig = Controller.get(model)
			local near = #meshParts(model)
			workspace_eye(env, Vector3.new(0, 5, 400))
			settle(0.6)
			expect(rig.level).toBe("mid")
			expect(#meshParts(model)).toBeLessThan(near)
			expect(model.MeshCar:FindFirstChild("Interior")).toBeNil()
			expect(model.MeshCar:FindFirstChild("Body")).never.toBeNil()
			print(string.format("[measure] mesh car mid: %d mesh parts (near %d)", #meshParts(model), near))
			workspace_eye(env, Vector3.new(0, 5, 2000))
			settle(0.6)
			expect(rig.level).toBe("off")
			expect(#meshParts(model)).toBe(0)
			-- the part-built car is back, names and lamps included
			expect(model.Lamps.HeadL:GetAttribute("LampKind")).toBe("head")
			expect(modifier(model.Lamps.HeadL)).toBe(0)
			expect(model:FindFirstChild("PlateFront", true):IsA("SurfaceGui")).toBe(true)
			for _, d in model:GetDescendants() do
				expect(string.sub(d.Name, 1, 6)).never.toBe("Built_")
			end
			workspace_eye(env)
			settle(0.6)
			expect(rig.level).toBe("near")
			expect(#meshParts(model)).toBe(near)
		end)
	end)

	t.describe("failures keep the part-built car", function()
		local function expectBuilt(model)
			expect(Controller.get(model)).toBeNil()
			expect(#meshParts(model)).toBe(0)
			expect(modifier(model.Body.Roof)).toBe(0)
			expect(model.Lamps.HeadL:GetAttribute("LampKind")).toBe("head")
		end

		t.it("mesh API switched off: one warning, no second attempt", function()
			AssetService:SetAttribute("MeshDenied", true)
			start()
			Packs.install(env, "demo", "stratos")
			local first, second = spawnCar(), spawnCar({ id = "stratos" })
			track(first)
			track(second)
			settle()
			expectBuilt(first)
			expectBuilt(second)
			expect(warningsWith("mesh cars are off")).toBe(1)
			expect(#env.warnings()).toBe(1)
			expect(Factory.stopped).never.toBeNil()
			local third = spawnCar()
			track(third)
			settle()
			expectBuilt(third)
			expect(#env.warnings()).toBe(1)
		end)

		t.it("memory budget used up (nil) and CreateMeshPartAsync errors", function()
			AssetService:SetAttribute("OpaqueFails", true) -- live meshes stay alive
			AssetService:SetAttribute("MeshBudget", 5)
			start()
			local model = spawnCar()
			track(model)
			settle()
			expectBuilt(model)
			expect(warningsWith("memory budget")).toBe(1)
		end)

		t.it("a damaged pack loses only itself", function()
			start()
			local broken = Packs.install(env, "demo", "stratos")
			broken.D1.Source = 'return "AAAA"'
			local bad, good = spawnCar({ id = "stratos" }), spawnCar()
			track(bad)
			track(good)
			settle(1)
			expectBuilt(bad)
			expect(Controller.get(good)).never.toBeNil()
			expect(warningsWith("stratos")).toBe(1)
		end)

		t.it("no pack: nothing happens and nothing is logged", function()
			start("somebody_else")
			local model = spawnCar()
			track(model)
			settle()
			expectBuilt(model)
			expect(#env.warnings()).toBe(0)
		end)

		t.it("opaque content refused: live meshes are used", function()
			AssetService:SetAttribute("OpaqueFails", true)
			start()
			local model = spawnCar()
			track(model)
			settle()
			expect(Controller.get(model)).never.toBeNil()
			expect(#env.warnings()).toBe(0)
		end)
	end)

	t.it("builds a pack once for any number of cars and frees its text", function()
		start()
		local a = spawnCar()
		track(a)
		settle()
		local made = AssetService:GetAttribute("PartsCreated")
		local b = spawnCar({ display = true })
		track(b)
		settle()
		expect(Controller.get(b)).never.toBeNil()
		expect(AssetService:GetAttribute("PartsCreated")).toBe(made)
		expect(#env.find("ReplicatedStorage/Shared/CarMeshes/sentinel"):GetChildren()).toBe(0)
		-- leaving: the rig goes with the model
		env.game:GetService("CollectionService"):GetInstanceRemovedSignal("VehicleModel"):Fire(a)
		expect(Controller.getStats().tracked).toBe(1)
	end)

	t.it("the driver sits at the pack's SeatDriver, never higher than the head box allows", function()
		start()
		local model, def = spawnCar(nil, nil, CFrame.new())
		local Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		local g = Geometry.layout(def.body)
		local seat = model.PrimaryPart.CFrame:PointToObjectSpace(model.DriveSeat.CFrame.Position)
		expect(seat.X).toBeNear(-1.4, 1e-3)
		expect(seat.Z).toBeNear(0.6, 1e-3)
		expect(seat.Y + g.chassisY).toBeNear(math.min(1.7, g.seatPartTop) - 0.2, 1e-3)
	end)

	t.it("the lights controller drives the mesh lamps and light modules", function()
		start()
		local Lights = env.require(CLIENT .. "Controllers/EmergencyLightsController")
		Lights.reducedOverride = false
		local model = spawnCar()
		model:SetAttribute("LightStage", 3)
		model:AddTag("PlayerVehicle")
		Lights.Start(Lights)
		env.game:GetService("Lighting").ClockTime = 23
		track(model)
		settle()
		Lights.update(100, 1 / 60)
		expect(model.Lamps.HeadL:IsA("MeshPart")).toBe(true)
		expect(model.Lamps.TailR.Material).toBe(Enum.Material.Neon)
		local entry = Lights.get(model)
		expect(#entry.modules).toBe(4)
		for _, module in entry.modules do
			expect(modifier(module.part)).toBe(0)
		end
		-- the beam starts between the mesh headlamps
		local g = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry").layout(Catalog.get("sentinel").body)
		expect(entry.road.headOrigins[1].Y + g.chassisY).toBeNear(2.6, 0.01)
	end)

	t.describe("police equipment", function()
		-- a loadout with the wanted parts, whatever the shop calls them
		local function loadoutWith(wanted)
			local loadout = Customization.defaultLoadout(Catalog.get("sentinel"))
			for slot, kind in wanted do
				for _, item in Customization.itemsForSlot(slot, Catalog.get("sentinel")) do
					if item.visual and item.visual[slot] == kind then
						loadout[slot] = item.id
					end
				end
			end
			return loadout
		end

		local function named(model, name)
			local out = {}
			for _, part in meshParts(model) do
				if part.Name == name then
					table.insert(out, part)
				end
			end
			return out
		end

		t.it("replaces the simple bar, push bar, lamps and spoiler and keeps the lights working", function()
			Packs.install(env, "equipment", "kit_equipment")
			start()
			local wanted = { lightbar = "led", pushbar = "guard", spoiler = "wing", aux = "push" }
			local model = spawnCar(nil, loadoutWith(wanted))
			track(model)
			settle(1)
			expect(#env.warnings()).toBe(0)
			local chassis = model.PrimaryPart
			local lights, sides = 0, {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("Group") then
					lights += 1
					sides[d.Name] = d:GetAttribute("Side")
					expect(d:IsA("MeshPart")).toBe(true)
					expect(typeof(d:GetAttribute("OnColor"))).toBe("Color3")
					expect(typeof(d:GetAttribute("OffColor"))).toBe("Color3")
				end
			end
			expect(lights).toBe(6)
			expect(sides).toEqual({ L1 = "L", L2 = "L", R1 = "R", R2 = "R", PushL = "L", PushR = "R" })
			expect(model.Lightbar.L1.Parent).toBe(model.Lightbar)
			-- the bar is as wide as the simple one and stands on the roof mount
			local g = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
				.layout(Catalog.get("sentinel").body)
			local width = env.require("ReplicatedStorage/Shared/Vehicle/Lightbar").width(g)
			local base = named(model, "led.Base")[1]
			expect(base.Size.X).toBeNear(4.4 * width * 280 / 1240, 0.01)
			local at = chassis.CFrame:PointToObjectSpace(base.CFrame.Position)
			expect(at.Y + g.chassisY).toBeNear(5.2 + 0.2, 0.02)
			expect(at.Z).toBeNear(0.2, 0.02)
			expect(named(model, "led.Lens")[1].Transparency).toBeGreaterThan(0.5)
			expect(#named(model, "led.W1")).toBe(1) -- clear optics, not driven
			expect(named(model, "led.W1")[1]:GetAttribute("Group")).toBeNil()
			-- push bar in front of the nose, lights on its cross plate
			local push = named(model, "guard.Base")[1]
			local nose = Controller.get(model).set.hits.noseMid.Z
			local front = chassis.CFrame:PointToObjectSpace(push.CFrame.Position).Z + push.Size.Z / 2
			expect(front).toBeLessThan(nose)
			expect(front).toBeGreaterThan(nose - 0.6)
			local lamp = chassis.CFrame:PointToObjectSpace(model.Lightbar.PushL.CFrame.Position)
			expect(lamp.X).toBeNear(-95 / 280, 0.02)
			-- the spoiler is painted, its feet are not
			local look = Looks.resolve(loadoutWith(wanted))
			expect(named(model, "wing.Paint")[1].Color).toEqual(look.paint)
			expect(named(model, "wing.Base")[1]:GetAttribute("Skin")).toBe("vertex")
			-- no simple part is left next to them
			for _, d in model.MeshCar:GetDescendants() do
				expect(d.Name == "PushBar" or d.Name == "Spoiler" or d.Name == "Housing").toBe(false)
			end
		end)

		t.it("follows a loadout change and leaves with the mesh car", function()
			Packs.install(env, "equipment", "kit_equipment")
			start()
			local model = spawnCar(nil, loadoutWith({ lightbar = "led" }))
			track(model)
			settle(1)
			expect(#named(model, "led.Base")).toBe(1)
			VehicleBuilder.applyLoadout(model, Catalog.get("sentinel"), loadoutWith({ lightbar = "classic" }))
			model:GetAttributeChangedSignal("Loadout"):Fire()
			settle()
			expect(#named(model, "led.Base")).toBe(0)
			-- the stand-in pack has no classic bar: the simple parts stay
			expect(model.Lightbar:FindFirstChild("L1"):IsA("MeshPart")).toBe(false)
			Controller.get(model):setLevel("off")
			expect(#meshParts(model)).toBe(0)
		end)

		t.it("without the equipment pack the simple parts are used", function()
			start()
			local model = spawnCar(nil, loadoutWith({ lightbar = "led" }))
			track(model)
			settle(1)
			expect(model.Lightbar.L1:IsA("MeshPart")).toBe(false)
			expect(#env.warnings()).toBe(0)
		end)
	end)

	t.it("the shipped equipment pack has every item the options offer", function()
		local shipped = t.newEnv({ side = "client" })
		local Library = shipped.require("ReplicatedStorage/Shared/Vehicle/Mesh/PackLibrary")
		local pack = Library.get("kit_equipment")
		expect(pack).never.toBeNil()
		local wantedParts =
			{ "led.Base", "led.Lens", "led.W1", "classic.Base", "beacon.Base", "beacon.B1", "visor.Base" }
		for _, bar in { "led", "classic" } do
			for _, module in { "L1", "L2", "R1", "R2" } do
				table.insert(wantedParts, bar .. "." .. module)
			end
		end
		for _, name in { "bar.Base", "guard.Base", "ram.Base", "lamp.Base", "lamp.Lamp", "visor.L1", "visor.R1" } do
			table.insert(wantedParts, name)
		end
		for _, kind in { "lip", "ducktail", "wing", "roof" } do
			table.insert(wantedParts, kind .. ".Paint")
		end
		for _, name in wantedParts do
			expect(pack.byName[name] and name).toBe(name)
		end
		expect(pack.data.triangles).toBeLessThan(45000)
	end)

	t.it("accessories move onto the mesh's surfaces", function()
		start()
		local Fit = env.require(CLIENT .. "CarMesh/MeshFit")
		local Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		local g = Geometry.layout(Catalog.get("sentinel").body)
		local size = Vector3.new(4, 0.3, 0.3)
		local bar = Fit.place("PushBar", nil, CFrame.new(0, 1.6, -9), size, g, {
			noseMid = Vector3.new(0, 1.6, -9.6),
			noseSide = Vector3.new(2, 1.6, -9.2),
		}, {})
		expect(bar.Position.Z).toBeNear(-9.8, 1e-3) -- clear of the furthest point
		local lip = Fit.place("Spoiler", nil, CFrame.new(0, g.fenderTop + 0.13, 9), size, g, {
			deck = Vector3.new(0, 3.9, 8.9),
		}, {})
		expect(lip.Position.Y).toBeNear(4.03, 1e-3)
		-- nothing known about the surface: unchanged
		local same = CFrame.new(1, 2, 3)
		expect(Fit.place("PushBar", nil, same, size, g, {}, {})).toEqual(same)
		-- push bars end at the front edge of the bonnet
		local edge = {
			bonnet1 = Vector3.new(0, g.fenderTop * 0.3, g.front + 0.4), -- through the grille
			bonnet2 = Vector3.new(0, 2.1, g.front + 0.7), -- still the bumper
			bonnet3 = Vector3.new(0, 2.6, g.front + 1),
			bonnet4 = Vector3.new(0, 2.9, g.front + 1.3),
		}
		expect(Fit.bonnetEdge(g, edge, g.front + 0.6)).toBeNear(2.6, 1e-3)
		expect(Fit.bonnetEdge(g, {}, g.front)).toBe(g.fenderTop)
		-- the demo pack's own surfaces were found while it was built
		local model = spawnCar()
		track(model)
		settle()
		local hits = Controller.get(model).set.hits
		expect(hits.doorR.X).toBeNear(3.42, 0.01)
		expect(hits.roof.Y).toBeNear(5.2, 0.01)
	end)

	t.it("moves the window banner to the measured glass and keeps its text", function()
		start()
		local StyleApply = env.require("ReplicatedStorage/Shared/Vehicle/StyleApply")
		local Banner = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Banner")
		local Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		local model = spawnCar()
		track(model)
		settle()
		local def = Catalog.get("sentinel")
		StyleApply.dress(model, def, {}, { banner = "night" }, {})
		model:GetAttributeChangedSignal("Dressed"):Fire()
		settle()
		local strip = model.MeshCar:FindFirstChild(Banner.NAME, true)
		expect(strip.LocalTransparencyModifier).toBe(0)
		expect(strip.Gui.Enabled).toBe(true)
		expect(strip.Gui.Text.Text).toBe("NIGHT SHIFT")
		local at, size = Banner.measured("sentinel")
		local ground = model.PrimaryPart.CFrame * CFrame.new(0, -Geometry.chassisCentreHeight(def.body), 0)
		expect((strip.CFrame.Position - (ground * at).Position).Magnitude).toBeLessThan(1e-3)
		expect((strip.Size - size).Magnitude).toBeLessThan(1e-3)
		StyleApply.dress(model, def, {}, {}, {})
		model:GetAttributeChangedSignal("Dressed"):Fire()
		settle()
		expect(model.MeshCar:FindFirstChild(Banner.NAME, true)).toBeNil()
	end)

	t.it("takes a pack of real size: Trim near one mesh's limit, Body above it, own rear wheels", function()
		start("sentinel", "detailed")
		expect(table.concat(Packs.expect.results.detailed.problems, "; ")).toBe("")
		local model = spawnCar()
		track(model)
		settle(3)
		local rig = Controller.get(model)
		expect(rig).never.toBeNil()
		local count, triangles, byHub = {}, {}, {}
		for _, part in meshParts(model) do
			count[part.Name] = (count[part.Name] or 0) + 1
			triangles[part.Name] = (triangles[part.Name] or 0) + part:GetAttribute("TestTriangles")
			expect(part:GetAttribute("TestTriangles")).toBeLessOrEqual(20000)
			local joint = part:FindFirstChild("Joint")
			if joint and joint.Part0.Name == "Hub" then
				byHub[joint.Part0.Parent.Name .. part.Name] = part
			end
		end
		expect(count.Trim).toBe(1)
		expect(triangles.Trim).toBe(19960)
		expect(count.Body).toBe(2)
		expect(triangles.Body).toBe(20800)
		-- the fin was cut in half and mirrored back to its full width
		local metal = model.MeshCar:FindFirstChild("Metal")
		expect(metal.Size.X).toBeNear(0.2, 1e-3)
		for _, side in { "L", "R" } do
			expect(byHub["F" .. side .. "WheelTire"].Size.Y).toBeNear(2.4, 0.01)
			expect(byHub["R" .. side .. "WheelTire"]).toBeNil()
			expect(byHub["R" .. side .. "RearTire"].Size.Y).toBeNear(2.52, 0.01)
			expect(byHub["R" .. side .. "RearRim"].Size.X).toBeNear(1.24, 0.01)
			expect(byHub["R" .. side .. "RearDisc"].Size.Y).toBeNear(1.4, 0.01)
			expect(byHub["R" .. side .. "RearRim"]:GetAttribute("Skin")).toBe("rim")
		end
		expect(count.WheelCaliper).toBe(4)
		expect(count.RearTire).toBe(2)
		-- rear calipers sit where the rear part has them, on both sides
		for _, name in { "RL", "RR" } do
			local hub = model.Wheels[name].Hub
			local nearest = math.huge
			for _, part in meshParts(model) do
				if part.Name == "WheelCaliper" then
					local at = hub.CFrame.Rotation:Inverse() * (part.CFrame.Position - hub.CFrame.Position)
					if at.Magnitude < 2 then
						nearest = at.Z
					end
				end
			end
			expect(nearest).toBeNear(-0.6, 0.01)
		end
		print(string.format("[measure] detailed pack: %d mesh parts", #meshParts(model)))
	end)

	t.describe("rim size", function()
		local INCH = 25.4 / 280 -- studs

		t.it("grows by inches, leaves some sidewall, squeezes only the sidewall", function()
			start()
			local RimSize = env.require(CLIENT .. "CarMesh/RimSize")
			expect(RimSize.factor("stock", 0.8, 1.2)).toBe(1)
			expect(RimSize.factor("plus2", 0.8, 1.2)).toBeNear((0.8 + INCH) / 0.8, 1e-6)
			expect(RimSize.factor("small", 0.8, 1.2)).toBeNear((0.8 - INCH / 2) / 0.8, 1e-6)
			expect(RimSize.factor("plus2", 1.04, 1.2) * 1.04).toBeNear(1.2 * RimSize.MAX_RATIO, 1e-6)
			expect(RimSize.factor("plus2", 1.1, 1.2)).toBe(1) -- already past the limit: stays
			local tyre = {
				vertices = { Vector3.new(0.3, 0.8, 0), Vector3.new(0.4, 0, 1), Vector3.new(0.2, 0, -1.2) },
				normals = {},
				colors = nil,
				triangles = {},
			}
			local out = RimSize.reshape(tyre, 1.1).vertices
			expect(out[1].Y).toBeNear(0.88, 1e-5)
			expect(out[1].X).toBeNear(0.3, 1e-5)
			expect(out[2].Z).toBeNear(1.04, 1e-5)
			expect(out[3].Z).toBeNear(-1.2, 1e-5)
		end)

		t.it("changes the wheels of a deployed car and back, tread and place unchanged", function()
			start()
			local StyleApply = env.require("ReplicatedStorage/Shared/Vehicle/StyleApply")
			local VehicleStyle = env.require("ReplicatedStorage/Shared/Config/VehicleStyle")
			local model = spawnCar()
			track(model)
			settle()
			local function wheels()
				local out = {}
				for _, part in meshParts(model) do
					local joint = part:FindFirstChild("Joint")
					local kind = string.match(part.Name, "^Wheel(.+)") or string.match(part.Name, "^Rear(.+)")
					if joint and joint.Part0.Name == "Hub" and (kind == "Rim" or kind == "Tire") then
						out[joint.Part0.Parent.Name .. kind] = part
					end
				end
				return out
			end
			local function dress(size)
				model:SetAttribute(StyleApply.ATTRIBUTE, VehicleStyle.encode({ rimSize = size, rimColor = "c8a03c" }))
				model:SetAttribute(StyleApply.REVISION, (model:GetAttribute(StyleApply.REVISION) or 0) + 1)
				model:GetAttributeChangedSignal(StyleApply.REVISION):Fire()
				settle()
				return wheels()
			end
			local before = wheels()
			local rim, tyre, colour = before.FLRim.Size, before.FLTire.Size, before.FLRim.Color
			local places = {}
			for name, part in before do
				places[name] = part.CFrame.Position
			end
			local after = dress("plus1")
			local count = 0
			for name, part in after do
				count += 1
				expect((part.CFrame.Position - places[name]).Magnitude).toBeNear(0, 1e-3)
			end
			expect(count).toBe(8)
			expect(after.FLRim.Size.Y).toBeNear(rim.Y + INCH, 0.01)
			expect(after.FLRim.Size.X).toBeNear(rim.X, 1e-4)
			expect(after.FLTire.Size.Y).toBeNear(tyre.Y, 1e-3)
			expect(after.FLRim.Color == colour).toBe(false) -- a new part, coloured too
			local again = dress("stock")
			expect(again.FRRim.Size).toEqual(rim)
			expect(#env.warnings()).toBe(0)
		end)
	end)

	t.it("an uploaded template wins over the pack", function()
		start()
		local model = spawnCar()
		model:SetAttribute("BodySource", "mesh")
		track(model)
		settle()
		expect(Controller.get(model)).toBeNil()
	end)
end
