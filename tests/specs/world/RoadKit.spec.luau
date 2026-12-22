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
			trees = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_trees"),
			yard = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_yard"),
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
			expect(w.pack.byName[name] or w.trees.byName[name] or w.yard.byName[name]).toBeTruthy()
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

	t.it("runs the median barrier round the whole loop, closed in every bend", function()
		local w = world()
		local RoadKit = w.env.require(SHARED .. "World/Build/RoadKit")
		local CF = w.env.roblox.CFrame
		local rows = {}
		RoadKit.decor(w.plan, function(kind, cframe, size)
			rows[kind] = rows[kind] or {}
			local half = size.Z * w.KIT.length / 2
			table.insert(rows[kind], {
				from = (cframe * CF.new(0, 0, half)).Position,
				to = (cframe * CF.new(0, 0, -half)).Position,
				size = size,
			})
		end)
		local tubes, length = 0, 0
		for _, road in w.plan.roads do
			if road.tunnel and w.RoadMath.ownsMedian(road) then
				tubes += 1
			end
		end
		for _, kind in { "KitBarrier", "KitGlareScreen" } do
			local list = rows[kind]
			local breaks, worst = 0, 0
			for index, item in list do
				local following = list[index % #list + 1]
				local gap = (following.from - item.to).Magnitude
				if gap > 5 then
					breaks += 1
				else
					worst = math.max(worst, gap)
				end
				length += (item.to - item.from).Magnitude
				expect(item.size.Z).toBeBetween(0.4, 1.6)
			end
			print(
				string.format("[measure] %s: %d pieces, worst joint %.2f studs, %d breaks", kind, #list, worst, breaks)
			)
			expect(breaks).toBe(tubes)
			expect(worst).toBeLessThan(0.5) -- the server's barrier inside reaches across
		end
		expect(length / 2).toBeGreaterThan(35000)
		-- both walls of every tube, closed too
		expect(#rows.KitTunnelWall).toBeGreaterThan(100)
		expect(#rows.KitTunnelSign).toBe(#rows.KitTunnelSignLens)
		expect(#rows.KitTunnelSign).toBeGreaterThan(15)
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
		expect(outer - inner).toBeBetween(200, 600) -- the lengths of the two rings
	end)

	t.it("hides the tunnel's plain walls behind the ribbed cladding", function()
		local w = world()
		local K, T = w.KIT.tunnel, w.W.Tunnel
		for _, z in STATIONS do
			for step = 0, 24 do
				local y = 0.3 + (T.tileHeight - 0.4) * step / 24
				local _, deepest = pierce("TunnelWall", y, z)
				expect(deepest).toBeLessThan(K.depth - 0.01) -- in front of the server's wall
				expect(deepest).toBeGreaterThan(-1)
			end
		end
		-- the kerb stays clear of the edge line of lane 1
		expect(T.innerWall - K.depth).toBeGreaterThan(0.6)
		-- cars stop at the kerb face on both sides
		local env = t.newEnv({ side = "server" })
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local plan = env.require(SHARED .. "World/WorldData").get().plan
		env.require(SHARED .. "World/WorldBuilder").new(plan, folder, nil):buildAll()
		local kerbs, roofs = 0, 0
		for _, part in folder.Tunnels:GetDescendants() do
			if part.Name == "TunnelKerb" then
				kerbs += 1
				expect(part.Transparency).toBe(1)
				expect(part.CanCollide).toBe(true)
			elseif part.Name == "TunnelRoof" then
				roofs += 1
			end
		end
		expect(kerbs).toBe(roofs * 2)
	end)

	t.it("puts a truss over each sign gantry, on its two feet", function()
		local w = world()
		local F = w.W.Furniture
		local gantries = w.env.require(SHARED .. "World/Props/StreetFurniture").gantries(w.plan)
		w.Decor.choose(w.set, true)
		expect(#gantries).toBeGreaterThan(5)
		expect(w.set.counts.KitGantry).toBe(#gantries)
		local mesh = w.MeshPack.read(w.pack, "Gantry")
		for _, gantry in gantries do
			local span = (gantry.right - gantry.left).Magnitude / w.KIT.gantry.span
			local low, high = math.huge, -math.huge
			for _, v in mesh.vertices do
				if v.Y * F.gantryHeight / w.KIT.gantry.height < 24 and v.X > 0 then
					low, high = math.min(low, v.X * span), math.max(high, v.X * span)
				end
			end
			local foot = (gantry.right - gantry.left).Magnitude / 2
			expect(low).toBeLessThan(foot - F.gantryThick / 2)
			expect(high).toBeGreaterThan(foot + F.gantryThick / 2)
		end
	end)

	t.it("carries the raised roads on modelled pillars that touch ground and girder", function()
		local w = world()
		local CorridorKit = w.env.require(SHARED .. "World/Dressing/CorridorKit")
		local Pieces = w.env.require(SHARED .. "World/Dressing/Pieces")
		local layout = w.env.require(SHARED .. "World/Build/Corridor").layout(w.plan)
		local K = w.KIT.deck
		local soffit = pierce("DeckSpan", 1, 0) and -math.huge or 0
		for _, v in w.MeshPack.read(w.pack, "DeckSpan").vertices do
			if math.abs(v.X) < 7.3 and math.abs(v.Z) > 20 then
				soffit = if soffit == -math.huge then v.Y else math.min(soffit, v.Y)
			end
		end
		expect(-soffit).toBeNear(K.soffit, 0.1)
		local before, after = 0, 0
		for _, deck in layout.decks do
			local P = Pieces.new()
			CorridorKit.deck(P, deck)
			local blocks, kit = Pieces.version(P.items, false), Pieces.version(P.items, true)
			before += #blocks
			after += #kit
			local names, spans = {}, {}
			for _, item in kit do
				expect(item.blocks == true).toBe(false)
				if item.mesh then
					names[item.mesh] = (names[item.mesh] or 0) + 1
				end
				if item.mesh == "DeckSpan" then
					table.insert(spans, item)
				elseif item.mesh == "DeckPierShaft" then
					expect(item.collide).toBe(true)
					expect(item.cframe.Position.Y - item.size.Y * K.shaft.Y).toBeNear(0, 1e-3)
				end
			end
			for _, item in blocks do
				expect(item.mesh).toBeNil()
			end
			expect(names.DeckPierShaft).toBeGreaterThan(8)
			expect(names.DeckPierCap).toBeGreaterThan(8)
			for index = 2, #spans do
				local a, b = spans[index - 1], spans[index]
				local CF = w.env.roblox.CFrame
				local from = (a.cframe * CF.new(0, 0, -a.size.Z * K.span / 2)).Position
				local to = (b.cframe * CF.new(0, 0, b.size.Z * K.span / 2)).Position
				expect((from - to).Magnitude).toBeLessThan(5) -- overlap in a bend, never a gap
				expect((b.cframe.Position - a.cframe.Position):Dot(a.cframe.LookVector)).toBeLessThan(
					(a.size.Z + b.size.Z) * K.span / 2 + 0.01
				)
			end
		end
		print(string.format("[measure] raised roads: %d plain parts, %d with the kit", before, after))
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

	-- Worst case over a sample of Beltway lane points: parts, triangles of the
	-- kits and the share of the trees, for one pair of view distances.
	local function worstNear(radius: number, nearRadius: number): (number, number, number)
		local w = world()
		w.Decor.choose(w.set, true)
		local size = w.set.cellSize
		local worst, triangles, wood = 0, 0, 0
		local cost, tree = {}, {}
		for name in w.KIT.looks do
			cost["Kit" .. name] = (w.pack.byName[name] or w.trees.byName[name] or w.yard.byName[name]).tris
			tree["Kit" .. name] = w.trees.byName[name] ~= nil
		end
		for _, lane in w.plan.lanes do
			if lane.class ~= "Highway" then
				continue
			end
			for index = 1, #lane.points, 12 do
				local origin = lane.points[index]
				local flat = Vector3.new(origin.X, 0, origin.Z)
				local count, tris, crowns = 0, 0, 0
				for cx = math.floor((origin.X - radius) / size), math.floor((origin.X + radius) / size) do
					for cz = math.floor((origin.Z - radius) / size), math.floor((origin.Z + radius) / size) do
						local cell = w.set.cells[w.Decor.key(cx, cz)]
						local distance = if cell then (cell.centre - flat).Magnitude else math.huge
						local shown = if distance <= nearRadius
							then #cell.items
							elseif distance <= radius then cell.farCount
							else 0
						for item = 1, shown do
							local kind = cell.items[item].kind
							tris += cost[kind] or 0
							crowns += if tree[kind] then cost[kind] else 0
						end
						count += shown
					end
				end
				worst = math.max(worst, count)
				triangles, wood = math.max(triangles, tris), math.max(wood, crowns)
			end
		end
		return worst, triangles, wood
	end

	t.it("stays within the part and triangle budget near any Beltway camera", function()
		local CONFIG = world().W.Decor
		for _, view in
			{
				{ name = "normal", far = CONFIG.radius, near = CONFIG.nearRadius, triangles = 210000 },
				{ name = "graphicsLow", far = CONFIG.lowRadius, near = CONFIG.lowNearRadius, triangles = 130000 },
			}
		do
			local parts, triangles, wood = worstNear(view.far, view.near)
			print(
				string.format(
					"[measure] kits, %s: worst %d parts, %d triangles, %d in trees",
					view.name,
					parts,
					triangles,
					wood
				)
			)
			expect(parts).toBeLessOrEqual(1100)
			expect(triangles).toBeLessOrEqual(view.triangles)
		end
	end)

	t.it("swaps the plain decoration for clones once the meshes are built", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		local MeshFactory = env.require(CLIENT .. "CarMesh/MeshFactory")
		local ready
		local asked = {}
		MeshFactory.request = function(id, _, callback)
			asked[id] = true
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
		expect(asked).toEqual({ kit_road = true, kit_trees = true, kit_yard = true })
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

	t.it("rebuilds the raised roads near the camera when the meshes arrive", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		local MeshFactory = env.require(CLIENT .. "CarMesh/MeshFactory")
		local request = MeshFactory.request
		local held = {}
		MeshFactory.request = function(...)
			table.insert(held, { ... })
		end
		local Decor = env.require(CLIENT .. "Controllers/DecorController")
		local Dressing = env.require(CLIENT .. "Controllers/DressingController")
		local plan = env.require(SHARED .. "World/WorldData").get().plan
		local deck = env.require(SHARED .. "World/Build/Corridor").layout(plan).decks[1]
		local middle = deck.stations[math.floor(#deck.stations / 2)].position
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(middle)
		Decor:Init()
		Decor:Start()
		Dressing:Init()
		Dressing:Start()
		local function settle()
			for _ = 1, 260 do
				Dressing.update(1 / 10)
			end
		end
		local function names()
			local found = {}
			for _, part in env.workspace.LocalDressing:GetChildren() do
				found[part.Name] = (found[part.Name] or 0) + 1
			end
			return found
		end
		settle()
		local plain = names()
		expect(plain.DeckConcrete).toBeGreaterThan(20)
		expect(plain.DeckSpan).toBeNil()
		MeshFactory.request = request
		for _, call in held do
			request(table.unpack(call))
		end
		for _ = 1, 1200 do
			if MeshFactory.get("kit_road") then
				break
			end
			env.advance(1 / 60)
		end
		settle()
		local after = names()
		expect(after.DeckSpan).toBeGreaterThan(10)
		expect(after.DeckPierShaft).toBeGreaterThan(3)
		expect(after.DeckConcrete or 0).toBeLessThan(plain.DeckConcrete / 2)
		for _, part in env.workspace.LocalDressing:GetChildren() do
			if part.Name == "DeckPierShaft" then
				expect(part.CanCollide).toBe(true)
				expect(part.CFrame.Position.Y - part.Size.Y / 2).toBeNear(0, 0.05)
			elseif part.Name == "DeckSpan" then
				expect(part.CanCollide).toBe(false)
				expect(part.Anchored).toBe(true)
			end
		end
		expect(env.errors()).toEqual({})
	end)
end
