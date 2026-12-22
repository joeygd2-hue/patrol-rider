-- WorldService boot, lighting, clock, weather and collision groups; the pure
-- Environment module behind them.

return function(t)
	local expect = t.expect

	t.describe("WorldService", function()
		t.it("builds the world in chunks after boot and fires Ready once", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			local fired = 0
			WorldService.Ready:Connect(function()
				fired += 1
			end)
			env.advance(1 / 60, 2)
			expect(WorldService.isReady()).toBe(false)
			local world = env.workspace:FindFirstChild("World")
			expect(world).toBeTruthy()
			-- the character spawn exists from the first frames, and clients can read the progress
			expect(env.workspace:GetAttribute("WorldReady")).toBe(false)
			expect(env.workspace:GetAttribute("WorldProgress")).toBeLessThan(0.5)
			local spawnFound = false
			for _, descendant in world:GetDescendants() do
				if descendant:IsA("SpawnLocation") then
					spawnFound = true
				end
			end
			expect(spawnFound).toBe(true)
			local frames = 2
			while not WorldService.isReady() and frames < 200 do
				env.advance(1 / 60, 1)
				frames += 1
			end
			env.flush()
			print(string.format("world ready after %d frames", frames))
			expect(WorldService.isReady()).toBe(true)
			expect(fired).toBe(1)
			expect(env.workspace:GetAttribute("WorldReady")).toBe(true)
			expect(env.workspace:GetAttribute("WorldProgress")).toBe(1)
			expect(frames).toBeGreaterThan(20) -- really chunked
			local stats = WorldService.getBuildStats()
			expect(stats.Roads).toBeGreaterThan(0)
			env.advance(1 / 60, 30)
			expect(fired).toBe(1)
			expect(env.errors()).toEqual({})
			expect(env.workspace:FindFirstChild("Vehicles")).toBeTruthy()
		end)

		t.it("registers the collision groups and their matrix", function()
			local env = t.newEnv({ side = "server" })
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			WorldService:Init()
			local groups = GameConfig.CollisionGroups
			local ws = env.workspace
			for _, name in { groups.Vehicle, groups.VehicleDetail, groups.Traffic, groups.Character, groups.Sensor } do
				expect(ws:IsCollisionGroupRegistered(name)).toBe(true)
			end
			expect(ws:CollisionGroupsAreCollidable(groups.Vehicle, groups.Default)).toBe(true)
			expect(ws:CollisionGroupsAreCollidable(groups.Vehicle, groups.Traffic)).toBe(true)
			expect(ws:CollisionGroupsAreCollidable(groups.Vehicle, groups.Vehicle)).toBe(true)
			for _, other in
				{
					groups.Default,
					groups.Vehicle,
					groups.VehicleDetail,
					groups.Traffic,
					groups.Character,
					groups.Sensor,
				}
			do
				expect(ws:CollisionGroupsAreCollidable(groups.VehicleDetail, other)).toBe(false)
				expect(ws:CollisionGroupsAreCollidable(groups.Sensor, other)).toBe(false)
			end
		end)

		t.it("configures lighting with current APIs and publishes clock and weather", function()
			local env = t.newEnv({ side = "server" })
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			WorldService:Init()
			local lighting = env.game:GetService("Lighting")
			expect(lighting.GlobalShadows).toBe(true)
			for _, name in { "Atmosphere", "Sky", "Bloom", "Grade", "ToneMap", "SunRays" } do
				expect(lighting:FindFirstChild(name)).toBeTruthy()
			end
			expect(env.workspace.Terrain:FindFirstChild("Clouds")).toBeTruthy()
			local clock = env.workspace:GetAttribute("ClockTime")
			expect(clock).toBeBetween(0, 24)
			expect(env.workspace:GetAttribute("Weather")).toBe("clear")
			expect(env.workspace:GetAttribute("Wetness")).toBe(0)
			-- the published clock is the shared warped clock of server time
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			local before = WorldService.getClockTime()
			expect(before).toBeNear(Environment.clockAt(env.serverTime()), 1e-9)
			env.advance(WorldConfig.Time.DayLength / 24, 1)
			local after = WorldService.getClockTime()
			expect(after).toBeNear(Environment.clockAt(env.serverTime()), 1e-9)
			expect((after - before) % 24).toBeGreaterThan(0.2) -- an hour's worth of real time moves the clock
			WorldService.update(1.5)
			expect(env.workspace:GetAttribute("ClockTime")).toBeNear(after, 1e-6)
			expect(lighting.ClockTime).toBeNear(before, 1e-3) -- each client shows its own sky
		end)

		t.it("boots night-first lighting with the graphics-library values", function()
			local env = t.newEnv({ side = "server" })
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			local Enum = env.roblox.Enum
			WorldService:Init()
			local lighting = env.game:GetService("Lighting")
			-- night key: the lamps light the road (WorldConfig.NightLook)
			local look = env.require("ReplicatedStorage/Shared/Config/WorldConfig").NightLook
			expect(lighting.Brightness).toBeNear(look.moonBrightness, 1e-6)
			expect(lighting.EnvironmentSpecularScale).toBe(1)
			expect(lighting.EnvironmentDiffuseScale).toBeNear(look.skyDiffuse, 1e-6)
			expect(lighting.ExposureCompensation).toBeNear(look.exposure, 1e-6)
			expect(lighting.OutdoorAmbient.B).toBeNear(look.outdoorAmbient.B, 1e-4)
			-- a dark, near-neutral wash (measured in Studio, 2026-12-22): the
			-- colour comes from the lamps, a brighter wash turned the night grey
			local wash = lighting.OutdoorAmbient
			expect(math.max(wash.R, wash.G, wash.B) * 255).toBeBetween(40, 90)
			expect((math.max(wash.R, wash.G, wash.B) - math.min(wash.R, wash.G, wash.B)) * 255).toBeLessThan(12)
			local atmosphere = lighting.Atmosphere
			expect(atmosphere.Density).toBeNear(look.hazeDensity, 1e-6)
			expect(atmosphere.Offset).toBeNear(look.hazeOffset, 1e-6)
			expect(atmosphere.Haze).toBeNear(look.haze, 1e-6)
			expect(atmosphere.StartDistance).toBe(60)
			-- dark navy haze and sky: no bright horizon band (target 3)
			expect(math.max(atmosphere.Color.R, atmosphere.Color.G, atmosphere.Color.B) * 255).toBeLessThan(60)
			expect(atmosphere.Color.B).toBeGreaterThan(atmosphere.Color.R)
			expect(math.max(atmosphere.Decay.R, atmosphere.Decay.G, atmosphere.Decay.B) * 255).toBeLessThan(40)
			expect(lighting.Bloom.Threshold).toBeNear(look.bloomThreshold, 1e-6)
			expect(lighting.ToneMap.TonemapperPreset).toBe(Enum.TonemapperPreset.Default)
			expect(lighting.Sky.SunAngularSize).toBe(12)
			expect(lighting.Sky.MoonAngularSize).toBe(11)
			expect(lighting.Sky.StarCount).toBe(2000)
			local clouds = env.workspace.Terrain.Clouds
			expect(clouds.Color.R).toBeLessThan(0.5) -- no white clouds at night
			expect(env.workspace.GlobalWind.Magnitude).toBeGreaterThan(1)
			local terrain = env.workspace.Terrain
			expect(terrain.WaterReflectance).toBeNear(0.6, 1e-6)
			expect(terrain.WaterTransparency).toBeNear(0.3, 1e-6)
			expect(terrain.WaterWaveSize).toBeNear(0.15, 1e-6)
			expect(terrain.WaterWaveSpeed).toBeNear(6, 1e-6)
			expect(math.floor(terrain.WaterColor.B * 255 + 0.5)).toBe(64) -- night water
		end)

		t.it("turns on frustum streaming for every player", function()
			local env = t.newEnv({ side = "server" })
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			local early = env.addPlayer("Early", 11)
			WorldService:Init()
			local late = env.addPlayer("Late", 12)
			local Automatic = env.roblox.Enum.FrustumStreamingMode.Automatic
			expect(early.FrustumStreaming).toBe(Automatic)
			expect(late.FrustumStreaming).toBe(Automatic)
		end)

		t.it("returns spawns by id with the staging area as default", function()
			local env = t.newEnv({ side = "server" })
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			expect(WorldService.getSpawn().kind).toBe("Staging")
			expect(WorldService.getSpawn("nope").id).toBe("start")
			expect(WorldService.getSpawn("hq").kind).toBe("HQ")
			expect(WorldService.getSpawn("proving_grounds").kind).toBe("TestTrack")
			expect(#WorldService.getSpawns()).toBeGreaterThan(8)
		end)
	end)

	t.describe("Environment", function()
		t.it("derives the clock from server time and wraps at 24", function()
			local env = t.newEnv({ side = "server" })
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
			local day = WorldConfig.Time.DayLength
			expect(Environment.clockAt(0)).toBeNear(WorldConfig.Time.StartClock, 1e-9)
			expect(Environment.clockAt(day)).toBeNear(WorldConfig.Time.StartClock, 1e-6)
			for time = 0, day * 2, day / 37 do
				expect(Environment.clockAt(time)).toBeBetween(0, 24)
			end
			expect(Environment.isNight(23)).toBe(true)
			expect(Environment.isNight(3)).toBe(true)
			expect(Environment.isNight(12)).toBe(false)
		end)

		t.it("honours the Studio DebugClock and DebugWeather attributes", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			local names = GameConfig.DebugAttributes
			env.workspace:SetAttribute(names.Clock, 19.25)
			expect(Environment.clockAt(0)).toBe(19.25)
			expect(Environment.clockAt(12345)).toBe(19.25)
			env.workspace:SetAttribute(names.Weather, "rain")
			env.advance(1.1, 2)
			expect(env.workspace:GetAttribute("ClockTime")).toBeNear(19.25, 1e-6)
			expect(env.workspace:GetAttribute("Weather")).toBe("rain")
			expect(env.workspace:GetAttribute("Wetness")).toBe(1)
			env.workspace:SetAttribute(names.Weather, "not-a-state") -- ignored: normal cycle resumes
			env.workspace:SetAttribute(names.Clock, nil)
			env.advance(1.1, 2)
			expect(Environment.clockAt(0)).toBeNear(
				env.require("ReplicatedStorage/Shared/Config/WorldConfig").Time.StartClock,
				1e-9
			)
			expect(WorldService.getWeather()).toBe("rain") -- holds until its own timer runs out
		end)

		t.it("cycles through weather states deterministically and tracks wetness", function()
			local env = t.newEnv({ side = "server" })
			local Environment = env.require("ReplicatedStorage/Shared/World/Environment")
			local a = Environment.Weather.new(42)
			local b = Environment.Weather.new(42)
			local seen = {}
			local maxWet = 0
			local wetWhileDry = false
			for _ = 1, 6 * 3600 do
				a:step(1)
				b:step(1)
				expect(a.state).toBe(b.state)
				seen[a.state] = true
				maxWet = math.max(maxWet, a.wetness)
				expect(a.wetness).toBeBetween(0, 1)
				if a.state == "clear" and a.wetness > 0.999 then
					wetWhileDry = true
				end
			end
			for _, state in { "clear", "overcast", "rain", "fog" } do
				expect(seen[state]).toBe(true)
			end
			expect(maxWet).toBeGreaterThan(0.5)
			expect(wetWhileDry).toBe(false)
			local look = Environment.lookFor("fog", 12)
			expect(look.density).toBeGreaterThan(Environment.lookFor("clear", 12).density)
		end)
	end)
end
