-- WorldBuilder: what the server builds from the real plan. (That every lane has
-- a road under it and nothing in the way: tests/specs/map/Expressway.spec.)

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
				if category:IsA("Model") then
					-- land, sea and the bridge are seen from everywhere
					expect(category.Name == "Ground" or category.Name == "HarborBridge").toBe(true)
					expect(category.ModelStreamingMode).toBe(w.env.roblox.Enum.ModelStreamingMode.Persistent)
					continue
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
					"Walls",
					"Barriers",
					"Piers",
					"Tunnels",
					"TunnelLights",
					"StreetLights",
					"Signs",
					"Sites",
					"Ground",
					"HarborBridge",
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
			expect(builder.kit.total).toBeGreaterThan(10000)
		end)
	end)

	t.describe("roads", function()
		t.it("tags every deck for the wet-road look, in asphalt", function()
			local w = built()
			local decks = 0
			for _, part in partsIn(w.folder.Roads) do
				if part.Name == "Deck" then
					decks += 1
					expect(part:HasTag(w.WorldConfig.Tags.RoadSurface)).toBe(true)
					expect(part.Material).toBe(w.env.roblox.Enum.Material.Asphalt)
					expect(part.Color).toEqual(w.WorldConfig.Colors.Asphalt)
				end
			end
			expect(decks).toBeGreaterThan(1500)
		end)

		t.it("stands the raised road on piers that reach the ground or the sea bed", function()
			local w = built()
			local Land = w.env.require("ReplicatedStorage/Shared/World/Map/Land")
			local shafts = 0
			for _, part in partsIn(w.folder.Piers) do
				if part.Name == "PierShaft" then
					shafts += 1
					local p = part.CFrame.Position
					local foot = p.Y - part.Size.Y / 2
					expect(foot).toBeLessThan(if Land.water(p.X, p.Z) then w.WorldConfig.Expressway.seaY else 0)
				end
			end
			expect(shafts).toBeGreaterThan(500)
		end)

		t.it("puts tall double-arm lamp poles on the median, both lenses over their own carriageway", function()
			local w = built()
			local F = w.WorldConfig.Furniture
			local poles, lenses = {}, 0
			for _, part in partsIn(w.folder.StreetLights) do
				if part.Name == "LightPole" and math.abs(part.Size.Y - F.medianPoleHeight) < 1e-3 then
					table.insert(poles, part.CFrame.Position - Vector3.new(0, part.Size.Y / 2, 0))
				elseif part:GetAttribute("Lamp") == "highway" then
					lenses += 1
					local arm = part:GetAttribute("Arm")
					expect(Vector3.new(arm.X, 0, arm.Z).Magnitude).toBeNear(F.medianArmReach, 1e-3)
					expect(part.CFrame.Position.Y - part:GetAttribute("RoadY")).toBeNear(F.medianPoleHeight, 1)
				end
			end
			expect(#poles).toBeGreaterThan(900)
			expect(lenses).toBe(#poles * 2)
			-- the lamps' own light reaches the road from up there
			expect(w.WorldConfig.Lights.kinds.highway.range).toBeGreaterThan(F.medianPoleHeight * 2)
		end)

		t.it("hangs bordered sign panels high over the lanes, floodlit", function()
			local w = built()
			local F = w.WorldConfig.Furniture
			local boards, borders, floods, pairs_ = 0, 0, 0, 0
			for _, part in partsIn(w.folder.Signs) do
				if part.Name == "SignBorder" then
					borders += 1
					if part.Size.Y == F.gantryPanel.Y then
						expect(part.Size).toEqual(F.gantryPanel)
					else -- one of the two on a sign bridge
						pairs_ += 1
						expect(part.Size.X).toBeBetween(18, 25)
						expect(part.Size.Y).toBe(F.bridgePanel.Y)
					end
					-- lowest edge over the road beneath it
					local hit = w.graph:nearest(part.CFrame.Position - Vector3.new(0, 26, 0), 60)
					expect(hit).toBeTruthy()
					local road = w.graph:sample(hit.laneId, hit.s)
					expect(part.CFrame.Position.Y - part.Size.Y / 2 - road.Y).toBeGreaterThan(17)
				elseif part.Name == "SignFlood" then
					floods += 1
					expect(part:FindFirstChildOfClass("SpotLight").Enabled).toBe(false)
				elseif part:FindFirstChildOfClass("SurfaceGui") then
					boards += 1
				end
			end
			expect(borders).toBeGreaterThan(8)
			expect(floods).toBe(borders * 2)
			expect(pairs_).toBeGreaterThan(5)
			expect(pairs_ % 2).toBe(0)
			expect(boards).toBeGreaterOrEqual(borders)
		end)

		t.it("closes each tunnel: walls, inner wall, a dark roof, lamps on both sides, a named portal", function()
			local w = built()
			local names = {}
			for _, part in partsIn(w.folder.Tunnels) do
				names[part.Name] = (names[part.Name] or 0) + 1
			end
			expect(names.TunnelRoof).toBeGreaterThan(20)
			expect(names.TunnelWall).toBe(names.TunnelRoof * 2)
			expect(names.TunnelInnerWall).toBe(names.TunnelRoof)
			expect(names.TunnelFlank).toBe(names.TunnelRoof * 2)
			local spans = 0
			for _, road in w.env.require("ReplicatedStorage/Shared/World/Map/Layout").list do
				spans += #w.env.require("ReplicatedStorage/Shared/World/Build/Expressway").tunnels(road)
			end
			expect(names.PortalHead).toBe(spans * 2)
			expect(names.TunnelName).toBe(spans * 2)
			local lamps = 0
			for _, part in partsIn(w.folder.TunnelLights) do
				lamps += 1
				expect(part:HasTag(w.WorldConfig.Tags.TunnelLight)).toBe(true)
				local light = part.LightHook:FindFirstChildOfClass("PointLight")
				expect(light.Enabled).toBe(false)
			end
			expect(lamps).toBeGreaterThan(100)
			for _, part in partsIn(w.folder.Tunnels) do
				if part.Name == "TunnelRoof" then
					expect(math.max(part.Color.R, part.Color.G, part.Color.B)).toBeLessThan(0.2)
				end
			end
		end)

		t.it("lays land and sea under the whole map without a hole", function()
			local w = built()
			local Land = w.env.require("ReplicatedStorage/Shared/World/Map/Land")
			local bounds = w.WorldConfig.Bounds
			local tiles = {}
			for _, part in partsIn(w.folder.Ground) do
				table.insert(tiles, {
					x0 = part.CFrame.Position.X - part.Size.X / 2,
					x1 = part.CFrame.Position.X + part.Size.X / 2,
					z0 = part.CFrame.Position.Z - part.Size.Z / 2,
					z1 = part.CFrame.Position.Z + part.Size.Z / 2,
					sea = part.Name == "Sea",
				})
			end
			for x = bounds.minX, bounds.maxX, 900 do
				for z = bounds.minZ, bounds.maxZ, 900 do
					local under = 0
					for _, tile in tiles do
						if x >= tile.x0 and x < tile.x1 and z >= tile.z0 and z < tile.z1 then
							under += 1
							local middle = Land.water(math.floor(x / 256) * 256 + 128, math.floor(z / 256) * 256 + 128)
							expect(tile.sea).toBe(middle)
						end
					end
					expect(under).toBe(1)
				end
			end
		end)

		t.it("hangs the harbour bridge on its towers, high over the water", function()
			local w = built()
			local names, top = {}, 0
			for _, part in partsIn(w.folder.HarborBridge) do
				names[part.Name] = (names[part.Name] or 0) + 1
				if part.Name == "BridgeTower" then
					top = math.max(top, part.CFrame.Position.Y + part.Size.Y / 2)
				end
			end
			expect(names.BridgeTower).toBe(4)
			expect(names.BridgeBeacon).toBe(4)
			expect(names.BridgeCable).toBeGreaterThan(40)
			expect(names.BridgeHanger).toBeGreaterThan(40)
			expect(top).toBeNear(w.WorldConfig.Expressway.bridge.top, 1)
		end)
	end)

	t.describe("props and sites", function()
		t.it("tags street lights and builds them switched off", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local lights = CollectionService:GetTagged(w.GameConfig.Tags.StreetLight)
			expect(#lights).toBeGreaterThan(300)
			for _, head in lights do
				local spot = head:FindFirstChildOfClass("SpotLight") or head:FindFirstChildOfClass("SurfaceLight")
				expect(spot).toBeTruthy()
				expect(spot.Enabled).toBe(false)
			end
		end)

		t.it("builds lamps and a culled, unshadowed SpotLight", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local LIGHTS = w.WorldConfig.Lights
			local kinds = {}
			for _, head in CollectionService:GetTagged(w.GameConfig.Tags.StreetLight) do
				local kind = head:GetAttribute("Lamp")
				expect(LIGHTS.kinds[kind]).toBeTruthy()
				kinds[kind] = (kinds[kind] or 0) + 1
				local spot = head:FindFirstChildOfClass(if kind == "wash" then "SurfaceLight" else "SpotLight")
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
			expect(kinds.sodium).toBeGreaterThan(100) -- the ramps
			expect(kinds.highway).toBeGreaterThan(1800) -- two per median pole
			-- housings and arms are client parts (Environment/Lamps), asked for by the lens
			local arms, own = 0, 0
			for _, part in partsIn(w.folder.StreetLights) do
				expect(part.Name ~= "LightArm").toBe(true)
				if part:GetAttribute("Arm") then
					arms += 1
				elseif part.Name == "LampHousing" then
					own += 1
				end
			end
			expect(own).toBe(0)
			expect(arms).toBe(kinds.sodium + kinds.highway)
			expect(kinds.mast + kinds.wash).toBeLessOrEqual(40) -- the lot is no more than one screen of lights
		end)

		t.it("builds the start lot: two terminals, one character spawn, the bay's slot", function()
			local w = built()
			local CollectionService = w.env.game:GetService("CollectionService")
			local terminals = CollectionService:GetTagged(w.GameConfig.Tags.GarageTerminal)
			expect(#terminals).toBe(2) -- in the working bay and beside the spawn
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
			local slots = CollectionService:GetTagged(w.WorldConfig.Hub.slotTag)
			expect(#slots).toBe(1)
			expect(slots[1]:GetAttribute("Slot")).toBe("BayCar")
			local names = {}
			for _, part in partsIn(w.folder.Sites) do
				names[part.Name] = (names[part.Name] or 0) + 1
			end
			for _, name in
				{
					"DealerFloor",
					"DealerDesk",
					"ShopFloor",
					"ShopLift",
					"Downlight",
					"FrontLetters",
					"PylonBox",
					"NeonRing",
				}
			do
				expect(names[name] ~= nil).toBe(true)
			end
			print(string.format("start lot: %d server parts", #partsIn(w.folder.Sites)))
			expect(#partsIn(w.folder.Sites)).toBeLessThan(250)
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
