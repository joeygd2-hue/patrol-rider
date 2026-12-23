-- The start lot beside the bay straight, a dealership and a workshop: every
-- player's first view of the game (Config/YardConfig, World/Build/Staging,
-- World/Build/Garage, World/Dressing/StagingYard).

return function(t)
	local expect = t.expect
	local SHARED = "ReplicatedStorage/Shared/"
	local Vector3 = require("@lune/roblox").Vector3
	local CAR = Vector3.new(7, 5, 19) -- the largest patrol car, and some

	local shared
	local function world()
		if shared then
			return shared
		end
		local env = t.newEnv({ side = "server" })
		local function need(path)
			return env.require(SHARED .. path)
		end
		local plan = need("World/WorldData").get().plan
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		need("World/WorldBuilder").new(plan, folder, nil):buildAll()
		local Staging = need("World/Build/Staging")
		local block = Staging.find(plan)
		local base = Staging.at(block, 0, 0)
		-- every solid part near the yard, in yard coordinates
		local solids = {}
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local frame = base:ToObjectSpace(part.CFrame)
				local reach = part.Size.Magnitude / 2
				local p = frame.Position
				if math.abs(p.X) - reach < 420 and p.Z - reach < 300 and p.Z + reach > -20 then
					table.insert(solids, { name = part.Name, frame = frame, size = part.Size })
				end
			end
		end
		local Pieces = need("World/Dressing/Pieces")
		local shape, near = need("World/Dressing/StagingYard").items(function(along, y, deep)
			return env.roblox.CFrame.new(along, y, deep)
		end)
		shared = {
			env = env,
			plan = plan,
			Staging = Staging,
			block = block,
			base = base,
			solids = solids,
			Y = need("Config/YardConfig"),
			W = need("Config/WorldConfig"),
			PackLibrary = need("Vehicle/Mesh/PackLibrary"),
			kit = Pieces.version(shape, true),
			plain = Pieces.version(shape, false),
			cars = near,
		}
		return shared
	end

	-- Solid parts standing in the box `size` at `cframe` (yard coordinates),
	-- `lift` studs above the ground: sampled on a 1.5-stud grid.
	local function hits(cframe, size, lift)
		local w = world()
		local found = {}
		for _, solid in w.solids do
			local reach = solid.size.Magnitude / 2 + size.Magnitude / 2
			if (solid.frame.Position - cframe.Position).Magnitude < reach + 6 then
				for x = -size.X / 2, size.X / 2, 1.5 do
					for z = -size.Z / 2, size.Z / 2, 1.5 do
						for _, y in { lift, lift + 2, lift + 4 } do
							local p =
								solid.frame:PointToObjectSpace((cframe * w.env.roblox.CFrame.new(x, y, z)).Position)
							if
								math.abs(p.X) < solid.size.X / 2
								and math.abs(p.Y) < solid.size.Y / 2
								and math.abs(p.Z) < solid.size.Z / 2
							then
								found[solid.name] = true
							end
						end
					end
				end
			end
		end
		return found
	end

	-- The middle of a building's space in lot coordinates.
	local function inside(name, x, z)
		local w = world()
		local frame = w.Staging.building(function(along, y, deep)
			return w.env.roblox.CFrame.new(along, y, deep)
		end, w.Y.buildings[name])
		return frame * w.env.roblox.CFrame.new(x, 0, z)
	end

	t.it("has a bay for most of a full server, noses to the buildings, none in another's way", function()
		local w = world()
		local starts = w.Staging.starts(w.block)
		expect(#starts).toBe(w.Y.starts.count)
		expect(#starts).toBeGreaterOrEqual(16)
		for i, start in starts do
			local pose = w.base:ToObjectSpace(start)
			expect(pose.LookVector.Z).toBeGreaterThan(0.99) -- toward the dealership and the garage
			expect(math.abs(pose.Position.X) + 10).toBeLessThan(w.Y.width / 2)
			expect(hits(pose, CAR, 0.3)).toEqual({}) -- nothing stands in the bay
			-- and there is room to swing out in front of it
			local ahead = pose * w.env.roblox.CFrame.new(0, 0, -CAR.Z / 2 - 14)
			expect(hits(ahead, Vector3.new(13, 5, 26), 0.3)).toEqual({})
			for j = i + 1, #starts do
				expect(math.abs(start:PointToObjectSpace(starts[j].Position).X)).toBeGreaterThan(12)
			end
		end
	end)

	t.it("agrees with the map about its size and lets a car drive in, through and out", function()
		local w = world()
		local lot = w.env.require(SHARED .. "World/Map/MapData").lot
		expect(w.Y.width).toBeNear(lot.length, 1)
		expect(w.Y.depth).toBeNear(lot.depth, 1)
		expect(w.Y.through).toBeNear(lot.lane, 1)
		local CF = w.env.roblox.CFrame
		for along = -w.Y.width / 2 + 8, w.Y.width / 2 - 8, 12 do
			expect(hits(CF.new(along, 0, w.Y.through), Vector3.new(12, 5, 14), 0.3)).toEqual({}) -- the lane
		end
		for along = -200, 200, 12 do
			expect(hits(CF.new(along, 0, 92), Vector3.new(12, 5, 14), 0.3)).toEqual({}) -- behind the bays
		end
		for deep = w.Y.through, 110, 10 do
			expect(hits(CF.new(0, 0, deep), Vector3.new(16, 5, 12), 0.3)).toEqual({}) -- between the two halves
		end
		-- the lanes the map lays into the lot meet the lane through it
		for _, name in { "lot_in", "lot_out" } do
			local found
			for _, ramp in w.env.require(SHARED .. "World/Map/MapData").ramps do
				if ramp.name == name then
					found = ramp.points
				end
			end
			local n = #found
			local at = if name == "lot_in"
				then Vector3.new(found[n - 2], found[n - 1], found[n])
				else Vector3.new(found[1], found[2], found[3])
			local p = w.base:PointToObjectSpace(at)
			expect(math.abs(p.Y)).toBeLessThan(0.2)
			expect(p.Z).toBeNear(w.Y.through, 3)
			expect(math.abs(p.X)).toBeBetween(w.Y.width / 2 - 60, w.Y.width / 2 + 60)
		end
	end)

	t.it("keeps both buildings on the lot, apart, with floors a car can drive onto", function()
		local w = world()
		local spans = {}
		for name, spec in w.Y.buildings do
			local floor = spec.blocks[1]
			local near, far =
				inside(name, 0, floor.size.Z / 2).Position, inside(name, floor.size.X, -floor.size.Z / 2).Position
			expect(math.max(near.Z, far.Z)).toBeLessThan(w.Y.depth - 8)
			expect(math.min(near.Z, far.Z)).toBeGreaterThan(w.Y.starts.deep + 60)
			table.insert(spans, { math.min(near.X, far.X), math.max(near.X, far.X) })
			expect(floor.at.Y + floor.size.Y / 2).toBeLessThan(0.3)
			-- front (local -X) toward the road
			expect((inside(name, 0, 0).Position - inside(name, 10, 0).Position).Z).toBeLessThan(-9.9)
			-- every lamp hangs under the roof
			for _, strip in spec.strips do
				expect(strip.at.Y).toBeBetween(17, 22)
			end
		end
		table.sort(spans, function(a, b)
			return a[1] < b[1]
		end)
		expect(spans[2][1] - spans[1][2]).toBeGreaterThan(20)
		expect(spans[1][1]).toBeGreaterThan(-w.Y.width / 2 + 15)
		expect(spans[2][2]).toBeLessThan(w.Y.width / 2 - 15)
	end)

	t.it("keeps the way into the working bay free, and its ring reachable", function()
		local w = world()
		local CF = w.env.roblox.CFrame
		local shop, bay = w.Y.buildings.workshop, w.W.Hub.bay
		for deep = 104, shop.deep + bay.ring + 8, 6 do
			expect(hits(CF.new(shop.along, 0, deep), Vector3.new(16, 5, 8), 0.9)).toEqual({})
		end
		-- a free circle round the ring, so the doors open and the camera moves
		local BaySpot = w.env.require(SHARED .. "Garage/BaySpot")
		local spot = w.base:ToObjectSpace(BaySpot.get())
		expect(spot.Position.X).toBeNear(shop.along, 0.1)
		expect(spot.Position.Z).toBeNear(shop.deep + bay.ring, 0.1)
		expect(spot.LookVector.Z).toBeGreaterThan(0.99) -- nose into the workshop
		expect(hits(CF.new(spot.Position.X, 0, spot.Position.Z), Vector3.new(54, 5, 40), 0.9)).toEqual({})
		-- a car leaving the bay stands clear in front of the door, nose out
		local out = w.base:ToObjectSpace(BaySpot.exit(BaySpot.get()))
		expect(out.LookVector.Z).toBeLessThan(-0.99)
		expect(hits(CF.new(out.Position.X, 0, out.Position.Z), CAR, 0.9)).toEqual({})
		for _, start in w.Staging.starts(w.block) do
			local p = w.base:PointToObjectSpace(start.Position)
			expect(math.abs(p.X - out.Position.X) > 9 or math.abs(p.Z - out.Position.Z) > 20).toBe(true)
		end
	end)

	t.it("films the bay from places inside it that see the car", function()
		local w = world()
		local spot = w.base:ToObjectSpace(w.env.require(SHARED .. "Garage/BaySpot").get())
		local client = t.newEnv({ side = "client" })
		local BayCamera = client.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BayCamera")
		local Catalog = client.require(SHARED .. "Config/VehicleCatalog")
		local MeshPack = client.require(SHARED .. "Vehicle/Mesh/MeshPack")
		local mesh = MeshPack.read(client.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_spawn"), "Workshop")
		local shop = inside("workshop", 0, 0)
		-- the first wall between two points, as a fraction of the way
		local function blocked(from, to)
			local a = shop:PointToObjectSpace(from)
			local d = shop:PointToObjectSpace(to) - a
			local first = 1
			for i = 1, #mesh.triangles, 3 do
				local p, q, r =
					mesh.vertices[mesh.triangles[i]],
					mesh.vertices[mesh.triangles[i + 1]],
					mesh.vertices[mesh.triangles[i + 2]]
				local e1, e2 = q - p, r - p
				local h = d:Cross(e2)
				local det = e1:Dot(h)
				if math.abs(det) > 1e-9 then
					local s = a - p
					local u = s:Dot(h) / det
					local c = s:Cross(e1)
					local v = d:Dot(c) / det
					local at = e2:Dot(c) / det
					if u >= 0 and v >= 0 and u + v <= 1 and at > 0 and at < first then
						first = at
					end
				end
			end
			return first
		end
		for _, id in { "outrider", "sentinel", "tempest" } do
			local def = Catalog.get(id)
			for name, shot in BayCamera.SHOTS do
				local target = BayCamera.target(def, shot)
				local distance = if shot.near then shot.distance else shot.distance * def.body.length
				local eye = BayCamera.pose(target, shot.yaw, shot.pitch, distance, shot.fov, 16 / 9, 0).Position
				local open = blocked(spot * eye, spot * target)
				if open < 0.999 then
					print(id, name, string.format("blocked after %.0f %%", open * 100))
				end
				expect(open).toBeGreaterThan(0.999)
			end
		end
	end)

	t.it("puts the sale page's area inside the dealership, reached through its open front", function()
		local w = world()
		local CF = w.env.roblox.CFrame
		local Z = w.Y.zones
		expect(#Z.list).toBe(1) -- a dealership and a garage, nothing else to stop at
		local spot = Z.list[1]
		expect(spot.menu).toBe("garage")
		local shop = w.Y.buildings.dealership
		expect(spot.along).toBe(shop.along)
		expect(spot.deep - Z.size.Z / 2).toBeGreaterThan(shop.deep)
		for deep = 104, spot.deep + Z.size.Z / 2, 6 do
			expect(hits(CF.new(spot.along, 0, deep), Vector3.new(20, 5, 8), 0.9)).toEqual({})
		end
		-- nobody drives into a car for sale on the way
		for _, item in w.cars do
			local p = item.cframe.Position
			expect(math.abs(p.X - spot.along) > 18 or p.Z < 150).toBe(true)
		end
	end)

	t.it("shows the menu's car clear of players, with nothing between it and the camera", function()
		local w = world()
		local show = w.base:ToObjectSpace(w.Staging.show(w.plan))
		local home = w.base:ToObjectSpace(w.Staging.home(w.plan))
		expect(hits(show, CAR, 0.3)).toEqual({})
		expect(show.LookVector.Z).toBeLessThan(-0.8) -- nose to the road, buildings behind
		for _, start in w.Staging.starts(w.block) do
			expect((w.base:PointToObjectSpace(start.Position) - show.Position).Magnitude).toBeGreaterThan(40)
		end
		-- the camera's swing (MenuScene: 15 studs, 38 +- 16 degrees left of the nose)
		local nose = math.atan2(show.LookVector.Z, show.LookVector.X)
		for swing = -54, -22, 4 do
			local a = nose + math.rad(swing)
			local toEye = Vector3.new(math.cos(a), 0, math.sin(a))
			for distance = 5, 15 do
				local p = show.Position + toEye * distance
				expect(hits(w.env.roblox.CFrame.new(p), Vector3.new(1.5, 0, 1.5), 0.5)).toEqual({})
			end
			-- waiting players stand out of its picture
			local eye = show.Position + toEye * 15
			expect((home.Position - eye).Unit:Dot(-toEye)).toBeLessThan(math.cos(math.rad(50)))
		end
		expect(hits(home, Vector3.new(12, 5, 12), 0.5)).toEqual({})
	end)

	t.it("shows the modelled buildings, or plain ones of the same size without the kit", function()
		local w = world()
		local KIT = w.env.require(SHARED .. "Config/RoadKitConfig")
		local triangles, counts = 0, {}
		for _, item in w.kit do
			if item.mesh then
				expect(KIT.looks[item.mesh]).toBeTruthy()
				for _, name in KIT.packs do
					local piece = w.PackLibrary.get(name).byName[item.mesh]
					if piece then
						triangles += piece.tris
						break
					end
				end
				counts[item.mesh] = (counts[item.mesh] or 0) + 1
			end
		end
		print(
			string.format(
				"[measure] start lot: %d pieces, %d triangles; %d plain parts without the kit",
				#w.kit,
				triangles,
				#w.plain
			)
		)
		expect(triangles).toBeLessThan(20000)
		expect(#w.kit).toBeLessThan(40)
		for _, name in
			{
				"Dealership",
				"DealershipGlass",
				"DealershipLens",
				"DealershipPylon",
				"Workshop",
				"WorkshopGlass",
				"WorkshopLens",
			}
		do
			expect(counts[name]).toBe(1)
		end
		expect(counts.YardLamp).toBe(#w.Y.mast.at)
		-- the blocks that collide lie where the meshes are
		local MeshPack = w.env.require(SHARED .. "Vehicle/Mesh/MeshPack")
		for name, piece in { dealership = "Dealership", workshop = "Workshop" } do
			local mesh = MeshPack.read(w.PackLibrary.get("kit_spawn"), piece)
			local size = { x = 0, z = 0 }
			for _, v in mesh.vertices do
				size.x, size.z = math.max(size.x, v.X), math.max(size.z, v.Z)
			end
			local floor = w.Y.buildings[name].blocks[1]
			expect(floor.size.X).toBeNear(size.x, 1.5)
			expect(floor.size.Z / 2).toBeNear(size.z, 2) -- (a canopy may reach past the walls)
		end
	end)

	t.it("parks patrol cars and cars for sale clear of walls and masts", function()
		local w = world()
		expect(#w.cars).toBe(w.Y.parked.count + #w.Y.pads)
		for _, item in w.cars do
			expect(item.car.police).toBe(true)
			expect(hits(item.cframe * w.env.roblox.CFrame.new(0, 0.2, 0), Vector3.new(7, 5, 17), 0.3)).toEqual({})
			local p = item.cframe.Position
			for _, mast in w.Y.mast.at do
				expect((Vector3.new(mast[1], 0, mast[2]) - Vector3.new(p.X, 0, p.Z)).Magnitude).toBeGreaterThan(10)
			end
		end
	end)

	t.it("lights the whole lot at night: no spot between the start bays and the buildings stays dark", function()
		local w = world()
		local wash = w.Y.wash
		for along = -240, 240, 20 do
			for deep = 20, 150, 10 do
				local lit = false
				for _, x in wash.along do
					for _, z in wash.deep do
						-- a surface light spreads about 60 degrees past its edge
						local dx = math.max(math.abs(along - x) - wash.size.X / 2, 0)
						local dz = math.max(math.abs(deep - z) - wash.size.Z / 2, 0)
						lit = lit or dx * dx + dz * dz < 30 * 30
					end
				end
				expect(lit).toBe(true)
			end
		end
	end)

	t.it("sends the first lesson's marker out of the lot and onto the Bay Route", function()
		local w = world()
		local graph = w.env.require(SHARED .. "World/WorldData").get().graph
		for _, start in w.Staging.starts(w.block) do
			expect(w.Staging.inside(w.plan, start.Position)).toBe(true)
		end
		local out = w.Staging.exit(w.block)
		expect(w.Staging.inside(w.plan, out.Position)).toBe(false)
		local hit = graph:nearest(out.Position, 80, out.LookVector)
		expect(hit).toBeTruthy()
		local laneId, s = graph:advance(hit.laneId, hit.s, 1600, nil)
		local position = graph:sample(laneId, s)
		expect(graph:describe(position).district).toBe("Bayfront")
	end)
end
