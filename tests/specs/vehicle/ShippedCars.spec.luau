-- Every car pack in src/shared/CarMeshes, as it ships: it opens, decodes,
-- has the parts and mounting points of the round 3 contract and fits the
-- catalog entry it stands for. (CarMesh.spec uses a small demo pack.)

return function(t)
	local expect = t.expect

	-- docs/briefs/round3-contracts.md
	local PARTS = {
		"Body",
		"Trim",
		"Glass",
		"Interior",
		"SteeringWheel",
		"Shifter",
		"PedalThrottle",
		"PedalBrake",
		"ClusterScreen",
		"DashScreen",
		"PlateFront",
		"PlateRear",
		"WheelTire",
		"WheelRim",
		"HeadL",
		"HeadR",
		"TailL",
		"TailR",
		"BrakeL",
		"BrakeR",
		"ReverseL",
		"ReverseR",
		"IndicatorFL",
		"IndicatorFR",
		"IndicatorRL",
		"IndicatorRR",
	}
	local EMPTIES = {
		"SeatDriver",
		"EyeDriver",
		"LightbarMount",
		"WheelFL",
		"WheelFR",
		"WheelRL",
		"WheelRR",
		"SteeringWheel",
		"Shifter",
		"PedalThrottle",
		"PedalBrake",
	}
	local MAX_TRIANGLES = 63_000
	local MAX_PART_TRIANGLES, MAX_PART_VERTICES = 20_000, 60_000

	local env = t.newEnv({ side = "client" })
	local MeshPack = env.require("ReplicatedStorage/Shared/Vehicle/Mesh/MeshPack")
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local MeshFit = env.require("StarterPlayer/StarterPlayerScripts/Client/CarMesh/MeshFit")
	local Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
	local Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
	local folder = env.find("ReplicatedStorage/Shared"):FindFirstChild("CarMeshes")

	local cars = {}
	for _, module in folder:GetChildren() do
		if string.sub(module.Name, 1, 4) ~= "kit_" and string.sub(module.Name, 1, 4) ~= "civ_" then
			table.insert(cars, module)
		end
	end
	table.sort(cars, function(a, b)
		return a.Name < b.Name
	end)

	t.it("ships cars", function()
		expect(#cars).toBeGreaterThan(8)
	end)

	for _, module in cars do
		t.it(`{module.Name}: decodes, complete, in budget, fits its catalog entry`, function()
			local pack, found = MeshPack.open(module)
			expect(found).toEqual({})
			local missing = {}
			for _, name in PARTS do
				if not pack.byName[name] then
					table.insert(missing, name)
				end
			end
			for _, name in EMPTIES do
				if not MeshPack.empty(pack, name) then
					table.insert(missing, "empty " .. name)
				end
			end
			expect(missing).toEqual({})
			expect(pack.data.triangles).toBeLessOrEqual(MAX_TRIANGLES)

			local low, high = math.huge, -math.huge
			local front, back, side = math.huge, -math.huge, 0
			for _, info in pack.data.parts do
				local mesh = MeshPack.read(pack, info.name)
				-- the engine's limit per mesh, after the loader has split a big part
				local triangles = 0
				for _, piece in MeshPack.split(mesh) do
					expect(#piece.triangles / 3).toBeLessOrEqual(MAX_PART_TRIANGLES)
					expect(#piece.vertices).toBeLessOrEqual(MAX_PART_VERTICES)
					triangles += #piece.triangles / 3
				end
				expect(triangles).toBe(MeshPack.triangleCount(info))
				if info.name == "Body" then
					local lo, hi = MeshPack.bounds(mesh)
					low, high = lo.Y, hi.Y
					front, back, side = lo.Z, hi.Z, math.max(hi.X, -lo.X)
				end
			end

			local entry = Catalog.get(module.Name)
			expect(entry).toBeTruthy()
			local size = entry.body
			-- the painted body: bumpers, sills and mirrors may be other parts
			expect(back - front).toBeBetween(size.length * 0.9, size.length * 1.03)
			expect(side * 2).toBeBetween(size.width * 0.9, size.width * 1.2)
			expect(high).toBeBetween(size.height * 0.85, size.height * 1.05)
			expect(low).toBeGreaterThan(0)
			local base = MeshPack.empty(pack, "WheelRL").position.Z - MeshPack.empty(pack, "WheelFL").position.Z
			expect(base).toBeBetween(size.wheelbase - 0.1, size.wheelbase + 0.1)
			-- a push bar as high as the bonnet edge stays out of the driver's view
			local layout = Geometry.layout(size)
			local hits, probes = {}, MeshFit.probes(layout)
			for _, info in pack.data.parts do
				if string.sub(info.name, 1, 4) == "Body" or info.name == "Trim" then
					MeshPack.probe(MeshPack.read(pack, info.name), probes)
				end
			end
			MeshFit.collect(hits, probes)
			local nose = MeshFit.place("PushBar", nil, CFrame.identity, Vector3.zero, layout, hits, {}).Position.Z
			local bonnet = MeshFit.bonnetEdge(layout, hits, nose)
			print(string.format("%s: push bar %.0f mm high", module.Name, bonnet * 280))
			-- 0.64: the real lip of the pickup `bruiser` is 1,275 mm high at 2,050 mm overall
			expect(bonnet).toBeBetween(size.height * 0.45, size.height * 0.64)
			expect(bonnet).toBeLessThan(MeshPack.empty(pack, "EyeDriver").position.Y - 0.5)

			-- wheels stand on the ground with the radius the physics rolls on
			-- (a tyre is squashed by the car's weight: the hub sits up to 14 mm low)
			local hub = (MeshPack.empty(pack, "WheelFL").position.Y + MeshPack.empty(pack, "WheelRL").position.Y) / 2
			expect(hub).toBeBetween(size.wheelRadius - 0.05, size.wheelRadius + 0.02)
		end)
	end
end
