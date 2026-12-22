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
local SOURCES = fs.readFile("assets/audio/SOURCES.md")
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

		t.it("every engine bank has seven loops with ascending pulling and overrun RPMs", function()
			local used = {}
			for _, p in EngineAudio.profiles do
				used[p.bank] = true
			end
			for bank, others in EngineAudio.FALLBACK do
				used[bank] = true
				for _, other in others do
					used[other] = true
				end
			end
			for _, def in VehicleCatalog.all() do
				expect(EngineAudio.profiles[def.audio] ~= nil and def.audio or ("no profile " .. def.audio)).toBe(
					def.audio
				)
			end
			local count, recorded = 0, 0
			for bank in used do
				count += 1
				expect(EngineAudio.FALLBACK[bank] ~= nil and bank or ("no fallback for " .. bank)).toBe(bank)
				local refs = {}
				for _, layer in EngineAudio.LAYERS do
					local entry = AudioManifest[EngineAudio.soundId(bank, layer)]
					expect(entry ~= nil and bank or ("missing " .. bank .. " " .. layer)).toBe(bank)
					expect(entry.loop).toBe(true)
					expect(entry.bus).toBe("engine")
					-- every engine loop says honestly where it comes from
					expect(entry.origin == "recording" or entry.origin == "stretched" or entry.origin == "derived").toBe(
						true
					)
					if entry.origin == "recording" then
						recorded += 1
					end
					refs[layer] = entry.refRpm
				end
				expect(refs.idle).toBeBetween(600, 1100)
				expect(refs.low).toBeGreaterThan(refs.idle)
				expect(refs.mid).toBeGreaterThan(refs.low)
				expect(refs.high).toBeGreaterThan(refs.mid)
				expect(refs.top).toBeGreaterThan(refs.high)
				expect(refs.off_high).toBeGreaterThan(refs.off_low)
				-- neighbouring loops are at most an octave apart: no loop is pitched by more than about half
				expect(refs.mid / refs.low).toBeLessThan(2.1)
				expect(refs.high / refs.mid).toBeLessThan(2.1)
				expect(refs.top / refs.high).toBeLessThan(2.1)
			end
			print(string.format("[measure] engine banks: %d, loops straight from recordings: %d", count, recorded))
			expect(count).toBe(10)
			for _, id in
				{
					"turbo_whistle",
					"turbo_blowoff",
					"supercharger_whine",
					table.unpack(EngineAudio.POP_SOUNDS),
				}
			do
				expect(AudioManifest[id] ~= nil and id or ("missing " .. id)).toBe(id)
				expect(AudioManifest[id].bus).toBe("engine")
			end
			for _, id in EngineAudio.BANG_SOUNDS do
				expect(AudioManifest[id].origin).toBe("recording")
			end
		end)

		t.it("credits every recording: author, page and licence in SOURCES.md, no NC or ND", function()
			for _, e in MANIFEST_JSON.sounds do
				for _, id in e.sources or {} do
					expect(
						string.find(SOURCES, "/sounds/" .. id .. "/", 1, true) ~= nil and id or ("uncredited " .. id)
					).toBe(id)
				end
			end
			expect(string.find(SOURCES, "BY-NC", 1, true)).toBeNil()
			expect(string.find(SOURCES, "BY-ND", 1, true)).toBeNil()
		end)

		t.it("the first upload batch has at most 60 files and a recorded engine for every car", function()
			local first = {}
			local count = 0
			for _, e in MANIFEST_JSON.sounds do
				if e.file and e.priority == 1 then
					first[e.id] = true
					count += 1
				end
			end
			print(string.format("[measure] first upload batch: %d files", count))
			expect(count).toBeLessOrEqual(60)
			for id in EngineAudio.vehicles do
				local _, p = EngineAudio.resolve(id)
				local playable = nil
				for _, bank in EngineAudio.banks(p) do
					if first[EngineAudio.soundId(bank, "top")] then
						playable = bank
						break
					end
				end
				expect(playable ~= nil and id or ("silent after batch 1: " .. id)).toBe(id)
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
