-- WorldBuilder: geometry built from the real plan.

return function(t)
	local expect = t.expect
	local Vector3 = require("@lune/roblox").Vector3

	local cache = nil
	local function built()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local world = WorldData.get()
		local folder = env.roblox.Instance.new("Folder")
		folder.Name = "World"
		folder.Parent = env.workspace
		local started = os.clock()
		local builder = WorldBuilder.new(world.plan, folder, env.workspace.Terrain)
		builder:buildAll()
		local elapsed = os.clock() - started
		cache = {
			env = env,
			plan = world.plan,
			graph = world.graph,
			folder = folder,
			builder = builder,
			elapsed = elapsed,
			GameConfig = GameConfig,
			WorldConfig = WorldConfig,
			WorldBuilder = WorldBuilder,
		}
		return cache
	end

	local function partsIn(root)
		local list = {}
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(list, descendant)
			end
		end
		return list
	end

	t.describe("budget and structure", function()
		t.it("stays within the part budget and reports parts per category", function()
			local w = built()
			local parts = partsIn(w.folder)
			local counts = w.builder.kit.counts
			local names = {}
			for name in counts do
				table.insert(names, name)
			end
			table.sort(names)
			local lines = {}
			for _, name in names do
				table.insert(lines, string.format("%s=%d", name, counts[name]))
			end
			print(string.format("WorldBuilder: %d parts in %.3f s: %s", #parts, w.elapsed, table.concat(lines, " ")))
			expect(#parts).toBe(w.builder.kit.total)
			-- the visual-upgrade brief caps the replicated world at 30,000 parts
			expect(w.WorldConfig.Build.partBudget).toBeLessOrEqual(30000)
			expect(#parts).toBeLessOrEqual(w.WorldConfig.Build.partBudget)
			expect(#parts).toBeGreaterThan(5000)
		end)

		t.it("anchors every part, disables touch and respects the maximum part size", function()
			local w = built()
			for _, part in partsIn(w.folder) do
				expect(part.Anchored).toBe(true)
				expect(part.CanTouch).toBe(false)
				local size = part.Size
				expect(math.max(size.X, size.Y, size.Z)).toBeLessOrEqual(w.WorldConfig.Build.maxPartLength)
				if not part.CanCollide and not part:IsA("SpawnLocation") then
					-- decoration never blocks raycasts
					expect(part.CanQuery).toBe(false)
				end
			end
		end)

		t.it("groups geometry into chunk models per category", function()
			local w = built()
			for _, category in w.folder:GetChildren() do
				if category.Name == "Skyline" then
					continue -- the persistent skyline model (own test)
				end
				expect(category.ClassName).toBe("Folder")
				for _, chunk in category:GetChildren() do
					expect(chunk.ClassName).toBe("Model")
					expect(string.match(chunk.Name, "^%-?%d+_%-?%d+$")).toBeTruthy()
				end
			end
			for _, name in
				{
					"Roads",
					"Markings",
					"Barriers",
					"Guardrails",
					"Bridges",
					"Tunnels",
					"Buildings",
					"StreetLights",
					"TrafficLights",
					"Signs",
					"Sites",
					"Ground",
				}
			do
				expect(w.folder:FindFirstChild(name)).toBeTruthy()
			end
		end)

		t.it("builds the same thing in steps as in one go", function()
			local w = built()
			local env = t.newEnv({ side = "server" })
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
			local folder = env.roblox.Instance.new("Folder")
			folder.Parent = env.workspace
			local builder = WorldBuilder.new(WorldData.get().plan, folder, nil)
			local steps = 0
			local lastProgress = 0
			while not builder:step(400) do
				steps += 1
				expect(builder:progress()).toBeGreaterOrEqual(lastProgress)
				lastProgress = builder:progress()
				expect(steps).toBeLessThan(500)
			end
			expect(builder:progress()).toBe(1)
			expect(builder.kit.total).toBe(w.builder.kit.total)
			expect(steps).toBeGreaterThan(10)
			expect(#builder.failures).toBe(0)
		end)

		t.it("skips a job that throws and still finishes (engine refused a Terrain write, 2026-12-22)", function()
			local env = t.newEnv({ side = "server" })
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
			local folder = env.roblox.Instance.new("Folder")
			folder.Parent = env.workspace
			local builder = WorldBuilder.new(WorldData.get().plan, folder, nil)
			-- the second job throws the way the engine did
			table.insert(builder._jobs, 2, function()
				error("The current thread cannot write 'Decoration' (lacking capability PluginOrOpenCloud)")
			end)
			local steps = 0
			while not builder:step(400) do
				steps += 1
				expect(steps).toBeLessThan(500)
			end
			expect(builder:progress()).toBe(1)
			expect(#builder.failures).toBe(1)
			expect(builder.failures[1].index).toBe(2)
			expect(builder.failures[1].message).toContain("Decoration")
			expect(builder.kit.total).toBeGreaterThan(20000)
		end)
	end)

	t.describe("roads", function()
		t.it("puts the road surface exactly at lane-point height", function()
			local w = built()
			-- index the drivable surfaces (roads, pads, aprons) by 128-stud cell
			local cells = {}
			local surfaces = {}
			for _, name in { "Roads", "Sites" } do
				for _, part in partsIn(w.folder:FindFirstChild(name)) do
					if part.CanCollide and part.Name ~= "Headquarters" then
						table.insert(surfaces, part)
						local p = part.CFrame.Position
						local reach = math.max(part.Size.X, part.Size.Z) / 2 + 2
						for cx = math.floor((p.X - reach) / 128), math.floor((p.X + reach) / 128) do
							for cz = math.floor((p.Z - reach) / 128), math.floor((p.Z + reach) / 128) do
								local key = cx * 100000 + cz
								cells[key] = cells[key] or {}
								table.insert(cells[key], part)
							end
						end
					end
				end
			end
			local function surfaceHeight(point)
				local best = nil
				local bucket = cells[math.floor(point.X / 128) * 100000 + math.floor(point.Z / 128)] or {}
				for _, part in bucket do
					local cframe = part.CFrame
					local localPoint = cframe:PointToObjectSpace(point)
					local half = part.Size / 2
					if math.abs(localPoint.X) <= half.X + 0.01 and math.abs(localPoint.Z) <= half.Z + 0.01 then
						local top = cframe * Vector3.new(0, half.Y, 0)
						local up = cframe.UpVector
						local y = top.Y - (up.X * (point.X - top.X) + up.Z * (point.Z - top.Z)) / up.Y
						if
							math.abs(y - point.Y) < 6
							and (best == nil or math.abs(y - point.Y) < math.abs(best - point.Y))
						then
							best = y
						end
					end
				end
				return best
			end
			local checked, worst, missing = 0, 0, 0
			local example = nil
			for _, lane in w.plan.lanes do
				local points = lane.points
				for index = 1, #points do
					local samples = { points[index] }
					if index > 1 then
						table.insert(samples, (points[index] + points[index - 1]) / 2)
					end
					for _, point in samples do
						local y = surfaceHeight(point)
						checked += 1
						if y == nil then
							missing += 1
							example = example
								or string.format(
									"no surface under lane %d (%s) at %s",
									lane.id,
									lane.roadName,
									tostring(point)
								)
						else
							local error_ = math.abs(y - point.Y)
							if error_ > worst then
								worst = error_
							end
							if error_ > 0.06 then
								example = example
									or string.format(
										"lane %d (%s): surface %.3f vs lane %.3f",
										lane.id,
										lane.roadName,
										y,
										point.Y
									)
							end
						end
					end
				end
			end
			print(
				string.format(
					"surface check: %d lane points, worst height error %.4f studs, %d without surface",
					checked,
					worst,
					missing
				)
			)
			expect(example).toBeNil()
			expect(missing).toBe(0)
			expect(worst).toBeLessOrEqual(0.06)
		end)

		t.it("leaves every lane clear of collidable obstacles", function()
			local w = built()
			local surfaceNames = { Apron = true, Skidpad = true, Intersection = true, HeadquartersSpawn = true }
			local cells = {}
			for _, category in w.folder:GetChildren() do
				if category.Name == "Roads" or category.Name == "Ground" then
					continue
				end
				for _, part in partsIn(category) do
					if part.CanCollide and not surfaceNames[part.Name] then
						local p = part.CFrame.Position
						local reach = part.Size.Magnitude / 2
						for cx = math.floor((p.X - reach) / 64), math.floor((p.X + reach) / 64) do
							for cz = math.floor((p.Z - reach) / 64), math.floor((p.Z + reach) / 64) do
								local key = cx * 100000 + cz
								cells[key] = cells[key] or {}
								table.insert(cells[key], part)
							end
						end
					end
				end
			end
			local blocked, example = 0, nil
			for _, lane in w.plan.lanes do
				local points = lane.points
				for index = 2, #points do
					local a, b = points[index - 1], points[index]
					local steps = math.max(1, math.ceil((b - a).Magnitude / 6))
					for step = 0, steps do
						for _, lift in { 0.4, 4 } do
							local point = a + (b - a) * (step / steps) + Vector3.new(0, lift, 0)
							local bucket = cells[math.floor(point.X / 64) * 100000 + math.floor(point.Z / 64)]
							if bucket then
								for _, part in bucket do
									local localPoint = part.CFrame:PointToObjectSpace(point)
									local half = part.Size / 2
									if
										math.abs(localPoint.X) < half.X
										and math.abs(localPoint.Y) < half.Y
										and math.abs(localPoint.Z) < half.Z
									then
										blocked += 1
										example = example
											or string.format(
												"lane %d (%s) blocked by %s/%s at %s",
												lane.id,
												lane.roadName,
												part.Parent.Parent.Name,
												part.Name,
												tostring(point)
											)
									end
								end
							end
						end
					end
				end
			end
			expect(example).toBeNil()
			expect(blocked).toBe(0)
		end)

		t.it("dashes the Beltway lane separators 11 on / 33 off, edge lines solid", function()
			local w = built()
			local MARK = w.WorldConfig.Markings
			local dashes, dashLength, longest = 0, 0, 0
			for _, part in partsIn(w.folder.Markings) do
				if part.Name == "LaneDash" then
					dashes += 1
					dashLength += part.Size.Z
					longest = math.max(longest, part.Size.Z)
					expect(part.CanCollide).toBe(false)
					expect(part.CanQuery).toBe(false)
					expect(part.CastShadow).toBe(false)
				end
			end
			-- 3 separators x 2 carriageways x ~42,000 studs / 44
			local beltway = 0
			for _, road in w.plan.roads do
				if road.class == "Highway" then
					for index = 2, #road.points do
						beltway += (road.points[index] - road.points[index - 1]).Magnitude * (road.lanesPerDirection - 1)
					end
				end
			end
			print(
				string.format(
					"lane dashes: %d, mean %.2f studs, longest %.2f, dash share %.3f",
					dashes,
					dashLength / dashes,
					longest,
					dashLength / beltway
				)
			)
			expect(longest).toBeLessOrEqual(MARK.dash + 0.01)
			expect(dashLength / dashes).toBeGreaterThan(MARK.dash * 0.9)
			expect(dashLength / beltway).toBeNear(MARK.dash / (MARK.dash + MARK.gap), 0.01)
			-- cat's eyes are client decor (Decor spec): none on the server
			expect(w.builder.kit.counts.CatsEyes).toBeNil()
		end)

		t.it("profiles the median barrier and splits the guardrail into rail and lip", function()
			local w = built()
			local F = w.WorldConfig.Furniture
			local names = {}
			for _, part in partsIn(w.folder.Barriers) do
				names[part.Name] = (names[part.Name] or 0) + 1
				expect(part.CanCollide).toBe(true)
				if part.Name == "BarrierStem" then
					expect(part.Size.X).toBeNear(F.barrierStemHalf, 1e-3)
				elseif part.Name == "BarrierBase" then
					expect(part.Size.X).toBeNear(F.barrierBaseHalf, 1e-3)
				end
			end
			expect(names.BarrierStem).toBeGreaterThan(100)
			expect(names.BarrierBase).toBe(names.BarrierStem)
			local rails, lips = 0, 0
			for _, part in partsIn(w.folder.Guardrails) do
				if part.Name == "GuardRail" then
					rails += 1
					expect(part.CanCollide).toBe(true)
					expect(part.Size.Y).toBeNear(F.railHeight, 1e-3)
				elseif part.Name == "RailLip" then
					lips += 1
					expect(part.CanCollide).toBe(false)
				end
			end
			expect(rails).toBeGreaterThan(50)
			expect(lips).toBe(rails)
			-- noise walls only next to the city, behind the rail, collidable
			for _, part in partsIn(w.folder.Guardrails) do
				if part.Name == "NoiseWall" then
					expect(part.CanCollide).toBe(true)
					expect(part.Size.Y).toBeNear(w.WorldConfig.Vegetation.noiseWallHeight + 1, 1e-3)
				end
			end
		end)

		t.it("puts 36-stud double-arm lamp poles on the median, never under an overpass", function()
			local w = built()
			local F = w.WorldConfig.Furniture
			local overpassPoints = {}
			for _, road in w.plan.roads do
				if road.class ~= "Highway" and road.elevated then
					for _, p in road.points do
						table.insert(overpassPoints, p)
					end
				end
			end
			local poles = 0
			local CFrame = w.env.roblox.CFrame
			for _, part in partsIn(w.folder.StreetLights) do
				if part.Name == "LightPole" and math.abs(part.Size.Y - F.medianPoleHeight) < 1e-3 then
					poles += 1
					local foot = (part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)).Position
					-- on the loop centre line: between the two carriageways' lane 1
					local hit = w.graph:nearest(foot, 60)
					expect(hit).toBeTruthy()
					expect(w.plan.lanes[hit.laneId].class).toBe("Highway")
					expect(hit.distance).toBeNear(w.WorldConfig.Highway.medianHalf + w.WorldConfig.LaneWidth / 2, 1.5)
					for _, p in overpassPoints do
						local flat = Vector3.new(p.X - foot.X, 0, p.Z - foot.Z)
						expect(flat.Magnitude).toBeGreaterThan(30)
					end
				end
			end
			print(string.format("median poles: %d", poles))
			expect(poles).toBeGreaterThan(150)
		end)

		t.it("builds bordered 25 x 13 gantry panels with exit tabs, floods and 18.6-stud clearance", function()
			local w = built()
			local F = w.WorldConfig.Furniture
			local names = {}
			local CFrame = w.env.roblox.CFrame
			for _, part in partsIn(w.folder.Signs) do
				names[part.Name] = (names[part.Name] or 0) + 1
				if part.Name == "SignBorder" then
					expect(part.Size).toEqual(F.gantryPanel)
					local bottom = (part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)).Position
					local hit = w.graph:nearest(bottom - Vector3.new(0, 19, 0), 80) -- query near road height
					expect(hit).toBeTruthy()
					local laneY = w.graph:sample(hit.laneId, hit.s).Y
					expect(bottom.Y - laneY).toBeGreaterOrEqual(18.6)
				elseif part.Name == "SignFlood" then
					local spot = part:FindFirstChildOfClass("SpotLight")
					expect(spot.Enabled).toBe(false)
					expect(spot.Shadows).toBe(false)
					expect(part:HasTag(w.WorldConfig.Tags.SignFlood)).toBe(true)
				elseif part.Name == "Chevron" then
					expect(part.CanCollide).toBe(false)
					expect(part:FindFirstChildOfClass("SurfaceGui")).toBeTruthy()
				end
			end
			print(
				string.format(
					"gantries: %d panels, %d exit tabs, %d floods, %d chevrons",
					names.SignBorder or 0,
					names.ExitTab or 0,
					names.SignFlood or 0,
					names.Chevron or 0
				)
			)
			expect(names.SignBorder).toBeGreaterOrEqual(12)
			expect(names.SignFlood).toBe(names.SignBorder * 2)
			expect(names.ExitTab).toBeGreaterOrEqual(10)
			expect(names.Chevron).toBeGreaterThan(40)
			-- every sign font is HighwayGothic, self-lit and bright enough to read at night
			for _, descendant in w.folder:GetDescendants() do
				if descendant:IsA("SurfaceGui") then
					expect(descendant.LightInfluence).toBe(0)
					expect(descendant.Brightness).toBeNear(2.5, 1e-6)
					expect(string.find(descendant.Label.FontFace.Family, "HighwayGothic", 1, true)).toBeTruthy()
				end
			end
		end)

		t.it("lines tunnels with tiles, a chamfer, a dark TunnelRoof and dense sodium lamp lines", function()
			local w = built()
			local T = w.WorldConfig.Tunnel
			local names = {}
			for _, part in partsIn(w.folder.Tunnels) do
				names[part.Name] = (names[part.Name] or 0) + 1
			end
			expect(names.TunnelRoof).toBeGreaterThan(10)
			expect(names.TunnelChamfer).toBe(names.TunnelRoof)
			expect(names.TunnelTiles).toBe(names.TunnelRoof)
			local lamps, lit = 0, 0
			for _, part in partsIn(w.folder.TunnelLights) do
				lamps += 1
				expect(part.Color).toEqual(T.lampColor)
				local light = part:FindFirstChildOfClass("PointLight")
				if light then
					lit += 1
					expect(light.Enabled).toBe(false) -- client culls them
					expect(light.Range).toBe(T.lightRange)
					expect(part:HasTag(w.WorldConfig.Tags.TunnelLight)).toBe(true)
				end
			end
			-- two lines every 12 studs over 2 x 1,000 studs per carriageway, denser in the ramps
			local tunnelLength = 0
			for _, road in w.plan.roads do
				if road.tunnel then
					for index = 2, #road.points do
						tunnelLength += (road.points[index] - road.points[index - 1]).Magnitude
					end
				end
			end
			print(
				string.format("tunnels: %.0f studs of carriageway, %d lamps, %d PointLights", tunnelLength, lamps, lit)
			)
			expect(lamps).toBeGreaterThan(tunnelLength * 2 / T.lampSpacing)
			expect(lamps).toBeLessThan(tunnelLength * 2 / T.lampSpacing * 1.3)
			expect(lit).toBeBetween(lamps / 2 / T.lightEvery, lamps / 2 / T.rampLightEvery)
		end)

		t.it("details bridges: fascia, hammerhead caps and a landmark arch per river crossing", function()
			local w = built()
			local names = {}
			for _, part in partsIn(w.folder.Bridges) do
				names[part.Name] = (names[part.Name] or 0) + 1
			end
			print(
				string.format(
					"bridges: fascia %d, caps %d, arch ribs %d, hangers %d, uplights %d",
					names.Fascia or 0,
					names.PierCap or 0,
					names.ArchRib or 0,
					names.ArchHanger or 0,
					names.ArchUplight or 0
				)
			)
			expect(names.Fascia).toBeGreaterThan(4)
			expect(names.PierCap).toBeGreaterThan(4)
			expect(names.ArchRib).toBe(2 * w.WorldConfig.Bridge.archSegments)
			expect(names.ArchHanger).toBeGreaterThan(10)
			expect(names.ArchUplight).toBe(4)
		end)

		t.it("builds a persistent skyline inside the real towers, with hills clear of every road", function()
			local w = built()
			local S = w.WorldConfig.Skyline
			local Enum = w.env.roblox.Enum
			local CFrame = w.env.roblox.CFrame
			local skyline = w.folder:FindFirstChild("Skyline")
			expect(skyline).toBeTruthy()
			expect(skyline.ClassName).toBe("Model")
			expect(skyline.ModelStreamingMode).toBe(Enum.ModelStreamingMode.Persistent)
			local parts = partsIn(skyline)
			expect(#parts).toBe(w.builder.kit.counts.Skyline)
			expect(#parts).toBeLessOrEqual(S.maxParts)
			-- detailed tower shafts, to check every skyline massing sits inside one
			local shafts = {}
			for _, part in partsIn(w.folder.Buildings) do
				if part.Name == "Tower" then
					table.insert(shafts, part)
				end
			end
			local towers, beacons, hills = 0, 0, 0
			for _, part in parts do
				expect(part.CanCollide).toBe(false)
				expect(part.CanQuery).toBe(false)
				if part.Name == "SkylineTower" then
					towers += 1
					local inside = false
					for _, shaft in shafts do
						local offset = shaft.CFrame:PointToObjectSpace(part.CFrame.Position)
						local room = (shaft.Size - part.Size) / 2
						if
							math.abs(offset.X) <= room.X + 1e-3
							and math.abs(offset.Y) <= room.Y + 1e-3
							and math.abs(offset.Z) <= room.Z + 1e-3
						then
							inside = true
							break
						end
					end
					expect(inside).toBe(true)
				elseif part.Name == "SkylineBeacon" then
					beacons += 1
					expect(part:HasTag(w.WorldConfig.Tags.Beacon)).toBe(true)
				elseif part.Name == "SkylineHill" then
					hills += 1
					local centre = part.CFrame.Position
					local radius = part.Size.X / 2
					for _, lane in w.plan.lanes do
						for _, point in lane.points do
							expect((point - centre).Magnitude).toBeGreaterThan(radius + 10)
						end
					end
				end
			end
			print(
				string.format(
					"skyline: %d parts (%d tower pieces, %d beacons, %d hills)",
					#parts,
					towers,
					beacons,
					hills
				)
			)
			expect(towers).toBeGreaterOrEqual(S.towers)
			expect(beacons).toBeGreaterThan(0)
			expect(hills).toBe(S.hills)
			expect(CFrame).toBeTruthy()
		end)

		t.it("tags every road surface and marking for the wet-road restyle", function()
			local w = built()
			local tags = w.WorldConfig.Tags
			local surfaces, markings = 0, 0
			for _, part in partsIn(w.folder.Roads) do
				expect(part:HasTag(tags.RoadSurface)).toBe(true)
				surfaces += 1
			end
			for _, part in partsIn(w.folder.Markings) do
				local tagged = part:HasTag(tags.RoadMarking) or part:HasTag(tags.RoadSurface)
				expect(tagged).toBe(true)
				markings += 1
			end
			expect(surfaces).toBeGreaterThan(1000)
			expect(markings).toBeGreaterThan(5000)
			local CollectionService = w.env.game:GetService("CollectionService")
			for _, head in CollectionService:GetTagged(w.GameConfig.Tags.StreetLight) do
				local roadY = head:GetAttribute("RoadY")
				expect(roadY).toBeType("number")
				local height = head.CFrame.Position.Y - roadY
				expect(height).toBeBetween(10, 40)
			end
		end)

		t.it("builds guardrails, median barriers, bridge piers, tunnel tubes and water", function()
			local w = built()
			local counts = w.builder.kit.counts
			expect(counts.Barriers).toBeGreaterThan(100)
			expect(counts.Guardrails).toBeGreaterThan(50)
			expect(counts.Tunnels).toBeGreaterThan(20)
			expect(counts.TunnelLights).toBeGreaterThan(20)
			local piers = 0
			for _, part in partsIn(w.folder.Bridges) do
				if part.Name == "Pier" or part.Name == "BridgePier" then
					piers += 1
				end
			end
			expect(piers).toBeGreaterThan(20)
			local riverBeds = 0
			for _, part in partsIn(w.folder.Ground) do
				if part.Name == "RiverBed" then
					riverBeds += 1
				end
			end
			expect(riverBeds).toBeGreaterThan(0)
		end)

		t.it("keeps overpass and river-bridge piers off the Beltway lanes", function()
			local w = built()
			for _, part in partsIn(w.folder.Bridges) do
				if part.Name == "Pier" then
					local p = part.CFrame.Position
					local hit = w.graph:nearest(Vector3.new(p.X, 1, p.Z), 20)
					if hit then
						expect(w.plan.lanes[hit.laneId].class == "Highway").toBe(false)
					end
				end
			end
		end)
	end)

	t.describe("props and sites", function()
		t.it("places a traffic light with lamps for every signalised approach", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local lights = CollectionService:GetTagged(w.GameConfig.Tags.TrafficLight)
			local approaches = 0
			for _, lane in w.plan.lanes do
				if lane.control == "signal" and lane.right == nil then
					approaches += 1
				end
			end
			expect(#lights).toBe(approaches)
			expect(#lights).toBeGreaterOrEqual(36)
			for _, light in lights do
				local signalId = light:GetAttribute("SignalId")
				local group = light:GetAttribute("SignalGroup")
				expect(w.plan.signals[signalId]).toBeTruthy()
				expect(group >= 1 and group <= w.plan.signals[signalId].groups).toBe(true)
				for _, lamp in { "Red", "Yellow", "Green" } do
					expect(light:FindFirstChild(lamp)).toBeTruthy()
				end
			end
		end)

		t.it("tags street lights and builds them switched off", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local lights = CollectionService:GetTagged(w.GameConfig.Tags.StreetLight)
			expect(#lights).toBeGreaterThan(300)
			for _, head in lights do
				local spot = head:FindFirstChildOfClass("SpotLight")
				expect(spot).toBeTruthy()
				expect(spot.Enabled).toBe(false)
			end
			local windows = CollectionService:GetTagged(w.WorldConfig.Tags.Window)
			expect(#windows).toBeGreaterThan(200)
		end)

		t.it("builds sodium / LED lamps with a dark housing and a culled, unshadowed SpotLight", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local LIGHTS = w.WorldConfig.Lights
			local kinds = {}
			for _, head in CollectionService:GetTagged(w.GameConfig.Tags.StreetLight) do
				local kind = head:GetAttribute("Lamp")
				expect(LIGHTS.kinds[kind]).toBeTruthy()
				kinds[kind] = (kinds[kind] or 0) + 1
				local spot = head:FindFirstChildOfClass("SpotLight")
				local look = LIGHTS.kinds[kind]
				expect(spot.Angle).toBe(look.angle)
				expect(spot.Range).toBe(look.range)
				expect(spot.Brightness).toBeNear(look.brightness, 1e-6)
				expect(spot.Shadows).toBe(false)
				expect(spot.Face).toBe(w.env.roblox.Enum.NormalId.Bottom)
				expect(head.Color).toEqual(w.WorldConfig.Colors.LampOff)
				expect(head.CastShadow).toBe(false)
				expect(head.CanCollide).toBe(false)
			end
			expect(kinds.sodium).toBeGreaterThan(100)
			expect(kinds.led).toBeGreaterThan(10)
			local housings = 0
			for _, part in partsIn(w.folder.StreetLights) do
				if part.Name == "LampHousing" then
					housings += 1
				end
			end
			expect(housings).toBe(kinds.sodium + kinds.led)
		end)

		t.it("gives towers floor rhythm, fins, crowns, window cells and beacons; shops neon tubes", function()
			local w = built()
			local B = w.WorldConfig.Buildings
			local towers, tall, shops = 0, 0, 0
			for _, block in w.plan.blocks do
				if block.kind == "Tower" then
					towers += 1
					if math.max(block.size.Y, 60) > B.beaconHeight then
						tall += 1
					end
				elseif block.kind == "Commercial" then
					shops += 1
				end
			end
			local names = {}
			for _, part in partsIn(w.folder.Buildings) do
				names[part.Name] = (names[part.Name] or 0) + 1
			end
			print(
				string.format(
					"buildings: %d towers (%d tall), %d shops; spandrels %d, fins %d, window cells %d, beacons %d, sign tubes %d",
					towers,
					tall,
					shops,
					names.Spandrel or 0,
					names.Fin or 0,
					names.WindowCell or 0,
					names.Beacon or 0,
					names.SignTube or 0
				)
			)
			expect(names.Fin).toBe(towers * 4)
			expect(names.Podium).toBe(towers)
			expect(names.Parapet).toBe(towers)
			expect(names.Beacon).toBe(tall)
			expect(names.Mast).toBe(tall)
			expect(names.Spandrel).toBeGreaterThan(towers * 3)
			expect(names.WindowCell).toBeBetween(towers * B.cells[1] * 0.9, towers * B.cells[2])
			expect(names.SignBand).toBeNil() -- no full neon boxes any more
			expect(names.SignBoard).toBe(shops)
			expect(names.SignTube).toBeBetween(shops * B.signTubes[1], shops * B.signTubes[2])
			local CollectionService = w.env.game:GetService("CollectionService")
			local tagged = 0
			for _, part in partsIn(w.folder.Buildings) do
				if part:HasTag(w.WorldConfig.Tags.Beacon) then
					tagged += 1
				end
			end
			expect(tagged).toBe(tall) -- (the skyline adds its own, tested separately)
			expect(#CollectionService:GetTagged(w.WorldConfig.Tags.Beacon)).toBeGreaterOrEqual(tall)
			for _, part in partsIn(w.folder.Buildings) do
				if
					part.Name == "WindowCell"
					or part.Name == "Spandrel"
					or part.Name == "Fin"
					or part.Name == "SignTube"
				then
					expect(part.CanCollide).toBe(false)
					expect(part.CastShadow).toBe(false)
				end
				if part.Name == "WindowCell" then
					expect(part:HasTag(w.WorldConfig.Tags.Window)).toBe(true)
					expect(math.min(part.Size.X, part.Size.Z)).toBeNear(0.3, 1e-3)
				end
			end
		end)

		t.it("builds the headquarters with garage terminals and a character spawn", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local terminals = CollectionService:GetTagged(w.GameConfig.Tags.GarageTerminal)
			expect(#terminals).toBe(2)
			for _, terminal in terminals do
				local prompt = terminal:FindFirstChildOfClass("ProximityPrompt")
				expect(prompt).toBeTruthy()
				expect(prompt.RequiresLineOfSight).toBe(false)
				expect(prompt.ActionText ~= "").toBe(true)
			end
			local spawns = 0
			for _, descendant in w.folder:GetDescendants() do
				if descendant:IsA("SpawnLocation") then
					spawns += 1
					expect(descendant.Neutral).toBe(true)
				end
			end
			expect(spawns).toBe(1)
		end)

		t.it("configures every sign SurfaceGui explicitly", function()
			local w = built()
			local guis = 0
			for _, descendant in w.folder:GetDescendants() do
				if descendant:IsA("SurfaceGui") then
					guis += 1
					expect(descendant.SizingMode).toBe(w.env.roblox.Enum.SurfaceGuiSizingMode.PixelsPerStud)
					local label = descendant:FindFirstChildOfClass("TextLabel")
					expect(label.TextScaled).toBe(true)
					expect(label.Text ~= "").toBe(true)
				end
			end
			expect(guis).toBeGreaterThan(20)
		end)
	end)
end
