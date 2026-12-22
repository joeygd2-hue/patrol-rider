-- The motor pool yard beside the Beltway: every player's first view of the
-- game (Config/YardConfig, World/Build/Staging, World/Build/Garage,
-- World/Dressing/StagingYard).

return function(t)
	local expect = t.expect
	local SHARED = "ReplicatedStorage/Shared/"
	local Vector3 = require("@lune/roblox").Vector3
	local CAR = Vector3.new(7, 5, 19) -- the largest patrol car, and some

	local shared
	local function city()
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
				if math.abs(p.X) - reach < 420 and p.Z - reach < 540 and p.Z + reach > -20 then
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
		local w = city()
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

	t.it("has a bay for most of a full server, noses to the gate, none in another's way", function()
		local w = city()
		local starts = w.Staging.starts(w.block)
		expect(#starts).toBe(w.Y.starts.count)
		expect(#starts).toBeGreaterOrEqual(16)
		for i, start in starts do
			local pose = w.base:ToObjectSpace(start)
			expect(pose.LookVector.Z).toBeLessThan(-0.99) -- toward the road
			expect(math.abs(pose.Position.X) + 10).toBeLessThan(w.Y.width / 2)
			expect(hits(pose, CAR, 0.3)).toEqual({}) -- nothing stands in the bay
			-- and there is room to swing out in front of it
			local ahead = pose * w.env.roblox.CFrame.new(0, 0, -CAR.Z / 2 - 20)
			expect(hits(ahead, Vector3.new(14, 5, 38), 0.3)).toEqual({})
			for j = i + 1, #starts do
				expect(math.abs(start:PointToObjectSpace(starts[j].Position).X)).toBeGreaterThan(12)
			end
		end
	end)

	t.it("gives the first two bays a straight, clear way through the gate onto the road", function()
		local w = city()
		local CF = w.env.roblox.CFrame
		for index = 1, 2 do
			local along = w.base:ToObjectSpace(w.Staging.starts(w.block)[index]).Position.X
			local deep = w.Y.starts.deep
			while deep > 14 do
				expect(hits(CF.new(along, 0, deep), Vector3.new(10, 5, 12), 0.3)).toEqual({})
				deep -= 12
			end
		end
		-- from any bay, along the forecourt lane to the middle aisle
		for along = 0, 250, 12 do
			expect(hits(CF.new(along, 0, 306), Vector3.new(12, 5, 16), 0.3)).toEqual({})
		end
	end)

	t.it("keeps the way into the working bay free, and its ring reachable", function()
		local w = city()
		local CF = w.env.roblox.CFrame
		for deep = 312, w.Y.garage.deep + w.W.Hub.bay.ringZ, 8 do
			expect(hits(CF.new(-2, 0, deep), Vector3.new(16, 5, 8), 0.9)).toEqual({})
		end
		local BaySpot = w.env.require(SHARED .. "Garage/BaySpot")
		local spot = w.base:ToObjectSpace(BaySpot.get())
		expect(spot.Position.X).toBeNear(0, 0.1)
		expect(spot.Position.Z).toBeNear(w.Y.garage.deep + w.W.Hub.bay.ringZ, 0.1)
		expect(spot.LookVector.Z).toBeGreaterThan(0.99) -- nose into the garage
		-- a car leaving the bay stands clear in front of the door, nose out
		local out = w.base:ToObjectSpace(BaySpot.exit(BaySpot.get()))
		expect(out.LookVector.Z).toBeLessThan(-0.99)
		expect(hits(CF.new(out.Position.X, 0, out.Position.Z), CAR, 0.9)).toEqual({})
		for _, start in w.Staging.starts(w.block) do
			local p = w.base:PointToObjectSpace(start.Position)
			expect(math.abs(p.X - out.Position.X) > 9 or math.abs(p.Z - out.Position.Z) > 20).toBe(true)
		end
	end)

	t.it("stands the leaderboards where a starting driver sees them, off everybody's way", function()
		local w = city()
		local boards = {}
		for _, part in w.env.workspace:GetDescendants() do
			if part:IsA("BasePart") and part:HasTag(w.Y.boards.tag) then
				table.insert(boards, w.base:ToObjectSpace(part.CFrame))
			end
		end
		expect(#boards).toBe(#w.Y.boards.list)
		local start = Vector3.new(w.Y.starts.from, 5, w.Y.starts.deep)
		local inView = 0
		for _, frame in boards do
			local p = frame.Position
			-- on the kerbed island, legs included, between two masts
			expect(math.abs(p.X) - w.Y.boards.size.X / 2).toBeGreaterThan(w.Y.row.from)
			expect(math.abs(p.Z - w.Y.rows[2].deep)).toBeLessThan(0.1)
			for _, mast in w.Y.mast.at do
				if mast[2] == w.Y.boards.deep then
					expect(math.abs(mast[1] - p.X)).toBeGreaterThan(w.Y.boards.size.X / 2 + 1)
				end
			end
			-- its written side looks at the forecourt, and at least two are in the first picture
			expect((frame * w.env.roblox.CFrame.new(0, 0, 10)).Position.Z).toBeGreaterThan(p.Z)
			local offset = p - start
			if math.deg(math.atan2(math.abs(offset.X), -offset.Z)) < 55 then
				inView += 1
			end
		end
		expect(inView).toBeGreaterOrEqual(2)
	end)

	t.it("keeps the areas that start a mode clear, beside the way out and not in it", function()
		local w = city()
		local Z = w.Y.zones
		for _, spot in Z.list do
			expect(math.abs(spot.along) - Z.size.X / 2).toBeGreaterThan(w.Y.starts.from + 14 + CAR.X / 2)
			local found = hits(w.env.roblox.CFrame.new(spot.along, 0, spot.deep or Z.deep), Z.size, 1)
			expect(found).toEqual({})
			if spot.menu then
				expect(spot.mode).toBeNil()
				continue
			end
			local Activities = w.env.require(SHARED .. "Config/Activities")
			local mode = Activities.get(spot.mode)
			expect(mode).toBeTruthy()
			expect(Activities.variant(mode, spot.variant).id).toBe(spot.variant)
		end
	end)

	t.it("shows the menu's car clear of players, with nothing between it and the camera", function()
		local w = city()
		local show = w.base:ToObjectSpace(w.Staging.show(w.plan))
		local home = w.base:ToObjectSpace(w.Staging.home(w.plan))
		expect(hits(show, CAR, 0.3)).toEqual({})
		expect(show.LookVector.Z).toBeLessThan(-0.8) -- nose to the road, garage behind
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
			-- waiting players stand beside or behind the camera, out of its picture
			local eye = show.Position + toEye * 15
			expect((home.Position - eye).Unit:Dot(-toEye)).toBeLessThan(math.cos(math.rad(65)))
		end
		expect(hits(home, Vector3.new(12, 5, 12), 0.5)).toEqual({})
	end)

	t.it("joins the road without a gap, a doubled surface or anything standing on the strip", function()
		local w = city()
		local A = w.Y.apron
		local roads = {}
		for _, road in w.plan.roads do
			if road.class == "Highway" then
				for index = 2, #road.points do
					table.insert(roads, { a = road.points[index - 1], b = road.points[index], half = road.width / 2 })
				end
			end
		end
		-- distance from the nearest paved edge of the Beltway, negative on it
		local function offRoad(p)
			local best = math.huge
			for _, r in roads do
				local dx, dz = r.b.X - r.a.X, r.b.Z - r.a.Z
				local length = math.sqrt(dx * dx + dz * dz)
				local u = ((p.X - r.a.X) * dx + (p.Z - r.a.Z) * dz) / length
				if u >= 0 and u <= length then
					best = math.min(best, math.abs((p.X - r.a.X) * dz - (p.Z - r.a.Z) * dx) / length - r.half)
				end
			end
			return best
		end
		for along = -w.Y.width / 2 + 2, A.ahead - 2, 6 do
			local edge = if along < A.wideFrom then 0 else A.wide
			if math.abs(along - A.wideFrom) < 3 then
				continue
			end
			expect(offRoad((w.Staging.at(w.block, along, edge + 0.5)).Position)).toBeBetween(0.2, 0.8)
		end
		-- the strip is level with the road
		local graph = w.env.require(SHARED .. "World/WorldData").get().graph
		local out = w.Staging.exit(w.block)
		local hit = graph:nearest(out.Position, 60, out.LookVector)
		expect(hit).toBeTruthy()
		local lane, direction = graph:sample(hit.laneId, hit.s)
		expect(direction:Dot(out.LookVector)).toBeGreaterThan(0.99)
		expect(math.abs(lane.Y - out.Position.Y)).toBeLessThan(0.1)
		-- nothing to hit: sign legs, rails, lamp posts, trees
		for along = -240, 240, 12 do
			for deep = 16, 36, 10 do
				expect(hits(w.env.roblox.CFrame.new(along, 0, deep), Vector3.new(12, 5, 12), 0.3)).toEqual({})
			end
		end
	end)

	t.it("moves the exit sign clear of the strip, still over the road before the exit", function()
		local w = city()
		local StreetFurniture = w.env.require(SHARED .. "World/Props/StreetFurniture")
		local moved = 0
		for _, gantry in StreetFurniture.gantries(w.plan) do
			local p = w.base:PointToObjectSpace(gantry.right)
			if math.abs(p.Z) < 40 and math.abs(p.X) < 500 then
				moved += 1
				expect(p.X).toBeLessThan(-w.Y.width / 2 - 20)
				expect(p.X).toBeGreaterThan(-w.Y.width / 2 - 60)
			end
		end
		expect(moved).toBe(1)
	end)

	t.it("opens onto the road: no rail between the strip and the lanes", function()
		local w = city()
		local RoadMath = w.env.require(SHARED .. "World/Build/RoadMath")
		local cells = RoadMath.classCells(w.plan, "Ramp")
		local checked = 0
		for _, road in w.plan.roads do
			if road.class == "Highway" and road.lanesPerDirection == w.W.Highway.lanes then
				for _, run in RoadMath.runs(road.points, 0.6) do
					local a, b = run.a, run.b
					local direction = (b - a).Unit
					for _, span in RoadMath.guardrailSpans(a, b, road.width / 2, cells) do
						for s = span[1], span[2], 4 do
							local rail = a + direction * s + RoadMath.rightOf(a, b) * (road.width / 2)
							local p = w.base:PointToObjectSpace(rail)
							if math.abs(p.Z) < 40 and math.abs(p.X) < 900 then
								checked += 1
								expect(math.abs(p.X)).toBeGreaterThan(w.Y.width / 2 - 4)
							end
						end
					end
				end
			end
		end
		print(string.format("%d rail samples beside the yard", checked))
		expect(checked).toBeGreaterThan(0)
	end)

	t.it("covers the server's plain walls with the modelled pieces, and never leaves an unknown one", function()
		local w = city()
		local KIT = w.env.require(SHARED .. "Config/RoadKitConfig")
		local packs = {}
		for _, name in KIT.packs do
			table.insert(packs, w.PackLibrary.get(name))
		end
		local triangles, counts = 0, {}
		for _, item in w.kit do
			if item.mesh then
				expect(KIT.looks[item.mesh]).toBeTruthy()
				for _, pack in packs do
					local piece = pack.byName[item.mesh]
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
				"[measure] yard: %d pieces, %d triangles; %d plain parts without the kit",
				#w.kit,
				triangles,
				#w.plain
			)
		)
		expect(triangles).toBeLessThan(40000)
		expect(#w.kit).toBeLessThan(170)
		-- one modelled mast per lamp, one barrier run per wall that is seen
		expect(counts.YardLamp).toBe(#w.Y.mast.at)
		expect(counts.StallRow).toBe(6)
		expect(counts.KerbRow).toBe(4)
		-- the ribbed front has no holes: its width at each level adds up
		local function covered(level)
			local width = 0
			for _, item in w.kit do
				local p = item.cframe.Position
				if item.mesh == "Cladding" and math.abs(p.Y - level) < 0.1 then
					width += item.size.Z * 25
				elseif item.mesh == "BayPortal" and level < 24 then
					width += item.size.Z * 44
				end
			end
			return width
		end
		for _, level in { 0, 12, 24 } do
			expect(covered(level)).toBeNear(w.Y.garage.width, 0.5)
		end
		-- the plain front stays behind the sheets (ribs reach 0.3 to the street)
		for _, solid in w.solids do
			if solid.name == "GarageFront" or solid.name == "GarageBand" or solid.name == "BayRoof" then
				local face = solid.frame.Position.Z - solid.size.Z / 2
				expect(face).toBeGreaterThan(w.Y.garage.deep)
			end
		end
	end)

	t.it("parks patrol cars in the stalls only, noses to the island", function()
		local w = city()
		local rows = 0
		for _, item in w.cars do
			expect(item.car.police).toBe(true)
			local p = item.cframe.Position
			if p.Z < 300 and p.X > w.Y.showroom.front then
				rows += 1
				local row
				for _, candidate in w.Y.rows do
					if math.abs(p.Z - candidate.deep) < 20 then
						row = candidate
					end
				end
				expect(row).toBeTruthy()
				local toIsland = if p.Z < row.deep then 1 else -1
				expect(item.cframe.LookVector.Z * toIsland).toBeGreaterThan(0.99)
				expect(math.abs(p.X)).toBeBetween(w.Y.row.from + 10, w.Y.row.from + w.Y.row.modules * 25 - 10)
				for _, mast in w.Y.mast.at do
					expect((Vector3.new(mast[1], 0, mast[2]) - Vector3.new(p.X, 0, p.Z)).Magnitude).toBeGreaterThan(10)
				end
			end
		end
		expect(rows).toBeBetween(8, 40)
	end)

	t.it("sends the first lesson's marker out of the gate and onto the Beltway", function()
		local w = city()
		local graph = w.env.require(SHARED .. "World/WorldData").get().graph
		for _, start in w.Staging.starts(w.block) do
			expect(w.Staging.inside(w.plan, start.Position)).toBe(true)
			expect(graph:nearest(start.Position, 80, start.LookVector)).toBeNil()
		end
		expect(w.Staging.inside(w.plan, w.Staging.exit(w.block).Position)).toBe(false)
	end)
end
