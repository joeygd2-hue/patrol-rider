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

	-- The place carries the uploaded asphalt variants (default.project.json);
	-- without them the road falls back to the overlays tested here.
	local function withoutVariants()
		for _, child in env.game:GetService("MaterialService"):GetChildren() do
			if child:IsA("MaterialVariant") then
				child:Destroy()
			end
		end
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

	t.describe("night light", function()
		-- sRGB <-> linear (the renderer works in linear light)
		local function linear(c)
			return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		end
		local function srgb(l)
			l = math.clamp(l, 0, 1)
			return if l <= 0.0031308 then l * 12.92 else 1.055 * l ^ (1 / 2.4) - 0.055
		end

		t.it("keeps the ambient neutral and dim, and lets the lamps light the road (offline model)", function()
			local look = WorldConfig.NightLook
			local gain = 2 ^ look.exposure
			local lamp = WorldConfig.Lights.kinds.highway
			-- the darkest spot of the carriageway: halfway between two lamps,
			-- falloff modelled as (1 - d/r)^2
			local reach = Vector3.new(
				WorldConfig.Build.streetLightSpacing / 2,
				WorldConfig.Furniture.medianPoleHeight,
				0
			).Magnitude
			local level = 2 * lamp.brightness * math.max(0, 1 - reach / lamp.range) ^ 2
			local function shade(albedo, channel, lampLevel)
				local light = linear(look.outdoorAmbient[channel]) + linear(lamp.light[channel]) * lampLevel
				return srgb(linear(albedo[channel]) * light * gain) * 255
			end
			local road = WorldConfig.Colors.Asphalt
			local lit = { r = shade(road, "R", level), g = shade(road, "G", level), b = shade(road, "B", level) }
			local unlit = { r = shade(road, "R", 0), b = shade(road, "B", 0) }
			print(
				string.format(
					"night model: asphalt between two lamps (%.0f, %.0f, %.0f), out of their reach (%.0f, -, %.0f), before tone mapping",
					lit.r,
					lit.g,
					lit.b,
					unlit.r,
					unlit.b
				)
			)
			-- lit road: readable at its darkest spot, warm
			expect(lit.r).toBeGreaterThan(40)
			expect(lit.r).toBeGreaterThan(lit.g)
			expect(lit.g).toBeGreaterThan(lit.b)
			-- what no lamp reaches: dark and without a colour of its own
			expect(unlit.r).toBeLessThan(lit.r / 2)
			expect(unlit.r).toBeGreaterThan(4)
			expect(math.abs(unlit.r - unlit.b)).toBeLessThan(4)
			-- white paint under a lamp stays white paint: below the bloom threshold
			-- without any lamp, by a wide margin
			local white = 0.85 * linear(look.outdoorAmbient.G) * gain
			expect(white).toBeLessThan(look.bloomThreshold / 5)
		end)

		t.it("overlaps the pools of neighbouring lamps on the Beltway and in the city", function()
			local B = WorldConfig.Build
			local kinds = WorldConfig.Lights.kinds
			local function reaches(kind, height, spacing)
				return (kind.range ^ 2 - height ^ 2) ^ 0.5 > spacing / 2
			end
			expect(reaches(kinds.highway, WorldConfig.Furniture.medianPoleHeight, B.streetLightSpacing)).toBe(true)
			expect(reaches(kinds.sodium, 24, B.cityLightSpacing)).toBe(true)
			expect(reaches(kinds.led, 24, B.cityLightSpacing)).toBe(true)
			expect(reaches(kinds.sodium, 24, B.rampLightSpacing)).toBe(true)
		end)
	end)

	t.describe("ground", function()
		t.it("darkens tagged grass tiles at night and restores them by day", function()
			env.require("ReplicatedStorage/Shared/Progression/SettingsSchema").specs.sky.default = "live" -- the server's day, not a picked sky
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
			table.clear(env.require("ReplicatedStorage/Shared/Config/AssetRegistry").Images) -- nothing uploaded
			withoutVariants()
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

	t.describe("light hierarchy", function()
		local function linear(c)
			return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		end

		t.it("keeps the car's own lights the strongest light on the road (offline model)", function()
			local VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
			local L = VehicleLooks.Lights
			local wash = WorldConfig.NightLook.outdoorAmbient
			-- the wash's strongest channel, linear (same exposure for every light)
			local washLevel = math.max(linear(wash.R), linear(wash.G), linear(wash.B))
			-- a SpotLight halfway along its range, falloff modelled as (1 - d/r)^2
			local headLevel = L.head.low.brightness * 0.25
			local strongestLamp = 0
			local Y = WorldConfig.Staging
			local height = {
				highway = WorldConfig.Furniture.medianPoleHeight,
				sodium = 18,
				led = 18,
				mast = Y.mast.height,
				wash = Y.wash.height,
			}
			for name, kind in WorldConfig.Lights.kinds do
				-- what reaches the road right under it
				strongestLamp = math.max(strongestLamp, kind.brightness * (1 - height[name] / kind.range) ^ 2)
			end
			print(
				string.format(
					"light hierarchy (offline model): wash %.2f, low beam at half range %.2f, lamp on the road %.2f, tail %.1f",
					washLevel,
					headLevel,
					strongestLamp,
					L.tail.brightness
				)
			)
			expect(headLevel).toBeGreaterOrEqual(2 * washLevel)
			expect(headLevel).toBeGreaterOrEqual(1.5 * strongestLamp)
			expect(L.tail.brightness).toBeGreaterOrEqual(3 * strongestLamp)
		end)

		t.it("never sets Ambient above OutdoorAmbient in any lighting key", function()
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			for _, key in Environment.KEYS do
				local p = key.p
				for _, channel in { "R", "G", "B" } do
					if p.ambient[channel] > p.outdoor[channel] + 1e-6 then
						error(`key {key.name} at {key.t}: Ambient.{channel} above OutdoorAmbient`)
					end
				end
			end
			local NL = WorldConfig.NightLook
			expect(NL.tunnelAmbient.G).toBeLessOrEqual(NL.outdoorAmbient.G)
		end)

		t.it("keeps night ground and road albedo in the midtones (>= 50 sRGB on the brightest channel)", function()
			local function brightest(c)
				return math.max(c.R, c.G, c.B) * 255
			end
			expect(brightest(WorldConfig.NightLook.groundNight)).toBeGreaterOrEqual(50)
			expect(brightest(WorldConfig.Colors.Asphalt)).toBeGreaterOrEqual(50)
		end)
	end)

	t.describe("rain in the light", function()
		local LitRain, owner, lamps

		local function setup()
			LitRain = env.require(CONTROLLERS .. "Environment/LitRain")
			owner = {
				Add = function(_self, item)
					return item
				end,
			}
			-- camera at the origin looking down -Z
			env.workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.new(0, 10, -100))
			lamps = {}
			for index, z in { -40, -90, -140, -190, -260, 30, -60 } do
				local x = if index == 7 then 30 else 0
				table.insert(lamps, { position = Vector3.new(x, 26, z), roadY = 0, kind = "sodium" })
			end
		end

		local function car(position, look)
			local model = Instance.new("Model")
			local root = Instance.new("Part")
			root.Size = Vector3.new(6, 4, 18)
			root.CFrame = CFrame.lookAt(position, position + look)
			root.AssemblyLinearVelocity = Vector3.zero
			root.Parent = model
			model.PrimaryPart = root
			model.Parent = env.workspace
			return model
		end

		local function emitter(name)
			local part = env.workspace:FindFirstChild(name)
			return part and part:FindFirstChildWhichIsA("ParticleEmitter")
		end

		t.it("puts self-lit streaks in the headlight pool, ending at the road", function()
			setup()
			local H = WorldConfig.LitRain.head
			local model = car(Vector3.new(0, 2, 0), Vector3.new(0, 0, -1))
			LitRain.update(1, Vector3.zero, 0.1, false, true, lamps, model, owner)
			local e = emitter("LocalRainLit")
			expect(e).toBeTruthy()
			expect(e.Rate).toBe(H.rate)
			expect(e.LightInfluence).toBe(0)
			expect(e.Brightness).toBeNear(H.brightness, 1e-4)
			local part = env.workspace:FindFirstChild("LocalRainLit")
			-- ahead of the nose, inside the headlight pool (VehicleLooks low beam range)
			local VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
			local ahead = -part.CFrame.Position.Z
			expect(ahead - H.box.Z / 2).toBeGreaterOrEqual(VehicleLooks.Camera.reference.length / 2 - 2)
			expect(ahead + H.box.Z / 2).toBeLessOrEqual(
				VehicleLooks.Camera.reference.length / 2 + VehicleLooks.Lights.head.low.range + 2
			)
			-- streaks fall from the box to about the road (car pivot - ~1)
			local fall = part.CFrame.Position.Y - 1
			expect(e.Lifetime.Max * e.Speed.Min).toBeNear(fall, 0.5)
			expect(e.Squash.Keypoints[1].Value).toBeLessThan(0)
			print(
				string.format(
					"lit rain: headlight box %.0f-%.0f studs ahead of the car centre, %d streaks/s, ~%.0f live",
					ahead - H.box.Z / 2,
					ahead + H.box.Z / 2,
					e.Rate,
					e.Rate * (e.Lifetime.Min + e.Lifetime.Max) / 2
				)
			)
		end)

		t.it("rains under the nearest lamps ahead, in the lamp colour, sized from the lamp height", function()
			setup()
			local P = WorldConfig.LitRain.lamp
			LitRain.update(0.5, Vector3.new(3, 0, 0), 1, false, true, lamps, nil, owner)
			local head, lampCount = LitRain.active()
			expect(head).toBe(false) -- no car, no headlight pool
			expect(lampCount).toBe(P.count)
			local zs = {}
			for _, part in env.workspace:GetChildren() do
				if part.Name == "LampRain" then
					local e = part:FindFirstChildWhichIsA("ParticleEmitter")
					if e.Rate > 0 then
						table.insert(zs, part.CFrame.Position.Z)
						expect(e.Rate).toBe(math.floor(0.5 * P.rate))
						expect(e.LightInfluence).toBe(0)
						expect(e.Color.Keypoints[1].Value).toEqual(WorldConfig.Lights.kinds.sodium.light)
						-- from just under the lens to the road
						expect(e.Lifetime.Max * e.Speed.Min).toBeNear(part.CFrame.Position.Y - 0, 0.5)
					end
				end
			end
			table.sort(zs, function(a, b)
				return a > b
			end)
			-- nearest four not behind the camera: -40, -60 (off to the side), -90, -140
			expect(zs).toEqual({ -40, -60, -90, -140 })
		end)

		t.it("stays off by day, follows graphicsLow, and stops when the rain stops", function()
			setup()
			local model = car(Vector3.new(0, 2, 0), Vector3.new(0, 0, -1))
			LitRain.update(1, Vector3.zero, 1, false, false, lamps, model, owner)
			local head, lampCount = LitRain.active()
			expect(head).toBe(false)
			expect(lampCount).toBe(0)
			LitRain.update(1, Vector3.zero, 1, true, true, lamps, model, owner)
			head, lampCount = LitRain.active()
			expect(head).toBe(true)
			expect(lampCount).toBe(WorldConfig.LitRain.lamp.lowCount)
			expect(emitter("LocalRainLit").Rate).toBe(WorldConfig.LitRain.head.lowRate)
			LitRain.update(0, Vector3.zero, 0.1, false, true, lamps, model, owner)
			head, lampCount = LitRain.active()
			expect(head).toBe(false)
			expect(lampCount).toBe(0)
		end)

		t.it("runs from the controller at night in rain without errors", function()
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			env.workspace:SetAttribute("Weather", "rain")
			env.workspace:SetAttribute("Wetness", 1)
			Controller:Init()
			Controller:Start()
			for step = 1, 30 do
				Controller.update(Environment.serverTimeFor(23) + step * 0.1, 0.5)
			end
			expect(env.workspace:FindFirstChild("LocalRain")).toBeTruthy()
			expect(env.errors()).toEqual({})
		end)
	end)

	t.describe("uploaded asphalt", function()
		local AssetRegistry, RoadGrain, RoadMaterial, MaterialService

		local function setup()
			AssetRegistry = env.require("ReplicatedStorage/Shared/Config/AssetRegistry")
			RoadGrain = env.require(CONTROLLERS .. "Environment/RoadGrain")
			RoadMaterial = env.require(CONTROLLERS .. "Environment/RoadMaterial")
			MaterialService = env.game:GetService("MaterialService")
			table.clear(AssetRegistry.Images) -- each test uploads what it needs
			withoutVariants()
		end

		t.it("has an uploaded id for every texture the world asks for", function()
			local Images = env.require("ReplicatedStorage/Shared/Config/AssetRegistry").Images
			local wanted = { WorldConfig.RoadGrain.asphalt.dry, WorldConfig.RoadGrain.asphalt.wet }
			for _, texture in WorldConfig.Facades.textures do
				for _, suffix in { "", "_night", "_night_cool" } do
					table.insert(wanted, texture.atlas .. suffix)
				end
			end
			for _, name in wanted do
				expect(string.match(tostring(Images[name]), "^rbxassetid://%d+$")).toBeTruthy()
			end
		end)

		t.it("falls back to the noise layers without ids, and fades the speckle when wet", function()
			setup()
			local G = WorldConfig.RoadGrain
			local dry = RoadGrain.layersFor(0, false, false)
			expect(#dry).toBe(#G.layers)
			expect(dry[1].texture).toBe(G.texture)
			expect(dry[1].transparency).toBe(G.layers[1].transparency)
			local wet = RoadGrain.layersFor(1, false, false)
			expect(wet[1].transparency).toBe(G.wetSpeckle)
			expect(wet[2].transparency).toBe(G.layers[2].transparency)
			expect(#RoadGrain.layersFor(0, true, false)).toBe(1)
		end)

		t.it("uses the uploaded asphalt texture when its id exists, with the dry/wet switch", function()
			setup()
			local G = WorldConfig.RoadGrain
			AssetRegistry.Images[G.asphalt.dry] = "rbxassetid://1001"
			local dry = RoadGrain.layersFor(0, false, false)
			expect(#dry).toBe(1)
			expect(dry[1].texture).toBe("rbxassetid://1001")
			expect(dry[1].studsPerTile).toBe(24)
			-- wet without a wet id keeps the dry texture
			expect(RoadGrain.layersFor(1, false, false)[1].texture).toBe("rbxassetid://1001")
			AssetRegistry.Images[G.asphalt.wet] = "rbxassetid://1002"
			expect(RoadGrain.layersFor(1, false, false)[1].texture).toBe("rbxassetid://1002")
			expect(RoadGrain.layersFor(G.wetFrom - 0.01, false, false)[1].texture).toBe("rbxassetid://1001")
			-- on the road parts through the controller
			local part = road(0)
			env.workspace.CurrentCamera.CFrame = CFrame.new(0, 6, 0)
			Controller:Init()
			Controller:Start()
			Controller.update(0, 0.6)
			local textures = grainOf(part)
			expect(#textures).toBe(1)
			expect(textures[1].Texture).toBe("rbxassetid://1001")
			env.workspace:SetAttribute("Wetness", 1)
			Controller.update(1, 0.6)
			textures = grainOf(part)
			expect(#textures).toBe(1)
			expect(textures[1].Texture).toBe("rbxassetid://1002")
			expect(env.errors()).toEqual({})
		end)

		t.it("switches the Asphalt override between the dry and wet MaterialVariants only when they exist", function()
			setup()
			local M = WorldConfig.RoadMaterial
			local Asphalt = Enum.Material.Asphalt
			RoadMaterial.update(1)
			expect(RoadMaterial.active()).toBe(false)
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe("Asphalt")
			local dry = Instance.new("MaterialVariant")
			dry.Name = M.dry
			dry.BaseMaterial = Asphalt
			dry.Parent = MaterialService
			RoadMaterial.update(1) -- no wet variant: stays dry
			expect(RoadMaterial.active()).toBe(true)
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe(M.dry)
			local wet = Instance.new("MaterialVariant")
			wet.Name = M.wet
			wet.BaseMaterial = Asphalt
			wet.Parent = MaterialService
			RoadMaterial.update(0)
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe(M.dry)
			RoadMaterial.update(M.wetFrom)
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe(M.wet)
			RoadMaterial.update((M.wetFrom + M.dryBelow) / 2) -- hysteresis: stays wet
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe(M.wet)
			RoadMaterial.update(M.dryBelow - 0.01)
			expect(MaterialService:GetBaseMaterialOverride(Asphalt)).toBe(M.dry)
			-- with the variant in use the grain draws no overlays
			expect(#RoadGrain.layersFor(0, false, true)).toBe(0)
		end)
	end)
end
