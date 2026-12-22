-- World dressing (World/Dressing: landmarks, billboards, roadside life,
-- district kits, parked cars) generated on the client from the plan, and
-- the DressingController that streams it near the camera.
--
-- Proves: determinism; five or more landmarks visible from the Beltway;
-- no piece inside any lane (exact 3D box test against every lane segment);
-- nothing inside a block or the headquarters hub; the instance / gui /
-- light budgets of DressingConfig.budget at every sampled lane point; and
-- the controller's per-frame cap, pooling, night lights and graphicsLow.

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
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local Dressing = env.require("ReplicatedStorage/Shared/World/Dressing/All")
		local plan = WorldData.get().plan
		-- the client passes DecorController's tree trunks; do the same
		local Decor = env.require("ReplicatedStorage/Shared/World/Build/Decor")
		local trees = {}
		for _, cell in Decor.build(plan).cells do
			for _, item in cell.items do
				if item.kind == "TreeTrunk" then
					table.insert(trees, item.cframe.Position)
				end
			end
		end
		local builder = Dressing.builder(plan, trees)
		local times = {}
		repeat
			local started = os.clock()
			local done = builder:step()
			table.insert(times, os.clock() - started)
		until done
		cache = {
			env = env,
			plan = plan,
			trees = trees,
			set = builder.set,
			times = times,
			Config = env.require("ReplicatedStorage/Shared/Config/DressingConfig"),
			Instancer = env.require("ReplicatedStorage/Shared/World/Dressing/Instancer"),
			Landmarks = env.require("ReplicatedStorage/Shared/World/Dressing/Landmarks"),
			Dressing = Dressing,
		}
		return cache
	end

	-- Every item of the set with the class it streams in.
	local function allItems(set)
		local list = {}
		for _, cell in set.cells do
			for _, class in { "small", "medium", "large", "skyline" } do
				for _, item in cell[class] do
					table.insert(list, item)
				end
			end
		end
		for _, landmark in set.landmarks do
			for _, item in landmark.items do
				table.insert(list, item)
			end
		end
		return list
	end

	-- Separating-axis test between two oriented boxes (centre, axes, halves).
	local function boxesOverlap(ca, axesA, ha, cb, axesB, hb, margin)
		local d = cb - ca
		local candidates = {}
		for _, a in axesA do
			table.insert(candidates, a)
		end
		for _, b in axesB do
			table.insert(candidates, b)
		end
		for _, a in axesA do
			for _, b in axesB do
				local c = a:Cross(b)
				if c.Magnitude > 1e-6 then
					table.insert(candidates, c.Unit)
				end
			end
		end
		for _, axis in candidates do
			local ra = math.abs(axesA[1]:Dot(axis)) * ha.X
				+ math.abs(axesA[2]:Dot(axis)) * ha.Y
				+ math.abs(axesA[3]:Dot(axis)) * ha.Z
			local rb = math.abs(axesB[1]:Dot(axis)) * hb.X
				+ math.abs(axesB[2]:Dot(axis)) * hb.Y
				+ math.abs(axesB[3]:Dot(axis)) * hb.Z
			if math.abs(d:Dot(axis)) > ra + rb + margin then
				return false
			end
		end
		return true
	end

	local LANE_HEIGHT = 18 -- studs above the lane surface that must stay empty

	t.describe("Dressing set", function()
		t.it("is deterministic and reports its build time per phase", function()
			local g = generated()
			local again = g.Dressing.build(g.plan, g.trees)
			expect(again.total).toBe(g.set.total)
			expect(#again.landmarks).toBe(#g.set.landmarks)
			for index, landmark in g.set.landmarks do
				expect(again.landmarks[index].id).toBe(landmark.id)
				expect((again.landmarks[index].centre - landmark.centre).Magnitude).toBeLessThan(1e-6)
			end
			local parts = {}
			for index, seconds in g.times do
				table.insert(parts, string.format("%d:%.3fs", index - 1, seconds))
			end
			local kits = {}
			for kit, count in g.set.counts do
				table.insert(kits, `{kit} {count}`)
			end
			table.sort(kits)
			print(`dressing: {g.set.total} items ({table.concat(kits, ", ")}); phases {table.concat(parts, " ")}`)
		end)

		t.it("places five or more landmarks, tall and visible from the Beltway", function()
			local g = generated()
			expect(#g.set.landmarks).toBeGreaterOrEqual(5)
			expect(#g.Landmarks.lastSkipped).toBe(0)
			for _, landmark in g.set.landmarks do
				local top = 0
				for _, item in landmark.items do
					if not item.near then
						top = math.max(top, item.cframe.Position.Y + item.size.Y / 2)
					end
				end
				local _, distance = g.Landmarks.nearestBeltway(g.plan, landmark.centre.X, landmark.centre.Z)
				-- the silhouette streams in before the Beltway gets within landmarkFar
				expect(distance - landmark.radius).toBeLessThan(g.Config.landmarkFar)
				expect(top).toBeGreaterThan(45)
				print(
					string.format(
						"landmark %-11s at (%5.0f, %5.0f)  top %3.0f  %3d far + %3d near pieces  %4.0f studs from the Beltway",
						landmark.id,
						landmark.centre.X,
						landmark.centre.Z,
						top,
						landmark.farCount,
						landmark.nearCount,
						distance
					)
				)
			end
		end)

		t.it("places the roadside scenes (work zones, breakdowns, call boxes, weigh stations)", function()
			local g = generated()
			local Roadside = g.env.require("ReplicatedStorage/Shared/World/Dressing/Roadside")
			-- placed counts belong to the latest build
			g.Dressing.build(g.plan, g.trees)
			local placed = Roadside.placed
			print(
				string.format(
					"roadside: %d work zones, %d breakdowns, %d call boxes, %d weigh-station signs",
					placed.zones,
					placed.breakdowns,
					placed.callBoxes,
					placed.weighStations
				)
			)
			expect(placed.zones).toBe(#g.Config.roadside.zones)
			expect(placed.breakdowns).toBe(#g.Config.roadside.breakdowns)
			expect(placed.weighStations).toBe(#g.Config.roadside.weighStations)
			expect(placed.callBoxes).toBeGreaterThan(20)
		end)

		t.it("dresses the lot across Patrol Drive from the hub, outside the hub footprint", function()
			local g = generated()
			local HubYard = g.env.require("ReplicatedStorage/Shared/World/Dressing/HubYard")
			g.Dressing.build(g.plan, g.trees)
			local frame = HubYard.placedAt
			expect(frame ~= nil).toBe(true)
			local hq = g.set.clearance.hqRect
			local p = frame.Position
			local outside = p.X < hq.minX or p.X > hq.maxX or p.Z < hq.minZ or p.Z > hq.maxZ
			expect(outside).toBe(true)
			local hubCentre = Vector3.new((hq.minX + hq.maxX) / 2, 0, (hq.minZ + hq.maxZ) / 2)
			expect((Vector3.new(p.X, 0, p.Z) - hubCentre).Magnitude).toBeLessThan(900)
			expect(g.set.counts.HubYard).toBeGreaterThan(40)
			print(
				string.format(
					"hub yard at (%.0f, %.0f): %d pieces (car transporter with 4 cars, containers, kiosk, boards)",
					p.X,
					p.Z,
					g.set.counts.HubYard
				)
			)
		end)

		t.it("keeps every piece out of every lane (3D box test against each lane segment)", function()
			local g = generated()
			local BUCKET = 64
			local buckets = {}
			local segments = 0
			for _, lane in g.plan.lanes do
				for index = 2, #lane.points do
					local a, b = lane.points[index - 1], lane.points[index]
					local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
					if flat.Magnitude > 1e-3 then
						local along = (b - a).Unit
						local right = flat.Unit:Cross(Vector3.new(0, 1, 0)).Unit
						local up = right:Cross(along).Unit
						local centre = (a + b) / 2 + up * (LANE_HEIGHT / 2)
						local seg = {
							centre = centre,
							axes = { right, up, along },
							half = Vector3.new(lane.width / 2, LANE_HEIGHT / 2, (b - a).Magnitude / 2),
							lane = lane.id,
						}
						segments += 1
						local r = lane.width / 2
						for bx = math.floor((math.min(a.X, b.X) - r) / BUCKET), math.floor((math.max(a.X, b.X) + r) / BUCKET) do
							for bz = math.floor((math.min(a.Z, b.Z) - r) / BUCKET), math.floor((math.max(a.Z, b.Z) + r) / BUCKET) do
								local k = bx * 100000 + bz
								buckets[k] = buckets[k] or {}
								table.insert(buckets[k], seg)
							end
						end
					end
				end
			end
			local items = allItems(g.set)
			local hits, tested = {}, 0
			for _, item in items do
				local cf = item.cframe
				local half = item.size / 2
				local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
				local p = cf.Position
				local r = half.Magnitude
				local seen = {}
				for bx = math.floor((p.X - r) / BUCKET), math.floor((p.X + r) / BUCKET) do
					for bz = math.floor((p.Z - r) / BUCKET), math.floor((p.Z + r) / BUCKET) do
						for _, seg in buckets[bx * 100000 + bz] or {} do
							if not seen[seg] then
								seen[seg] = true
								tested += 1
								if boxesOverlap(seg.centre, seg.axes, seg.half, p, axes, half, 0) then
									table.insert(
										hits,
										string.format(
											"%s at (%.1f, %.1f, %.1f) lane %d",
											item.look,
											p.X,
											p.Y,
											p.Z,
											seg.lane
										)
									)
								end
							end
						end
					end
				end
			end
			if #hits > 0 then
				print(table.concat(hits, "\n", 1, math.min(#hits, 20)))
			end
			expect(#hits).toBe(0)
			print(
				string.format(
					"lane clearance: %d pieces against %d lane segments (%d box tests), 0 overlaps",
					#items,
					segments,
					tested
				)
			)
		end)

		t.it("stays out of blocks, the headquarters hub, the river (except the ship) and the map edge", function()
			local g = generated()
			local clearance = g.set.clearance
			local hq = clearance.hqRect
			local inBlock = {}
			-- the outfitting bay is dressed inside; nothing else at headquarters is
			local bay = g.env.require("ReplicatedStorage/Shared/World/Dressing/Workshop").frame(g.plan)
			local B = g.env.require("ReplicatedStorage/Shared/Config/WorldConfig").Hub.bay
			local inBay = 0
			for _, item in allItems(g.set) do
				local p = item.cframe.Position
				local room = bay:PointToObjectSpace(p)
				if
					math.abs(room.X) <= B.width / 2 - 2
					and room.Y >= 0
					and room.Y <= B.height
					and room.Z >= B.front - B.ringZ + 1 -- (the front itself is the yard's)
					and room.Z <= B.back - B.ringZ - 2
				then
					inBay += 1
					continue
				end
				expect(p.X >= hq.minX and p.X <= hq.maxX and p.Z >= hq.minZ and p.Z <= hq.maxZ).toBe(false)
				local block = clearance:blockAt(p.X, p.Z, 0)
				if block and block.kind ~= "Staging" then -- its yard dresses it
					table.insert(inBlock, `{item.look} in {block.kind} block {block.id}`)
				end
				expect(p.X > g.plan.min.X and p.X < g.plan.max.X and p.Z > g.plan.min.Z and p.Z < g.plan.max.Z).toBe(
					true
				)
			end
			expect(inBay).toBe(g.set.counts.Workshop)
			if #inBlock > 0 then
				print(table.concat(inBlock, "\n", 1, math.min(#inBlock, 20)))
			end
			expect(#inBlock).toBe(0)
		end)

		t.it("dresses the outfitting bay and keeps the ring, the way in and every bay camera free", function()
			local g = generated()
			local Workshop = g.env.require("ReplicatedStorage/Shared/World/Dressing/Workshop")
			local BayCamera = g.env.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BayCamera")
			local VehicleCatalog = g.env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local Pieces = g.env.require("ReplicatedStorage/Shared/World/Dressing/Pieces")
			local B = g.env.require("ReplicatedStorage/Shared/Config/WorldConfig").Hub.bay
			local frame = Workshop.frame(g.plan)
			local shape, fittings = Workshop.items(frame)
			local items = table.clone(shape)
			table.move(fittings, 1, #fittings, #items + 1, items)
			local columns = 0
			for _, item in items do
				local c = frame:PointToObjectSpace(item.cframe.Position)
				local world = Pieces.halfExtents({ cframe = frame:Inverse() * item.cframe, size = item.size })
				if item.collide then
					columns += 1
				end
				if c.Y - world.Y > B.gridHeight - 4 or c.Y + world.Y < 0.2 then
					continue -- under the roof or painted on the floor
				end
				-- the ring, and the lane from the door to it
				local dx = math.max(0, math.abs(c.X) - world.X)
				local dz = math.max(0, math.abs(c.Z) - world.Z)
				expect(dx * dx + dz * dz >= 17 * 17).toBe(true)
				expect(dx >= 28 or c.Z - world.Z > 0).toBe(true)
			end
			expect(columns).toBe(6)
			-- car space (nose -Z) stands turned round on the ring (nose +Z)
			local spot = frame * CFrame.Angles(0, math.pi, 0)
			local poses = 0
			for _, def in VehicleCatalog.all() do
				for _, shot in BayCamera.SHOTS do
					local target = BayCamera.target(def, shot)
					local distance = if shot.near then shot.distance else shot.distance * def.body.length
					local pose =
						BayCamera.pose(target, shot.yaw, shot.pitch, distance, shot.fov, 16 / 9, BayCamera.SHIFT)
					local eye = (spot * pose).Position
					poses += 1
					for _, item in items do
						local inside = item.cframe:PointToObjectSpace(eye)
						expect(
							math.abs(inside.X) > item.size.X / 2 + 0.3
								or math.abs(inside.Y) > item.size.Y / 2 + 0.3
								or math.abs(inside.Z) > item.size.Z / 2 + 0.3
						).toBe(true)
					end
				end
			end
			print(string.format("workshop: %d + %d pieces, %d camera poses clear", #shape, #fittings, poses))
		end)

		t.it("never lets a decor tree trunk grow through a dressing piece", function()
			local g = generated()
			local grid = {}
			for _, p in g.trees do
				local k = math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)
				grid[k] = grid[k] or {}
				table.insert(grid[k], p)
			end
			local Enum = roblox.Enum
			-- a trunk is a vertical segment of radius ~1 from the ground to twice its centre height
			local function inside(item, point)
				local lp = item.cframe:PointToObjectSpace(point)
				local half = item.size / 2
				if item.shape == Enum.PartType.Ball then
					return lp.Magnitude < half.X + 1
				elseif item.shape == Enum.PartType.Cylinder then
					return math.abs(lp.X) < half.X + 1 and Vector3.new(0, lp.Y, lp.Z).Magnitude < half.Y + 1
				end
				return math.abs(lp.X) < half.X + 1 and math.abs(lp.Y) < half.Y + 1 and math.abs(lp.Z) < half.Z + 1
			end
			local through = {}
			for _, item in allItems(g.set) do
				local p = item.cframe.Position
				local r = item.size.Magnitude / 2 + 2
				for gx = math.floor((p.X - r) / 32), math.floor((p.X + r) / 32) do
					for gz = math.floor((p.Z - r) / 32), math.floor((p.Z + r) / 32) do
						for _, trunk in grid[gx * 100000 + gz] or {} do
							for y = 0.5, trunk.Y * 2, 1 do
								if inside(item, Vector3.new(trunk.X, y, trunk.Z)) then
									table.insert(through, string.format("%s at (%.0f, %.0f)", item.look, p.X, p.Z))
									break
								end
							end
						end
					end
				end
			end
			if #through > 0 then
				print(table.concat(through, "\n", 1, math.min(#through, 10)))
			end
			expect(#through).toBe(0)
		end)

		t.it("holds the instance, gui and landmark budgets at every sampled lane point", function()
			local g = generated()
			local Config, Instancer, set = g.Config, g.Instancer, g.set
			local function measure(low)
				local radii = if low then Config.lowRadius else Config.radius
				local far = if low then Config.lowLandmarkFar else Config.landmarkFar
				local near = if low then Config.lowLandmarkNear else Config.landmarkNear
				local worst = { cell = 0, landmark = 0, guis = 0, carriers = 0, sum = 0, points = 0 }
				local size = set.cellSize
				for _, lane in g.plan.lanes do
					for index = 1, #lane.points, 2 do
						local p = lane.points[index]
						local flat = Vector3.new(p.X, 0, p.Z)
						local cellCost, guis, carriers = 0, 0, 0
						local reach = radii.large
						for cx = math.floor((p.X - reach) / size), math.floor((p.X + reach) / size) do
							for cz = math.floor((p.Z - reach) / size), math.floor((p.Z + reach) / size) do
								local cell = set.cells[g.Dressing.key(cx, cz)]
								if cell then
									local distance = (cell.centre - flat).Magnitude
									for _, class in { "small", "medium", "large" } do
										if distance <= radii[class] then
											for _, item in cell[class] do
												cellCost += Instancer.itemCost(item)
												if item.gui then
													guis += 1
												end
												if
													item.light
													and (item.cframe.Position - p).Magnitude <= Config.lightRadius
												then
													carriers += 1
												end
											end
										end
									end
								end
							end
						end
						local landmarkCost = 0
						for _, landmark in set.landmarks do
							local distance = (Vector3.new(landmark.centre.X, 0, landmark.centre.Z) - flat).Magnitude
								- landmark.radius
							for _, item in landmark.items do
								if (item.near and distance <= near) or (not item.near and distance <= far) then
									landmarkCost += Instancer.itemCost(item)
									if item.gui then
										guis += 1
									end
								end
							end
						end
						worst.cell = math.max(worst.cell, cellCost)
						worst.landmark = math.max(worst.landmark, landmarkCost)
						worst.guis = math.max(worst.guis, guis)
						worst.carriers = math.max(worst.carriers, carriers)
						worst.sum += cellCost + landmarkCost
						worst.points += 1
					end
				end
				return worst
			end
			local full = measure(false)
			local low = measure(true)
			print(
				string.format(
					"budget (full): worst %d cell instances (cap %d), %d landmark instances (cap %d), %d guis (cap %d), mean %.0f; %d light carriers in reach (pool %d) over %d lane points",
					full.cell,
					Config.budget.cellInstances,
					full.landmark,
					Config.budget.landmarkInstances,
					full.guis,
					Config.budget.guis,
					full.sum / full.points,
					full.carriers,
					Config.budget.lights,
					full.points
				)
			)
			print(
				string.format(
					"budget (graphicsLow): worst %d cell instances, %d landmark instances, %d guis, mean %.0f",
					low.cell,
					low.landmark,
					low.guis,
					low.sum / low.points
				)
			)
			expect(full.cell).toBeLessOrEqual(Config.budget.cellInstances)
			expect(full.landmark).toBeLessOrEqual(Config.budget.landmarkInstances)
			expect(full.guis).toBeLessOrEqual(Config.budget.guis)
			expect(low.cell).toBeLessOrEqual(full.cell)
			expect(low.landmark).toBeLessOrEqual(full.landmark)
		end)
	end)

	t.describe("DressingController", function()
		local env, Controller, Config

		t.beforeEach(function()
			env = t.newEnv({ side = "client" })
			env.addPlayer("Driver", 901)
			Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/DressingController")
			Config = env.require("ReplicatedStorage/Shared/Config/DressingConfig")
		end)

		local function boot()
			Controller:Init()
			Controller:Start()
			local frames = 0
			while not Controller.getStats().ready and frames < 50 do
				Controller.update(1 / 60)
				frames += 1
			end
			expect(Controller.getStats().ready).toBe(true)
			return Controller.getSet()
		end

		local worstUpdate = 0
		local function timed(dt)
			local started = os.clock()
			Controller.update(dt)
			worstUpdate = math.max(worstUpdate, os.clock() - started)
		end

		local function settle(frames)
			timed(Config.refreshInterval)
			for _ = 1, frames or 400 do
				timed(1 / 60)
			end
			timed(Config.refreshInterval)
			for _ = 1, frames or 400 do
				timed(1 / 60)
			end
		end

		local function liveParts()
			local list = {}
			for _, child in env.workspace:FindFirstChild("LocalDressing"):GetChildren() do
				table.insert(list, child)
			end
			return list
		end

		local function landmarkView(set, id)
			for _, landmark in set.landmarks do
				if landmark.id == id then
					return landmark
				end
			end
			return set.landmarks[1]
		end

		t.it("streams near the camera with a per-frame cap, pools on the move, lights only at night", function()
			local set = boot()
			local camera = env.workspace.CurrentCamera
			local arena = landmarkView(set, "arena")
			-- on the Beltway south of the city, looking at the arena
			camera.CFrame = CFrame.new(Vector3.new(arena.centre.X, 8, 4800))
			Controller.setNightOverride(false)
			Controller.update(Config.refreshInterval)
			expect(Controller.getStats().lastFrame).toBeLessOrEqual(Config.instancesPerFrame + 16)
			settle()
			local day = Controller.getStats()
			expect(day.queued).toBe(0)
			expect(day.instances).toBeGreaterThan(0)
			expect(day.lights).toBe(0)
			expect(day.landmarksFar).toBeGreaterThan(0)
			expect(day.peakFrame).toBeLessOrEqual(Config.instancesPerFrame + 16)
			for _, child in liveParts() do
				if child:IsA("BasePart") then
					expect(child.Anchored).toBe(true)
					expect(child.CanTouch).toBe(false)
					-- only the walls and pillars beside the Beltway stop a car
					if not string.find(child.Name, "Concrete") then
						expect(child.CanCollide).toBe(false)
					end
				else
					expect(child:IsA("Model")).toBe(true)
					for _, part in child:GetDescendants() do
						if part:IsA("BasePart") then
							expect(part.Anchored).toBe(true)
							if part.Name ~= "Body" then
								expect(part.CanCollide).toBe(false)
							end
						end
					end
				end
			end
			Controller.setNightOverride(true)
			settle(60)
			local night = Controller.getStats()
			expect(night.night).toBe(true)
			expect(night.lights).toBeLessOrEqual(Config.budget.lights)
			expect(night.lightsCreated).toBeLessOrEqual(Config.budget.lights)
			print(
				string.format(
					"controller at the arena: %d instances (%d units, %d guis, %d landmark silhouettes, %d detailed), %d lights at night, peak %d instances per frame",
					night.instances,
					night.units,
					night.guis,
					night.landmarksFar,
					night.landmarksNear,
					night.lights,
					night.peakFrame
				)
			)
			-- the total holds all three classes, each with a budget of its own
			-- (the city beside the Beltway is the third)
			local budget = Config.budget
			expect(night.instances).toBeLessOrEqual(
				budget.cellInstances + budget.skylineInstances + budget.landmarkInstances
			)
			expect(night.guis).toBeLessOrEqual(Config.budget.guis)

			print(
				string.format(
					"controller: worst update() after the set is ready %.1f ms (offline, emulated instances)",
					worstUpdate * 1000
				)
			)

			-- drive to the far side of the map: things go back to the pools and are reused
			camera.CFrame = CFrame.new(Vector3.new(-6400, 8, -2000))
			settle()
			local moved = Controller.getStats()
			expect(moved.queued).toBe(0)
			expect(moved.instances + moved.pooled).toBeGreaterThan(0)
			Controller.setNightOverride(false)
			settle(30)
			expect(Controller.getStats().lights).toBe(0)
			expect(env.errors()).toEqual({})
		end)

		t.it("builds landmark detail only within landmarkNear and animates without errors", function()
			local set = boot()
			local wheel = landmarkView(set, "wheel")
			local camera = env.workspace.CurrentCamera
			camera.CFrame = CFrame.new(wheel.centre + Vector3.new(0, 10, -(wheel.radius + 200)))
			settle()
			local near = Controller.getStats()
			expect(near.landmarksNear).toBeGreaterThan(0)
			camera.CFrame = CFrame.new(
				wheel.centre + Vector3.new(0, 10, -(wheel.radius + Config.landmarkNear + Config.hysteresis + 300))
			)
			settle()
			local farAway = Controller.getStats()
			expect(farAway.landmarksNear).toBeLessThan(near.landmarksNear)
			for _ = 1, 120 do
				Controller.update(1 / 30)
			end
			expect(env.errors()).toEqual({})
		end)

		t.it("builds less and lights fewer on graphicsLow", function()
			local ProfileController =
				env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
			local set = boot()
			local arena = landmarkView(set, "arena")
			env.workspace.CurrentCamera.CFrame = CFrame.new(Vector3.new(arena.centre.X, 8, 4800))
			Controller.setNightOverride(true)
			settle()
			local full = Controller.getStats()
			ProfileController.getSetting = function(key)
				return key == "graphicsLow"
			end
			settle()
			local low = Controller.getStats()
			expect(low.instances).toBeLessThan(full.instances)
			expect(low.lights).toBeLessOrEqual(Config.budget.lowLights)
			expect(env.errors()).toEqual({})
		end)
	end)
end
