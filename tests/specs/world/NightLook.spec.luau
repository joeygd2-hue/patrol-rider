-- Night look (owner targets 1, 3, 6 and rain): the sodium wash, asphalt
-- grain overlays, rain visible at driving speed, tunnel ambient. Offline
-- checks of the logic and of simple models; nothing here proves the look
-- in the engine (renderer not emulated).

return function(t)
	local expect = t.expect
	local env, Controller, WorldConfig, CollectionService, Instance, Vector3, CFrame, Enum

	local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		Controller = env.require(CONTROLLERS .. "EnvironmentController")
		WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		CollectionService = env.game:GetService("CollectionService")
		Instance = env.roblox.Instance
		Vector3 = env.roblox.Vector3
		CFrame = env.roblox.CFrame
		Enum = env.roblox.Enum
	end)

	local function tag(instance, name)
		instance:AddTag(name)
		CollectionService:GetInstanceAddedSignal(name):Fire(instance)
	end

	local function road(z)
		local part = Instance.new("Part")
		part.Name = "Asphalt"
		part.Anchored = true
		part.Size = Vector3.new(36, 1, 50)
		part.CFrame = CFrame.new(0, -0.5, z)
		part.Parent = env.workspace
		tag(part, WorldConfig.Tags.RoadSurface)
		return part
	end

	local function grainOf(part)
		local list = {}
		for _, child in part:GetChildren() do
			if child:IsA("Texture") then
				table.insert(list, child)
			end
		end
		return list
	end

	t.describe("sodium wash", function()
		-- sRGB <-> linear (the renderer works in linear light)
		local function linear(c)
			return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		end
		local function srgb(l)
			l = math.clamp(l, 0, 1)
			return if l <= 0.0031308 then l * 12.92 else 1.055 * l ^ (1 / 2.4) - 0.055
		end

		t.it("lights unlit asphalt and grass to a readable warm colour (offline model, no tone map)", function()
			local look = WorldConfig.NightLook
			local gain = 2 ^ look.exposure
			local function shade(albedo)
				return {
					r = srgb(linear(albedo.R) * linear(look.outdoorAmbient.R) * gain) * 255,
					g = srgb(linear(albedo.G) * linear(look.outdoorAmbient.G) * gain) * 255,
					b = srgb(linear(albedo.B) * linear(look.outdoorAmbient.B) * gain) * 255,
				}
			end
			local asphalt = shade(WorldConfig.Colors.Asphalt)
			local grass = shade(WorldConfig.NightLook.groundNight)
			print(
				string.format(
					"night wash model: asphalt (%.0f, %.0f, %.0f), grass (%.0f, %.0f, %.0f) before tone mapping; old look asphalt ~ (5, 6, 8)",
					asphalt.r,
					asphalt.g,
					asphalt.b,
					grass.r,
					grass.g,
					grass.b
				)
			)
			-- road clearly readable without any lamp, warm (sodium) not blue
			expect(asphalt.r).toBeGreaterThan(45)
			expect(asphalt.r).toBeGreaterThan(asphalt.g)
			expect(asphalt.g).toBeGreaterThan(asphalt.b)
			-- ground off the road not black, but darker than the road
			expect(grass.g).toBeGreaterThan(20)
			expect(grass.g).toBeLessThan(asphalt.g)
		end)
	end)

	t.describe("ground", function()
		t.it("darkens tagged grass tiles at night and restores them by day", function()
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local tile = Instance.new("Part")
			tile.Name = "Ground"
			tile.Color = WorldConfig.Colors.Grass
			tile.Parent = env.workspace
			Controller:Init()
			Controller:Start()
			tag(tile, WorldConfig.Tags.Ground)
			Controller.update(Environment.serverTimeFor(23), 1.1)
			expect(tile.Color).toEqual(WorldConfig.NightLook.groundNight)
			Controller.update(Environment.serverTimeFor(12), 1.1)
			expect(tile.Color).toEqual(WorldConfig.Colors.Grass)
			expect(env.errors()).toEqual({})
		end)

		t.it("tags every grass ground tile the server builds", function()
			local senv = t.newEnv({ side = "server" })
			local WorldData = senv.require("ReplicatedStorage/Shared/World/WorldData")
			local Kit = senv.require("ReplicatedStorage/Shared/World/Build/Kit")
			local Roads = senv.require("ReplicatedStorage/Shared/World/Build/Roads")
			local folder = senv.roblox.Instance.new("Folder")
			local kit = Kit.new(folder)
			for _, job in Roads.groundJobs(kit, WorldData.get().plan, nil) do
				job()
			end
			local tiles, tagged = 0, 0
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "Ground" then
					tiles += 1
					if part:HasTag(WorldConfig.Tags.Ground) then
						tagged += 1
					end
				end
			end
			expect(tiles).toBeGreaterThan(10)
			expect(tagged).toBe(tiles)
		end)
	end)

	t.describe("asphalt grain", function()
		t.it("dresses only the nearest road surfaces within range, and moves with the camera", function()
			local parts = {}
			for index = 0, 99 do
				parts[index + 1] = road(-index * 50)
			end
			local camera = env.workspace.CurrentCamera
			camera.CFrame = CFrame.new(0, 6, 0)
			Controller:Init()
			Controller:Start()
			Controller.update(0, 0.6)
			local G = WorldConfig.RoadGrain
			local inRange = 0
			for _, part in parts do
				if math.abs(part.CFrame.Position.Z) - 25 <= G.radius then
					inRange += 1
				end
			end
			expect(Controller.grainSurfaces()).toBe(math.min(G.maxSurfaces, inRange))
			local first = grainOf(parts[1])
			expect(#first).toBe(#G.layers)
			for index, texture in first do
				expect(texture.Face).toBe(Enum.NormalId.Top)
				expect(texture.Texture).toBe(G.texture)
				expect(texture.StudsPerTileU).toBe(G.layers[index].studsPerTile)
			end
			expect(#grainOf(parts[100])).toBe(0)
			-- drive 3,000 studs: the overlays follow, the old ones are released
			camera.CFrame = CFrame.new(0, 6, -3000)
			Controller.update(1, 0.6)
			expect(#grainOf(parts[1])).toBe(0)
			expect(#grainOf(parts[61])).toBe(#G.layers)
			local textures = 0
			for _, descendant in env.workspace:GetDescendants() do
				if descendant:IsA("Texture") then
					textures += 1
				end
			end
			expect(textures).toBeLessOrEqual(G.maxSurfaces * #G.layers)
			-- graphicsLow: fewer surfaces, one layer
			local ProfileController = env.require(CONTROLLERS .. "ProfileController")
			ProfileController.getSetting = function(key)
				return key == "graphicsLow"
			end
			Controller.update(2, 0.6)
			expect(Controller.grainSurfaces()).toBeLessOrEqual(G.lowMaxSurfaces)
			expect(#grainOf(parts[61])).toBe(1)
			-- streamed out: no error, count drops
			parts[61]:Destroy()
			CollectionService:GetInstanceRemovedSignal(WorldConfig.Tags.RoadSurface):Fire(parts[61])
			Controller.update(3, 0.6)
			expect(env.errors()).toEqual({})
		end)

		t.it("boxDistance is zero on the surface and grows off it", function()
			local RoadGrain = env.require(CONTROLLERS .. "Environment/RoadGrain")
			local cframe = CFrame.new(10, 0, 0)
			local size = Vector3.new(20, 1, 100)
			expect(RoadGrain.boxDistance(cframe, size, Vector3.new(10, 0.5, 40))).toBe(0)
			expect(RoadGrain.boxDistance(cframe, size, Vector3.new(10, 0.5, 60))).toBeNear(10, 1e-6)
			expect(RoadGrain.boxDistance(cframe, size, Vector3.new(30, 0.5, 0))).toBeNear(10, 1e-6)
		end)
	end)

	t.describe("rain", function()
		-- Simulates the two emitters' particles (spawn in the box, fall at the
		-- configured speed, die after their lifetime) while the camera drives
		-- north, and counts streaks inside the chase view ahead of the car.
		local function visibleStreaks(Rain, speed)
			local R = WorldConfig.Rain
			local seed = 12345
			local function random()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end
			local particles = {}
			local cameraY = 7
			local nearAt, farAt = Vector3.zero, Vector3.zero
			local nearRate, farRate = Rain.rates(1, false)
			local dt = 1 / 60
			local carry = { 0, 0 }
			local camZ = 0
			local look = CFrame.lookAt(Vector3.new(0, cameraY, 0), Vector3.new(0, cameraY - 10, -45))
			for frame = 1, 180 do
				local time = frame * dt
				camZ = -speed * time
				local camera = look + Vector3.new(0, 0, camZ)
				if frame % 6 == 1 then
					nearAt, farAt = Rain.placement(camera, Vector3.new(0, 0, -speed))
				end
				for index, emitter in { { nearAt, R.nearBox, nearRate }, { farAt, R.farBox, farRate } } do
					carry[index] += emitter[3] * dt
					while carry[index] >= 1 do
						carry[index] -= 1
						local box = emitter[2]
						local fall = R.speed.Min + (R.speed.Max - R.speed.Min) * random()
						table.insert(particles, {
							x = emitter[1].X + (random() - 0.5) * box.X,
							y = emitter[1].Y,
							z = emitter[1].Z + (random() - 0.5) * box.Z,
							vy = -fall,
							age = 0,
							life = R.lifetime.Min + (R.lifetime.Max - R.lifetime.Min) * random(),
						})
					end
				end
				for index = #particles, 1, -1 do
					local p = particles[index]
					p.age += dt
					p.vy -= 40 * dt
					p.y += p.vy * dt
					if p.age > p.life then
						table.remove(particles, index)
					end
				end
			end
			local visible = 0
			for _, p in particles do
				local ahead = camZ - p.z
				local side = math.abs(p.x)
				if ahead > 4 and ahead < 90 and side < ahead * 0.8 and p.y > 0 and p.y < cameraY + 22 then
					visible += 1
				end
			end
			return visible
		end

		t.it("keeps streaks in the chase view at 0, 75 and 150 mph (offline kinematic model)", function()
			local Rain = env.require(CONTROLLERS .. "Environment/Rain")
			local Units = env.require("ReplicatedStorage/Shared/Core/Units")
			local counts = {}
			for _, mph in { 0, 75, 150 } do
				local speed = Units.fromMph(mph)
				counts[mph] = visibleStreaks(Rain, speed)
				expect(counts[mph]).toBeGreaterThan(40)
			end
			print(
				string.format(
					"rain model: %d / %d / %d streaks in the view ahead at 0 / 75 / 150 mph",
					counts[0],
					counts[75],
					counts[150]
				)
			)
		end)
	end)

	t.describe("tunnels", function()
		t.it("eases the indoor ambient to the teal tunnel look under a TunnelRoof", function()
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local lighting = env.game:GetService("Lighting")
			local roof = Instance.new("Part")
			roof.Name = "TunnelRoof"
			roof.Parent = env.workspace
			env.workspace.CurrentCamera.CFrame = CFrame.new(0, 6, 0)
			-- the harness raycast: a TunnelRoof overhead while inside
			local inside = true
			env.setRaycast(function(origin, direction)
				if direction.Y > 0 and inside then
					return {
						Instance = roof,
						Position = origin + Vector3.new(0, 18, 0),
						Normal = Vector3.new(0, -1, 0),
						Distance = 18,
					}
				end
				return nil
			end)
			Controller:Init()
			Controller:Start()
			local now = Environment.serverTimeFor(23)
			for step = 1, 100 do
				Controller.update(now + step * 0.1, 0.1)
			end
			local teal = WorldConfig.NightLook.tunnelAmbient
			expect(lighting.Ambient.G).toBeNear(teal.G, 0.02)
			expect(lighting.Ambient.B).toBeNear(teal.B, 0.02)
			inside = false
			for step = 101, 200 do
				Controller.update(now + step * 0.1, 0.1)
			end
			expect(lighting.Ambient.G).toBeNear(Controller.getLighting().ambient.G, 0.01)
		end)
	end)
end
