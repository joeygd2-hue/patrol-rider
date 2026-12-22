-- The modelled road furniture along the Beltway (pack kit_road): the server's
-- blocks are hidden inside the pieces, the pieces cover the whole loop, and
-- DecorController swaps the plain decoration for them once they are built.

return function(t)
	local expect = t.expect
	local Vector3 = require("@lune/roblox").Vector3
	local SHARED = "ReplicatedStorage/Shared/"
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	local cache = nil
	local function world()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local Decor = env.require(SHARED .. "World/Build/Decor")
		local plan = env.require(SHARED .. "World/WorldData").get().plan
		local set = Decor.build(plan)
		cache = {
			env = env,
			plan = plan,
			Decor = Decor,
			set = set,
			W = env.require(SHARED .. "Config/WorldConfig"),
			KIT = env.require(SHARED .. "Config/RoadKitConfig"),
			MeshPack = env.require(SHARED .. "Vehicle/Mesh/MeshPack"),
			pack = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_road"),
			RoadMath = env.require(SHARED .. "World/Build/RoadMath"),
			StreetLights = env.require(SHARED .. "World/Props/StreetLights"),
		}
		return cache
	end

	local meshes = {}
	-- Lowest and highest x where the line (y, z) runs through a piece.
	local function pierce(piece: string, y: number, z: number): (number, number)
		local w = world()
		local mesh = meshes[piece] or w.MeshPack.read(w.pack, piece)
		meshes[piece] = mesh
		local low, high = math.huge, -math.huge
		for index = 1, #mesh.triangles, 3 do
			local a = mesh.vertices[mesh.triangles[index]]
			local b = mesh.vertices[mesh.triangles[index + 1]]
			local c = mesh.vertices[mesh.triangles[index + 2]]
			local area = (b.Y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (b.Z - a.Z)
			if math.abs(area) > 1e-9 then
				local u = ((y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (z - a.Z)) / area
				local v = ((b.Y - a.Y) * (z - a.Z) - (y - a.Y) * (b.Z - a.Z)) / area
				if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6 then
					local x = a.X + (b.X - a.X) * u + (c.X - a.X) * v
					low, high = math.min(low, x), math.max(high, x)
				end
			end
		end
		return low, high
	end

	local STATIONS = { -11.3, -6.1, 0.7, 4.9, 10.2 }

	t.it("ships every piece the config names", function()
		local w = world()
		expect(w.pack).toBeTruthy()
		for name in w.KIT.looks do
			expect(w.pack.byName[name]).toBeTruthy()
			expect(w.Decor.KINDS["Kit" .. name].mesh).toBe(name)
		end
	end)

	t.it("hides the server's median barrier inside the modelled one", function()
		local w = world()
		local F = w.W.Furniture
		for _, z in STATIONS do
			for _, corner in
				{
					{ F.barrierBaseHalf, 0.1 },
					{ F.barrierBaseHalf, F.barrierBaseHeight },
					{ F.barrierStemHalf, F.barrierBaseHeight },
					{ F.barrierStemHalf, F.barrierHeight },
				}
			do
				local low, high = pierce("Barrier", corner[2], z)
				expect(low).toBeLessThan(-corner[1])
				expect(high).toBeGreaterThan(corner[1])
			end
		end
		expect(w.KIT.glareLift).toBeGreaterOrEqual(F.barrierHeight)
	end)

	t.it("hides the noise wall and the rail behind their modelled faces", function()
		local w = world()
		local F = w.W.Furniture
		for _, z in STATIONS do
			for _, y in { 0.2, 3.3, 7.1, w.W.Vegetation.noiseWallHeight } do
				local low, high = pierce("NoiseWall", y, z)
				expect(low).toBeLessThan(-F.noiseWallThick / 2)
				expect(high).toBeGreaterThan(F.noiseWallThick / 2)
			end
			-- the road is on -X: the beam stands in front of the block at every height
			local front = F.railOffset - F.railThick / 2 - w.KIT.railOut
			for step = 0, 12 do
				local y = F.railTop - F.railHeight * step / 12
				expect((pierce("GuardRail", y, z))).toBeLessThan(front - 0.01)
			end
		end
	end)

	t.it("puts the modelled lamp lenses on the server's lenses", function()
		local w = world()
		local F = w.W.Furniture
		local lens = w.MeshPack.read(w.pack, "LightPoleLens")
		local centre, size = w.MeshPack.centre({
			vertices = (function()
				local right = {}
				for _, v in lens.vertices do
					if v.X > 0 then
						table.insert(right, v)
					end
				end
				return right
			end)(),
		} :: any)
		expect(centre.X).toBeNear(F.medianArmReach, 0.02)
		expect(centre.Y).toBeNear(w.KIT.poleLens, 0.02)
		expect(size.X).toBeNear(F.medianLens.Z, 0.05)
		expect(size.Z).toBeNear(F.medianLens.X, 0.05)
		-- the thin server pole fits inside the shaft up to the arms
		local corner = F.medianPoleThick / 2 * math.sqrt(2)
		local _, high = pierce("LightPole", 24, 0)
		expect(high).toBeGreaterThan(corner)
	end)

	t.it("covers the whole median outside the tunnels exactly once", function()
		local w = world()
		w.Decor.choose(w.set, true)
		local median = 0
		for _, road in w.plan.roads do
			if w.RoadMath.ownsMedian(road) and not road.tunnel then
				for _, run in w.RoadMath.runs(road.points, 0.6) do
					median += (run.b - run.a).Magnitude
				end
			end
		end
		local covered, count = 0, 0
		local ends = {}
		for _, cell in w.set.cells do
			for _, item in cell.items do
				if item.kind == "KitBarrier" then
					local length = item.size.Z * w.KIT.length - w.KIT.overlap
					covered += length
					count += 1
					expect(item.size.Z).toBeBetween(0.4, 1.6)
					table.insert(ends, item.cframe * w.env.roblox.CFrame.new(0, 0, length / 2))
				end
			end
		end
		print(string.format("[measure] median barrier: %d pieces over %.0f studs", count, covered))
		expect(covered).toBeNear(median, 1)
		expect(count).toBeGreaterThan(1200)
	end)

	t.it("has exactly one owner of the median all the way round", function()
		local w = world()
		local inner, outer = 0, 0
		for _, road in w.plan.roads do
			if road.class == "Highway" then
				local length = 0
				for index = 2, #road.points do
					length += (road.points[index] - road.points[index - 1]).Magnitude
				end
				if w.RoadMath.ownsMedian(road) then
					inner += length
				else
					outer += length
				end
			end
		end
		-- the outer ring is longer by about two pi times the distance between them
		expect(outer - inner).toBeBetween(200, 600)
	end)

	t.it("shows either the blocks or the pieces, never both", function()
		local w = world()
		for _, kit in { true, false } do
			w.Decor.choose(w.set, kit)
			local counted = 0
			for _, cell in w.set.cells do
				for _, item in cell.items do
					counted += 1
					local kind = w.Decor.KINDS[item.kind]
					expect(kind.mesh ~= nil and not kit).toBe(false)
					expect(kind.blocks == true and kit).toBe(false)
				end
			end
			expect(counted).toBe(w.set.total)
			expect((w.set.counts.GlareScreen or 0) > 0).toBe(not kit)
			expect((w.set.counts.KitGlareScreen or 0) > 0).toBe(kit)
			expect(w.set.counts.CatsEye).toBeGreaterThan(1000)
		end
	end)

	t.it("stays within the part budget near any Beltway camera", function()
		local w = world()
		w.Decor.choose(w.set, true)
		local CONFIG = w.W.Decor
		local size = w.set.cellSize
		local worst, triangles = 0, 0
		local cost = {}
		for name in w.KIT.looks do
			cost["Kit" .. name] = w.pack.byName[name].tris
		end
		for _, lane in w.plan.lanes do
			if lane.class ~= "Highway" then
				continue
			end
			for index = 1, #lane.points, 12 do
				local origin = lane.points[index]
				local flat = Vector3.new(origin.X, 0, origin.Z)
				local count, tris = 0, 0
				for cx = math.floor((origin.X - CONFIG.radius) / size), math.floor((origin.X + CONFIG.radius) / size) do
					for cz = math.floor((origin.Z - CONFIG.radius) / size), math.floor((origin.Z + CONFIG.radius) / size) do
						local cell = w.set.cells[w.Decor.key(cx, cz)]
						local distance = if cell then (cell.centre - flat).Magnitude else math.huge
						local shown = if distance <= CONFIG.nearRadius
							then #cell.items
							elseif distance <= CONFIG.radius then cell.farCount
							else 0
						for item = 1, shown do
							tris += cost[cell.items[item].kind] or 0
						end
						count += shown
					end
				end
				worst, triangles = math.max(worst, count), math.max(triangles, tris)
			end
		end
		print(string.format("[measure] with the road kit: worst %d parts, %d kit triangles", worst, triangles))
		expect(worst).toBeLessOrEqual(1100)
		expect(triangles).toBeLessOrEqual(160000)
	end)

	t.it("swaps the plain decoration for clones once the meshes are built", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		local MeshFactory = env.require(CLIENT .. "CarMesh/MeshFactory")
		local ready
		MeshFactory.request = function(id, _, callback)
			expect(id).toBe("kit_road")
			ready = callback
		end
		local Controller = env.require(CLIENT .. "Controllers/DecorController")
		local KIT = env.require(SHARED .. "Config/RoadKitConfig")
		local CONFIG = env.require(SHARED .. "Config/WorldConfig").Decor
		Controller:Init()
		Controller:Start()
		local set = Controller.getSet()
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(1000, 8, -4769)
		local function settle()
			for _ = 1, 40 do
				Controller.update(CONFIG.interval)
			end
		end
		local function names()
			local found = {}
			for _, part in env.workspace.LocalDecor:GetChildren() do
				found[part.Name] = (found[part.Name] or 0) + 1
			end
			return found
		end
		settle()
		expect(names().GlareScreen).toBeGreaterThan(10)
		expect(names().KitBarrier).toBeNil()

		local pieces = {}
		for name in KIT.looks do
			local template = env.roblox.Instance.new("MeshPart")
			template.Name = name
			template.Size = Vector3.new(2, 3, KIT.length)
			table.insert(pieces, { name = name, template = template, offset = Vector3.new(0, 1.5, 0) })
		end
		-- an incomplete pack changes nothing
		local last = table.remove(pieces)
		ready({ pieces = pieces })
		settle()
		expect(names().KitBarrier).toBeNil()
		table.insert(pieces, last)
		ready({ pieces = pieces })
		settle()
		local after = names()
		expect(after.KitBarrier).toBeGreaterThan(30)
		expect(after.KitLightPole).toBeGreaterThan(3)
		expect(after.GlareScreen).toBeNil()
		expect(after.GuardrailPost).toBeNil()
		for _, part in env.workspace.LocalDecor:GetChildren() do
			expect(part.Anchored).toBe(true)
			if part.Name == "KitBarrier" then
				expect(part:IsA("MeshPart")).toBe(true)
				expect(part.CFrame.Position.Y).toBeNear(1 + 1.5, 1e-3) -- road height + the mesh centre
				expect(part.CFrame.Position.Z).toBeNear(-4800, 1e-3)
			elseif part.Name == "KitNoiseGlass" then
				expect(part.Transparency).toBeNear(0.45, 1e-6)
			end
		end
		-- far away and back: the clones are reused
		local stats = Controller.getStats()
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(0, 8, 0)
		settle()
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(1000, 8, -4769)
		settle()
		expect(names().KitBarrier).toBe(after.KitBarrier)
		expect(Controller.getStats().placed).toBe(stats.placed)
		expect(set.counts.KitBarrier).toBeGreaterThan(1200)
		expect(env.errors()).toEqual({})
	end)

	t.it("builds the real pieces and stands them over the server's blocks", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		local Controller = env.require(CLIENT .. "Controllers/DecorController")
		local MeshFactory = env.require(CLIENT .. "CarMesh/MeshFactory")
		local CONFIG = env.require(SHARED .. "Config/WorldConfig").Decor
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(1000, 8, -4769)
		Controller:Init()
		Controller:Start()
		local frames = 0
		while not MeshFactory.get("kit_road") and frames < 1200 do
			env.advance(1 / 60)
			frames += 1
		end
		for _ = 1, 40 do
			Controller.update(CONFIG.interval)
		end
		print(string.format("[measure] road kit ready after %d frames", frames))
		local seen = {}
		for _, part in env.workspace.LocalDecor:GetChildren() do
			seen[part.Name] = (seen[part.Name] or 0) + 1
			if part.Name == "KitBarrier" then
				local p = part.CFrame.Position
				expect(p.Z).toBeNear(-4800, 0.02)
				expect(p.Y - part.Size.Y / 2).toBeBetween(0.9, 1.1) -- stands on the road surface
				expect(part.Size.Y).toBeNear(3.6, 0.05)
				expect(part.Anchored).toBe(true)
				expect(part.CanCollide).toBe(false)
				expect(part.CanQuery).toBe(false)
			elseif part.Name == "KitGuardRail" and part.CFrame.Position.X < 1400 then
				-- behind the paved edge of its own carriageway, beam towards the road
				local side = math.sign(part.CFrame.Position.Z + 4800)
				expect(math.abs(part.CFrame.Position.Z + 4800)).toBeBetween(61.5, 63)
				expect(part.CFrame.RightVector.Z * side).toBeNear(1, 1e-3)
			end
		end
		expect(seen.KitBarrier).toBeGreaterThan(30)
		expect(seen.KitGuardRail).toBeGreaterThan(10)
		expect(seen.KitGlareScreen).toBeGreaterThan(30)
		expect(seen.GlareScreen).toBeNil()
		expect(env.errors()).toEqual({})
	end)
end
