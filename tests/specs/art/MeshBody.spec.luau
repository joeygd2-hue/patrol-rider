-- Mesh vehicles from the local session: VehicleBuilder prefers a delivered
-- ReplicatedStorage.Assets.vehicles.<id> model, keeps its own collider, seat
-- and Hub/Mount rig, and falls back to the part-built body (with a warning
-- naming the problem) when the model is invalid. The harness cannot load
-- real meshes, so the template here is a synthetic Model of Parts with the
-- contract's names.

return function(t)
	local expect = t.expect
	local H = t.load("specs/art/ArtHelpers")
	local roblox = require("@lune/roblox")
	local CFrame, Vector3, Instance, Color3, Enum =
		roblox.CFrame, roblox.Vector3, roblox.Instance, roblox.Color3, roblox.Enum

	local env, VehicleBuilder, Customization
	local SPEC = H.SPECS.sedan
	local ORIGIN = CFrame.new(140, 25, -60) -- where the template sat when "saved"

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
	end)

	local function folder(parent, name)
		local found = parent:FindFirstChild(name)
		if not found then
			found = Instance.new("Folder")
			found.Name = name
			found.Parent = parent
		end
		return found
	end

	local function part(parent, name, size, position, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = ORIGIN * CFrame.new(position)
		p.Anchored = true
		p.CanCollide = true
		p.Color = Color3.fromRGB(200, 30, 30)
		if shape then
			p.Shape = shape
		end
		p.Parent = parent
		return p
	end

	-- A template following "Vehicle mesh contract v1"; `opts` breaks one rule.
	local function template(opts)
		opts = opts or {}
		local model = Instance.new("Model")
		model.Name = "test_sedan"
		local L, W, Ht, ride = SPEC.length * (opts.lengthScale or 1), SPEC.width, SPEC.height, SPEC.rideHeight
		local body
		if not opts.noBody then
			body = part(model, "Body", Vector3.new(W, Ht - ride, L), Vector3.new(0, ride + (Ht - ride) / 2, 0))
		end
		local anchorBase = body or part(model, "Trim", Vector3.new(W - 1, 1, L - 1), Vector3.new(0, 1.5, 0))
		if body then
			part(model, "Trim", Vector3.new(W - 1, 1, L - 1), Vector3.new(0, 1.5, 0))
		end
		for _, name in opts.panels or {} do
			part(model, name, Vector3.new(W, 1, 4), Vector3.new(0, 2.5, 0))
		end
		part(model, "Glass", Vector3.new(W - 1, 1.6, 6), Vector3.new(0, Ht - 1, 0))
		part(model, "Interior", Vector3.new(W - 1.5, 1, 5), Vector3.new(0, 2.5, 0))
		if not opts.noWheel then
			part(
				model,
				"Wheel",
				Vector3.new(SPEC.wheelWidth, SPEC.wheelRadius * 2, SPEC.wheelRadius * 2),
				Vector3.new(30, 0, 0),
				Enum.PartType.Cylinder
			)
		end
		for i, name in VehicleBuilder.LAMP_NAMES do
			part(
				model,
				name,
				Vector3.new(0.3, 0.2, 0.1),
				Vector3.new((i % 2 == 0) and 2 or -2, 3, (i <= 6) and -9 or 9)
			)
		end
		part(model, "PlateFront", Vector3.new(1.2, 0.6, 0.02), Vector3.new(0, 1.4, -9.31))
		part(model, "PlateRear", Vector3.new(1.2, 0.6, 0.02), Vector3.new(0, 1.4, 9.31))
		part(model, "ClusterScreen", Vector3.new(1, 0.4, 0.02), Vector3.new(-1.5, 3.2, -2.5))
		part(model, "DashScreen", Vector3.new(0.8, 0.5, 0.02), Vector3.new(0.2, 3.0, -2.5))
		local zf, zr = -SPEC.wheelbase / 2, SPEC.wheelbase / 2
		if opts.reversed then
			zf, zr = zr, zf
		end
		local trackRear = SPEC.trackRear + (opts.rearTrackDelta or 0)
		local empties = {
			WheelFL = Vector3.new(-SPEC.trackFront / 2, SPEC.wheelRadius, zf),
			WheelFR = Vector3.new(SPEC.trackFront / 2, SPEC.wheelRadius, zf),
			WheelRL = Vector3.new(-trackRear / 2, SPEC.wheelRadius, zr),
			WheelRR = Vector3.new(trackRear / 2, SPEC.wheelRadius, zr),
		}
		for name, position in empties do
			if name ~= opts.dropEmpty then
				if name == "WheelFL" or name == "WheelFR" then
					-- attachments under Body (position relative to the parent part)
					local a = Instance.new("Attachment")
					a.Name = name
					a.CFrame = anchorBase.CFrame:ToObjectSpace(ORIGIN * CFrame.new(position))
					a.Parent = anchorBase
				else
					part(model, name, Vector3.new(0.1, 0.1, 0.1), position)
				end
			end
		end
		local seat = Instance.new("Attachment")
		seat.Name = "SeatDriver"
		seat.CFrame = anchorBase.CFrame:ToObjectSpace(ORIGIN * CFrame.new(-1.4, 1.7, -0.5))
		seat.Parent = anchorBase
		part(model, "LightbarMount", Vector3.new(0.1, 0.1, 0.1), Vector3.new(0, Ht, -0.4))
		for i = 1, opts.extraParts or 0 do
			part(model, "Extra" .. i, Vector3.new(0.2, 0.2, 0.2), Vector3.new(0, 2, 0))
		end
		return model
	end

	local function deliver(instance)
		local assets = folder(env.game:GetService("ReplicatedStorage"), "Assets")
		local vehicles = folder(assets, "vehicles")
		instance.Parent = vehicles
		return instance
	end

	local function build()
		local def = H.def("test_sedan", SPEC)
		return VehicleBuilder.build(def, Customization.defaultLoadout(def), { plate = "MHP 77", unit = "9" }), def
	end

	local function meshAnchors(model)
		local out = {}
		for _, wheel in model.Wheels:GetChildren() do
			out[wheel.Name] = wheel.Hub.Mount.C0.Position
		end
		return out
	end

	t.describe("happy path", function()
		t.it("uses the mesh, keeps the game's rig and honours the contract", function()
			local source = deliver(template())
			local before = #source:GetDescendants()
			local model, def = build()
			expect(model:GetAttribute("BodySource")).toBe("mesh")
			local problems = H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
			expect(table.concat(problems, "; ")).toBe("")
			-- the delivered template is untouched
			expect(#source:GetDescendants()).toBe(before)
			expect(source.Parent).never.toBeNil()
			-- shell parts landed in Body, lamps in Lamps, no empties left
			expect(model.Body:FindFirstChild("Body")).never.toBeNil()
			expect(model.Body:FindFirstChild("Glass")).never.toBeNil()
			expect(model.Lamps:FindFirstChild("BrakeR"):GetAttribute("LampKind")).toBe("brake")
			for _, name in { "WheelFL", "WheelRR", "SeatDriver", "LightbarMount" } do
				expect(model:FindFirstChild(name, true)).toBeNil()
			end
			print(string.format("[measure] mesh car: %d instances", H.count(model)))
		end)

		t.it("places the body from the wheel empties, not from where the template was saved", function()
			deliver(template())
			local model = build()
			local chassis = model.PrimaryPart
			local shell = model.Body.Body
			local rel = chassis.CFrame:PointToObjectSpace(shell.CFrame.Position)
			local chassisY = SPEC.rideHeight + (SPEC.height - SPEC.rideHeight) / 2
			expect(rel.X).toBeNear(0, 1e-3)
			expect(rel.Z).toBeNear(0, 1e-3)
			expect(rel.Y + chassisY).toBeNear(SPEC.rideHeight + (SPEC.height - SPEC.rideHeight) / 2, 1e-3)
		end)

		t.it("instances the wheel four times, left side turned to face out", function()
			deliver(template())
			local model = build()
			for _, name in { "FL", "FR", "RL", "RR" } do
				local wheel = model.Wheels[name]
				local mesh = wheel:FindFirstChild("Wheel")
				expect(mesh).never.toBeNil()
				expect(mesh.CanCollide).toBe(false)
				local joint = mesh:FindFirstChildOfClass("WeldConstraint")
				expect(joint.Part0).toBe(wheel.Hub)
			end
			local function axle(name)
				local wheel = model.Wheels[name]
				return wheel.Hub.CFrame:VectorToObjectSpace(wheel.Wheel.CFrame.RightVector)
			end
			expect(axle("FR").X).toBeNear(1, 1e-3)
			expect(axle("FL").X).toBeNear(-1, 1e-3)
			expect(axle("RL").X).toBeNear(-1, 1e-3)
		end)

		t.it("puts hubs at the template's wheel empties (Mount.C0) even when they differ from the catalog", function()
			deliver(template({ rearTrackDelta = 0.3 }))
			local model, def = build()
			expect(model:GetAttribute("BodySource")).toBe("mesh")
			local anchors = meshAnchors(model)
			local spec = VehicleBuilder.wheelAnchors(def)
			expect(anchors.RR.X - spec.RR.X).toBeNear(0.15, 1e-3)
			expect(anchors.FL.X - spec.FL.X).toBeNear(0, 1e-3)
			local problems = H.contractProblems(model, anchors, VehicleBuilder.INSTANCE_BUDGET)
			expect(table.concat(problems, "; ")).toBe("")
		end)

		t.it(
			"recolours Body for paint, seats the driver at SeatDriver (head box permitting) and mounts the lightbar",
			function()
				deliver(template())
				local model = build()
				local Looks = env.require("ReplicatedStorage/Shared/Vehicle/Styles/Looks")
				expect(model.Body.Body.Color).toEqual(Looks.DEFAULT.paint)
				local chassis = model.PrimaryPart
				local chassisY = SPEC.rideHeight + (SPEC.height - SPEC.rideHeight) / 2
				local seat = chassis.CFrame:PointToObjectSpace(model.DriveSeat.CFrame.Position)
				expect(seat.X).toBeNear(-1.4, 1e-3)
				-- the SeatDriver empty (1.7 -> seat centre 1.5) unless the seated R15
				-- head box (Config/VehicleLooks.Occupant) needs the seat lower
				local Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
				local g = Geometry.layout(SPEC)
				expect(seat.Y + chassisY).toBeNear(math.min(1.5, g.seatPartTop - 0.2), 1e-3)
				expect(seat.Y + chassisY).toBeLessThan(1.5) -- this low sedan needs it lower
				expect(#model.Lightbar:GetChildren()).toBeGreaterThan(0)
				local mount = model:GetAttribute("LightbarMount")
				expect(mount.Position.Y + chassisY).toBeNear(SPEC.height, 1e-3)
				expect(mount.Position.Z).toBeNear(-0.4, 1e-3)
				local Labels = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Labels")
				expect(Labels.getText(model, "PlateFront")).toBe("MHP 77")
				expect(Labels.getText(model, "UnitNumber")).toBe("9")
			end
		)
	end)

	t.it("livery panels: Body_door / Body_roof take the livery colour, Body the paint", function()
		deliver(template({ panels = { "Body_door", "Body_roof" } }))
		local def = H.def("test_sedan", SPEC)
		local loadout = Customization.defaultLoadout(def)
		loadout.livery = "livery_heritage" -- doors and roof in the secondary colour
		local model = VehicleBuilder.build(def, loadout, { plate = "MHP 77", unit = "9" })
		expect(model:GetAttribute("BodySource")).toBe("mesh")
		local secondary = Color3.fromRGB(200, 180, 140)
		expect(model.Body.Body_door.Color).toEqual(secondary)
		expect(model.Body.Body_roof.Color).toEqual(secondary)
		expect(model.Body.Body.Color).never.toEqual(secondary)
	end)

	t.describe("validation failures fall back to the part-built body", function()
		local cases = {
			{ "missing Body", { noBody = true }, "Body" },
			{ "missing Wheel", { noWheel = true }, "Wheel" },
			{ "missing wheel empty", { dropEmpty = "WheelRL" }, "WheelRL" },
			{ "wrong size", { lengthScale = 1.1 }, "length" },
			{ "forward is not -Z", { reversed = true }, "forward" },
			{ "too many parts", { extraParts = 20 }, "visual parts" },
			{ "unknown paint panel", { panels = { "Body_wing" } }, "Body_wing" },
		}
		for _, case in cases do
			t.it(case[1], function()
				deliver(template(case[2]))
				local model, def = build()
				expect(model:GetAttribute("BodySource")).toBe("parts")
				local problems =
					H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
				expect(table.concat(problems, "; ")).toBe("")
				local text = table.concat(env.warnings(), "\n")
				expect(string.find(text, "test_sedan", 1, true) ~= nil).toBe(true)
				expect(string.find(text, case[3], 1, true) ~= nil).toBe(true)
			end)
		end

		t.it("a delivered instance that is not a Model", function()
			local f = Instance.new("Folder")
			f.Name = "test_sedan"
			deliver(f)
			local model = build()
			expect(model:GetAttribute("BodySource")).toBe("parts")
			expect(string.find(table.concat(env.warnings(), "\n"), "not a Model", 1, true) ~= nil).toBe(true)
		end)

		t.it("warns once per vehicle, not on every spawn", function()
			deliver(template({ noWheel = true }))
			build()
			build()
			local n = 0
			for _, line in env.warnings() do
				if string.find(line, "test_sedan", 1, true) then
					n += 1
				end
			end
			expect(n).toBe(1)
		end)

		t.it("no delivered model: part-built body and no warning", function()
			local model = build()
			expect(model:GetAttribute("BodySource")).toBe("parts")
			expect(#env.warnings()).toBe(0)
		end)
	end)
end
