-- CivilianBuilder: every body type and colour builds an anchored traffic car
-- within budget, pivoted on the road at its footprint centre, with lamps,
-- plate text and dispatch words; plus the AI police unit and mesh props.

return function(t)
	local expect = t.expect
	local H = t.load("specs/art/ArtHelpers")
	local roblox = require("@lune/roblox")
	local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance

	local env, CivilianBuilder, CivilianVehicles

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		CivilianBuilder = env.require("ReplicatedStorage/Shared/Vehicle/CivilianBuilder")
		CivilianVehicles = env.require("ReplicatedStorage/Shared/Config/CivilianVehicles")
	end)

	-- Engine pivot rule (the core harness shim ignores PivotOffset).
	local function pivotOf(model)
		local primary = model.PrimaryPart
		return primary.CFrame * primary.PivotOffset
	end

	local function extents(model)
		local minV = Vector3.new(math.huge, math.huge, math.huge)
		local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
		local pivot = CFrame.new()
		for _, part in H.parts(model) do
			local cf = pivot:ToObjectSpace(part.CFrame)
			local s = part.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local p = cf * Vector3.new(x * s.X, y * s.Y, z * s.Z)
						minV = Vector3.new(math.min(minV.X, p.X), math.min(minV.Y, p.Y), math.min(minV.Z, p.Z))
						maxV = Vector3.new(math.max(maxV.X, p.X), math.max(maxV.Y, p.Y), math.max(maxV.Z, p.Z))
					end
				end
			end
		end
		return minV, maxV
	end

	local function contract(model, describe)
		local problems = {}
		local parts = H.parts(model)
		if #parts > CivilianBuilder.MAX_PARTS then
			table.insert(problems, #parts .. " parts")
		end
		if H.count(model) > CivilianBuilder.MAX_INSTANCES then
			table.insert(problems, H.count(model) .. " instances")
		end
		if not model.PrimaryPart or model.PrimaryPart.Name ~= "Body" then
			table.insert(problems, "PrimaryPart is not Body")
		end
		for _, part in parts do
			if not part.Anchored then
				table.insert(problems, part.Name .. " unanchored")
			end
			if part.CanCollide ~= (part == model.PrimaryPart) then
				table.insert(problems, part.Name .. " collision wrong")
			end
		end
		for _, name in { "Head", "BrakeL", "BrakeR", "IndicatorL", "IndicatorR" } do
			local lamp = model:FindFirstChild(name)
			if not lamp or lamp:GetAttribute("LampKind") == nil then
				table.insert(problems, "lamp " .. name)
			end
		end
		if pivotOf(model).Position.Magnitude > 1e-3 then
			table.insert(problems, "pivot not at the ground centre")
		end
		local minV, maxV = extents(model)
		if math.abs(minV.Y) > 0.02 then
			table.insert(problems, string.format("lowest point %.3f (wheels must touch the road)", minV.Y))
		end
		if math.abs((maxV.Z - minV.Z) - describe.length) > 0.4 then
			table.insert(problems, string.format("length %.2f vs %.2f", maxV.Z - minV.Z, describe.length))
		end
		if math.abs((maxV.X - minV.X) - describe.width) > 0.4 then
			table.insert(problems, string.format("width %.2f vs %.2f", maxV.X - minV.X, describe.width))
		end
		if math.abs(minV.Z + maxV.Z) > 0.6 or math.abs(minV.X + maxV.X) > 0.1 then
			table.insert(problems, "footprint not centred on the pivot")
		end
		return problems
	end

	t.describe("body types", function()
		t.it("offers 9-10 bodies and a 12-colour palette", function()
			expect(CivilianBuilder.bodyCount).toBeBetween(9, 10)
			expect(CivilianBuilder.colorCount).toBe(12)
		end)

		t.it("every body x colour honours the traffic contract", function()
			local report = {}
			for body = 1, CivilianBuilder.bodyCount do
				for color = 1, CivilianBuilder.colorCount, 5 do
					local d = CivilianBuilder.describe(body, color)
					local model = CivilianBuilder.build(body, color, "ABC " .. body)
					local problems = contract(model, d)
					expect(d.class .. ": " .. table.concat(problems, "; ")).toBe(d.class .. ": ")
					if color == 1 then
						table.insert(report, d.class .. "=" .. #H.parts(model) .. "/" .. H.count(model))
					end
				end
			end
			print("[measure] civilian parts/instances: " .. table.concat(report, ", "))
		end)

		t.it("paints the body in the requested colour and writes plate text", function()
			local model = CivilianBuilder.build(1, 6, "PLT 42")
			local red = CivilianVehicles.colors[6].color
			expect(model.Body.Color).toEqual(red)
			expect(model.Roof.Color).toEqual(red)
			expect(model:GetAttribute("CivColor")).toBe("red")
			local plate = model:FindFirstChild("Plate", true)
			expect(plate.Text.Text).toBe("PLT 42")
		end)

		t.it("dispatch words match the incident vocabulary", function()
			local classes = {}
			for body = 1, CivilianBuilder.bodyCount do
				classes[CivilianBuilder.describe(body, 1).class] = true
			end
			for _, word in { "sedan", "suv", "pickup", "van", "sports car" } do
				expect(classes[word]).toBe(true)
			end
			expect(CivilianBuilder.describe(1, 2).color).toBe("black")
			-- indices wrap instead of erroring
			expect(CivilianBuilder.describe(CivilianBuilder.bodyCount + 1, 13).class).toBe(
				CivilianBuilder.describe(1, 1).class
			)
		end)

		t.it("pivots onto a road surface", function()
			-- what PivotTo does in the engine: move every part by target * pivot^-1
			local model = CivilianBuilder.build(9, 3, "BUS 1")
			local target = CFrame.new(100, 10, 50) * CFrame.Angles(0, 0.5, 0)
			local delta = target * pivotOf(model):Inverse()
			for _, part in H.parts(model) do
				part.CFrame = delta * part.CFrame
			end
			expect(pivotOf(model).Position.Y).toBeNear(10, 1e-4)
			local lowest = math.huge
			for _, part in H.parts(model) do
				lowest = math.min(lowest, part.CFrame.Position.Y - part.Size.Y / 2)
			end
			expect(lowest).toBeNear(10, 0.05)
		end)

		t.it("colour picks follow the traffic mix", function()
			local counts = {}
			local n = 2000
			for i = 0, n - 1 do
				local c = CivilianVehicles.colors[CivilianVehicles.pickColor((i + 0.5) / n)].name
				counts[c] = (counts[c] or 0) + 1
			end
			expect(counts.white / n).toBeNear(0.25, 0.02)
			expect(counts.black / n).toBeNear(0.2, 0.02)
			expect((counts.white + counts.black + counts.grey + counts.silver) / n).toBeGreaterThan(0.7)
			expect(counts.orange or 0).toBeGreaterThan(0)
		end)
	end)

	t.describe("AI police unit", function()
		t.it("is a black-and-white sedan with an animatable two-module lightbar", function()
			local model = CivilianBuilder.buildPolice("MHP 9")
			local d = CivilianBuilder.describe(CivilianVehicles.indexOf("sedan"), 1)
			expect(table.concat(contract(model, d), "; ")).toBe("")
			local modules = 0
			for _, part in H.parts(model) do
				if part:GetAttribute("Group") then
					modules += 1
					expect(part:GetAttribute("Group")).toBe("primary")
					expect(part:GetAttribute("OnColor")).never.toBeNil()
				end
			end
			expect(modules).toBe(2)
			expect(model.L1:GetAttribute("Side")).toBe("L")
			expect(model.Doors.Color).never.toEqual(model.Body.Color)
			expect(model:HasTag(CivilianBuilder.EMERGENCY_TAG)).toBe(true)
		end)
	end)

	t.describe("mesh props", function()
		local function deliver(model)
			local rs = env.game:GetService("ReplicatedStorage")
			local assets = rs:FindFirstChild("Assets")
			if not assets then
				assets = Instance.new("Folder")
				assets.Name = "Assets"
				assets.Parent = rs
			end
			local props = assets:FindFirstChild("props")
			if not props then
				props = Instance.new("Folder")
				props.Name = "props"
				props.Parent = assets
			end
			model.Parent = props
		end

		local function civTemplate(lengthScale)
			local b = CivilianVehicles.bodies[1]
			local model = Instance.new("Model")
			model.Name = "civ_" .. b.id
			local origin = CFrame.new(-40, 7, 12)
			local function add(name, size, pos)
				local p = Instance.new("Part")
				p.Name = name
				p.Size = size
				p.CFrame = origin * CFrame.new(pos)
				p.Anchored = false
				p.Parent = model
			end
			add("Body", Vector3.new(b.width, b.height, b.length * lengthScale), Vector3.new(0, b.height / 2, 0))
			add("Head", Vector3.new(2, 0.2, 0.1), Vector3.new(0, 2, -b.length / 2))
			add("BrakeL", Vector3.new(0.5, 0.2, 0.1), Vector3.new(-2, 2, b.length / 2))
			add("BrakeR", Vector3.new(0.5, 0.2, 0.1), Vector3.new(2, 2, b.length / 2))
			add("Plate", Vector3.new(1.2, 0.6, 0.02), Vector3.new(0, 1, b.length / 2))
			return model
		end

		t.it("uses a valid civ_<body> mesh with its own collider", function()
			deliver(civTemplate(1))
			local model = CivilianBuilder.build(1, 2, "MESH 1")
			expect(model:FindFirstChild("Shell")).never.toBeNil()
			expect(model.Shell.Color).toEqual(CivilianVehicles.colors[2].color)
			expect(model.PrimaryPart.Name).toBe("Body")
			expect(model.PrimaryPart.Transparency).toBe(1)
			expect(model.BrakeL:GetAttribute("LampKind")).toBe("brake")
			expect(pivotOf(model).Position.Magnitude).toBeLessThan(1e-3)
			expect(model.Plate:FindFirstChild("Plate").Text.Text).toBe("MESH 1")
			for _, part in H.parts(model) do
				expect(part.Anchored).toBe(true)
			end
		end)

		t.it("falls back to parts with a warning when the mesh is the wrong size", function()
			deliver(civTemplate(1.3))
			local model = CivilianBuilder.build(1, 2, "X")
			expect(model:FindFirstChild("Shell")).toBeNil()
			expect(model:FindFirstChild("Roof")).never.toBeNil()
			expect(string.find(table.concat(env.warnings(), "\n"), "length", 1, true) ~= nil).toBe(true)
		end)
	end)
end
