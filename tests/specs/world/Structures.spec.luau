-- World structures, round 2: the headquarters hub and its spawns, facade
-- window grids (pure overlay + FacadeController), tunnel earth and portals,
-- and the map edge (Horizon).

return function(t)
	local expect = t.expect

	local cache = nil
	local function headquarters(w)
		for _, spawn in w.plan.spawns do
			if spawn.id == "hq" then
				return spawn
			end
		end
		return nil
	end

	local function built()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local world = WorldData.get()
		local folder = env.roblox.Instance.new("Folder")
		folder.Name = "World"
		folder.Parent = env.workspace
		local builder = WorldBuilder.new(world.plan, folder, env.workspace.Terrain)
		builder:buildAll()
		cache = {
			env = env,
			plan = world.plan,
			graph = world.graph,
			folder = folder,
			builder = builder,
			WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig"),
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

	local function inside(cframe, size, point, margin)
		local q = cframe:PointToObjectSpace(point)
		local half = size / 2
		return math.abs(q.X) < half.X + margin and math.abs(q.Y) < half.Y + margin and math.abs(q.Z) < half.Z + margin
	end

	t.describe("headquarters hub", function()
		t.it("deploys between the hub blocks facing the gateway, seconds from the Exit 1 on-ramp", function()
			local w = built()
			local H = w.WorldConfig.Hub
			local Vector3 = w.env.roblox.Vector3
			local hq = headquarters(w)
			expect(hq.id).toBe("hq")
			local position, look = hq.cframe.Position, hq.cframe.LookVector
			-- between the two hub blocks, inside the hub's length
			local west, east
			for _, block in w.plan.blocks do
				if block.kind == "HQ" then
					west = block
				elseif block.kind == "HQFleet" then
					east = block
				end
			end
			expect(west).toBeTruthy()
			expect(east).toBeTruthy()
			expect(west.center.X < position.X and position.X < east.center.X).toBe(true)
			expect(position.Z > H.north and position.Z < H.south).toBe(true)
			-- facing the gateway arch (the hub exit)
			local toGate = Vector3.new(H.avenueX, position.Y, H.gatewayZ) - position
			expect(look:Dot(toGate.Unit)).toBeGreaterThan(0.95)
			expect(toGate.Magnitude).toBeLessThan(400)
			-- every deploy spawn of the hub faces the same way (hq_downtown is the
			-- southbound start of the Downtown time attack)
			for _, spawn in w.plan.spawns do
				if spawn.kind == "HQ" and spawn.id ~= "hq_downtown" then
					expect(spawn.cframe.LookVector:Dot(look)).toBeGreaterThan(0.999)
				end
			end
			-- road distance to the start of the nearest entrance ramp
			local home = w.graph:nearest(position, 20, look)
			local best = math.huge
			for _, lane in w.plan.lanes do
				if lane.class == "Ramp" and string.find(lane.roadName, "Entrance") then
					local route = w.graph:route(home.laneId, lane.id)
					if route and #route >= 1 then
						local before = {}
						for index = 1, #route - 1 do
							table.insert(before, route[index])
						end
						local distance = (if #before > 0 then w.graph:routeLength(before) else 0) - home.s
						best = math.min(best, distance)
					end
				end
			end
			print(
				string.format(
					"hub spawn: %.0f studs to the gateway, %.0f studs of road to the on-ramp",
					toGate.Magnitude,
					best
				)
			)
			expect(best).toBeLessOrEqual(H.maxRampDistance)
		end)

		t.it("keeps the hub blocks off every lane and reserves their exact footprint", function()
			local w = built()
			for _, block in w.plan.blocks do
				if block.kind == "HQ" or block.kind == "HQFleet" then
					local cframe = w.env.roblox.CFrame.new(block.center.X, 1, block.center.Z)
						* w.env.roblox.CFrame.Angles(0, block.rotation, 0)
					for _, lane in w.plan.lanes do
						for _, point in lane.points do
							expect(inside(cframe, block.size + w.env.roblox.Vector3.new(0, 100, 0), point, 0)).toBe(
								false
							)
						end
					end
					-- no other block overlaps the hub
					for _, other in w.plan.blocks do
						if other ~= block and other.kind ~= "HQ" and other.kind ~= "HQFleet" then
							local half = other.size / 2
							for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 0, 0 } } do
								local p = other.center
									+ w.env.roblox.Vector3.new(corner[1] * half.X, 1, corner[2] * half.Z)
								expect(inside(cframe, block.size + w.env.roblox.Vector3.new(0, 100, 0), p, -1)).toBe(
									false
								)
							end
						end
					end
				end
			end
		end)
	end)

	t.describe("facade grids", function()
		t.it("draws a regular grid with the configured share of dark offices, within the frame cap", function()
			local env = t.newEnv({ side = "server" })
			local Facades = env.require("ReplicatedStorage/Shared/World/Build/Facades")
			local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			local F = WorldConfig.Facades
			for name, style in F.styles do
				for _, size in { { 4, 3 }, { 14, 12 }, { 24, 40 }, { 40, 44 } } do
					local cols, rows = size[1], size[2]
					local rects = Facades.overlay(cols, rows, 1234, style)
					expect(#rects).toBeLessOrEqual(F.maxFrames)
					local again = Facades.overlay(cols, rows, 1234, style)
					expect(#again).toBe(#rects)
					local lines = 0
					for index, rect in rects do
						expect(
							rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= 1 + 1e-9 and rect.y + rect.h <= 1 + 1e-9
						).toBe(true)
						expect(again[index].x).toBe(rect.x)
						if not rect.dark then
							lines += 1
						end
					end
					expect(lines).toBeGreaterOrEqual(4) -- at least the frame of the face
					if style.dark > 0 and cols >= 14 and rows >= 12 then
						local lit = Facades.litShare(cols, rows, rects)
						expect(lit).toBeBetween(1 - style.dark - 0.12, 1 - style.dark + 0.12)
					elseif style.dark == 0 then
						expect(Facades.litShare(cols, rows, rects)).toBe(1)
					end
					expect(#Facades.overlayFar(rows, style, F.farLines)).toBeLessOrEqual(F.farLines + 1)
				end
				expect(name ~= "").toBe(true)
			end
		end)

		t.it(
			"grids the nearest panels in full, far ones with floor lines, a capped number of frames per step",
			function()
				local env = t.newEnv({ side = "client" })
				env.addPlayer("Driver", 902)
				local Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/FacadeController")
				local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
				table.clear(env.require("ReplicatedStorage/Shared/Config/AssetRegistry").Images) -- the drawn grid
				local F = WorldConfig.Facades
				local roblox = env.roblox
				local folder = roblox.Instance.new("Folder")
				folder.Parent = env.workspace
				local panels = {}
				for index = 1, 400 do
					local panel = roblox.Instance.new("Part")
					panel.Name = "Facade"
					panel.Anchored = true
					panel.Size = roblox.Vector3.new(100, 120, 0.3)
					panel.CFrame = roblox.CFrame.new(index * 12, 60, 0)
					panel:SetAttribute("Cols", 12)
					panel:SetAttribute("Rows", 10)
					panel:SetAttribute("Seed", index)
					panel:SetAttribute("Style", if index % 2 == 0 then "office" else "curtain")
					panel:SetAttribute("Frame", roblox.Color3.fromRGB(90, 90, 90))
					panel:AddTag(F.tag)
					panel.Parent = folder
					panels[index] = panel
				end
				Controller:Init()
				Controller:Start()
				env.workspace.CurrentCamera.CFrame = roblox.CFrame.new(0, 60, -50)
				Controller.update(F.interval)
				local first = Controller.getStats()
				expect(first.frames).toBeLessOrEqual(F.framesPerStep)
				for _ = 1, 400 do
					Controller.update(1 / 60)
				end
				local stats = Controller.getStats()
				expect(stats.panels).toBe(400)
				expect(stats.full).toBe(math.min(F.maxOverlays, math.floor(F.overlayRadius / 12)))
				expect(stats.full + stats.far).toBeLessOrEqual(F.maxOverlays + F.maxFar)
				expect(stats.far).toBeGreaterThan(0)
				-- the nearest panel has a full grid (more frames than floor lines)
				local gui = panels[1]:FindFirstChild("FacadeGrid")
				expect(gui).toBeTruthy()
				expect(#gui:GetChildren()).toBeGreaterThan(F.farLines)
				expect(gui.LightInfluence).toBe(1)
				-- the farthest panel (4.8k studs) has none
				expect(panels[400]:FindFirstChild("FacadeGrid")).toBeNil()
				-- moving away releases every overlay to the pool
				env.workspace.CurrentCamera.CFrame = roblox.CFrame.new(0, 60, 20000)
				Controller.update(F.interval)
				local away = Controller.getStats()
				expect(away.full + away.far).toBe(0)
				local created = away.created
				env.workspace.CurrentCamera.CFrame = roblox.CFrame.new(0, 60, -50)
				for _ = 1, 400 do
					Controller.update(1 / 60)
				end
				Controller.update(F.interval)
				expect(Controller.getStats().created).toBe(created) -- reused, not recreated
				print(
					string.format(
						"facade overlays: %d full, %d far, %d frames (%d created)",
						stats.full,
						stats.far,
						stats.frames,
						created
					)
				)
			end
		)
	end)

	t.describe("menu spot and audio zones", function()
		t.it("keeps the headquarters spawn open to the sky, hub features around it", function()
			local w = built()
			local hq = headquarters(w).cframe
			local nearest = {}
			for _, part in partsIn(w.folder) do
				local p = part.CFrame:PointToObjectSpace(hq.Position)
				local half = part.Size / 2
				local over = math.abs(p.X) < half.X + 12 and math.abs(p.Z) < half.Z + 12
				if over and part.CFrame.Y - half.Y > hq.Y + 2 then
					error("over the headquarters spawn: " .. part.Name)
				end
				if part.Name == "Turntable" or part.Name == "BayHeader" or part.Name == "LobbyGlass" then
					local d = (part.CFrame.Position - hq.Position).Magnitude
					nearest[part.Name] = math.min(nearest[part.Name] or math.huge, d)
				end
			end
			-- the showcase pieces are all within a short look of the car
			expect(nearest.Turntable).toBeLessThan(300)
			expect(nearest.BayHeader).toBeLessThan(350)
			expect(nearest.LobbyGlass).toBeLessThan(250)
			print(
				string.format(
					"menu spot: open sky; turntable %.0f, bay door %.0f, lobby %.0f studs",
					nearest.Turntable,
					nearest.BayHeader,
					nearest.LobbyGlass
				)
			)
		end)

		t.it("tags tunnel roofs, overpass decks and the drive-in bay for the reverb zones", function()
			local w = built()
			local AudioMix = w.env.require("ReplicatedStorage/Shared/Config/AudioMix")
			local presets = {}
			local roofs = 0
			for _, part in partsIn(w.folder) do
				if part.Name == "TunnelRoof" then
					roofs += 1
				end
				if part:HasTag(AudioMix.ZONE_TAG) then
					local preset = part:GetAttribute(AudioMix.ZONE_ATTRIBUTE)
					expect(AudioMix.REVERB[preset]).toBeTruthy()
					presets[preset] = (presets[preset] or 0) + 1
					if part.Name == "TunnelRoof" then
						expect(preset).toBe("tunnel")
					end
				end
			end
			expect(presets.tunnel).toBe(roofs)
			expect(presets.underpass or 0).toBeGreaterThan(10) -- elevated decks
			expect(presets.garage).toBe(2) -- bay roof + the box round the interior
			-- the box holds the bay's car slot (camera in the bay -> garage)
			local zone, slot
			for _, descendant in w.folder:GetDescendants() do
				if descendant.Name == "BayAudioZone" then
					zone = descendant
				elseif descendant:IsA("Attachment") and descendant:GetAttribute("Slot") == "BayCar" then
					slot = descendant
				end
			end
			expect(zone.Transparency).toBe(1)
			expect(zone.CanCollide).toBe(false)
			local slotAt = (slot.Parent.CFrame * slot.CFrame).Position -- (no WorldCFrame offline)
			expect(inside(zone.CFrame, zone.Size, slotAt + w.env.roblox.Vector3.new(0, 4, 0), 0)).toBe(true)
			print(
				string.format(
					"reverb zones: %d tunnel roofs, %d overpass deck pieces, %d garage",
					presets.tunnel,
					presets.underpass or 0,
					presets.garage
				)
			)
		end)
	end)

	t.describe("street fronts", function()
		t.it(
			"gives the blocks around headquarters and along Patrol Drive storefronts and civic fronts, inside their blocks",
			function()
				local w = built()
				local FR = w.WorldConfig.Frontage
				local Frontage = w.env.require("ReplicatedStorage/Shared/World/Build/Frontage")
				local Vector3 = w.env.roblox.Vector3
				local chosen = Frontage.select(w.plan)
				local hq = headquarters(w).cframe.Position
				local patrol = {}
				for _, road in w.plan.roads do
					if road.name == "Patrol Drive" then
						table.insert(patrol, road)
					end
				end
				expect(#patrol).toBeGreaterThan(0)
				local function nearPatrol(block)
					for _, road in patrol do
						for index = 2, #road.points do
							local a, b = road.points[index - 1], road.points[index]
							local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
							local ap = Vector3.new(block.center.X - a.X, 0, block.center.Z - a.Z)
							local u = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
							if (ap - ab * u).Magnitude <= FR.reach + math.max(block.size.X, block.size.Z) / 2 then
								return true
							end
						end
					end
					return false
				end
				-- which block each building part stands in (these blocks are axis-aligned)
				local byBlock = {}
				local candidates = {}
				for _, block in w.plan.blocks do
					if block.kind == "Commercial" or block.kind == "Civic" then
						expect(block.rotation).toBe(0)
						table.insert(candidates, block)
						byBlock[block.id] = {}
					end
				end
				for _, part in partsIn(w.folder.Buildings) do
					local p = part.CFrame.Position
					for _, block in candidates do
						if
							math.abs(p.X - block.center.X) <= block.size.X / 2 + 8
							and math.abs(p.Z - block.center.Z) <= block.size.Z / 2 + 8
						then
							table.insert(byBlock[block.id], part)
							break
						end
					end
				end
				local detailed = { Commercial = 0, Civic = 0 }
				local nearHub, alongPatrol = 0, 0
				local storefronts = 0
				for _, block in candidates do
					local c = Vector3.new(block.center.X, 0, block.center.Z)
					local close = (c - Vector3.new(hq.X, 0, hq.Z)).Magnitude <= FR.radius
					if close or nearPatrol(block) then
						expect(chosen[block.id]).toBe(true)
					end
					local names, heights = {}, {}
					for _, part in byBlock[block.id] do
						names[part.Name] = (names[part.Name] or 0) + 1
						if part.Name == "Store" then
							heights[math.floor(part.Size.Y + 0.5)] = true
						end
						-- nothing pokes out of the block (footprint 3-6 studs inside its edge)
						local cf, half = part.CFrame, part.Size / 2
						local ex = math.abs(cf.RightVector.X) * half.X
							+ math.abs(cf.UpVector.X) * half.Y
							+ math.abs(cf.LookVector.X) * half.Z
						local ez = math.abs(cf.RightVector.Z) * half.X
							+ math.abs(cf.UpVector.Z) * half.Y
							+ math.abs(cf.LookVector.Z) * half.Z
						expect(math.abs(cf.X - block.center.X) + ex).toBeLessOrEqual(block.size.X / 2 + 0.5)
						expect(math.abs(cf.Z - block.center.Z) + ez).toBeLessOrEqual(block.size.Z / 2 + 0.5)
					end
					expect(names.Windows).toBeNil() -- the old glass ring ("one blue stripe")
					if not chosen[block.id] then
						if block.kind == "Commercial" then
							expect(names.Shopfront).toBe(1)
						else
							expect(names.Facade or 0).toBeGreaterOrEqual(2)
						end
						continue
					end
					detailed[block.kind] += 1
					if close then
						nearHub += 1
					else
						alongPatrol += 1
					end
					if block.kind == "Commercial" then
						local stores = names.Store or 0
						storefronts += stores
						expect(stores).toBeBetween(2, 4)
						local distinct = 0
						for _ in heights do
							distinct += 1
						end
						expect(distinct).toBeGreaterOrEqual(2) -- varied heights along the row
						expect(names.Shopfront).toBe(stores)
						expect(names.Door).toBe(stores)
						expect(names.Cornice).toBe(stores)
						expect(names.SignBoard).toBe(1) -- the block's neon sign
						expect(names.ShopSign).toBe(stores - 1)
					else
						expect(names.Lobby).toBe(1)
						expect(names.Door).toBe(1)
						expect(names.Canopy).toBe(1)
						expect(names.CivicSign).toBe(1)
						expect(names.CivicMass).toBe(1)
						expect(names.Facade).toBeGreaterOrEqual(4)
						expect(names.Flag).toBe(1)
					end
				end
				expect(detailed.Commercial).toBeGreaterOrEqual(10)
				expect(detailed.Civic).toBeGreaterOrEqual(10)
				expect(nearHub).toBeGreaterOrEqual(5)
				-- name boards are self-lit text
				local texts = 0
				for _, part in partsIn(w.folder.Buildings) do
					if part.Name == "ShopSign" or part.Name == "CivicSign" then
						local gui = part:FindFirstChildOfClass("SurfaceGui")
						expect(gui).toBeTruthy()
						expect(gui.LightInfluence).toBe(0)
						texts += 1
					end
				end
				print(
					string.format(
						"street fronts: %d commercial rows (%d storefronts), %d civic fronts; %d near the hub, %d along the streets; %d name boards",
						detailed.Commercial,
						storefronts,
						detailed.Civic,
						nearHub,
						alongPatrol,
						texts
					)
				)
			end
		)
	end)

	t.describe("facade textures", function()
		t.it(
			"uses the uploaded atlases once AssetRegistry has ids (day lit, night unlit, cool looks); no id keeps the grid",
			function()
				local env = t.newEnv({ side = "client" })
				env.addPlayer("Driver", 903)
				local Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/FacadeController")
				local AssetRegistry = env.require("ReplicatedStorage/Shared/Config/AssetRegistry")
				table.clear(AssetRegistry.Images)
				local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
				local F = WorldConfig.Facades
				local roblox = env.roblox
				local folder = roblox.Instance.new("Folder")
				folder.Parent = env.workspace
				-- office warm, office cool, curtain cool, house (no CatsEye look)
				local specs = {
					{ style = "office", look = "facadeWarm", cols = 16, rows = 12, width = 128 },
					{ style = "office", look = "facadeCool", cols = 16, rows = 12, width = 128 },
					{ style = "curtain", look = "facadeWhite", cols = 20, rows = 10, width = 120 },
					{ style = "house", look = nil, cols = 4, rows = 1, width = 28 },
				}
				local panels = {}
				for index, spec in specs do
					local panel = roblox.Instance.new("Part")
					panel.Name = "Facade"
					panel.Anchored = true
					panel.Size = roblox.Vector3.new(spec.width, spec.rows * WorldConfig.Buildings.floor, 0.3)
					panel.CFrame = roblox.CFrame.new(index * 40, 60, 0)
					panel:SetAttribute("Cols", spec.cols)
					panel:SetAttribute("Rows", spec.rows)
					panel:SetAttribute("Seed", index)
					panel:SetAttribute("Style", spec.style)
					if spec.look then
						panel:SetAttribute("CatsEye", spec.look)
					end
					panel:AddTag(F.tag)
					panel.Parent = folder
					panels[index] = panel
				end
				local night = false
				Controller:Init()
				Controller:Start()
				Controller.setNightSource(function()
					return night
				end)
				env.workspace.CurrentCamera.CFrame = roblox.CFrame.new(0, 60, -50)
				local function settle()
					Controller.update(F.interval)
					for _ = 1, 20 do
						Controller.update(1 / 60)
					end
				end
				local function gui(index)
					return panels[index]:FindFirstChild("FacadeGrid")
				end
				local function image(index)
					local g = gui(index)
					return g and g:FindFirstChild("FacadeImage")
				end
				local function cells(index)
					local count = 0
					for _, child in gui(index):GetChildren() do
						if child.Name == "Cell" then
							count += 1
						end
					end
					return count
				end

				-- no ids: the drawn grid, day and night
				settle()
				expect(Controller.getStats().images).toBe(0)
				for index = 1, 4 do
					expect(cells(index)).toBeGreaterThan(0)
					expect(image(index)).toBeNil()
				end

				-- day atlas uploaded: office / curtain panels switch to one tiled image, lit by the scene
				AssetRegistry.Images.facade_a = "rbxassetid://101"
				settle()
				expect(Controller.getStats().images).toBe(3)
				for index = 1, 3 do
					local label = image(index)
					expect(label).toBeTruthy()
					expect(label.Image).toBe("rbxassetid://101")
					expect(label.ScaleType).toBe(roblox.Enum.ScaleType.Tile)
					expect(cells(index)).toBe(0)
					expect(gui(index).LightInfluence).toBe(1)
				end
				-- StudsPerTile 64 x 144 on an office panel (8-stud bays, 12-stud floors)
				local tile = image(1).TileSize
				expect(tile.X.Offset).toBe(64 * F.pixelsPerStud)
				expect(tile.Y.Offset).toBe(144 * F.pixelsPerStud)
				-- the curtain tile is fitted to its own 6-stud bays: 8 bays x 12 floors
				expect(image(3).TileSize.X.Offset).toBe(8 * 6 * F.pixelsPerStud)
				-- facade_b has no id: the house panel keeps its grid
				expect(image(4)).toBeNil()
				expect(cells(4)).toBeGreaterThan(0)

				-- night without night atlases: back to the grid (a day atlas is never shown at night)
				night = true
				settle()
				expect(Controller.getStats().images).toBe(0)
				expect(cells(1)).toBeGreaterThan(0)

				-- night atlases: unlit, warm looks get _night, cool looks _night_cool
				AssetRegistry.Images.facade_a_night = "rbxassetid://102"
				AssetRegistry.Images.facade_a_night_cool = "rbxassetid://103"
				settle()
				expect(image(1).Image).toBe("rbxassetid://102")
				expect(image(2).Image).toBe("rbxassetid://103")
				expect(image(3).Image).toBe("rbxassetid://103")
				for index = 1, 3 do
					expect(gui(index).LightInfluence).toBe(0)
					expect(math.abs(gui(index).Brightness - F.nightBrightness)).toBeLessThan(1e-3) -- float32
				end
				expect(image(4)).toBeNil()

				-- morning: the day atlas again, lit by the scene
				night = false
				settle()
				expect(image(2).Image).toBe("rbxassetid://101")
				expect(gui(2).LightInfluence).toBe(1)
				expect(gui(2).Brightness).toBe(1)
				expect(env.errors()).toEqual({})
			end
		)
	end)

	t.describe("tunnel earth and portals", function()
		t.it("covers every tunnel with earth that keeps clear of the bore and of every other lane", function()
			local w = built()
			local TC = w.WorldConfig.TunnelCover
			local TunnelCover = w.env.require("ReplicatedStorage/Shared/World/Build/TunnelCover")
			local Vector3 = w.env.roblox.Vector3
			local layout = TunnelCover.layout(w.plan)
			local tunnelRoads, tunnelLanes = 0, {}
			for _, road in w.plan.roads do
				if road.tunnel then
					tunnelRoads += 1
					for _, laneId in road.laneIds do
						tunnelLanes[laneId] = true
					end
				end
			end
			expect(tunnelRoads).toBeGreaterOrEqual(2)
			expect(#layout.portals).toBe(tunnelRoads * 2)
			expect(layout.dropped).toBe(0)
			-- the cap covers the bore along every run, above the roof
			local checked = 0
			for _, run in layout.runs do
				local flat = Vector3.new(run.b.X - run.a.X, 0, run.b.Z - run.a.Z)
				local length = flat.Magnitude
				local direction = flat.Unit
				local right = Vector3.new(-direction.Z, 0, direction.X)
				for along = 35, length - 35, 20 do
					for _, lateral in { -run.half + 2, 0, run.half, run.half + TC.sideWidth / 2 } do
						local p = run.a + direction * along + right * lateral + Vector3.new(0, 40, 0)
						local covered = false
						for _, fill in layout.fills do
							if inside(fill.cframe, fill.size, p, 0) then
								covered = true
								break
							end
						end
						expect(covered).toBe(true)
						checked += 1
					end
				end
			end
			expect(checked).toBeGreaterThan(100)
			-- slopes reach the ground; nothing enters the bore or comes near another lane
			for _, fill in layout.fills do
				local bottom = fill.cframe.Position.Y - fill.size.Y / 2
				expect(bottom).toBeLessOrEqual(if string.find(fill.name, "Cap") then 36 else 0)
			end
			local samples = 0
			for _, lane in w.plan.lanes do
				for index = 2, #lane.points do
					local a, b = lane.points[index - 1], lane.points[index]
					local steps = math.max(1, math.ceil((b - a).Magnitude / 6))
					for step = 0, steps do
						local p = a + (b - a) * (step / steps)
						local lifts = if tunnelLanes[lane.id] then { 1, 11, 21 } else { 1 }
						local margin = if tunnelLanes[lane.id] then 0 else TC.clearance - 1
						for _, lift in lifts do
							local q = p + Vector3.new(0, lift, 0)
							for _, fill in layout.fills do
								if inside(fill.cframe, fill.size, q, margin) then
									error(
										string.format("%s fill reaches lane %d at %s", fill.name, lane.id, tostring(q))
									)
								end
							end
							samples += 1
						end
					end
				end
			end
			print(
				string.format(
					"tunnel cover: %d earth fills, %d portals, %d lane samples clear",
					#layout.fills,
					#layout.portals,
					samples
				)
			)
		end)

		t.it("gives every portal a headwall, pilaster, coping, wing wall and a name plate", function()
			local w = built()
			local layout = w.env.require("ReplicatedStorage/Shared/World/Build/TunnelCover").layout(w.plan)
			local names, plates = {}, {}
			for _, part in partsIn(w.folder.Tunnels) do
				names[part.Name] = (names[part.Name] or 0) + 1
				if part.Name == "PortalNamePlate" then
					local label = part:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
					plates[label.Text] = true
				end
			end
			local portals = #layout.portals
			for _, name in
				{ "PortalHeadwall", "PortalPilaster", "PortalPier", "PortalCoping", "PortalWing", "PortalNamePlate" }
			do
				expect(names[name]).toBe(portals)
			end
			for _, tunnel in w.WorldConfig.Highway.tunnels do
				expect(plates[string.upper(tunnel.name)]).toBe(true)
			end
		end)
	end)

	t.describe("map edge", function()
		t.it("closes the edge with a ground skirt and two rings of hills outside the bounds", function()
			local w = built()
			local H = w.WorldConfig.Horizon
			local RIVER = w.WorldConfig.River
			local Horizon = w.env.require("ReplicatedStorage/Shared/World/Build/Horizon")
			local layout = Horizon.layout(w.plan)
			local min, max = w.plan.min, w.plan.max
			-- the skirt tiles exactly cover the ring around the bounds, minus the river channel
			local area = 0
			for _, tile in layout.tiles do
				area += tile.size.X * tile.size.Z
				expect(math.max(tile.size.X, tile.size.Z)).toBeLessOrEqual(w.WorldConfig.Build.maxPartLength)
				expect(tile.cframe.Position.Y + tile.size.Y / 2).toBeNear(0, 1e-6)
			end
			local outer = (max.X - min.X + 2 * H.skirt) * (max.Z - min.Z + 2 * H.skirt)
			local inner = (max.X - min.X) * (max.Z - min.Z)
			local river = 2 * RIVER.halfWidth * 2 * H.skirt
			expect(area).toBeNear(outer - inner - river, 1)
			-- hills: the configured count, every foot outside the bounds, none on the river
			expect(#layout.hills).toBe(H.hills + H.farHills)
			for _, hill in layout.hills do
				local c = hill.centre
				local dx = math.max(min.X - c.X, 0, c.X - max.X)
				local dz = math.max(min.Z - c.Z, 0, c.Z - max.Z)
				expect(math.sqrt(dx * dx + dz * dz)).toBeGreaterOrEqual(hill.footprint + 99)
				if c.Z < min.Z or c.Z > max.Z then
					expect(math.abs(c.X - RIVER.x)).toBeGreaterOrEqual(hill.footprint + RIVER.halfWidth)
				end
				expect(hill.radius * 2).toBeLessOrEqual(w.WorldConfig.Build.maxPartLength)
			end
			-- built: a persistent model within its part cap; only the skirt floor collides
			local model = w.folder:FindFirstChild("Horizon")
			expect(model.ClassName).toBe("Model")
			expect(model.ModelStreamingMode).toBe(w.env.roblox.Enum.ModelStreamingMode.Persistent)
			local parts = partsIn(model)
			expect(#parts).toBe(w.builder.kit.counts.Horizon)
			expect(#parts).toBeLessOrEqual(H.maxParts)
			for _, part in parts do
				expect(part.CanCollide).toBe(part.Name ~= "HorizonHill" and part.Name ~= "HorizonFarHill")
			end
			print(string.format("horizon: %d parts (%d skirt tiles, %d hills)", #parts, #layout.tiles, #layout.hills))
		end)
	end)
end
