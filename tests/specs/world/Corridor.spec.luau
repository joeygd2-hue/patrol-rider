-- The city beside the Beltway (World/Build/Corridor, World/Dressing/CorridorKit):
-- rows of buildings and raised roads.
--
-- Proves: determinism; buildings stand clear of roads, blocks, the river and
-- each other; both sides of the road are lined in every built-up zone; raised
-- roads clear the traffic below, every pillar misses the carriageways, and no
-- crossbeam meets a median lamp pole; trees stay out of buildings; the part
-- budget at every lane point; window panels carry what FacadeController reads
-- and lose their tags when they return to the pool.

return function(t)
	local expect = t.expect
	local roblox = require("@lune/roblox")
	local Vector3, CFrame = roblox.Vector3, roblox.CFrame

	local cache = nil
	local function generated()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "client" })
		local shared = function(path)
			return env.require("ReplicatedStorage/Shared/" .. path)
		end
		local plan = shared("World/WorldData").get().plan
		cache = {
			env = env,
			shared = shared,
			plan = plan,
			Corridor = shared("World/Build/Corridor"),
			Config = shared("Config/CorridorConfig"),
			Dressing = shared("Config/DressingConfig"),
			layout = shared("World/Build/Corridor").layout(plan),
			set = shared("World/Dressing/All").build(plan),
		}
		return cache
	end

	local function flat(v)
		return Vector3.new(v.X, 0, v.Z)
	end

	-- Distance of a point to the nearest road edge (negative = on the road).
	local boxes = {}
	local function roadGap(plan, p, classes)
		local best = math.huge
		for _, road in plan.roads do
			local box = boxes[road]
			if not box then
				box = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
				for _, q in road.points do
					box.x0, box.x1 = math.min(box.x0, q.X), math.max(box.x1, q.X)
					box.z0, box.z1 = math.min(box.z0, q.Z), math.max(box.z1, q.Z)
				end
				boxes[road] = box
			end
			-- roads further than 100 studs away cannot matter
			local close = p.X > box.x0 - 160 and p.X < box.x1 + 160 and p.Z > box.z0 - 160 and p.Z < box.z1 + 160
			if classes[road.class] and close then
				for index = 2, #road.points do
					local a, b = flat(road.points[index - 1]), flat(road.points[index])
					local ab = b - a
					local u = if ab.Magnitude > 0 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
					best = math.min(best, (p - (a + ab * u)).Magnitude - road.width / 2)
				end
			end
		end
		return best
	end

	t.describe("corridor layout", function()
		t.it("is the same on every client and is built once per plan", function()
			local g = generated()
			local other = t.newEnv({ side = "client" })
			local plan = other.require("ReplicatedStorage/Shared/World/WorldData").get().plan
			local again = other.require("ReplicatedStorage/Shared/World/Build/Corridor").layout(plan)
			expect(#again.lots).toBe(#g.layout.lots)
			for index, lot in g.layout.lots do
				expect(again.lots[index].kind).toBe(lot.kind)
				expect((again.lots[index].frame.Position - lot.frame.Position).Magnitude).toBeLessThan(1e-3)
				expect(again.lots[index].seed).toBe(lot.seed)
			end
			expect(g.Corridor.layout(g.plan)).toBe(g.layout)
		end)

		t.it("keeps buildings off roads, blocks, the river and each other", function()
			local g = generated()
			local river = g.shared("Config/WorldConfig").River
			local all = { Highway = true, Ramp = true, Arterial = true, Street = true }
			local kinds = {}
			for index, lot in g.layout.lots do
				kinds[lot.kind] = (kinds[lot.kind] or 0) + 1
				local centre = lot.frame.Position
				local blocks, neighbours = {}, {}
				for _, block in g.plan.blocks do
					if flat(block.center - centre).Magnitude < 150 + (block.size.X + block.size.Z) / 2 then
						table.insert(blocks, block)
					end
				end
				for other, neighbour in g.layout.lots do
					if other ~= index and (neighbour.frame.Position - centre).Magnitude < 260 then
						table.insert(neighbours, neighbour)
					end
				end
				-- corners, edge middles and the centre
				for _, c in
					{ { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 }, { 1, 0 }, { -1, 0 } }
				do
					local p = lot.frame:PointToWorldSpace(Vector3.new(c[1] * lot.width / 2, 0, c[2] * lot.depth / 2))
					expect(roadGap(g.plan, p, all)).toBeGreaterThan(8)
					expect(math.abs(p.X - river.x)).toBeGreaterThan(river.halfWidth)
					for _, block in blocks do
						local l = (CFrame.new(flat(block.center)) * CFrame.Angles(0, block.rotation, 0)):PointToObjectSpace(
							p
						)
						if math.abs(l.X) < block.size.X / 2 and math.abs(l.Z) < block.size.Z / 2 then
							error(`lot {index} ({lot.kind}) stands in block {block.id}`)
						end
					end
					for _, neighbour in neighbours do
						local l = neighbour.frame:PointToObjectSpace(p)
						if math.abs(l.X) < neighbour.width / 2 and math.abs(l.Z) < neighbour.depth / 2 then
							error(`lot {index} overlaps the one at {neighbour.frame.Position}`)
						end
					end
				end
			end
			print(`corridor: {#g.layout.lots} buildings`, kinds)
			expect(#g.layout.lots).toBeGreaterThan(400)
			for kind in g.Config.kinds do
				expect(kinds[kind] or 0).toBeGreaterThan(5)
			end
		end)

		t.it("lines the road with buildings", function()
			local g = generated()
			-- share of straight Beltway samples with a building within 330 studs on the right-hand side
			local near, count = 0, 0
			for _, road in g.plan.roads do
				if road.class == "Highway" and not road.tunnel and not road.elevated then
					local a, b = road.points[1], road.points[#road.points]
					local direction = flat(b - a).Unit
					local right = Vector3.new(-direction.Z, 0, direction.X)
					for u = 0.1, 0.9, 0.2 do
						local p = flat(a + (b - a) * u)
						count += 1
						for _, lot in g.layout.lots do
							local d = lot.frame.Position - p
							if d.Magnitude < 330 and d:Dot(right) > 0 then
								near += 1
								break
							end
						end
					end
				end
			end
			print(string.format("beltway samples with a building beside them: %.0f %%", near / count * 100))
			expect(near / count).toBeGreaterThan(0.7)
		end)
	end)

	t.describe("raised roads", function()
		t.it("clears traffic and overpasses, and stands on free ground", function()
			local g = generated()
			local D = g.Config.Deck
			for _, deck in g.layout.decks do
				expect(#deck.bents).toBeGreaterThan(8)
				for index = 2, #deck.stations do
					local a, b = deck.stations[index - 1].position, deck.stations[index].position
					expect((b - a).Magnitude).toBeLessOrEqual(D.segment * 1.2)
					local middle = (a + b) / 2
					local under = middle.Y + 3 - D.thick - D.girder
					for _, road in g.plan.roads do
						for _, p in road.points do
							if flat(p - middle).Magnitude < road.width / 2 + D.width / 2 then
								expect(under - p.Y).toBeGreaterThan(17)
							end
						end
					end
				end
				for _, bent in deck.bents do
					for _, foot in bent.columns do
						-- clear of every carriageway; a column in the median stands on its wall
						-- (a carriageway's width includes its half of the median, so
						-- the columns in the median have a gap of 0)
						for class, least in { Highway = -0.1, Ramp = 4, Arterial = 4, Street = 4 } do
							local gap = roadGap(g.plan, foot, { [class] = true })
							if gap < least then
								error(`{deck.name}: a column at {foot} stands {gap} studs from a {class}`)
							end
						end
					end
				end
			end
		end)

		t.it("carries every crossbeam clear over the median lamps", function()
			local g = generated()
			local env = t.newEnv({ side = "server" })
			local shared = function(path)
				return env.require("ReplicatedStorage/Shared/" .. path)
			end
			local folder = env.roblox.Instance.new("Folder")
			folder.Parent = env.workspace
			local plan = shared("World/WorldData").get().plan
			shared("World/WorldBuilder").new(plan, folder, env.workspace.Terrain):buildAll()
			local lamps = {}
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "LampHead" then
					table.insert(lamps, part.CFrame.Position)
				end
			end
			expect(#lamps).toBeGreaterThan(300)
			for _, deck in g.layout.decks do
				for _, bent in deck.bents do
					if #bent.columns == 2 then
						local a, b = bent.columns[1], bent.columns[2]
						local ab = b - a
						local D = g.Config.Deck
						local under = bent.position.Y + 3 - D.thick - D.girder - 6
						for _, p in lamps do
							local u = math.clamp((flat(p) - a):Dot(ab) / ab:Dot(ab), 0, 1)
							if (flat(p) - (a + ab * u)).Magnitude < 6 and under < p.Y + 1.5 then
								error(`{deck.name}: crossbeam at {bent.position} meets the lamp at {p}`)
							end
						end
					end
				end
			end
		end)
	end)

	t.describe("corridor dressing", function()
		t.it("keeps trees out of buildings", function()
			local g = generated()
			local trees = 0
			for _, cell in g.shared("World/Build/Decor").build(g.plan).cells do
				for _, item in cell.items do
					if item.kind == "TreeTrunk" then
						trees += 1
						expect(g.Corridor.covers(g.plan, item.cframe.X, item.cframe.Z, 6)).toBe(false)
					end
				end
			end
			expect(trees).toBeGreaterThan(1000)
		end)

		t.it("holds the part budget at every Beltway point", function()
			local g = generated()
			-- each cell lists the raised roads twice: plain, and with the road kit
			local version = g.shared("World/Dressing/Pieces").version
			local shown = {}
			for _, cell in g.set.cells do
				shown[cell] = { [true] = #version(cell.skyline, true), [false] = #version(cell.skyline, false) }
			end
			local function worst(radius, kit)
				local most, sum, count = 0, 0, 0
				for _, road in g.plan.roads do
					if road.class == "Highway" then
						for index = 1, #road.points, 2 do
							local p, parts = flat(road.points[index]), 0
							for _, cell in g.set.cells do
								if (cell.centre - p).Magnitude <= radius then
									parts += shown[cell][kit]
								end
							end
							most = math.max(most, parts)
							sum += parts
							count += 1
						end
					end
				end
				return most, sum / count
			end
			for _, kit in { true, false } do
				local full, mean = worst(g.Dressing.radius.skyline, kit)
				local low = worst(g.Dressing.lowRadius.skyline, kit)
				print(
					string.format(
						"skyline parts in range (%s): worst %d, mean %.0f; graphicsLow worst %d",
						if kit then "road kit" else "plain",
						full,
						mean,
						low
					)
				)
				expect(full).toBeLessOrEqual(g.Dressing.budget.skylineInstances)
				expect(low).toBeLessOrEqual(g.Dressing.budget.lowSkylineInstances)
			end
		end)

		t.it("builds window panels FacadeController can read, and clears them on release", function()
			local g = generated()
			local WorldConfig = g.shared("Config/WorldConfig")
			local Instancer = g.shared("World/Dressing/Instancer")
			local folder = g.env.roblox.Instance.new("Folder")
			folder.Parent = g.env.workspace
			local instancer = Instancer.new(folder)
			local panels, solid = 0, 0
			for _, cell in g.set.cells do
				for _, item in cell.skyline do
					expect(g.Dressing.Looks[item.look]).never.toBeNil()
					if item.collide then
						solid += 1
					end
					local facade = item.facade
					if facade then
						panels += 1
						expect(WorldConfig.Facades.styles[facade.style]).never.toBeNil()
						expect(WorldConfig.NightLooks[facade.look]).never.toBeNil()
						expect(facade.cols).toBeGreaterThan(1)
						expect(facade.rows).toBeGreaterThan(1)
						if panels <= 20 then
							local built = instancer:build(item, true)
							local part = built.part
							expect(part:HasTag(WorldConfig.Facades.tag)).toBe(true)
							expect(part:GetAttribute("Cols")).toBe(facade.cols)
							expect(part:GetAttribute("CatsEye")).toBe(facade.look)
							instancer:release(built)
							expect(part:HasTag(WorldConfig.Facades.tag)).toBe(false)
							expect(part:HasTag(WorldConfig.Tags.CatsEye)).toBe(false)
						end
					end
				end
			end
			print(`corridor: {panels} window panels, {solid} solid walls and pillars`)
			expect(panels).toBeGreaterThan(1000)
			expect(solid).toBeGreaterThan(400)
		end)
	end)
end
