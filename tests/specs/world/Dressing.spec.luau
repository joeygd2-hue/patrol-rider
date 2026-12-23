-- World dressing (World/Dressing: the start lot's buildings, landmarks, the
-- port and the rows of buildings beside the roads) generated on the client
-- from the plan, and the DressingController that streams it near the camera.
--
-- Proves: determinism; nothing stands in or over a road; nothing but the ship
-- stands in the water; the instance / gui / light budgets of
-- DressingConfig.budget along every road; and the controller's per-frame cap,
-- pooling, night lights and graphicsLow.

return function(t)
	local expect = t.expect
	local roblox = require("@lune/roblox")
	local Vector3, CFrame = roblox.Vector3, roblox.CFrame
	local SHARED = "ReplicatedStorage/Shared/"

	local cache = nil
	local function generated()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "client" })
		local function need(path)
			return env.require(SHARED .. path)
		end
		local Dressing = need("World/Dressing/All")
		local plan = need("World/WorldData").get().plan
		local builder = Dressing.builder(plan)
		local times = {}
		repeat
			local started = os.clock()
			local done = builder:step()
			table.insert(times, os.clock() - started)
		until done
		cache = {
			env = env,
			need = need,
			plan = plan,
			set = builder.set,
			times = times,
			Config = need("Config/DressingConfig"),
			Instancer = need("World/Dressing/Instancer"),
			Pieces = need("World/Dressing/Pieces"),
			Layout = need("World/Map/Layout"),
			Dressing = Dressing,
		}
		return cache
	end

	local CLASSES = { "small", "medium", "large", "skyline" }

	t.describe("Dressing set", function()
		t.it("is deterministic and reports its build time per phase", function()
			local g = generated()
			local again = g.Dressing.build(g.plan)
			expect(again.total).toBe(g.set.total)
			for key, cell in g.set.cells do
				for _, class in CLASSES do
					local other = again.cells[key][class]
					expect(#other).toBe(#cell[class])
					local last = cell[class][#other]
					if last then
						expect((other[#other].cframe.Position - last.cframe.Position).Magnitude).toBeLessThan(1e-6)
					end
				end
			end
			local parts, kits = {}, {}
			for index, seconds in g.times do
				table.insert(parts, string.format("%d:%.3fs", index - 1, seconds))
			end
			for kit, count in g.set.counts do
				table.insert(kits, `{kit} {count}`)
			end
			table.sort(kits)
			print(`dressing: {g.set.total} items ({table.concat(kits, ", ")}); phases {table.concat(parts, " ")}`)
		end)

		t.it("stands on every shore side: each road has buildings beside it", function()
			local g = generated()
			for _, road in g.Layout.list do
				local beside = 0
				for s = 0, road.length, 500 do
					local at = g.Layout.at(road, s, 0)
					for _, cell in g.set.cells do
						if
							#cell.skyline > 0
							and (Vector3.new(cell.centre.X, 0, cell.centre.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude
								< 900
						then
							beside += 1
							break
						end
					end
				end
				local share = beside / (math.floor(road.length / 500) + 1)
				print(string.format("%s: buildings within 900 studs along %.0f %%", road.name, share * 100))
				expect(share).toBeGreaterThan(if road.name == "bridge" then 0.1 else 0.6) -- (over water)
			end
		end)

		t.it("keeps every road clear", function()
			local g = generated()
			local Decks = g.need("World/Map/Decks")
			local Staging = g.need("World/Build/Staging")
			local ground = Staging.at(Staging.find(g.plan), 0, 0).Position.Y
			local checked = 0
			local function check(item, kit)
				-- the footprint of the turned box, a sample every 12 studs at most
				local size, frame = item.size, item.cframe
				if item.mesh or item.car then
					return
				end
				local spread = Vector3.new(
					math.abs(frame.XVector.X) * size.X
						+ math.abs(frame.YVector.X) * size.Y
						+ math.abs(frame.ZVector.X) * size.Z,
					0,
					math.abs(frame.XVector.Z) * size.X
						+ math.abs(frame.YVector.Z) * size.Y
						+ math.abs(frame.ZVector.Z) * size.Z
				)
				-- (bounding box first, the exact shape only when that touches a road)
				if not Decks.near(frame.Position.X, frame.Position.Z, spread.Magnitude / 2) then
					return
				end
				checked += 1
				local nx = math.max(1, math.min(8, math.ceil(size.X / 12)))
				local ny = math.max(1, math.min(8, math.ceil(size.Y / 12)))
				local nz = math.max(1, math.min(8, math.ceil(size.Z / 12)))
				for ix = 0, nx do
					for iy = 0, ny do
						for iz = 0, nz do
							local p = frame
								* Vector3.new(
									(ix / nx - 0.5) * size.X,
									(iy / ny - 0.5) * size.Y,
									(iz / nz - 0.5) * size.Z
								)
							if Decks.near(p.X, p.Z, 0) then
								error(`{kit} piece {item.look} reaches over a road at {p}`)
							end
						end
					end
				end
			end
			for _, cell in g.set.cells do
				for _, class in CLASSES do
					for _, item in cell[class] do
						local p = item.cframe.Position
						if not Staging.inside(g.plan, Vector3.new(p.X, ground, p.Z)) then
							check(item, class)
						end
					end
				end
			end
			for _, landmark in g.set.landmarks do
				for _, item in landmark.items do
					check(item, landmark.id)
				end
			end
			print(`{checked} pieces beside a road looked at closely`)
		end)

		t.it("puts landmarks on land, and only the ship into the water", function()
			local g = generated()
			local Land = g.need("World/Map/Land")
			expect(#g.set.landmarks).toBeGreaterOrEqual(4)
			for _, landmark in g.set.landmarks do
				expect(Land.water(landmark.centre.X, landmark.centre.Z)).toBe(landmark.recipe == "ship")
				-- close enough to a road to be seen from it
				local nearest = math.huge
				for _, road in g.Layout.list do
					for s = 0, road.length, 200 do
						local at = g.Layout.at(road, s, 0)
						nearest = math.min(
							nearest,
							(Vector3.new(at.X, 0, at.Z) - Vector3.new(landmark.centre.X, 0, landmark.centre.Z)).Magnitude
						)
					end
				end
				print(string.format("%s: %.0f studs from the nearest road", landmark.id, nearest))
				expect(nearest).toBeLessThan(g.Config.landmarkFar * 0.6)
			end
		end)

		t.it("stays inside the instance, sign and light budgets everywhere on the road", function()
			local g = generated()
			local Config, set = g.Config, g.set
			local budget = Config.budget
			-- what each (cell, class) costs, with the kit's meshes and without
			local costs = {}
			for _, cell in set.cells do
				for _, class in CLASSES do
					local entry = { centre = cell.centre, class = class, cost = 0, guis = 0, lights = {} }
					for _, kit in { true, false } do
						local cost = 0
						for _, item in g.Pieces.version(cell[class], kit) do
							cost += g.Instancer.itemCost(item)
							if kit and item.gui then
								entry.guis += 1
							end
							if kit and item.light then
								table.insert(entry.lights, item.cframe.Position)
							end
						end
						entry.cost = math.max(entry.cost, cost)
					end
					if entry.cost > 0 then
						table.insert(costs, entry)
					end
				end
			end
			local marks = {}
			for _, landmark in set.landmarks do
				local far, near = 0, 0
				for _, item in landmark.items do
					local cost = g.Instancer.itemCost(item)
					if item.near then
						near += cost
					else
						far += cost
					end
				end
				table.insert(marks, { centre = landmark.centre, radius = landmark.radius, far = far, near = near })
			end
			local function measure(low)
				local radii = if low then Config.lowRadius else Config.radius
				local far = if low then Config.lowLandmarkFar else Config.landmarkFar
				local near = if low then Config.lowLandmarkNear else Config.landmarkNear
				local worst = { cell = 0, skyline = 0, landmark = 0, guis = 0, lights = 0, at = nil }
				for _, road in g.Layout.list do
					for s = 0, road.length, 250 do
						local at = g.Layout.at(road, s, 0)
						local x, z = at.X, at.Z
						local cell, skyline, landmark, guis, lights = 0, 0, 0, 0, 0
						for _, entry in costs do
							local dx, dz = entry.centre.X - x, entry.centre.Z - z
							local radius = radii[entry.class]
							if dx * dx + dz * dz <= radius * radius then
								if entry.class == "skyline" then
									skyline += entry.cost
								else
									cell += entry.cost
								end
								guis += entry.guis
								for _, p in entry.lights do
									if (p - at).Magnitude <= Config.lightRadius then
										lights += 1
									end
								end
							end
						end
						for _, mark in marks do
							local distance = math.sqrt((mark.centre.X - x) ^ 2 + (mark.centre.Z - z) ^ 2) - mark.radius
							landmark += (if distance <= far then mark.far else 0) + (if distance <= near
								then mark.near
								else 0)
						end
						if skyline > worst.skyline then
							worst.at = `{road.name} {s}`
						end
						worst.cell = math.max(worst.cell, cell)
						worst.skyline = math.max(worst.skyline, skyline)
						worst.landmark = math.max(worst.landmark, landmark)
						worst.guis = math.max(worst.guis, guis)
						worst.lights = math.max(worst.lights, lights)
					end
				end
				return worst
			end
			local full, low = measure(false), measure(true)
			for name, worst in { full = full, low = low } do
				print(
					string.format(
						"budget (%s): worst %d near pieces, %d buildings (at %s), %d landmark pieces, %d signs, %d lights in reach",
						name,
						worst.cell,
						worst.skyline,
						tostring(worst.at),
						worst.landmark,
						worst.guis,
						worst.lights
					)
				)
			end
			expect(full.cell).toBeLessOrEqual(budget.cellInstances)
			expect(full.skyline).toBeLessOrEqual(budget.skylineInstances)
			expect(full.landmark).toBeLessOrEqual(budget.landmarkInstances)
			expect(full.guis).toBeLessOrEqual(budget.guis)
			expect(low.skyline).toBeLessOrEqual(budget.lowSkylineInstances)
			expect(low.cell).toBeLessOrEqual(budget.cellInstances / 2)
			-- far fewer near detail for phones
			expect(low.landmark).toBeLessThan(full.landmark)
		end)
	end)

	t.describe("Modelled towers", function()
		t.it("have a plain stand-in of the same size and stay cheap", function()
			local g = generated()
			local env = t.newEnv({ side = "client" })
			local pack = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_skyline")
			local MeshPack = env.require(SHARED .. "Vehicle/Mesh/MeshPack")
			local CityKit = env.require(SHARED .. "World/Dressing/CityKit")
			local Pieces = env.require(SHARED .. "World/Dressing/Pieces")
			local City = env.require(SHARED .. "Config/CityscapeConfig")
			local CFrame, models = env.roblox.CFrame, 0
			for kind, spec in City.kinds do
				if not spec.model then
					continue
				end
				models += 1
				local P = Pieces.new()
				CityKit.lot(P, {
					kind = kind,
					frame = CFrame.new(),
					width = spec.width[1],
					depth = spec.depth[1],
					floors = spec.floors[1],
					seed = 5,
				})
				local plain, kit = Pieces.version(P.items, false), Pieces.version(P.items, true)
				local lens, body = {}, 0
				for _, item in kit do
					if item.mesh then
						expect(pack.byName[item.mesh]).toBeTruthy()
						if string.find(item.mesh, "Lens", 1, true) then
							lens[item.look] = (lens[item.look] or 0) + 1
						else
							body += 1
						end
					end
				end
				expect(body).toBe(1)
				expect(lens).toEqual({ TowerLit = 1, TowerDim = 1, TowerDark = 1 })
				for _, item in plain do
					expect(item.mesh).toBeNil()
				end
				-- the stand-in's block against the model's box
				local low, high = env.roblox.Vector3.one * math.huge, env.roblox.Vector3.one * -math.huge
				for _, v in MeshPack.read(pack, spec.model .. "Mid").vertices do
					low, high = low:Min(v), high:Max(v)
				end
				local block = plain[2].size -- the first item is the yard under it
				expect(plain[1].size.Y).toBeLessThan(2)
				expect(high.X - low.X).toBeNear(block.X, 8)
				expect(high.Z - low.Z).toBeNear(block.Z, 8)
				expect(low.Y).toBeNear(0, 0.5)
				if spec.mast then
					expect(high.Y).toBeNear(spec.mast.Y, 1)
					local lamp = kit[1]
					for _, item in kit do
						lamp = if item.look == "BeaconRed" then item else lamp
					end
					expect(lamp.look).toBe("BeaconRed")
					expect(lamp.cframe.Position.Y).toBeNear(high.Y + 1, 0.5)
				else
					expect(high.Y).toBeNear(block.Y, 10)
				end
			end
			expect(models).toBe(4)

			-- triangles of the towers in range, from everywhere on the road
			local towers = {}
			for _, cell in g.set.cells do
				for _, item in cell.skyline do
					if item.mesh and pack.byName[item.mesh] then
						table.insert(towers, { p = cell.centre, tris = pack.byName[item.mesh].tris })
					end
				end
			end
			local worst = 0
			for _, road in g.Layout.list do
				for s = 0, road.length, 500 do
					local at, sum = g.Layout.at(road, s, 0), 0
					for _, tower in towers do
						local dx, dz = tower.p.X - at.X, tower.p.Z - at.Z
						if dx * dx + dz * dz < g.Config.radius.skyline ^ 2 then
							sum += tower.tris
						end
					end
					worst = math.max(worst, sum)
				end
			end
			print(string.format("[measure] modelled towers: %d pieces, worst %d triangles in range", #towers, worst))
			expect(#towers).toBeGreaterThan(100)
			expect(worst).toBeLessThan(30000)
		end)
	end)

	t.describe("DressingController", function()
		local function boot(low)
			local env = t.newEnv({ side = "client" })
			local Config = env.require(SHARED .. "Config/DressingConfig")
			local Layout = env.require(SHARED .. "World/Map/Layout")
			local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
			if low then
				env.require(CLIENT .. "ProfileController").getSetting = function(key)
					return key == "graphicsLow"
				end
			end
			local Controller = env.require(CLIENT .. "DressingController")
			Controller:Init()
			Controller:Start()
			local frames = 0
			while not Controller.getStats().ready and frames < 50 do
				Controller.update(1 / 60)
				frames += 1
			end
			expect(Controller.getStats().ready).toBe(true)
			local rig = { env = env, Config = Config, Controller = Controller }
			function rig.look(road, s)
				env.workspace.CurrentCamera.CFrame =
					CFrame.new(Layout.at(Layout.roads[road], s, 0) + Vector3.new(0, 6, 0))
			end
			function rig.settle(count)
				for _ = 1, 2 do
					Controller.update(Config.refreshInterval)
					for _ = 1, count or 400 do
						Controller.update(1 / 60)
					end
				end
			end
			return rig
		end

		t.it("builds in slices from pools, never touchable, and lights up at night", function()
			local rig = boot()
			local Controller, Config = rig.Controller, rig.Config
			rig.look("inner", 12000)
			Controller.setNightOverride(false)
			Controller.update(Config.refreshInterval)
			expect(Controller.getStats().lastFrame).toBeLessOrEqual(Config.instancesPerFrame + 16)
			rig.settle()
			local day = Controller.getStats()
			expect(day.queued).toBe(0)
			expect(day.instances).toBeGreaterThan(0)
			expect(day.lights).toBe(0)
			expect(day.peakFrame).toBeLessOrEqual(Config.instancesPerFrame + 16)
			for _, part in rig.env.workspace:FindFirstChild("LocalDressing"):GetDescendants() do
				if part:IsA("BasePart") then
					expect(part.Anchored).toBe(true)
					expect(part.CanTouch).toBe(false)
				end
			end
			Controller.setNightOverride(true)
			rig.settle(60)
			local night = Controller.getStats()
			expect(night.night).toBe(true)
			expect(night.lights).toBeLessOrEqual(Config.budget.lights)
			expect(night.lightsCreated).toBeLessOrEqual(Config.budget.lights)
			-- the far side of the map: things go back to the pools and are reused
			rig.look("outer", 20000)
			rig.settle()
			local moved = Controller.getStats()
			expect(moved.queued).toBe(0)
			expect(moved.instances + moved.pooled).toBeGreaterThan(0)
			Controller.setNightOverride(false)
			rig.settle(30)
			expect(Controller.getStats().lights).toBe(0)
			expect(rig.env.errors()).toEqual({})
		end)

		t.it("builds landmark detail only close by and animates without errors", function()
			local rig = boot()
			local Controller, Config = rig.Controller, rig.Config
			local mark = Controller.getSet().landmarks[1]
			local function from(distance)
				rig.env.workspace.CurrentCamera.CFrame =
					CFrame.new(mark.centre + Vector3.new(0, 40, -(mark.radius + distance)))
				rig.settle()
				return Controller.getStats()
			end
			local near = from(200)
			expect(near.landmarksNear).toBeGreaterThan(0)
			expect(from(Config.landmarkNear + Config.hysteresis + 300).landmarksNear).toBeLessThan(near.landmarksNear)
			for _ = 1, 120 do
				Controller.update(1 / 30)
			end
			expect(rig.env.errors()).toEqual({})
		end)

		t.it("builds less and lights fewer on graphicsLow", function()
			local seen = {}
			for _, low in { false, true } do
				local rig = boot(low)
				rig.look("inner", 12000)
				rig.Controller.setNightOverride(true)
				rig.settle()
				seen[low] = rig.Controller.getStats()
				expect(rig.env.errors()).toEqual({})
				if low then
					expect(seen[low].lights).toBeLessOrEqual(rig.Config.budget.lowLights)
				end
			end
			expect(seen[true].instances).toBeLessThan(seen[false].instances)
		end)
	end)
end
