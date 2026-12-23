-- The modelled road furniture along the expressway (pack kit_road): the
-- server's blocks are hidden inside the pieces, the pieces cover every road,
-- and DecorController swaps the plain decoration for them once they are built.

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
			lot = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_spawn"),
			Layout = env.require(SHARED .. "World/Map/Layout"),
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
			expect(w.pack.byName[name] or w.lot.byName[name]).toBeTruthy()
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

	-- Both ends of every barrier piece, by the road it stands on.
	local function rows(piece)
		local w = world()
		local CF = w.env.roblox.CFrame
		local list = {}
		w.env.require(SHARED .. "World/Build/RoadKit").decor(w.plan, function(kind, cframe, size)
			if kind == "Kit" .. piece then
				local half = size.Z * w.KIT.length / 2
				table.insert(list, {
					from = (cframe * CF.new(0, 0, half)).Position,
					to = (cframe * CF.new(0, 0, -half)).Position,
					cframe = cframe,
				})
			end
		end)
		return list
	end

	t.it("runs the median barrier along every open road, closed in every bend", function()
		local w = world()
		local open = w.env.require(SHARED .. "World/Build/RoadKit").open
		local list = rows("Barrier")
		local index = 0
		for _, road in w.Layout.list do
			for _, span in open(road) do
				-- pieces come in the road's order: follow them from end to end
				local at = w.Layout.at(road, span[1], 0)
				local stop = w.Layout.at(road, span[2], 0)
				local travelled = 0
				repeat
					index += 1
					local piece = list[index]
					expect((piece.from - at).Magnitude).toBeLessThan(0.6)
					travelled += (piece.to - piece.from).Magnitude
					at = piece.to
				until (at - stop).Magnitude < 0.6 or index == #list
				expect((at - stop).Magnitude).toBeLessThan(0.6)
				expect(travelled).toBeNear(span[2] - span[1], (span[2] - span[1]) * 0.01 + 2)
			end
		end
		expect(index).toBe(#list)
		print(`[measure] {#list} barrier pieces`)
	end)

	t.it("puts a steel rail on every outer wall", function()
		local w = world()
		local length = 0
		for _, piece in rows("ParapetRail") do
			length += (piece.to - piece.from).Magnitude
		end
		local walls = 0
		for _, wall in w.Layout.walls do
			for index = 2, #wall.points do
				walls += (wall.points[index] - wall.points[index - 1]).Magnitude
			end
		end
		expect(length).toBeNear(walls, walls * 0.01)
	end)

	t.it("covers the tunnels' plain walls with cladding, and stops cars at its kerb", function()
		local w = world()
		local cladding = rows("TunnelWall")
		local tunnels, length = 0, 0
		for _, road in w.Layout.list do
			for _, span in w.env.require(SHARED .. "World/Build/Expressway").tunnels(road) do
				tunnels += 1
				length += span[2] - span[1]
			end
		end
		expect(tunnels).toBeGreaterOrEqual(4)
		local covered = 0
		for _, piece in cladding do
			covered += (piece.to - piece.from).Magnitude
		end
		expect(covered).toBeNear(length * 4, length * 0.06) -- two walls in each tube
		-- the piece's kerb reaches `depth` studs out of the wall it hides
		local near, far = math.huge, -math.huge
		for _, v in w.MeshPack.read(w.pack, "TunnelWall").vertices do
			near, far = math.min(near, v.X), math.max(far, v.X)
		end
		expect(far).toBeGreaterOrEqual(w.KIT.tunnel.depth - 0.05)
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
		expect(kerbs).toBe(roofs * 4)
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
			expect((w.set.counts.BarrierFoot or 0) > 0).toBe(not kit)
			expect((w.set.counts.KitBarrier or 0) > 0).toBe(kit)
			expect(w.set.counts.CatsEye).toBeGreaterThan(1000)
		end
	end)

	-- Worst case along the roads: parts and triangles of the kit for one pair
	-- of view distances.
	local function worstNear(radius: number, nearRadius: number): (number, number, string)
		local w = world()
		w.Decor.choose(w.set, true)
		local size = w.set.cellSize
		local worst, triangles, place = 0, 0, ""
		local cost = {}
		for name in w.KIT.looks do
			cost["Kit" .. name] = (w.pack.byName[name] or w.lot.byName[name]).tris
		end
		for _, road in w.Layout.list do
			for s = 0, road.length, 100 do
				local origin = w.Layout.at(road, s, 0)
				local flat = Vector3.new(origin.X, 0, origin.Z)
				local count, tris = 0, 0
				for cx = math.floor((origin.X - radius) / size), math.floor((origin.X + radius) / size) do
					for cz = math.floor((origin.Z - radius) / size), math.floor((origin.Z + radius) / size) do
						local cell = w.set.cells[w.Decor.key(cx, cz)]
						local distance = if cell then (cell.centre - flat).Magnitude else math.huge
						local shown = if distance <= nearRadius
							then #cell.items
							elseif distance <= radius then cell.farCount
							else 0
						for item = 1, shown do
							tris += cost[cell.items[item].kind] or 0
						end
						count += shown
					end
				end
				if count > worst then
					worst, place = count, `{road.name} {s}`
				end
				triangles = math.max(triangles, tris)
			end
		end
		return worst, triangles, place
	end

	t.it("stays within the part and triangle budget everywhere on the road", function()
		local CONFIG = world().W.Decor
		for _, view in
			{
				{ name = "normal", far = CONFIG.radius, near = CONFIG.nearRadius, parts = 1100, triangles = 210000 },
				{
					name = "graphicsLow",
					far = CONFIG.lowRadius,
					near = CONFIG.lowNearRadius,
					parts = 700,
					triangles = 130000,
				},
			}
		do
			local parts, triangles, place = worstNear(view.far, view.near)
			print(
				string.format(
					"[measure] road kit, %s: worst %d parts (at %s), %d triangles",
					view.name,
					parts,
					place,
					triangles
				)
			)
			expect(parts).toBeLessOrEqual(view.parts)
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
		local Layout = env.require(SHARED .. "World/Map/Layout")
		local bay = Layout.at(Layout.roads.outer, 24000, 20)
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(bay + Vector3.new(0, 6, 0))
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
		expect(asked).toEqual({ kit_road = true, kit_spawn = true })
		expect(names().BarrierFoot).toBeGreaterThan(5)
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
		expect(after.BarrierFoot).toBeNil()
		for _, part in env.workspace.LocalDecor:GetChildren() do
			expect(part.Anchored).toBe(true)
			if part.Name == "KitBarrier" then
				expect(part:IsA("MeshPart")).toBe(true)
				expect(part.CFrame.Position.Y).toBeNear(bay.Y + 1.5, 4) -- road height + the mesh centre
			end
		end
		-- far away and back: the clones are reused
		local stats = Controller.getStats()
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(Layout.at(Layout.roads.outer, 50000, 0))
		settle()
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(bay + Vector3.new(0, 6, 0))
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
		local Layout = env.require(SHARED .. "World/Map/Layout")
		local bay, direction = Layout.at(Layout.roads.outer, 24000, 0)
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(bay + Vector3.new(0, 6, 0))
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
				-- in the middle of the road, standing on it
				local p = part.CFrame.Position
				local delta = p - bay
				local flat = Vector3.new(delta.X, 0, delta.Z)
				if flat.Magnitude < 200 then
					expect(flat:Cross(direction).Magnitude).toBeLessThan(1)
				end
				expect(p.Y - part.Size.Y / 2).toBeBetween(bay.Y - 3, bay.Y + 3)
				expect(part.Size.Y).toBeNear(3.6, 0.05)
				expect(part.Anchored).toBe(true)
				expect(part.CanCollide).toBe(false)
				expect(part.CanQuery).toBe(false)
			end
		end
		expect(seen.KitBarrier).toBeGreaterThan(30)
		expect(seen.KitParapetRail).toBeGreaterThan(10)
		expect(seen.KitGlareScreen).toBeGreaterThan(30)
		expect(seen.BarrierFoot).toBeNil()
		-- pieces nobody places are not built
		for _, piece in MeshFactory.get("kit_road").pieces do
			expect(env.require(SHARED .. "Config/RoadKitConfig").looks[piece.name]).toBeTruthy()
		end
		expect(env.errors()).toEqual({})
	end)
end
