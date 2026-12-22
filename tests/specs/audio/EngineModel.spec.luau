-- Engine sound model (pure): cross-fade curves over rpm and load, pitch per
-- layer, gear-shift cut / glide / bark, rev limiter, overrun pops, turbo
-- spool and blow-off, supercharger whine, and the remote-car rpm guess.
-- Also AudioMath (dB, band weights, Doppler, air absorption, zone rules)
-- and the EngineAudio vehicle -> profile resolution.

return function(t)
	local expect = t.expect
	local env, EngineModel, EngineAudio, AudioMath

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		EngineModel = env.require("ReplicatedStorage/Shared/Audio/EngineModel")
		EngineAudio = env.require("ReplicatedStorage/Shared/Config/EngineAudio")
		AudioMath = env.require("ReplicatedStorage/Shared/Audio/AudioMath")
	end)

	-- a bank of loops (refRpm)
	local function layers()
		return {
			{ kind = "idle", ref = 800 },
			{ kind = "on", ref = 1680 },
			{ kind = "on", ref = 3070 },
			{ kind = "on", ref = 5280 },
			{ kind = "off", ref = 1932 },
			{ kind = "off", ref = 4214 },
		}
	end
	local IDLE, ON_LOW, ON_MID, ON_HIGH, OFF_LOW, OFF_HIGH = 1, 2, 3, 4, 5, 6

	local function sum(list)
		local total = 0
		for _, v in list do
			total += v
		end
		return total
	end

	local function argmax(list)
		local best, index = -1, 0
		for i, v in list do
			if v > best then
				best, index = v, i
			end
		end
		return index
	end

	local function input(rpm, throttle, gear, shifting)
		return { rpm = rpm, throttle = throttle, gear = gear, shifting = shifting, idle = 800, redline = 6600 }
	end

	-- runs the model until it settles on a fixed input
	local function settle(state, profile, inp, seconds, induction, level)
		local mix
		for _ = 1, math.floor(seconds * 60) do
			mix = EngineModel.step(state, profile, layers(), inp, 1 / 60, induction, level)
		end
		return mix
	end

	t.describe("AudioMath", function()
		t.it("converts decibels and builds band weights that sum to one", function()
			expect(AudioMath.dbToGain(0)).toBeNear(1, 1e-12)
			expect(AudioMath.dbToGain(-6)).toBeNear(0.501, 1e-3)
			expect(AudioMath.gainToDb(0.5)).toBeNear(-6.02, 1e-2)
			local out = {}
			local refs = { 1680, 3070, 5280 }
			for _, rpm in { 500, 1680, 2200, 2270, 3070, 4000, 5280, 9000 } do
				AudioMath.bandWeights(refs, rpm, 0.45, out)
				expect(sum(out)).toBeNear(1, 1e-9)
			end
			AudioMath.bandWeights(refs, 1680, 0.45, out)
			expect(out[1]).toBeGreaterThan(0.99)
			-- at the geometric mean of two references they share equally
			AudioMath.bandWeights(refs, math.sqrt(1680 * 3070), 0.45, out)
			expect(out[1]).toBeNear(0.5, 1e-6)
			expect(out[2]).toBeNear(0.5, 1e-6)
		end)

		t.it("raises the pitch of an approaching source and lowers it when it leaves", function()
			local V3 = env.roblox.Vector3
			local zero = V3.new(0, 0, 0)
			local up = AudioMath.doppler(zero, zero, V3.new(200, 0, 0), V3.new(-150, 0, 0), 1225, 1, 0.5, 2)
			local down = AudioMath.doppler(zero, zero, V3.new(200, 0, 0), V3.new(150, 0, 0), 1225, 1, 0.5, 2)
			expect(up).toBeNear(1225 / (1225 - 150), 1e-9)
			expect(down).toBeNear(1225 / (1225 + 150), 1e-9)
			-- passing sideways: no shift
			expect(AudioMath.doppler(zero, zero, V3.new(0, 0, 50), V3.new(150, 0, 0), 1225, 1, 0.5, 2)).toBeNear(
				1,
				1e-9
			)
			print(string.format("[measure] doppler at 150 studs/s: approach x%.3f, recede x%.3f", up, down))
		end)

		t.it("darkens distant sources and classifies reverb zones", function()
			expect(AudioMath.distanceLowpass(10, 60, 1200, 16000, 2200)).toBeNear(16000, 1e-6)
			expect(AudioMath.distanceLowpass(2000, 60, 1200, 16000, 2200)).toBeNear(2200, 1e-6)
			local mid = AudioMath.distanceLowpass(630, 60, 1200, 16000, 2200)
			expect(mid).toBeNear(math.sqrt(16000 * 2200), 1)
			expect(AudioMath.classifyZone(nil, 10, 10, nil, 70, 45)).toBe("open")
			expect(AudioMath.classifyZone(30, nil, nil, nil, 70, 45)).toBe("underpass")
			expect(AudioMath.classifyZone(30, 20, 25, nil, 70, 45)).toBe("tunnel")
			expect(AudioMath.classifyZone(30, 20, 90, nil, 70, 45)).toBe("underpass")
			expect(AudioMath.classifyZone(nil, nil, nil, "garage", 70, 45)).toBe("garage")
		end)
	end)

	t.describe("EngineModel", function()
		t.it("plays the idle loop at idle and hands over to the rpm bands by rpm and load", function()
			local state = EngineModel.new(800, 1)
			local w = {}
			EngineModel.weights(state, layers(), 800, 0, 800, w)
			expect(sum(w)).toBeNear(1, 1e-9)
			expect(w[IDLE]).toBeGreaterThan(0.95)
			-- full throttle at the high band's rpm: the high band dominates
			EngineModel.weights(state, layers(), 5280, 1, 800, w)
			expect(argmax(w)).toBe(ON_HIGH)
			expect(w[ON_HIGH]).toBeGreaterThan(0.9)
			-- off throttle at the same rpm: the overrun loop dominates
			EngineModel.weights(state, layers(), 4300, 0, 800, w)
			expect(argmax(w)).toBe(OFF_HIGH)
			-- part throttle: mostly on (load^ON_CURVE)
			EngineModel.weights(state, layers(), 3070, 0.4, 800, w)
			local on = w[ON_LOW] + w[ON_MID] + w[ON_HIGH]
			expect(on).toBeNear(0.4 ^ EngineAudio.ON_CURVE, 0.02)
			-- curve sample for the report
			local line = {}
			for _, rpm in { 800, 1200, 1680, 2270, 3070, 4030, 5280, 6600 } do
				EngineModel.weights(state, layers(), rpm, 1, 800, w)
				table.insert(
					line,
					string.format("%d:%s", rpm, ({ "idle", "low", "mid", "high", "offL", "offH" })[argmax(w)])
				)
			end
			print("[measure] engine crossfade, full throttle, loudest layer by rpm: " .. table.concat(line, " "))
		end)

		t.it("pitches every loop by rpm / refRpm with equal-power gains", function()
			local profile = EngineAudio.profiles.v8_sedan
			local state = EngineModel.new(800, 1)
			local mix = settle(state, profile, input(3070, 1, 2, false), 1)
			expect(mix.rpm).toBeNear(3070, 5)
			for index, layer in layers() do
				expect(mix.pitches[index]).toBeNear(math.clamp(mix.rpm * profile.tone / layer.ref, 0.3, 3), 1e-6)
			end
			expect(argmax(mix.gains)).toBe(ON_MID)
			-- equal power: squared gains (without layer-group levels) sum to one
			local power = 0
			for index, layer in layers() do
				local g = mix.gains[index]
				if layer.kind == "idle" then
					g /= AudioMath.dbToGain(profile.idleDb)
				elseif layer.kind == "off" then
					g /= AudioMath.dbToGain(profile.offDb)
				end
				power += g * g
			end
			expect(power).toBeNear(1, 1e-6)
			-- louder toward the redline
			local low = settle(EngineModel.new(800, 1), profile, input(1200, 1, 1, false), 1).level
			local high = settle(EngineModel.new(800, 1), profile, input(6400, 1, 3, false), 1).level
			expect(AudioMath.gainToDb(high) - AudioMath.gainToDb(low)).toBeGreaterThan(4)
		end)

		t.it("cuts, glides and barks through an upshift and blips on a downshift", function()
			local profile = EngineAudio.profiles.v8_muscle
			local state = EngineModel.new(800, 7)
			settle(state, profile, input(6000, 1, 2, false), 1)
			local before = settle(state, profile, input(6000, 1, 2, false), 0.1)
			local beforeLevel, beforeRpm = before.level, before.rpm
			-- the drivetrain reports the new gear with the clutch open; its rpm free-revs
			local mix = EngineModel.step(state, profile, layers(), input(6500, 1, 3, true), 1 / 60)
			for _ = 1, 10 do
				mix = EngineModel.step(state, profile, layers(), input(6500, 1, 3, true), 1 / 60)
			end
			expect(mix.rpm).toBeLessThan(beforeRpm * 0.9) -- glides down, ignores the free-rev
			expect(mix.level).toBeLessThan(beforeLevel * 0.7) -- the cut
			expect(mix.load).toBeLessThan(0.2)
			-- clutch bites: bark event and a level bump
			local barked = false
			for _ = 1, 30 do
				mix = EngineModel.step(state, profile, layers(), input(4200, 1, 3, false), 1 / 60)
				for _, event in mix.events do
					barked = barked or event == "bark"
				end
			end
			expect(barked).toBe(true)
			print(
				string.format(
					"[measure] upshift 2->3 v8_muscle: rpm %.0f -> glide %.0f, cut %.1f dB",
					beforeRpm,
					state.shiftTarget,
					EngineAudio.SHIFT.cutDb
				)
			)
			-- downshift: blip upward
			settle(state, profile, input(3000, 0.2, 3, false), 1)
			local blipped = false
			mix = EngineModel.step(state, profile, layers(), input(3000, 0.2, 2, true), 1 / 60)
			for _, event in mix.events do
				blipped = blipped or event == "blip"
			end
			expect(blipped).toBe(true)
			for _ = 1, 6 do
				mix = EngineModel.step(state, profile, layers(), input(3000, 0.2, 2, true), 1 / 60)
			end
			expect(mix.rpm).toBeGreaterThan(3200)
		end)

		t.it("flags the rev limiter and pops on the overrun after a high-rpm lift", function()
			local profile = EngineAudio.profiles.v8_muscle
			local state = EngineModel.new(780, 987654321)
			local mix = settle(state, profile, input(6600 * 1.01, 1, 3, false), 0.5)
			expect(mix.limiter).toBe(true)
			expect(mix.limiterHz).toBe(profile.limiterHz)
			mix = settle(state, profile, input(6000, 1, 3, false), 0.3)
			expect(mix.limiter).toBe(false)
			local pops = 0
			for _ = 1, 60 do
				mix = EngineModel.step(state, profile, layers(), input(5200, 0, 3, false), 1 / 60)
				for _, event in mix.events do
					if event == "pop" then
						pops += 1
					end
				end
			end
			expect(pops).toBeGreaterThan(0)
			print(
				string.format("[measure] v8_muscle overrun: %d pops in the first second after a lift at 6000 rpm", pops)
			)
			-- a quiet profile does not crackle
			local calm = EngineModel.new(800, 3)
			settle(calm, EngineAudio.profiles.v6_sedan, input(6000, 1, 3, false), 0.5)
			local calmPops = 0
			for _ = 1, 60 do
				local m =
					EngineModel.step(calm, EngineAudio.profiles.v6_sedan, layers(), input(5000, 0, 3, false), 1 / 60)
				calmPops += #m.events
			end
			expect(calmPops).toBe(0)
		end)

		t.it("spools a turbo with load and rpm and vents it on a lift; whines a supercharger with rpm", function()
			local profile = EngineAudio.profiles.v8_hyper
			local state = EngineModel.new(900, 5)
			local mix = settle(state, profile, input(1500, 1, 1, false), 0.5, "turbo", 1)
			expect(mix.boost).toBeLessThan(0.1)
			mix = settle(state, profile, input(6500, 1, 2, false), 2, "turbo", 1)
			expect(mix.boost).toBeGreaterThan(0.7)
			expect(mix.inductionGain).toBeGreaterThan(0.5)
			local vented = false
			mix = EngineModel.step(state, profile, layers(), input(6500, 0, 2, false), 1 / 60, "turbo", 1)
			for _, event in mix.events do
				vented = vented or event == "blowoff"
			end
			expect(vented).toBe(true)
			local sc = EngineModel.new(780, 5)
			local lowMix = settle(sc, EngineAudio.profiles.v8_muscle, input(1500, 1, 1, false), 0.5, "supercharger", 1)
			local lowGain, lowPitch = lowMix.inductionGain, lowMix.inductionPitch
			local highMix = settle(sc, EngineAudio.profiles.v8_muscle, input(6000, 1, 2, false), 0.5, "supercharger", 1)
			expect(highMix.inductionGain).toBeGreaterThan(lowGain)
			expect(highMix.inductionPitch).toBeNear(highMix.rpm / EngineAudio.SUPERCHARGER.refRpm, 1e-6)
			expect(highMix.inductionPitch).toBeGreaterThan(lowPitch)
		end)

		t.it("guesses a remote car's rpm and gear from its speed", function()
			local rpm, gear = EngineModel.estimateRpm(800, 6600, 200, 0, 6)
			expect(rpm).toBe(800)
			expect(gear).toBe(0)
			local lastGear = 0
			for speed = 10, 200, 10 do
				local r, g = EngineModel.estimateRpm(800, 6600, 200, speed, 6)
				expect(r).toBeBetween(800, 6600)
				expect(g).toBeGreaterOrEqual(lastGear)
				lastGear = g
			end
			expect(lastGear).toBe(6)
		end)
	end)

	t.describe("garage tuning", function()
		local ROSTER = {
			{ "sentinel", "dart", "sentinel_pi" },
			{ "outrider", "patrolman", "bastion", "vantage" },
			{ "warden", "mustero", "rally_rs", "bruiser", "outrider_hp" },
			{ "stratos", "regent", "avanti_rs", "fury", "ronin", "stingray" },
			{ "warden_srx", "kestrel", "apex", "fury_interceptor", "argent" },
			{ "vantor", "colossus", "papilio" },
			{ "tempest", "monarch" },
		}

		t.it("gives all 28 cars of the roster an engine of their own", function()
			local count = 0
			local engines = {}
			for _, tier in ROSTER do
				for _, id in tier do
					count += 1
					expect(EngineAudio.vehicles[id] ~= nil and id or ("no engine for " .. id)).toBe(id)
					local profileId, p = EngineAudio.resolve(id, nil)
					expect(EngineAudio.profiles[profileId]).toBeTruthy()
					engines[p.bank] = (engines[p.bank] or 0) + 1
				end
			end
			expect(count).toBe(28)
			local banks = 0
			for _ in engines do
				banks += 1
			end
			expect(banks).toBe(10)
		end)

		t.it("every exhaust stage is louder, brighter, more overdriven and crackles more; stock is civil", function()
			for id in EngineAudio.vehicles do
				local _, p = EngineAudio.resolve(id, nil)
				local last = nil
				for stage = 0, 4 do
					local tune = EngineAudio.tune(p, { exhaust = stage })
					if last then
						expect(tune.levelDb).toBeGreaterThan(last.levelDb + 1)
						expect(tune.onHz).toBeGreaterThan(last.onHz)
						expect(tune.offHz).toBeGreaterThan(last.offHz)
						expect(tune.drive).toBeGreaterThan(last.drive)
						expect(tune.crackle).toBeGreaterThan(last.crackle)
						expect(tune.popVolume).toBeGreaterThan(last.popVolume)
						-- tone (without the makeup gain common to all bands) tilts up
						expect(tune.highDb - tune.midDb).toBeGreaterThan(last.highDb - last.midDb)
					end
					last = tune
				end
				expect(last.launch).toBeGreaterThan(0)
				expect(EngineAudio.tune(p, nil).launch).toBe(0)
				expect(EngineAudio.tune(p, nil).limiterShots).toBe(0)
			end
			local _, patrol = EngineAudio.resolve("dart", nil)
			local stock, open = EngineAudio.tune(patrol, nil), EngineAudio.tune(patrol, { exhaust = 4 })
			print(
				string.format(
					"[measure] dart exhaust 0 -> 4: level %+.1f -> %+.1f dB, low-pass %.0f -> %.0f Hz, overdrive %.2f -> %.2f, %.1f -> %.1f pops/s",
					stock.levelDb,
					open.levelDb,
					stock.onHz,
					open.onHz,
					stock.drive,
					open.drive,
					stock.crackle,
					open.crackle
				)
			)
		end)

		t.it("sport and delete mufflers open the exhaust, the sliders move one band each", function()
			local _, profile = EngineAudio.resolve("sentinel", "v8_sedan")
			local function voiced(muffler, pop, throat, bass)
				return EngineAudio.tune(profile, nil, { muffler = muffler, pop = pop, throat = throat, bass = bass })
			end
			local stock, sport, delete = voiced("stock", 0, 0, 0), voiced("sport", 0, 0, 0), voiced("delete", 0, 0, 0)
			expect(stock).toEqual(EngineAudio.tune(profile, nil))
			for _, key in { "levelDb", "onHz", "drive", "crackle", "popVolume" } do
				expect(sport[key]).toBeGreaterThan(stock[key])
				expect(delete[key]).toBeGreaterThan(sport[key])
			end
			local tuned = voiced("stock", 4, -3, 6)
			expect(tuned.highDb - stock.highDb).toBeNear(4, 1e-6)
			expect(tuned.midDb - stock.midDb).toBeNear(-3, 1e-6)
			expect(tuned.lowDb - stock.lowDb).toBeNear(6, 1e-6)
			expect(tuned.popVolume).toBeGreaterThan(stock.popVolume)
			expect(tuned.levelDb).toBe(stock.levelDb)
			expect(voiced("nonsense", 0, 0, 0)).toEqual(stock)
		end)

		t.it("ignores bad stages and fits a turbo to an engine without one", function()
			local _, p = EngineAudio.resolve("warden", nil)
			local stock = EngineAudio.tune(p, nil)
			expect(EngineAudio.tune(p, { exhaust = 0 / 0, turbo = "x", engine = -3 }).levelDb).toBe(stock.levelDb)
			expect(EngineAudio.tune(p, { exhaust = 99 }).levelDb).toBe(EngineAudio.tune(p, { exhaust = 4 }).levelDb)
			expect(stock.induction).toBeNil()
			expect(EngineAudio.tune(p, { turbo = 1 }).induction).toBe("turbo")
			local _, m4 = EngineAudio.resolve("stratos", nil)
			local first, last = EngineAudio.tune(m4, nil), EngineAudio.tune(m4, { turbo = 4 })
			expect(last.inductionLevel).toBeGreaterThan(first.inductionLevel)
			expect(last.blowoff).toBeGreaterThan(first.blowoff)
			expect(last.spoolTau).toBeLessThan(first.spoolTau)
		end)

		local function countShots(stages, seconds, feed)
			local _, p = EngineAudio.resolve("stratos", nil)
			local tune = EngineAudio.tune(p, stages)
			local state = EngineModel.new(800, 42)
			local counts = { pop = 0, bang = 0 }
			local lastShot, gap = -1, math.huge
			for frame = 1, math.floor(seconds * 60) do
				local mix = EngineModel.step(state, p, layers(), feed(frame / 60), 1 / 60, tune.induction, 1, tune)
				for _, event in mix.events do
					if counts[event] then
						counts[event] += 1
						gap = math.min(gap, frame / 60 - lastShot)
						lastShot = frame / 60
					end
				end
			end
			return counts, gap
		end

		t.it("crackles longer and denser on the overrun with every stage", function()
			local function lift(time)
				return if time < 1 then input(6200, 1, 3, false) else input(5200, 0, 3, false)
			end
			local stock = countShots(nil, 3, lift)
			local open, gap = countShots({ exhaust = 4 }, 3, lift)
			print(
				string.format("[measure] stratos lift at 6200 rpm: %d pops stock, %d at stage 4", stock.pop, open.pop)
			)
			expect(open.pop).toBeGreaterThan(stock.pop + 3)
			expect(gap).toBeGreaterOrEqual(EngineAudio.POP_GAP - 1e-6)
		end)

		t.it("bangs at a launch and stutters on the limiter only with a tuned exhaust", function()
			local function launch(time)
				if time < 0.5 then
					return input(800, 0, 1, false)
				end
				return input(math.min(800 + (time - 0.5) * 2500, 5000), 1, 1, false)
			end
			expect(countShots(nil, 2, launch).bang).toBe(0)
			expect(countShots({ exhaust = 1 }, 2, launch).bang).toBe(0)
			expect(countShots({ exhaust = 4 }, 2, launch).bang).toBe(3)
			local function limiter()
				return input(6700, 1, 3, false)
			end
			local quiet = countShots(nil, 3, limiter)
			local loud = countShots({ exhaust = 4, engine = 4 }, 3, limiter)
			expect(quiet.pop + quiet.bang).toBe(0)
			expect(loud.pop + loud.bang).toBeGreaterThan(4)
		end)
	end)

	t.describe("EngineAudio", function()
		t.it("gives every vehicle a profile with its own character", function()
			local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local seen = {}
			for _, def in Catalog.all() do
				local id, profile, induction = EngineAudio.resolve(def.id, def.audio)
				expect(profile).toBeTruthy()
				expect(profile.id).toBe(id)
				seen[id] = (seen[id] or 0) + 1
				if induction then
					expect(induction == "turbo" or induction == "supercharger").toBe(true)
				end
			end
			expect(EngineAudio.resolve("vantor", "v12_exotic")).toBe("v10_super")
			expect(EngineAudio.resolve("outrider", "v6_sedan")).toBe("v6_turbo")
			local _, _, induction = EngineAudio.resolve("warden_srx", "v8_muscle")
			expect(induction).toBe("supercharger")
			expect(EngineAudio.resolve(nil, "nonsense")).toBe(EngineAudio.DEFAULT_PROFILE)
			-- a car's own differences never leak into the shared profile
			local _, car = EngineAudio.resolve("bruiser", nil)
			expect(car.tone).toBeNear(0.9, 1e-9)
			expect(EngineAudio.profiles.v6_turbo.tone).toBe(1)
			local names = {}
			for id, n in seen do
				table.insert(names, id .. "=" .. n)
			end
			table.sort(names)
			print("[measure] engine profiles in use: " .. table.concat(names, " "))
		end)
	end)
end
