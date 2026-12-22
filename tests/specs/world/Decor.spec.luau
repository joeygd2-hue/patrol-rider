-- Decor (client-side decoration generated from the plan) and the
-- DecorController that builds it near the camera from a pool.

return function(t)
	local expect = t.expect
	local Vector3 = require("@lune/roblox").Vector3

	local cache = nil
	local function generated()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local Decor = env.require("ReplicatedStorage/Shared/World/Build/Decor")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local world = WorldData.get()
		local started = os.clock()
		local set = Decor.build(world.plan)
		cache = {
			env = env,
			set = set,
			plan = world.plan,
			graph = world.graph,
			Decor = Decor,
			WorldConfig = WorldConfig,
			elapsed = os.clock() - started,
		}
		return cache
	end

	local function beltwaySeparatorLength(plan)
		local total = 0
		for _, road in plan.roads do
			if road.class == "Highway" then
				for index = 2, #road.points do
					total += (road.points[index] - road.points[index - 1]).Magnitude * (road.lanesPerDirection - 1)
				end
			end
		end
		return total
	end

	t.describe("Decor.build", function()
		t.it("is deterministic and groups every item into its cell", function()
			local g = generated()
			local again = g.Decor.build(g.plan)
			expect(again.total).toBe(g.set.total)
			local kinds = {}
			for name, count in g.set.counts do
				table.insert(kinds, string.format("%s=%d", name, count))
			end
			table.sort(kinds)
			print(
				string.format("Decor: %d client items in %.3f s: %s", g.set.total, g.elapsed, table.concat(kinds, " "))
			)
			local counted = 0
			for key, cell in g.set.cells do
				expect(cell.key).toBe(key)
				for _, item in cell.items do
					counted += 1
					local p = item.cframe.Position
					expect(math.floor(p.X / g.set.cellSize)).toBe(cell.cx)
					expect(math.floor(p.Z / g.set.cellSize)).toBe(cell.cz)
					expect(g.Decor.KINDS[item.kind]).toBeTruthy()
				end
			end
			expect(counted).toBe(g.set.total)
		end)

		t.it("puts white cat's eyes in every second separator gap and amber ones on the median line", function()
			local g = generated()
			local MARK = g.WorldConfig.Markings
			local beltway = beltwaySeparatorLength(g.plan)
			local white, amber, worstHeight = 0, 0, 0
			for _, cell in g.set.cells do
				for _, item in cell.items do
					if item.kind == "CatsEye" then
						expect(item.size).toEqual(MARK.catsEyeSize)
						if item.variant == 1 then
							white += 1
						else
							amber += 1
						end
						-- sits on the road surface: centre = lane height + half its height
						local p = item.cframe.Position
						local hit = g.graph:nearest(Vector3.new(p.X, p.Y, p.Z), 40)
						expect(hit).toBeTruthy()
						local lanePoint = g.graph:sample(hit.laneId, hit.s)
						worstHeight = math.max(worstHeight, math.abs(p.Y - MARK.catsEyeSize.Y / 2 - lanePoint.Y))
					end
				end
			end
			print(string.format("cat's eyes: %d white, %d amber, worst height error %.3f", white, amber, worstHeight))
			expect(white).toBeNear(beltway / MARK.catsEyeEvery, beltway / MARK.catsEyeEvery * 0.03)
			expect(amber).toBeGreaterThan(500)
			expect(worstHeight).toBeLessThan(0.1)
		end)
	end)

	t.describe("guardrail posts", function()
		t.it("stand every 13.6 studs along the server-built rails", function()
			local g = generated()
			local F = g.WorldConfig.Furniture
			local posts = 0
			for _, cell in g.set.cells do
				for _, item in cell.items do
					if item.kind == "GuardrailPost" then
						posts += 1
						expect(item.size).toEqual(F.postSize)
					end
				end
			end
			-- rail length from a server build
			local env = t.newEnv({ side = "server" })
			local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local folder = env.roblox.Instance.new("Folder")
			folder.Parent = env.workspace
			WorldBuilder.new(WorldData.get().plan, folder, nil):buildAll()
			local railLength = 0
			for _, part in folder.Guardrails:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "GuardRail" then
					railLength += part.Size.Z
				end
			end
			print(string.format("guardrail: %.0f studs of rail, %d client posts", railLength, posts))
			expect(posts).toBeNear(railLength / F.postSpacing, railLength / F.postSpacing * 0.05)
		end)
	end)

	t.describe("roadside rhythm", function()
		t.it(
			"passes a post, panel or delineator at least once a second at 75 mph on every Beltway carriageway",
			function()
				local g = generated()
				local Roads = g.env.require("ReplicatedStorage/Shared/World/Build/Roads")
				local Units = g.env.require("ReplicatedStorage/Shared/Core/Units")
				local HW = g.WorldConfig.Highway
				local RHYTHM = { GlareScreen = true, GuardrailPost = true, Delineator = true, NoiseWallPost = true }
				local maxGap = Units.fromMph(75) -- studs passed in one second
				local size = g.set.cellSize
				local worst, roads, glare = 0, 0, 0
				for _, road in g.plan.roads do
					if road.class ~= "Highway" or road.tunnel or road.lanesPerDirection ~= HW.lanes then
						continue
					end
					roads += 1
					local half = road.width / 2
					local stations = {}
					local travelled = 0
					for _, run in Roads.runs(road.points, 0.6) do
						local a, b = run.a, run.b
						local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
						local length = delta.Magnitude
						if length < 1e-6 then
							continue
						end
						local direction = delta / length
						local seen = {}
						local lowX, highX = math.min(a.X, b.X) - half - 20, math.max(a.X, b.X) + half + 20
						local lowZ, highZ = math.min(a.Z, b.Z) - half - 20, math.max(a.Z, b.Z) + half + 20
						for cx = math.floor(lowX / size), math.floor(highX / size) do
							for cz = math.floor(lowZ / size), math.floor(highZ / size) do
								local cell = g.set.cells[g.Decor.key(cx, cz)]
								if cell and not seen[cell] then
									seen[cell] = true
									for _, item in cell.items do
										if RHYTHM[item.kind] then
											local p = item.cframe.Position
											local offset = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
											local along = offset:Dot(direction)
											local lateral = (offset - direction * along).Magnitude
											if along >= 0 and along <= length and lateral <= half + 8 then
												table.insert(stations, travelled + along)
												if item.kind == "GlareScreen" then
													glare += 1
												end
											end
										end
									end
								end
							end
						end
						travelled += length
					end
					table.sort(stations)
					expect(#stations).toBeGreaterThan(0)
					for index = 2, #stations do
						worst = math.max(worst, stations[index] - stations[index - 1])
					end
				end
				print(
					string.format(
						"roadside rhythm: %d carriageways, worst gap %.1f studs (%.2f s at 75 mph), %d glare panels counted",
						roads,
						worst,
						worst / maxGap,
						glare
					)
				)
				expect(roads).toBeGreaterThan(2)
				expect(glare).toBeGreaterThan(1000)
				expect(worst).toBeLessOrEqual(maxGap)
			end
		)
	end)

	t.describe("client cost", function()
		t.it("keeps the decor near any Beltway camera position within a few thousand parts", function()
			local g = generated()
			local CONFIG = g.WorldConfig.Decor
			local size = g.set.cellSize
			local worst, total, samples = 0, 0, 0
			for _, lane in g.plan.lanes do
				if lane.class == "Highway" then
					for index = 1, #lane.points, 8 do
						local origin = lane.points[index]
						local flat = Vector3.new(origin.X, 0, origin.Z)
						-- far layer within radius, near layer within nearRadius (DecorController)
						local count = 0
						for cx = math.floor((origin.X - CONFIG.radius) / size), math.floor((origin.X + CONFIG.radius) / size) do
							for cz = math.floor((origin.Z - CONFIG.radius) / size), math.floor((origin.Z + CONFIG.radius) / size) do
								local cell = g.set.cells[g.Decor.key(cx, cz)]
								local distance = if cell then (cell.centre - flat).Magnitude else math.huge
								if distance <= CONFIG.nearRadius then
									count += #cell.items
								elseif distance <= CONFIG.radius then
									count += cell.farCount
								end
							end
						end
						worst = math.max(worst, count)
						total += count
						samples += 1
					end
				end
			end
			print(
				string.format(
					"decor parts near a Beltway camera: mean %.0f, worst %d (%d samples)",
					total / samples,
					worst,
					samples
				)
			)
			-- ARCHITECTURE §9: client decor about 800 parts near the camera
			expect(worst).toBeLessOrEqual(900)
			expect(total / samples).toBeLessOrEqual(800)
		end)

		t.it("orders every cell's items far layer first, near layer after", function()
			local g = generated()
			for _, cell in g.set.cells do
				for index, item in cell.items do
					local near = g.Decor.KINDS[item.kind].near == true
					expect(near).toBe(index > cell.farCount)
				end
			end
		end)
	end)

	t.describe("vegetation", function()
		t.it("plants 1,200-2,500 trees in clumps, clear of roads, blocks and the river", function()
			local g = generated()
			local V = g.WorldConfig.Vegetation
			local trunks = {}
			local canopy, far = 0, 0
			for _, cell in g.set.cells do
				for _, item in cell.items do
					if item.kind == "TreeTrunk" then
						local p = item.cframe.Position
						table.insert(trunks, Vector3.new(p.X, 0, p.Z))
						expect(p.Y - item.size.Y / 2).toBeNear(0, 1e-6) -- stands on the ground
					elseif item.kind == "Canopy" or item.kind == "Conifer" then
						canopy += 1
						expect(item.size.X).toBe(item.size.Y) -- balls stay round
					elseif item.kind == "CanopyFar" or item.kind == "ConiferFar" then
						far += 1
					end
				end
			end
			print(string.format("trees: %d (%d near canopies, %d far)", #trunks, canopy, far))
			expect(#trunks).toBeBetween(1200, 2500)
			expect(far).toBeGreaterThan(0)
			-- clear of every road (the graph's nearest lane is beyond the clear zone)
			local Vegetation = g.env.require("ReplicatedStorage/Shared/World/Build/Vegetation")
			local blocked = Vegetation.blocked(g.plan)
			local closest = math.huge
			for _, p in trunks do
				local hit = g.graph:nearest(Vector3.new(p.X, 1, p.Z), 60)
				if hit then
					closest = math.min(closest, hit.distance)
				end
				expect(math.abs(p.X - g.WorldConfig.River.x)).toBeGreaterThan(g.WorldConfig.River.halfWidth)
				local cx, cz = math.floor(p.X / 16), math.floor(p.Z / 16)
				expect(blocked[(cx + 32768) * 65536 + (cz + 32768)]).toBeNil()
			end
			print(string.format("closest tree to a lane centre: %.1f studs", closest))
			expect(closest).toBeGreaterThan(g.WorldConfig.LaneWidth / 2 + 8)
			-- minimum spacing between trunks
			local grid = {}
			for _, p in trunks do
				local k = math.floor(p.X / 16) * 100000 + math.floor(p.Z / 16)
				grid[k] = grid[k] or {}
				table.insert(grid[k], p)
			end
			for _, p in trunks do
				local cx, cz = math.floor(p.X / 16), math.floor(p.Z / 16)
				for dx = -1, 1 do
					for dz = -1, 1 do
						for _, other in grid[(cx + dx) * 100000 + (cz + dz)] or {} do
							if other ~= p then
								expect((other - p).Magnitude).toBeGreaterOrEqual(V.minGap - 1e-6)
							end
						end
					end
				end
			end
		end)

		t.it("lays a terrain grass verge beside the Beltway, never over the river", function()
			local g = generated()
			local Roads = g.env.require("ReplicatedStorage/Shared/World/Build/Roads")
			local blocks = Roads.vergeBlocks(g.plan)
			expect(#blocks).toBeGreaterThan(100)
			for _, block in blocks do
				local p = block.cframe.Position
				expect(block.size.X).toBe(g.WorldConfig.Vegetation.vergeWidth)
				expect(p.Y + block.size.Y / 2).toBeNear(0.4, 1e-6) -- grass surface just above the ground parts
				expect(math.abs(p.X - g.WorldConfig.River.x)).toBeGreaterThan(g.WorldConfig.River.halfWidth)
				-- clear of the Beltway lanes; under any other road the grass stays below its surface
				local hit = g.graph:nearest(Vector3.new(p.X, 1, p.Z), 200)
				if hit then
					local lane = g.plan.lanes[hit.laneId]
					if lane.class == "Highway" then
						expect(hit.distance).toBeGreaterThan(g.WorldConfig.Vegetation.vergeWidth / 2)
					else
						expect(g.graph:sample(hit.laneId, hit.s).Y).toBeGreaterOrEqual(0.9)
					end
				end
			end
		end)
	end)

	t.describe("DecorController", function()
		local env, Controller, WorldConfig, CFrame

		t.beforeEach(function()
			env = t.newEnv({ side = "client" })
			env.addPlayer("Driver", 901)
			-- the plain version: the road kit's meshes never arrive (RoadKit.spec has them)
			env.require("StarterPlayer/StarterPlayerScripts/Client/CarMesh/MeshFactory").request = function() end
			Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/DecorController")
			WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			CFrame = env.roblox.CFrame
		end)

		local function liveParts()
			local list = {}
			local folder = env.workspace:FindFirstChild("LocalDecor")
			for _, child in folder:GetChildren() do
				table.insert(list, child)
			end
			return list
		end

		t.it("builds only the cells near the camera, a capped number of parts per frame", function()
			Controller:Init()
			Controller:Start()
			local set = Controller.getSet()
			-- stand on the Beltway at the first cat's eye
			local origin
			for _, cell in set.cells do
				for _, item in cell.items do
					if item.kind == "CatsEye" then
						origin = item.cframe.Position
						break
					end
				end
				if origin then
					break
				end
			end
			local camera = env.workspace.CurrentCamera
			camera.CFrame = CFrame.new(origin + Vector3.new(0, 6, 0))
			local CONFIG = WorldConfig.Decor
			Controller.update(CONFIG.interval) -- refresh + first batch
			expect(Controller.getStats().placed).toBeLessOrEqual(CONFIG.partsPerFrame)
			local frames = 0
			while Controller.getStats().queued > 0 and frames < 500 do
				Controller.update(1 / 60)
				frames += 1
			end
			Controller.update(CONFIG.interval)
			local stats = Controller.getStats()
			expect(stats.queued).toBe(0)
			expect(stats.placed).toBeGreaterThan(0)
			-- every built part is near; every item well inside its layer's radius is built
			local near = 0
			local flat = Vector3.new(origin.X, 0, origin.Z)
			local Decor = env.require("ReplicatedStorage/Shared/World/Build/Decor")
			for _, cell in set.cells do
				for _, item in cell.items do
					local p = item.cframe.Position
					local reach = if Decor.KINDS[item.kind].near then CONFIG.nearRadius else CONFIG.radius
					if (Vector3.new(p.X, 0, p.Z) - flat).Magnitude < reach - set.cellSize then
						near += 1
					end
				end
			end
			local parts = liveParts()
			expect(#parts).toBe(stats.placed)
			expect(#parts).toBeGreaterOrEqual(near)
			for _, part in parts do
				local p = part.CFrame.Position
				expect((Vector3.new(p.X, 0, p.Z) - flat).Magnitude).toBeLessThan(CONFIG.radius + set.cellSize * 0.75)
				expect(part.Anchored).toBe(true)
				expect(part.CanCollide).toBe(false)
				expect(part.CanQuery).toBe(false)
				expect(part.CanTouch).toBe(false)
			end
			local kinds = {}
			for _, part in parts do
				kinds[part.Name] = (kinds[part.Name] or 0) + 1
				local kind = Decor.KINDS[part.Name]
				expect(kind).toBeTruthy()
				if kind.tag then
					expect(part:HasTag(kind.tag)).toBe(true)
					expect(part:GetAttribute(kind.attribute) ~= nil).toBe(true)
				else
					expect(#part:GetTags()).toBe(0) -- posts and trees carry no tag
				end
				expect(part.Shape).toBe(kind.shape or env.roblox.Enum.PartType.Block)
				expect(part.CastShadow).toBe(kind.shadow == true)
			end
			expect(kinds.CatsEye).toBeGreaterThan(0)
			expect((kinds.GuardrailPost or 0) + (kinds.GlareScreen or 0)).toBeGreaterThan(0)
			-- near-layer parts only within the near radius
			for _, part in parts do
				if Decor.KINDS[part.Name].near then
					local p = part.CFrame.Position
					expect((Vector3.new(p.X, 0, p.Z) - flat).Magnitude).toBeLessThan(
						CONFIG.nearRadius + CONFIG.hysteresis + set.cellSize * 0.75
					)
				end
			end
			print(
				string.format(
					"decor near the camera: %d parts in %d cells after %d frames",
					stats.placed,
					stats.cells,
					frames + 1
				)
			)

			-- drive far away: the old cells go back to the pool and are reused
			local far
			for _, cell in set.cells do
				local p = cell.items[1].cframe.Position
				if (Vector3.new(p.X, 0, p.Z) - flat).Magnitude > 4000 then
					far = p
					break
				end
			end
			camera.CFrame = CFrame.new(far + Vector3.new(0, 6, 0))
			Controller.update(CONFIG.interval)
			local afterMove = Controller.getStats()
			expect(afterMove.pooled + afterMove.placed).toBeGreaterOrEqual(stats.placed)
			for _ = 1, 500 do
				Controller.update(1 / 60)
			end
			local settled = Controller.getStats()
			for _, part in liveParts() do
				local p = part.CFrame.Position
				expect((Vector3.new(p.X, 0, p.Z) - Vector3.new(far.X, 0, far.Z)).Magnitude).toBeLessThan(
					CONFIG.radius + set.cellSize * 0.75
				)
			end
			-- instances are recycled: never more alive than the larger of the two neighbourhoods
			expect(settled.placed + settled.pooled).toBeLessOrEqual(
				math.max(stats.placed, settled.placed) + CONFIG.partsPerFrame
			)
			expect(env.errors()).toEqual({})
		end)

		t.it("shrinks the radius on graphicsLow", function()
			local ProfileController =
				env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
			Controller:Init()
			Controller:Start()
			local set = Controller.getSet()
			local origin
			local most = 0
			for _, cell in set.cells do
				if #cell.items > most then
					most = #cell.items
					origin = cell.items[#cell.items].cframe.Position
				end
			end
			env.workspace.CurrentCamera.CFrame = CFrame.new(origin)
			local function settle()
				Controller.update(WorldConfig.Decor.interval)
				for _ = 1, 400 do
					Controller.update(1 / 60)
				end
				Controller.update(WorldConfig.Decor.interval)
				for _ = 1, 400 do
					Controller.update(1 / 60)
				end
				return Controller.getStats().placed
			end
			local full = settle()
			ProfileController.getSetting = function(key)
				return key == "graphicsLow"
			end
			local low = settle()
			expect(low).toBeLessThan(full)
			expect(env.errors()).toEqual({})
		end)
	end)
end
