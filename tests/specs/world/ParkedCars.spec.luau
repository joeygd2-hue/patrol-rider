--!nocheck
-- Parked cars near the player show the meshes of the traffic packs
-- (World/Dressing/Instancer.detail + client CarMesh/ParkedMeshes), with the
-- packs that ship.

return function(t: any)
	local expect = t.expect
	local Env = t.load("harness/Env")

	local function setup()
		local env = Env.new({ side = "client" })
		local Instance = env.roblox.Instance
		local folder = Instance.new("Folder")
		folder.Name = "Scenery"
		folder.Parent = env.workspace
		local Instancer = env.require("ReplicatedStorage/Shared/World/Dressing/Instancer")
		local Parked = env.require("StarterPlayer/StarterPlayerScripts/Client/CarMesh/ParkedMeshes")
		Instancer.meshCar = Parked.template
		return env, Instancer, Instancer.new(folder), folder
	end

	local function meshes(model): number
		local count = 0
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				count += 1
			end
		end
		return count
	end

	t.describe("parked mesh cars", function()
		t.it("swaps the nearest cars to their mesh and back, collider and pivot unchanged", function()
			local env, Instancer, inst, folder = setup()
			local CFrame, Vector3 = env.roblox.CFrame, env.roblox.Vector3
			local built = {}
			for index = 1, 6 do
				local spec = { body = "sedan", color = 2, hazards = index == 1 }
				built[index] = inst:build({
					look = "Car",
					car = spec,
					size = Vector3.new(7, 6, 18),
					cframe = CFrame.new(index * 40, 3, 0) * CFrame.Angles(0, 1, 0),
					collide = true,
				}, false)
			end
			expect(meshes(folder)).toBe(0)
			local plain = inst.alive
			-- the first pass only asks for the pack
			expect(inst:detail(Vector3.new(0, 0, 0), 200, 3)).toBe(0)
			env.advance(1 / 60, 240)
			expect(inst:detail(Vector3.new(0, 0, 0), 200, 3)).toBe(3)
			for index, record in built do
				local model = record.instance
				expect(meshes(model) > 0).toBe(index <= 3)
				expect(model.Parent).toBe(folder)
				expect(model.PrimaryPart.Name).toBe("Body")
				expect(model.PrimaryPart.CanCollide).toBe(true)
				expect((model:GetPivot().Position - record.item.cframe.Position).Magnitude).toBeLessThan(0.01)
			end
			-- the shell sits on the car's place, wheels on the ground
			local low = math.huge
			for _, d in built[2].instance:GetDescendants() do
				if d:IsA("MeshPart") then
					expect((d.CFrame.Position - built[2].item.cframe.Position).Magnitude).toBeLessThan(11)
					low = math.min(low, d.CFrame.Position.Y - d.Size.Y / 2)
				end
			end
			expect(math.abs(low - 3)).toBeLessThan(0.15)
			-- hazard lights of the mesh car can blink
			expect(#built[1].lamps).toBe(2)
			-- driving on: other cars take over, nothing is lost
			expect(inst:detail(Vector3.new(380, 0, 0), 200, 3)).toBe(2)
			expect(meshes(built[1].instance)).toBe(0)
			expect(meshes(built[6].instance) > 0).toBe(true)
			expect(inst:detail(Vector3.new(5000, 0, 0), 200, 3)).toBe(0)
			expect(inst.alive).toBe(plain)
			for _, record in built do
				inst:release(record)
			end
			expect(inst.alive).toBe(0)
			expect(inst:detail(Vector3.new(0, 0, 0), 200, 3)).toBe(0)
			expect(Instancer.itemCost(built[1].item) <= 16).toBe(true)
		end)

		t.it("a parked patrol car has white doors and its roof lights on the light bar", function()
			local env, _, inst = setup()
			local CFrame, Vector3 = env.roblox.CFrame, env.roblox.Vector3
			local record = inst:build({
				look = "Car",
				car = { body = "sedan", color = 1, police = true },
				size = Vector3.new(7, 6, 18),
				cframe = CFrame.new(0, 0, 0),
			}, false)
			inst:detail(Vector3.new(0, 0, 0), 200, 3)
			env.advance(1 / 60, 240)
			expect(inst:detail(Vector3.new(0, 0, 0), 200, 3)).toBe(1)
			local model = record.instance
			local shell, doors = model:FindFirstChild("Shell"), model:FindFirstChild("Body_door")
			expect(shell.Color.R).toBeLessThan(0.15)
			expect(doors.Color.R).toBeGreaterThan(0.85)
			expect(#record.lamps).toBe(2)
			local roof = shell.CFrame.Position.Y + shell.Size.Y / 2
			local light = model:FindFirstChild("L1").CFrame.Position
			expect(light.Y).toBeBetween(roof, roof + 0.8)
			expect(light.X).toBeLessThan(0)
		end)

		t.it("every traffic pack that ships fits its body and its budget", function()
			local env = setup()
			local Civilian = env.require("ReplicatedStorage/Shared/Config/CivilianVehicles")
			local Library = env.require("ReplicatedStorage/Shared/Vehicle/Mesh/PackLibrary")
			local Factory = env.require("StarterPlayer/StarterPlayerScripts/Client/CarMesh/MeshFactory")
			local found = {}
			for _, body in Civilian.bodies do
				local id = "civ_" .. body.id
				if Library.get(id) then
					local set
					Factory.request(id, 1, function(made)
						set = made
					end)
					env.advance(1 / 60, 240)
					expect(set).toBeTruthy()
					expect(#set.pieces).toBeLessOrEqual(10)
					local lo, hi = math.huge, -math.huge
					for _, piece in set.pieces do
						lo = math.min(lo, piece.offset.Z - piece.template.Size.Z / 2)
						hi = math.max(hi, piece.offset.Z + piece.template.Size.Z / 2)
					end
					table.insert(found, string.format("%s %.1f", body.id, hi - lo))
					expect(math.abs(hi - lo - body.length)).toBeLessThan(0.5)
					expect(math.abs(hi + lo)).toBeLessThan(0.3)
					expect(set.triangles).toBeLessThan(15000)
				end
			end
			print("[measure] traffic packs: " .. table.concat(found, ", "))
			expect(#found).toBeGreaterOrEqual(8)
		end)
	end)
end
