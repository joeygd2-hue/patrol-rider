-- EnvironmentController: local traffic lights, street lights, windows and weather.

return function(t)
	local expect = t.expect
	local env, Controller, WorldData, WorldConfig, GameConfig, CollectionService, Instance, Vector3, Enum

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 900)
		env.require("ReplicatedStorage/Shared/Progression/SettingsSchema").specs.sky.default = "live" -- the server's day, not a picked sky
		Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/EnvironmentController")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
		CollectionService = env.game:GetService("CollectionService")
		Instance = env.roblox.Instance
		Vector3 = env.roblox.Vector3
		Enum = env.roblox.Enum
	end)

	local function lamp(name, parent)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = Vector3.new(1, 1, 1)
		part.Parent = parent
		return part
	end

	local function trafficLight(signalId, group)
		local model = Instance.new("Model")
		model.Name = "TrafficLight"
		model:SetAttribute("SignalId", signalId)
		model:SetAttribute("SignalGroup", group)
		for _, name in { "Red", "Yellow", "Green" } do
			lamp(name, model)
		end
		model.Parent = env.workspace
		return model
	end

	-- tag an instance and fire the added signal the way streaming-in would
	local function tag(instance, name)
		instance:AddTag(name)
		CollectionService:GetInstanceAddedSignal(name):Fire(instance)
	end

	local function lit(model)
		local on = {}
		for _, name in { "Red", "Yellow", "Green" } do
			if model[name].Material == Enum.Material.Neon then
				table.insert(on, name)
			end
		end
		return table.concat(on, ",")
	end

	t.it("drives traffic-light lamps from the shared signal clock, including streamed-in lights", function()
		local graph = WorldData.get().graph
		local early = trafficLight(1, 1)
		tag(early, GameConfig.Tags.TrafficLight)
		Controller:Init()
		Controller:Start()
		local late = trafficLight(1, 2)
		tag(late, GameConfig.Tags.TrafficLight) -- streams in after Start
		local checked = 0
		for time = 0, 120, 0.7 do
			Controller.update(time, 0.2)
			local expected1 = graph:signalState(1, 1, time)
			local expected2 = graph:signalState(1, 2, time)
			local name = { green = "Green", yellow = "Yellow", red = "Red" }
			expect(lit(early)).toBe(name[expected1])
			expect(lit(late)).toBe(name[expected2])
			expect(lit(early) == "Green" and lit(late) == "Green").toBe(false)
			checked += 1
		end
		expect(checked).toBeGreaterThan(100)
		-- streamed out: no errors when the model disappears
		late:RemoveTag(GameConfig.Tags.TrafficLight)
		CollectionService:GetInstanceRemovedSignal(GameConfig.Tags.TrafficLight):Fire(late)
		late.Parent = nil
		Controller.update(200, 0.2)
		expect(env.errors()).toEqual({})
	end)

	t.it("switches street lights and windows at dusk and dawn", function()
		local head = lamp("LampHead", env.workspace)
		local spot = Instance.new("SpotLight")
		spot.Enabled = false
		spot.Parent = head
		tag(head, GameConfig.Tags.StreetLight)
		local band = lamp("Windows", env.workspace)
		tag(band, WorldConfig.Tags.Window)
		local white = lamp("CatsEye", env.workspace)
		white:SetAttribute("CatsEye", "white")
		tag(white, WorldConfig.Tags.CatsEye)
		local amber = lamp("CatsEye", env.workspace)
		amber:SetAttribute("CatsEye", "amber")
		tag(amber, WorldConfig.Tags.CatsEye)
		local flood = lamp("SignFlood", env.workspace)
		local floodLight = Instance.new("SpotLight")
		floodLight.Enabled = false
		floodLight.Parent = flood
		tag(flood, WorldConfig.Tags.SignFlood)
		Controller:Init()
		Controller:Start()
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local function timeFor(clock)
			return Environment.serverTimeFor(clock)
		end
		Controller.update(timeFor(23), 1.1)
		expect(Controller.isNight()).toBe(true)
		expect(spot.Enabled).toBe(true)
		expect(head.Material).toBe(Enum.Material.Neon)
		-- windows: the deterministic lit subset decides
		local lit = Environment.windowState(band.CFrame.Position, 23)
		expect(band.Material).toBe(if lit then Enum.Material.Neon else Enum.Material.Glass)
		expect(white.Material).toBe(Enum.Material.Neon)
		expect(floodLight.Enabled).toBe(true)
		expect(white.Color).toEqual(WorldConfig.CatsEyes.white.night)
		expect(amber.Color).toEqual(WorldConfig.CatsEyes.amber.night)
		-- reflectors stay dim (colour value <= 160, note 12)
		expect(math.max(white.Color.R, white.Color.G, white.Color.B) * 255).toBeLessOrEqual(160.5)
		Controller.update(timeFor(12), 1.1)
		expect(Controller.isNight()).toBe(false)
		expect(spot.Enabled).toBe(false)
		expect(band.Material).toBe(Enum.Material.Glass)
		expect(white.Material).toBe(Enum.Material.SmoothPlastic)
		expect(floodLight.Enabled).toBe(false)
		expect(amber.Color).toEqual(WorldConfig.CatsEyes.amber.day)
		Controller.update(timeFor(20), 1.1)
		expect(spot.Enabled).toBe(true)
		local lighting = env.game:GetService("Lighting")
		expect(lighting.ClockTime).toBeNear(20, 1e-3)
	end)

	t.it("blends weather visuals and rains around the camera", function()
		local lighting = env.game:GetService("Lighting")
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Parent = lighting
		Controller:Init()
		Controller:Start()
		env.workspace:SetAttribute("Weather", "rain")
		env.workspace:SetAttribute("Wetness", 0.5)
		for step = 1, 300 do
			Controller.update(step * 0.1, 0.1)
		end
		expect(atmosphere.Density).toBeGreaterThan(0.38)
		local rain = env.workspace:FindFirstChild("LocalRain")
		expect(rain).toBeTruthy()
		expect(rain.Rain.Rate).toBeGreaterThan(100)
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local rainDensity = atmosphere.Density
		env.workspace:SetAttribute("Weather", "clear")
		for step = 301, 700 do
			Controller.update(step * 0.1, 0.1)
		end
		expect(rain.Rain.Rate).toBe(0)
		-- settled on the clear look for the current clock (8 s blend, 40 s elapsed)
		local clearTarget = Environment.lightingFor(Environment.clockAt(70), "clear")
		expect(atmosphere.Density).toBeNear(clearTarget.atmoDensity, 0.01)
		expect(atmosphere.Density).toBeLessThan(rainDensity - 0.05)
		expect(env.errors()).toEqual({})
	end)

	t.it("applies every lighting preset field and eases into weather changes", function()
		local lighting = env.game:GetService("Lighting")
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local parts = {}
		for className, name in
			{
				Atmosphere = "Atmosphere",
				BloomEffect = "Bloom",
				ColorCorrectionEffect = "Grade",
				SunRaysEffect = "SunRays",
				Sky = "Sky",
			}
		do
			local object = Instance.new(className)
			object.Name = name
			object.Parent = lighting
			parts[name] = object
		end
		local clouds = Instance.new("Clouds")
		clouds.Parent = env.workspace.Terrain
		Controller:Init()
		Controller:Start()
		env.workspace:SetAttribute("Weather", "clear")
		Controller.update(Environment.serverTimeFor(16.8), 0.1)
		local want = Environment.lightingFor(16.8, "clear")
		-- first update snaps to the preset (no fade from engine defaults)
		expect(lighting.Brightness).toBeNear(want.brightness, 1e-6)
		expect(lighting.ExposureCompensation).toBeNear(want.exposure, 1e-6)
		expect(lighting.EnvironmentDiffuseScale).toBeNear(want.diffuse, 1e-6)
		expect(lighting.EnvironmentSpecularScale).toBeNear(1, 1e-6)
		expect(lighting.OutdoorAmbient.R).toBeNear(want.outdoor.R, 1e-4)
		expect(lighting.Ambient.B).toBeNear(want.ambient.B, 1e-4)
		expect(lighting.ColorShift_Top.G).toBeNear(want.shiftTop.G, 1e-4)
		expect(parts.Atmosphere.Offset).toBeNear(want.atmoOffset, 1e-6)
		expect(parts.Atmosphere.Glare).toBeNear(want.atmoGlare, 1e-6)
		expect(parts.Atmosphere.Color.G).toBeNear(want.atmoColor.G, 1e-4)
		expect(parts.Atmosphere.Decay.B).toBeNear(want.atmoDecay.B, 1e-4)
		expect(parts.Atmosphere.StartDistance).toBeNear(60, 1e-6)
		expect(parts.Bloom.Threshold).toBeNear(want.bloomThreshold, 1e-6)
		expect(parts.Bloom.Size).toBeNear(want.bloomSize, 1e-6)
		expect(parts.Grade.Contrast).toBeNear(want.ccContrast, 1e-6)
		expect(parts.Grade.TintColor.B).toBeNear(want.ccTint.B, 1e-4)
		expect(parts.SunRays.Intensity).toBeNear(want.sunRays, 1e-6)
		expect(clouds.Color.R).toBeNear(want.cloudColor.R, 1e-4)
		expect(clouds.Density).toBeNear(want.cloudDensity, 1e-6)
		expect(parts.Sky.StarCount).toBe(2000)
		-- weather change eases in: halfway-ish after one blend time, settled after five
		env.workspace:SetAttribute("Weather", "fog")
		local base = Environment.serverTimeFor(16.8)
		for step = 1, 80 do
			Controller.update(base + step * 0.1, 0.1)
		end
		local fogDensity = Environment.lightingFor(Environment.clockAt(base + 8), "fog").atmoDensity
		expect(parts.Atmosphere.Density).toBeBetween(want.atmoDensity + 0.05, fogDensity - 0.02)
		for step = 81, 400 do
			Controller.update(base + step * 0.1, 0.1)
		end
		expect(parts.Atmosphere.Density).toBeNear(0.6, 0.01)
		expect(parts.Atmosphere.StartDistance).toBeLessThan(2)
		expect(parts.Sky.StarCount).toBe(0)
		expect(env.errors()).toEqual({})
	end)

	t.it("enables only the nearest street lights within range, never more than the cap", function()
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local CFrame = env.roblox.CFrame
		local LIGHTS = WorldConfig.Lights
		local heads = {}
		for index = 1, 300 do
			local head = lamp("LampHead", env.workspace)
			head.CFrame = CFrame.new(index * 7, 30, (index % 5) * 3)
			head:SetAttribute("Lamp", if index % 2 == 0 then "led" else "sodium")
			local spot = Instance.new("SpotLight")
			spot.Enabled = true -- built off; the controller must take control
			spot.Parent = head
			tag(head, GameConfig.Tags.StreetLight)
			table.insert(heads, head)
		end
		Controller:Init()
		Controller:Start()
		local camera = env.workspace.CurrentCamera
		local function check(origin)
			camera.CFrame = CFrame.new(origin)
			Controller.update(Environment.serverTimeFor(23), 0.3)
			local enabled, worstOn, bestOff = 0, 0, math.huge
			for _, head in heads do
				local offset = head.CFrame.Position - origin
				local d = offset.Magnitude
				local ahead = offset:Dot(camera.CFrame.LookVector) >= -LIGHTS.behind
				if head.SpotLight.Enabled then
					enabled += 1
					worstOn = math.max(worstOn, d)
					expect(d).toBeLessOrEqual(LIGHTS.maxDistance)
					expect(ahead).toBe(true)
				elseif d <= LIGHTS.maxDistance and ahead then
					bestOff = math.min(bestOff, d)
				end
			end
			expect(enabled).toBeLessOrEqual(LIGHTS.maxActive)
			expect(worstOn).toBeLessOrEqual(bestOff) -- nearest first
			expect(Controller.activeStreetLights()).toBe(enabled)
			return enabled
		end
		expect(check(Vector3.new(0, 10, 0))).toBe(LIGHTS.maxActive)
		expect(check(Vector3.new(1050, 10, 0))).toBe(LIGHTS.maxActive)
		-- near the far end fewer lamps are in range than the cap
		local edge = check(Vector3.new(2500, 10, 0))
		expect(edge).toBeGreaterThan(0)
		expect(edge).toBeLessOrEqual(LIGHTS.maxActive)
		-- far away: nothing in range
		expect(check(Vector3.new(0, 10, 9000))).toBe(0)
		-- lenses glow at night with their kind's colour
		expect(heads[1].Material).toBe(Enum.Material.Neon)
		expect(heads[1].Color).toEqual(LIGHTS.kinds.sodium.lens)
		expect(heads[2].Color).toEqual(LIGHTS.kinds.led.lens)
		-- a lamp streaming out is dropped without errors
		local gone = heads[3]
		gone:RemoveTag(GameConfig.Tags.StreetLight)
		CollectionService:GetInstanceRemovedSignal(GameConfig.Tags.StreetLight):Fire(gone)
		gone.Parent = nil
		table.remove(heads, 3)
		expect(check(Vector3.new(0, 10, 0))).toBe(LIGHTS.maxActive)
		-- facing down the row: the lamps left behind go dark, the road ahead stays lit
		local eye = Vector3.new(700, 10, 0)
		camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(1, 0, 0))
		Controller.update(Environment.serverTimeFor(23), 0.3)
		for _, head in heads do
			if head.CFrame.Position.X < eye.X - LIGHTS.behind - 1 then
				expect(head.SpotLight.Enabled).toBe(false)
			end
		end
		expect(Controller.activeStreetLights()).toBe(LIGHTS.maxActive)
		-- graphicsLow: only the few lamps round the car, lenses still lit
		local ProfileController = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
		ProfileController.getSetting = function(key)
			return key == "graphicsLow"
		end
		expect(check(Vector3.new(0, 10, 0))).toBe(LIGHTS.lowMaxActive)
		expect(heads[1].Material).toBe(Enum.Material.Neon)
		ProfileController.getSetting = function()
			return nil
		end
		-- by day: everything off
		camera.CFrame = CFrame.new(0, 10, 0)
		Controller.update(Environment.serverTimeFor(12), 0.3)
		for _, head in heads do
			expect(head.SpotLight.Enabled).toBe(false)
		end
		expect(heads[1].Material).toBe(Enum.Material.SmoothPlastic)
		expect(heads[1].Color).toEqual(WorldConfig.Colors.LampOff)
		expect(env.errors()).toEqual({})
	end)

	t.it("lights a deterministic 25-55 % of windows at 21 h, 10-20 % at 3 h, with the colour mix", function()
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local CFrame = env.roblox.CFrame
		local bands = {}
		for index = 1, 1200 do
			local band = lamp("WindowCell", env.workspace)
			band.CFrame = CFrame.new((index % 40) * 37.5, 20 + (index // 40) * 12, (index // 40) * 23.25)
			tag(band, WorldConfig.Tags.Window)
			table.insert(bands, band)
		end
		Controller:Init()
		Controller:Start()
		local function ratioAt(clock)
			Controller.update(Environment.serverTimeFor(clock), WorldConfig.Windows.refresh + 0.01)
			local lit, colours = 0, { 0, 0, 0 }
			for _, band in bands do
				if band.Material == Enum.Material.Neon then
					lit += 1
					for index, colour in WorldConfig.Windows.colors do
						if band.Color == colour then
							colours[index] += 1
						end
					end
				end
			end
			return lit / #bands, colours, lit
		end
		local at21, colours, count = ratioAt(21)
		local at3 = ratioAt(3)
		local atNoon = ratioAt(12)
		print(
			string.format(
				"lit windows: 21 h %.3f, 3 h %.3f, noon %.3f; warm/cool/tv %d/%d/%d",
				at21,
				at3,
				atNoon,
				colours[1],
				colours[2],
				colours[3]
			)
		)
		expect(at21).toBeBetween(0.25, 0.55)
		expect(at3).toBeBetween(0.10, 0.20)
		expect(atNoon).toBe(0)
		expect(colours[1] / count).toBeBetween(0.6, 0.8)
		expect(colours[2] / count).toBeBetween(0.15, 0.35)
		expect(colours[3] / count).toBeBetween(0.01, 0.1)
		-- same answer on every peer: a second controller in a fresh client agrees
		local first = {}
		ratioAt(22)
		for index, band in bands do
			first[index] = band.Material
		end
		for index, band in bands do
			local want = Environment.windowState(band.CFrame.Position, 22)
			expect(first[index] == Enum.Material.Neon).toBe(want)
		end
		expect(env.errors()).toEqual({})
	end)

	t.it("blinks aviation beacons at 1 Hz at night only", function()
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local beacon = lamp("Beacon", env.workspace)
		tag(beacon, WorldConfig.Tags.Beacon)
		Controller:Init()
		Controller:Start()
		local base = Environment.serverTimeFor(23)
		base = math.floor(base) -- whole second: phase 0
		local pattern = {}
		for step = 0, 7 do
			local now = base + step * 0.25
			Controller.update(now, 0.25)
			expect(Environment.beaconOn(now)).toBe((step % 4) < 2)
			pattern[step + 1] = if beacon.Material == Enum.Material.Neon then "1" else "0"
		end
		expect(table.concat(pattern)).toBe("11001100")
		expect(beacon.Color).toEqual(WorldConfig.Windows.beaconOff)
		local noon = math.floor(Environment.serverTimeFor(12))
		Controller.update(noon, 0.3)
		Controller.update(noon + 0.1, 0.3)
		expect(beacon.Material).toBe(Enum.Material.SmoothPlastic)
		expect(env.errors()).toEqual({})
	end)

	t.it("culls tunnel PointLights to the nearest few and lifts exposure under a TunnelRoof", function()
		local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		local CFrame = env.roblox.CFrame
		local T = WorldConfig.Tunnel
		local lights = {}
		for index = 1, 80 do
			local part = lamp("TunnelLamp", env.workspace)
			part.CFrame = CFrame.new(0, 20, -index * 12)
			local light = Instance.new("PointLight")
			light.Enabled = false
			light.Parent = part
			tag(part, WorldConfig.Tags.TunnelLight)
			table.insert(lights, light)
		end
		local roof = lamp("TunnelRoof", env.workspace)
		Controller:Init()
		Controller:Start()
		local camera = env.workspace.CurrentCamera
		camera.CFrame = CFrame.new(0, 6, -480)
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
		local now = Environment.serverTimeFor(12) -- tunnels are lit by day too
		for step = 1, 40 do
			Controller.update(now + step * 0.1, 0.1)
		end
		local enabled = 0
		for index, light in lights do
			if light.Enabled then
				enabled += 1
				expect(math.abs(-index * 12 + 480)).toBeLessOrEqual(T.lightDistance)
			end
		end
		expect(enabled).toBe(T.maxLights)
		expect(Controller.activeTunnelLights()).toBe(T.maxLights)
		local lighting = env.game:GetService("Lighting")
		local preset = Controller.getLighting()
		expect(Controller.getTunnelBoost()).toBeGreaterThan(T.exposureBoost * 0.9)
		expect(lighting.ExposureCompensation).toBeNear(preset.exposure + Controller.getTunnelBoost(), 1e-6)
		-- leaving the tunnel: the boost eases back to 0
		inside = false
		for step = 41, 120 do
			Controller.update(now + step * 0.1, 0.1)
		end
		expect(Controller.getTunnelBoost()).toBeLessThan(0.01)
		expect(env.errors()).toEqual({})
	end)
end
