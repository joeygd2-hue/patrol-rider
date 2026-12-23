-- Wet roads: quantised darkening, reflection streaks under lit sources,
-- rain/splash emitters (graphics notes 09, 16).

return function(t)
	local expect = t.expect

	t.describe("Environment wet helpers", function()
		t.it("quantises wetness, darkens colours and fades streaks with wetness", function()
			local env = t.newEnv({ side = "server" })
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			local Color3 = env.roblox.Color3
			expect(Environment.wetStep(0)).toBe(0)
			expect(Environment.wetStep(0.1)).toBe(0)
			expect(Environment.wetStep(0.13)).toBe(0.25)
			expect(Environment.wetStep(0.6)).toBe(0.5)
			expect(Environment.wetStep(0.9)).toBe(1)
			expect(Environment.wetStep(2)).toBe(1)
			local dry = WorldConfig.Colors.Asphalt
			local wet = Environment.wetColor(dry, WorldConfig.Wet.roadFactor, 1)
			-- wet = dry x roadFactor per channel (e.g. (84,84,88) x 0.58 -> (49,49,51))
			local factor = WorldConfig.Wet.roadFactor
			expect(wet.R).toBeNear(dry.R * factor, 1e-6)
			expect(wet.B).toBeNear(dry.B * factor, 1e-6)
			expect(wet.R).toBeLessThan(dry.R)
			expect(Environment.wetColor(dry, WorldConfig.Wet.roadFactor, 0)).toEqual(dry)
			local paint = Environment.wetColor(WorldConfig.Colors.Marking, WorldConfig.Wet.markingFactor, 1)
			expect(paint.R).toBeNear(WorldConfig.Colors.Marking.R * WorldConfig.Wet.markingFactor, 1e-6)
			expect(Environment.streakTransparency(0, 1)).toBe(1)
			expect(Environment.streakTransparency(0.04, 1)).toBe(1)
			-- transparency 1 - streakStrength x wetness x strength
			local strength = WorldConfig.Wet.streakStrength
			expect(Environment.streakTransparency(1, 1)).toBeNear(1 - strength, 1e-9)
			expect(Environment.streakTransparency(0.5, 1)).toBeNear(1 - strength / 2, 1e-9)
			expect(Color3).toBeTruthy()
		end)
	end)

	t.describe("WetRoadController", function()
		local env, Wet, Lights, WorldConfig, GameConfig, CollectionService, Instance, Vector3, CFrame, Enum, Environment, Color3

		t.beforeEach(function()
			env = t.newEnv({ side = "client" })
			env.addPlayer("Driver", 902)
			Wet = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/WetRoadController")
			Lights = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/EnvironmentController")
			WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			CollectionService = env.game:GetService("CollectionService")
			Instance = env.roblox.Instance
			Vector3 = env.roblox.Vector3
			CFrame = env.roblox.CFrame
			Enum = env.roblox.Enum
			Color3 = env.roblox.Color3
		end)

		local function part(name, cframe, color)
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored = true
			p.Size = Vector3.new(4, 1, 4)
			p.CFrame = cframe
			p.Color = color
			p.Parent = env.workspace
			return p
		end

		local function tag(instance, name)
			instance:AddTag(name)
			CollectionService:GetInstanceAddedSignal(name):Fire(instance)
		end

		t.it("darkens road surfaces and markings in steps, a capped number per frame", function()
			local roads, marks = {}, {}
			for index = 1, 700 do
				local road = part("Roads", CFrame.new(index * 5, 0, 0), WorldConfig.Colors.Asphalt)
				tag(road, WorldConfig.Tags.RoadSurface)
				table.insert(roads, road)
			end
			for index = 1, 100 do
				local mark = part("LaneDash", CFrame.new(index * 5, 0.1, 0), WorldConfig.Colors.Marking)
				tag(mark, WorldConfig.Tags.RoadMarking)
				table.insert(marks, mark)
			end
			Lights:Init()
			Lights:Start()
			Wet:Init()
			Wet:Start()
			env.workspace:SetAttribute("Wetness", 1)
			Wet.update(1 / 60)
			local changed = 0
			for _, road in roads do
				if road.Color ~= WorldConfig.Colors.Asphalt then
					changed += 1
				end
			end
			expect(changed).toBeLessOrEqual(WorldConfig.Wet.restylePerFrame) -- no 800-part burst
			for _ = 1, 5 do
				Wet.update(1 / 60)
			end
			local wetRoad = Environment.wetColor(WorldConfig.Colors.Asphalt, WorldConfig.Wet.roadFactor, 1)
			local wetMark = Environment.wetColor(WorldConfig.Colors.Marking, WorldConfig.Wet.markingFactor, 1)
			for _, road in roads do
				expect(road.Color).toEqual(wetRoad)
			end
			for _, mark in marks do
				expect(mark.Color).toEqual(wetMark)
			end
			-- a road part streaming in while wet arrives wet
			local late = part("Roads", CFrame.new(0, 0, 50), WorldConfig.Colors.Asphalt)
			tag(late, WorldConfig.Tags.RoadSurface)
			expect(late.Color).toEqual(wetRoad)
			-- drying back to half, then fully dry
			env.workspace:SetAttribute("Wetness", 0.5)
			for _ = 1, 5 do
				Wet.update(1 / 60)
			end
			expect(roads[1].Color).toEqual(
				Environment.wetColor(WorldConfig.Colors.Asphalt, WorldConfig.Wet.roadFactor, 0.5)
			)
			env.workspace:SetAttribute("Wetness", 0)
			for _ = 1, 5 do
				Wet.update(1 / 60)
			end
			expect(roads[1].Color).toEqual(WorldConfig.Colors.Asphalt)
			expect(env.errors()).toEqual({})
		end)

		t.it("lightens the road and its lines with the daylight of the sky shown, night stays", function()
			local DAY = WorldConfig.RoadDay
			local road = part("Roads", CFrame.new(0, 0, 0), WorldConfig.Colors.Asphalt)
			tag(road, WorldConfig.Tags.RoadSurface)
			local mark = part("LaneDash", CFrame.new(0, 0.1, 0), WorldConfig.Colors.Marking)
			tag(mark, WorldConfig.Tags.RoadMarking)
			local daylight = 1
			Lights.getLighting = function()
				return { daylight = daylight }
			end
			Wet:Start()
			local function settle()
				for _ = 1, 3 do
					Wet.update(1 / 60)
				end
			end
			settle()
			-- the warm light grey of the owner's recording, not the blue-black of the night
			local c = road.Color
			expect(c.R * 255).toBeBetween(105, 120)
			expect(c.R).toBeGreaterThan(c.B)
			expect(mark.Color.R / c.R).toBeGreaterThan(1.8) -- the lines still stand out
			daylight = 0.75 -- the sunset sky
			settle()
			expect(road.Color).toEqual(Environment.dayColor(WorldConfig.Colors.Asphalt, DAY.road, 0.75))
			env.workspace:SetAttribute("Wetness", 1)
			settle()
			expect(road.Color.R).toBeNear(
				WorldConfig.Colors.Asphalt.R * (1 + (DAY.road.X - 1) * 0.75) * WorldConfig.Wet.roadFactor,
				1e-3
			)
			env.workspace:SetAttribute("Wetness", 0)
			daylight = 0
			settle()
			expect(road.Color).toEqual(WorldConfig.Colors.Asphalt)
			expect(mark.Color).toEqual(WorldConfig.Colors.Marking)
			-- the texture over the nearest road follows the same steps
			local RoadGrain = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Environment/RoadGrain")
			local night, nightKey = RoadGrain.layersFor(0, false, false, 0)
			local noon, noonKey = RoadGrain.layersFor(0, false, false, 1)
			expect(nightKey).never.toBe(noonKey)
			expect(night[1].color).toEqual(WorldConfig.RoadGrain.asphalt.color)
			expect(night[1].transparency).toBe(WorldConfig.RoadGrain.asphalt.transparency)
			expect(noon[1].color.R).toBeNear(DAY.road.X, 1e-6)
			expect(noon[1].transparency).toBeNear(DAY.overlay, 1e-6)
			expect(env.errors()).toEqual({})
		end)

		t.it("lays reflection streaks under the nearest lit lamps ahead, toward the camera", function()
			env.require("ReplicatedStorage/Shared/Progression/SettingsSchema").specs.sky.default = "live" -- the server's day, not a picked sky
			-- 60 lamps along +Z every 12 studs, 24 studs above the road (y = 1)
			for index = 1, 60 do
				local head = part("LampHead", CFrame.new(10, 25, -index * 12), WorldConfig.Colors.LampOff)
				head:SetAttribute("Lamp", "sodium")
				head:SetAttribute("RoadY", 1)
				local spot = Instance.new("SpotLight")
				spot.Parent = head
				tag(head, GameConfig.Tags.StreetLight)
			end
			-- one lamp behind the camera must not get a streak
			local behind = part("LampHead", CFrame.new(10, 25, 200), WorldConfig.Colors.LampOff)
			behind:SetAttribute("RoadY", 1)
			tag(behind, GameConfig.Tags.StreetLight)
			Lights:Init()
			Lights:Start()
			Wet:Init()
			Wet:Start()
			local camera = env.workspace.CurrentCamera
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 6, 0), Vector3.new(0, 6, -100))
			local night = Environment.serverTimeFor(23)
			Lights.update(night, 0.3)
			expect(Lights.isNight()).toBe(true)
			env.workspace:SetAttribute("Wetness", 1)
			Wet.update(0.1)
			local visible = Wet.visibleStreaks()
			expect(visible).toBe(math.min(20, WorldConfig.Wet.streaks)) -- lamps within 250 studs ahead: 12..240
			local eye = camera.CFrame.Position
			local LAYERS = WorldConfig.Wet.streakLayers
			local shown = 0
			for _, streak in Wet.getStreaks() do
				expect(#streak.beams).toBe(#LAYERS)
				if streak.shown then
					shown += 1
					local foot, tip = streak.foot.WorldPosition, streak.tip.WorldPosition
					expect(foot.Y).toBeNear(1.06, 1e-3) -- lies on the road
					expect(tip.Y).toBeNear(1.06, 1e-3)
					expect(foot.Z).toBeLessThan(0) -- under a lamp ahead, never behind
					expect(foot.X).toBeNear(10, 1e-3)
					-- runs straight at the camera, past the point where a mirror shows the lamp, and stops before it
					local flat = Vector3.new(eye.X, foot.Y, eye.Z)
					expect((tip - foot).Unit:Dot((flat - foot).Unit)).toBeGreaterThan(0.999)
					local mirror = (flat - foot).Magnitude * 5 / (5 + 24)
					expect((flat - tip).Magnitude).toBeBetween(0.3 * mirror, 0.9 * mirror)
					for layer, beam in streak.beams do
						expect(beam.Enabled).toBe(true)
						expect(beam.FaceCamera).toBe(true)
						expect(beam.Width1).toBeLessThan(beam.Width0) -- never a slab in front of the car
						expect(beam.Width0).toBeLessOrEqual(WorldConfig.Wet.streakWidth[2] * LAYERS[1].width)
						expect(beam.Color.Keypoints[1].Value).toEqual(WorldConfig.Lights.kinds.sodium.lens)
						local keys = beam.Transparency.Keypoints
						expect(keys[1].Value).toBe(1) -- soft at both ends
						expect(keys[#keys].Value).toBe(1)
						expect(keys[3].Value).toBeNear(1 - WorldConfig.Wet.streakStrength * LAYERS[layer].share, 0.006)
					end
				end
			end
			expect(shown).toBe(visible)
			-- all layers together stay a sheen on the road
			local sum = 0
			for _, layer in LAYERS do
				sum += layer.share * WorldConfig.Wet.streakStrength
			end
			expect(sum).toBeBetween(0.25, 0.5)
			local holder = camera:FindFirstChild("WetReflections")
			expect(holder.CanCollide).toBe(false)
			expect(holder.CanQuery).toBe(false)
			expect(holder.Transparency).toBe(1)
			-- dry: everything hidden
			env.workspace:SetAttribute("Wetness", 0)
			Wet.update(0.1)
			expect(Wet.visibleStreaks()).toBe(0)
			for _, streak in Wet.getStreaks() do
				for _, beam in streak.beams do
					expect(beam.Enabled).toBe(false)
				end
			end
			-- graphicsLow: fewer streaks
			local ProfileController =
				env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
			ProfileController.getSetting = function(key)
				return key == "graphicsLow"
			end
			env.workspace:SetAttribute("Wetness", 1)
			Wet.update(0.2)
			expect(Wet.visibleStreaks()).toBe(WorldConfig.Wet.lowStreaks)
			expect(Wet.getStreaks()[1].beams[1].Enabled).toBe(true)
			expect(Wet.getStreaks()[1].beams[#LAYERS].Enabled).toBe(false) -- and fewer beams in each
			expect(env.errors()).toEqual({})
		end)

		t.it("streaks lit WetReflect parts (vehicle lamps) by day too", function()
			local world = Instance.new("Folder")
			world.Name = GameConfig.Folders.World
			world.Parent = env.workspace
			local tail = part("TailLamp", CFrame.new(0, 3, -40), Color3.fromRGB(255, 30, 20))
			tail.Material = Enum.Material.Neon
			tag(tail, WorldConfig.Tags.WetReflect)
			local off = part("TailLamp", CFrame.new(4, 3, -40), Color3.fromRGB(90, 10, 10))
			tag(off, WorldConfig.Tags.WetReflect) -- not Neon: unlit, no streak
			Lights:Init()
			Lights:Start()
			Wet:Init()
			Wet:Start()
			env.workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 6, 0), Vector3.new(0, 6, -100))
			Lights.update(Environment.serverTimeFor(12), 0.3)
			env.workspace:SetAttribute("Wetness", 0.8)
			Wet.update(0.1)
			expect(Wet.visibleStreaks()).toBe(1)
			local shown
			for _, streak in Wet.getStreaks() do
				if streak.shown then
					shown = streak
				end
			end
			expect(shown.color).toEqual(tail.Color)
			expect(shown.foot.WorldPosition.Y).toBeNear(0.06, 1e-3) -- harness ground plane at y = 0
			local alpha = 1 - Environment.streakTransparency(0.8, 0.8)
			local share = WorldConfig.Wet.streakLayers[1].share
			expect(shown.beams[1].Transparency.Keypoints[3].Value).toBeNear(1 - alpha * share, 0.006)
			expect(env.errors()).toEqual({})
		end)

		t.it(
			"rains near and far streaks (near only on graphicsLow), led ahead of a moving camera, with splashes",
			function()
				Lights:Init()
				Lights:Start()
				env.workspace:SetAttribute("Weather", "rain")
				env.workspace:SetAttribute("Wetness", 1)
				local camera = env.workspace.CurrentCamera
				local base = Environment.serverTimeFor(23)
				for step = 1, 200 do
					camera.CFrame = CFrame.new(0, 10, -step * 30) -- 300 studs/s north at 0.1 s steps
					Lights.update(base + step * 0.1, 0.1)
				end
				local rain = env.workspace:FindFirstChild("LocalRain")
				expect(rain.Rain.Rate).toBe(WorldConfig.Rain.rate)
				expect(rain.Rain.Texture).toBe(WorldConfig.Rain.texture)
				-- VelocityParallel streaks stretch with NEGATIVE squash (particle docs)
				expect(rain.Rain.Squash.Keypoints[1].Value).toBeNear(WorldConfig.Rain.squash, 1e-6)
				expect(WorldConfig.Rain.squash).toBeLessThan(0)
				expect(WorldConfig.Rain.rate).toBeLessOrEqual(400) -- engine cap per emitter
				local far = env.workspace:FindFirstChild("LocalRainFar")
				expect(far.Rain.Rate).toBe(math.floor(WorldConfig.Rain.rate * WorldConfig.Rain.farShare))
				expect(far.CFrame.Position.Z).toBeLessThan(rain.CFrame.Position.Z - 20) -- further ahead (north)
				expect(rain.Rain.LightInfluence).toBe(1)
				-- emitter sits ahead of the camera by velocity x lead
				local lead = rain.CFrame.Position.Z - camera.CFrame.Position.Z
				expect(lead).toBeNear(-300 * WorldConfig.Rain.lead, 1)
				local splash = env.workspace:FindFirstChild("LocalSplash")
				expect(splash.Splash.Rate).toBe(WorldConfig.Rain.splashRate)
				expect(splash.CFrame.Position.Y).toBeNear(0.2, 1e-3) -- on the road (harness ground at 0)
				local ProfileController =
					env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
				ProfileController.getSetting = function(key)
					return key == "graphicsLow"
				end
				Lights.update(base + 30, 1.1)
				Lights.update(base + 30.1, 0.1)
				expect(rain.Rain.Rate).toBe(WorldConfig.Rain.lowRate)
				expect(WorldConfig.Rain.lowRate).toBeLessOrEqual(100) -- phone cap
				expect(far.Rain.Rate).toBe(0)
				expect(splash.Splash.Rate).toBe(0)
				expect(env.errors()).toEqual({})
			end
		)
	end)
end
