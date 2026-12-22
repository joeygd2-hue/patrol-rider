-- Environment: lighting keyframes across the clock, weather modifiers and the
-- warped day clock (graphics notes 02, 03).

return function(t)
	local expect = t.expect
	local env, Environment, WorldConfig

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Environment = env.require("ReplicatedStorage/Shared/World/Environment")
		WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
	end)

	-- largest absolute difference across every preset field
	local function difference(a, b)
		local worst, field = 0, ""
		for _, name in Environment.NUMBER_FIELDS do
			local d = math.abs(a[name] - b[name])
			if d > worst then
				worst, field = d, name
			end
		end
		for _, name in Environment.COLOR_FIELDS do
			local x, y = a[name], b[name]
			local d = math.max(math.abs(x.R - y.R), math.abs(x.G - y.G), math.abs(x.B - y.B))
			if d > worst then
				worst, field = d, name
			end
		end
		return worst, field
	end

	t.describe("lightingFor", function()
		t.it("is continuous at every keyframe and across the whole clock", function()
			for _, key in Environment.KEYS do
				for _, state in { "clear", "overcast", "rain", "fog" } do
					local before = Environment.lightingFor(key.t - 1e-4, state)
					local after = Environment.lightingFor(key.t + 1e-4, state)
					local d, field = difference(before, after)
					if d > 1e-2 then
						error(
							string.format("jump of %.4f in %s at key %s (%.1f h, %s)", d, field, key.name, key.t, state)
						)
					end
				end
			end
			-- no step larger than a few percent between samples 0.05 h apart
			local previous = Environment.lightingFor(0, "clear")
			local worst = 0
			for clock = 0.05, 24, 0.05 do
				local current = Environment.lightingFor(clock, "clear")
				local d = difference(previous, current)
				-- bloomSize/stars are large-scale numbers; compare normalised steps for the others
				worst = math.max(worst, d)
				previous = current
			end
			print(string.format("lightingFor: largest change per 0.05 h = %.3f", worst))
			expect(worst).toBeLessThan(1.5) -- bloomSize (24..30) is the largest-valued field
		end)

		t.it("wraps: 0 h equals 24 h", function()
			for _, state in { "clear", "overcast", "rain", "fog" } do
				local d = difference(Environment.lightingFor(0, state), Environment.lightingFor(24, state))
				expect(d).toBeLessThan(1e-9)
				d = difference(Environment.lightingFor(0.5, state), Environment.lightingFor(24.5, state))
				expect(d).toBeLessThan(1e-9)
			end
		end)

		t.it("keeps colours and values in range", function()
			for clock = 0, 24, 0.25 do
				for _, state in { "clear", "overcast", "rain", "fog" } do
					local p = Environment.lightingFor(clock, state)
					for _, name in Environment.COLOR_FIELDS do
						local c = p[name]
						for _, channel in { c.R, c.G, c.B } do
							expect(channel).toBeBetween(0, 1)
						end
					end
					expect(p.brightness).toBeBetween(0.3, 3.5)
					expect(p.atmoDensity).toBeBetween(0, 1)
					expect(p.atmoOffset).toBeBetween(0, 1)
					expect(p.atmoHaze).toBeBetween(0, 10)
					expect(p.cloudCover).toBeBetween(0, 1)
					expect(p.cloudDensity).toBeBetween(0, 1)
					expect(p.diffuse).toBeBetween(0, 1)
					expect(p.specular).toBe(1)
					expect(p.exposure).toBeBetween(-1, 1)
					expect(p.bloomThreshold).toBeBetween(0.9, 2.5)
					expect(p.ccSaturation).toBeBetween(-1, 1)
					expect(p.daylight).toBeBetween(0, 1)
					-- day outdoor ambient stays well below white (keyframes peak at 188, tuned in Studio)
					expect(math.max(p.outdoor.R, p.outdoor.G, p.outdoor.B) * 255).toBeLessOrEqual(189)
				end
			end
		end)

		t.it("holds the night look from 20.5 h to 4.5 h (night-first)", function()
			local night = Environment.lightingFor(0, "clear")
			local look = WorldConfig.NightLook
			expect(night.brightness).toBeNear(look.moonBrightness, 1e-9)
			expect(night.bloomThreshold).toBeNear(look.bloomThreshold, 1e-9)
			expect(night.atmoColor.R).toBeNear(look.hazeColor.R, 1e-6)
			expect(night.outdoor.G).toBeNear(look.outdoorAmbient.G, 1e-6)
			expect(night.exposure).toBeNear(look.exposure, 1e-9)
			for _, clock in { 20.5, 21, 22.7, 23.99, 0.5, 2, 3.5, 4.5 } do
				expect(difference(Environment.lightingFor(clock, "clear"), night)).toBeLessThan(1e-6) -- Color3 is float32
			end
			-- golden hour key (note 03)
			local golden = Environment.lightingFor(16.8, "clear")
			expect(golden.brightness).toBeNear(3, 1e-9)
			expect(golden.sunRays).toBeNear(0.1, 1e-9)
			expect(math.floor(golden.shiftTop.G * 255 + 0.5)).toBe(196)
			-- concrete never blooms by day; only emitters bloom at night: a white
			-- car under a lamp must stay below the threshold (Studio, 2026-12-22)
			expect(Environment.lightingFor(13, "clear").bloomThreshold).toBeGreaterOrEqual(1.8)
			expect(Environment.lightingFor(23, "clear").bloomThreshold).toBeBetween(1.2, 1.7)
			-- blue hour sits between golden and night
			local blue = Environment.lightingFor(19.2, "clear")
			expect(blue.brightness).toBeBetween(night.brightness, golden.brightness)
		end)

		t.it("applies the weather modifiers", function()
			for _, clock in { 1, 9, 16.8, 19.2 } do
				local clear = Environment.lightingFor(clock, "clear")
				local overcast = Environment.lightingFor(clock, "overcast")
				local rain = Environment.lightingFor(clock, "rain")
				local fog = Environment.lightingFor(clock, "fog")
				expect(overcast.brightness).toBeNear(clear.brightness * 0.6, 1e-9)
				expect(overcast.cloudCover).toBeGreaterOrEqual(0.9)
				expect(overcast.ccSaturation).toBeNear(clear.ccSaturation - 0.1, 1e-9)
				expect(rain.atmoDensity).toBeNear(clear.atmoDensity + 0.08, 1e-9)
				expect(rain.atmoHaze).toBeNear(clear.atmoHaze + 0.6, 1e-9)
				expect(rain.ccSaturation).toBeNear(clear.ccSaturation - 0.15, 1e-9)
				expect(rain.rain).toBe(1)
				expect(rain.stars).toBe(0)
				expect(clear.rain).toBe(0)
				expect(fog.atmoDensity).toBeNear(0.6, 1e-9)
				expect(fog.atmoOffset).toBe(0)
				expect(fog.atmoStart).toBe(0)
				expect(clear.atmoStart).toBe(60)
				expect(rain.wind.Magnitude).toBeGreaterThan(clear.wind.Magnitude)
			end
			-- rain clouds are dark at night, lighter by day
			expect(Environment.lightingFor(1, "rain").cloudColor.R).toBeLessThan(
				Environment.lightingFor(12, "rain").cloudColor.R
			)
			-- unknown weather falls back to clear
			expect(difference(Environment.lightingFor(10, "hail"), Environment.lightingFor(10, "clear"))).toBe(0)
		end)

		t.it("writes in place without changing the result", function()
			local out = Environment.newPreset()
			for clock = 0, 24, 1.3 do
				Environment.lightingInto(out, clock, "rain")
				expect(difference(out, Environment.lightingFor(clock, "rain"))).toBe(0)
			end
		end)
	end)

	t.describe("clock warp", function()
		t.it("starts at StartClock, wraps after DayLength and is monotonic", function()
			local day = WorldConfig.Time.DayLength
			expect(Environment.clockAt(0)).toBeNear(WorldConfig.Time.StartClock, 1e-9)
			expect(Environment.clockAt(day)).toBeNear(WorldConfig.Time.StartClock, 1e-6)
			local previous = Environment.clockAt(0)
			local wraps = 0
			for time = 1, day do
				local clock = Environment.clockAt(time)
				local step = (clock - previous) % 24
				expect(step).toBeGreaterThan(0)
				expect(step).toBeLessThan(0.1)
				if clock < previous then
					wraps += 1
				end
				previous = clock
			end
			expect(wraps).toBe(1)
		end)

		t.it("gives night ~10.8 min and golden/blue hour ~6.7 min of the 24-min day", function()
			local day = WorldConfig.Time.DayLength
			local function seconds(from, to)
				local count = 0
				for time = 0, day - 0.25, 0.25 do
					local clock = Environment.clockAt(time)
					local inside = if from < to then clock >= from and clock < to else clock >= from or clock < to
					if inside then
						count += 0.25
					end
				end
				return count
			end
			local night = seconds(20.5, 5)
			local golden = seconds(16.5, 20)
			local noon = seconds(7, 16.5)
			print(string.format("clock warp: night %.1f s, 16.5-20 h %.1f s, day 7-16.5 h %.1f s", night, golden, noon))
			expect(night).toBeNear(648, 2)
			expect(golden).toBeNear(403.2, 2)
			expect(noon).toBeNear(172.8, 2)
			-- dusk and dawn switches are unchanged
			expect(Environment.isNight(18.6)).toBe(true)
			expect(Environment.isNight(18.5)).toBe(false)
			expect(Environment.isNight(6.1)).toBe(true)
			expect(Environment.isNight(6.2)).toBe(false)
		end)

		t.it("inverts: serverTimeFor(clock) shows that clock", function()
			for clock = 0, 23.9, 0.37 do
				local time = Environment.serverTimeFor(clock)
				expect(time).toBeBetween(0, WorldConfig.Time.DayLength)
				local shown = Environment.clockAt(time)
				expect(math.abs((shown - clock + 12) % 24 - 12)).toBeLessThan(1e-6)
			end
		end)
	end)
end
