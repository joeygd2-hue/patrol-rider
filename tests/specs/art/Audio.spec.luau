-- Audio: Config/AudioManifest <-> assets/audio consistency, the verification
-- report written by tools/audio/verify.py, and Config/Sirens coverage.
-- Files are read once at load time (Lune IO must not run inside test bodies).

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function walk(dir, prefix, into)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path, prefix .. name .. "/", into)
		elseif string.sub(name, -4) == ".ogg" then
			into[prefix .. name] = fs.metadata(path).size or 0
		end
	end
	return into
end

local ON_DISK = walk("assets/audio", "", {})
local MANIFEST_JSON = serde.decode("json", fs.readFile("assets/audio/manifest.json"))
local REPORT = serde.decode("json", fs.readFile("assets/audio/report.json"))

return function(t)
	local expect = t.expect
	local env, AudioManifest, Sirens, Customization, VehicleCatalog, GameConfig, EngineAudio, AudioMix

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		AudioManifest = env.require("ReplicatedStorage/Shared/Config/AudioManifest")
		Sirens = env.require("ReplicatedStorage/Shared/Config/Sirens")
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
		EngineAudio = env.require("ReplicatedStorage/Shared/Config/EngineAudio")
		AudioMix = env.require("ReplicatedStorage/Shared/Config/AudioMix")
	end)

	t.describe("manifest and files", function()
		t.it("every entry has the agreed shape", function()
			local buses = {}
			for _, bus in AudioMix.BUSES do
				if bus ~= "master" then
					buses[bus] = true
				end
			end
			local n = 0
			for id, entry in AudioManifest do
				n += 1
				expect(type(id)).toBe("string")
				expect(type(entry.asset)).toBe("number")
				expect(entry.asset).toBeGreaterOrEqual(0)
				expect(buses[entry.bus] and entry.bus or ("bad bus on " .. id)).toBe(entry.bus)
				expect(type(entry.loop)).toBe("boolean")
				expect(entry.baseVolume).toBeBetween(0.05, 1)
				if entry.refRpm ~= nil then
					expect(entry.refRpm).toBeGreaterThan(500)
				end
				if entry.file == nil then
					expect(entry.asset).toBeGreaterThan(0) -- Roblox-owned asset, nothing to upload
				end
			end
			print(string.format("[measure] audio manifest entries: %d", n))
			expect(n).toBeGreaterOrEqual(60)
		end)

		t.it("every manifest file exists and every file is in the manifest", function()
			local listed = {}
			for id, entry in AudioManifest do
				if entry.file then
					listed[entry.file] = true
					expect(ON_DISK[entry.file] ~= nil and id or ("missing file for " .. id)).toBe(id)
				end
			end
			local total = 0
			for file, size in ON_DISK do
				total += size
				expect(listed[file] and file or ("orphan " .. file)).toBe(file)
			end
			print(string.format("[measure] assets/audio total %.2f MB", total / 1024 / 1024))
			expect(total).toBeLessThan(10 * 1024 * 1024)
		end)

		t.it("manifest.json (written with the files) agrees with the Luau manifest", function()
			local seen = 0
			for _, e in MANIFEST_JSON.sounds do
				local entry = AudioManifest[e.id]
				expect(entry ~= nil and e.id or ("json id not in manifest " .. e.id)).toBe(e.id)
				expect(entry.bus).toBe(e.bus)
				expect(entry.loop).toBe(e.loop)
				if e.ref_rpm ~= nil then
					expect(entry.refRpm).toBeNear(e.ref_rpm, 1e-6)
				end
				seen += 1
			end
			local count = 0
			for _ in AudioManifest do
				count += 1
			end
			expect(seen).toBe(count)
		end)

		t.it("the verification report passed: import rules, levels, seams", function()
			expect(#REPORT.failures).toBe(0)
			expect(#REPORT.orphanFiles).toBe(0)
			expect(REPORT.worstSeamRatio).toBeLessOrEqual(1.05)
			expect(REPORT.worstPeakDb).toBeLessOrEqual(-0.3)
			for _, r in REPORT.results do
				expect(r.codec).toBe("vorbis")
				expect(r.sampleRate).toBeLessOrEqual(48000)
				expect(r.channels).toBe(1)
				expect(r.duration).toBeLessOrEqual(420)
				expect(r.ok).toBe(true)
			end
			print(
				string.format(
					"[measure] verify report: %d files, worst seam ratio %.3f, worst peak %.2f dBFS, worst codec SNR %.1f dB",
					REPORT.sounds,
					REPORT.worstSeamRatio,
					REPORT.worstPeakDb,
					REPORT.worstCodecSnrDb
				)
			)
		end)

		t.it("every engine profile has six layers with ascending on- and off-throttle RPMs", function()
			local profiles = {}
			for _, def in VehicleCatalog.all() do
				local id = EngineAudio.resolve(def.id, def.audio)
				profiles[id] = true
				profiles[def.audio] = true
			end
			for id in EngineAudio.profiles do
				profiles[id] = true
			end
			local count = 0
			for profile in profiles do
				count += 1
				expect(EngineAudio.profiles[profile] ~= nil and profile or ("no runtime profile " .. profile)).toBe(
					profile
				)
				local refs = {}
				for _, layer in EngineAudio.LAYERS do
					local entry = AudioManifest["engine_" .. profile .. "_" .. layer]
					expect(entry ~= nil and profile or ("missing " .. profile .. " " .. layer)).toBe(profile)
					expect(entry.loop).toBe(true)
					expect(entry.bus).toBe("engine")
					refs[layer] = entry.refRpm
				end
				local p = EngineAudio.profiles[profile]
				expect(refs.idle).toBeNear(p.idleRpm, p.idleRpm * 0.02)
				expect(refs.low).toBeGreaterThan(refs.idle)
				expect(refs.mid).toBeGreaterThan(refs.low)
				expect(refs.high).toBeGreaterThan(refs.mid)
				expect(refs.off_high).toBeGreaterThan(refs.off_low)
			end
			print(string.format("[measure] engine profiles with six layers: %d", count))
			for _, id in { "turbo_whistle", "turbo_blowoff", "supercharger_whine", "exhaust_pop_1" } do
				expect(AudioManifest[id] ~= nil and id or ("missing " .. id)).toBe(id)
				expect(AudioManifest[id].bus).toBe("engine")
			end
		end)

		t.it("UI cues named in ARCHITECTURE §6.6 exist", function()
			for _, id in { "click", "confirm", "error", "toast" } do
				expect(AudioManifest[id].bus).toBe("ui")
				expect(AudioManifest[id].loop).toBe(false)
			end
			for _, id in
				{
					"radio_static",
					"radio_squelch",
					"radio_alert",
					"radar_beep",
					"radar_lock",
					"tire_squeal",
					"wind",
					"road_rumble",
					"amb_rain",
					"amb_city",
				}
			do
				expect(AudioManifest[id] ~= nil and id or ("missing " .. id)).toBe(id)
			end
		end)
	end)

	t.describe("sirens", function()
		t.it("every set covers every siren tone with a looping siren-bus sound", function()
			for id, set in Sirens.sets do
				for _, tone in GameConfig.SirenTones do
					local sound, speed, layer = Sirens.soundFor(id, tone)
					local entry = AudioManifest[sound]
					expect(entry ~= nil and sound or ("missing " .. tostring(sound))).toBe(sound)
					expect(entry.loop).toBe(true)
					expect(entry.bus).toBe("siren")
					expect(speed).toBeBetween(0.5, 3)
					if layer then
						expect(AudioManifest[layer].loop).toBe(true)
					end
				end
				expect(AudioManifest[set.airHorn].bus).toBe("siren")
			end
			expect(Sirens.soundFor("standard", "off")).toBeNil()
			expect(Sirens.soundFor("bogus", "yelp")).toBe("siren_yelp")
		end)

		t.it("every siren and horn item maps to sounds", function()
			for _, item in Customization.allItems() do
				if item.slot == "siren" then
					expect(Sirens.sets[item.visual.siren] ~= nil and item.id or ("no set for " .. item.id)).toBe(
						item.id
					)
				elseif item.slot == "horn" then
					expect(AudioManifest[Sirens.hornSound(item.visual.horn)] ~= nil).toBe(true)
					expect(Sirens.horns[item.visual.horn] ~= nil and item.id or ("no horn for " .. item.id)).toBe(
						item.id
					)
				end
			end
		end)
	end)
end
