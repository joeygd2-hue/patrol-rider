-- Runtime audio: the bus graph, manifest / registry resolution, zero ids,
-- bus volumes from settings, ducking, and vehicle audio (engine bands,
-- sirens, horn, distance culling).

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local function audioRoot(ui: any): any
		return ui.env.game:GetService("SoundService"):FindFirstChild("PatrolriderAudio")
	end

	local function countClass(root: any, className: string): number
		local count = 0
		for _, item in root:GetDescendants() do
			if item.ClassName == className then
				count += 1
			end
		end
		return count
	end

	local function wiresFrom(root: any, source: any): { any }
		local found = {}
		for _, item in root:GetDescendants() do
			if item:IsA("Wire") and item.SourceInstance == source then
				table.insert(found, item)
			end
		end
		return found
	end

	t.describe("AudioController", function()
		local function setup()
			local ui = UiEnv.new(t, { controllers = { "ProfileController", "AudioController" } })
			ui.profile()
			return ui, ui.controller("AudioController")
		end

		t.it("builds the bus graph: buses -> world / master -> glue -> limiter -> output", function()
			local ui, Audio = setup()
			local AudioMix = ui.module("Config/AudioMix")
			local root = audioRoot(ui)
			expect(root).toBeTruthy()
			local master = root:FindFirstChild("Bus_master")
			local glue = root:FindFirstChild("Glue")
			local limiter = root:FindFirstChild("Limiter")
			local output = root:FindFirstChild("Output")
			local world = root:FindFirstChild("World")
			expect(output.ClassName).toBe("AudioDeviceOutput")
			expect(wiresFrom(root, master)[1].TargetInstance).toBe(glue)
			expect(wiresFrom(root, glue)[1].TargetInstance).toBe(limiter)
			expect(wiresFrom(root, limiter)[1].TargetInstance).toBe(output)
			expect(limiter.ClassName).toBe("AudioLimiter")
			expect(limiter.MaxLevel).toBe(AudioMix.LIMITER.maxLevel)
			expect(limiter.MaxLevel).toBeLessThan(0) -- headroom: nothing reaches full scale
			expect(glue.Threshold).toBe(AudioMix.COMPRESSOR.threshold)
			expect(glue.Ratio).toBe(AudioMix.COMPRESSOR.ratio)
			-- world -> master directly and through the reverb send
			local targets = {}
			for _, w in wiresFrom(root, world) do
				targets[w.TargetInstance.Name] = true
			end
			expect(targets.Bus_master).toBe(true)
			expect(targets.ReverbSend).toBe(true)
			expect(wiresFrom(root, root:FindFirstChild("Reverb"))[1].TargetInstance).toBe(master)
			for _, bus in Audio.BUSES do
				if bus ~= "master" then
					local fader = root:FindFirstChild("Bus_" .. bus)
					expect(fader.ClassName).toBe("AudioFader")
					local into = wiresFrom(root, fader)[1].TargetInstance
					if AudioMix.WORLD_BUSES[bus] then
						-- through the cabin's shelf
						expect(into.Name).toBe(if bus == "engine" then "Cabin_engine" else "Cabin_outside")
						into = wiresFrom(root, into)[1].TargetInstance
						expect(into).toBe(world)
					else
						expect(into).toBe(master)
					end
				end
			end
			-- our own listener on the camera feeds the world bus
			local listener = root:FindFirstChild("PatrolriderListener")
				or ui.env.workspace.CurrentCamera:FindFirstChild("PatrolriderListener")
			expect(listener.ClassName).toBe("AudioListener")
			expect(listener.AudioInteractionGroup).toBe(AudioMix.INTERACTION_GROUP)
			expect(listener.Parent).toBe(ui.env.workspace.CurrentCamera)
			expect(wiresFrom(root, listener)[1].TargetInstance.Name).toBe("Cabin_outside")
		end)

		t.it("keeps the highs outside in the cockpit view, the engine's less than the rest", function()
			local ui, Audio = setup()
			local CABIN = ui.module("Config/AudioMix").CABIN
			local root = audioRoot(ui)
			local own, outside = root:FindFirstChild("Cabin_engine"), root:FindFirstChild("Cabin_outside")
			expect(own.Bypass and outside.Bypass).toBe(true)
			Audio.setCabin(true)
			ui.env.advance(1 / 60, 6)
			expect(outside.Bypass).toBe(false)
			expect(outside.Gain).toBeLessThan(-2) -- under way, not at once
			expect(outside.Gain).toBeGreaterThan(CABIN.outside + 2)
			ui.env.advance(1 / 60, 90)
			expect(outside.Gain).toBe(CABIN.outside)
			expect(own.Gain).toBe(CABIN.engine)
			expect(own.Gain).toBeGreaterThan(outside.Gain)
			Audio.setCabin(false)
			ui.env.advance(1 / 60, 90)
			expect(own.Gain).toBe(0)
			expect(own.Bypass and outside.Bypass).toBe(true)
		end)

		t.it("mixes the engine loudest and ducks under the radio", function()
			local ui, Audio = setup()
			local AudioMix = ui.module("Config/AudioMix")
			local root = audioRoot(ui)
			for bus, db in AudioMix.LEVEL_DB do
				if bus ~= "engine" and bus ~= "master" then
					expect(db).toBeLessThan(AudioMix.LEVEL_DB.engine)
				end
			end
			Audio.setBusVolume("engine", 1)
			Audio.setDuck("radio", true)
			ui.env.advance(1 / 60, 120)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(AudioMix.DUCK.radio.engine, 1e-3)
			local user = ui.module("Progression/SettingsSchema").defaults().musicVolume
			local music = 10 ^ (AudioMix.LEVEL_DB.music / 20) * AudioMix.DUCK.radio.music * user
			expect(root:FindFirstChild("Bus_music").Volume).toBeNear(music, 1e-3)
			Audio.setDuck("radio", false)
			ui.env.advance(1 / 60, 240)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(1, 1e-3)
			-- several sources multiply
			Audio.setDuck("radio", true)
			Audio.setDuck("menu", true)
			ui.env.advance(1 / 60, 120)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(
				AudioMix.DUCK.radio.engine * AudioMix.DUCK.menu.engine,
				1e-3
			)
			local parts = {}
			for _, bus in AudioMix.BUSES do
				table.insert(parts, string.format("%s %+.0f", bus, AudioMix.LEVEL_DB[bus]))
			end
			print("[measure] bus levels dB: " .. table.concat(parts, ", "))
		end)

		t.it("fades the reverb send in for a tunnel and wakes the reverb", function()
			local ui, Audio = setup()
			local AudioMix = ui.module("Config/AudioMix")
			local root = audioRoot(ui)
			local send, reverb = root:FindFirstChild("ReverbSend"), root:FindFirstChild("Reverb")
			expect(send.Volume).toBe(0)
			expect(reverb.Bypass).toBe(true)
			Audio.setZone("tunnel")
			ui.env.advance(1 / 60, 3)
			expect(reverb.Bypass).toBe(false)
			expect(reverb.DecayTime).toBeNear(AudioMix.REVERB.tunnel.decay, 1e-6)
			ui.env.advance(1 / 60, 240)
			expect(send.Volume).toBeNear(AudioMix.REVERB.tunnel.send, 1e-2)
			expect(Audio.zoneAmount()).toBeNear(1, 0.02)
		end)

		t.it("finds tunnels by probing up and sideways, and tagged zones by attribute", function()
			local ui, Audio = setup()
			local roblox = ui.env.roblox
			local camera = ui.env.workspace.CurrentCamera
			camera.CFrame = roblox.CFrame.new(0, 10, 0)
			local slab = roblox.Instance.new("Part")
			slab.Size = roblox.Vector3.new(80, 4, 200)
			slab.Parent = ui.env.workspace
			local hits = { up = 20, side = 18 }
			ui.env.setRaycast(function(_origin, direction)
				local distance = if direction.Y > 0 then hits.up elseif direction.Y == 0 then hits.side else nil
				if not distance then
					return nil
				end
				return { Distance = distance, Instance = slab, Position = _origin + direction.Unit * distance }
			end)
			ui.env.advance(1 / 60, 30)
			expect(Audio.getZone()).toBe("tunnel")
			hits.side = nil
			ui.env.advance(1 / 60, 30)
			expect(Audio.getZone()).toBe("underpass")
			hits.up = nil
			ui.env.advance(1 / 60, 30)
			expect(Audio.getZone()).toBe("open")
			-- a small part overhead (a sign, a tree) does not count
			hits.up, hits.side = 20, 18
			slab.Size = roblox.Vector3.new(4, 1, 4)
			ui.env.advance(1 / 60, 30)
			expect(Audio.getZone()).toBe("open")
			-- a tagged zone box around the camera wins
			local AudioMix = ui.module("Config/AudioMix")
			local zone = roblox.Instance.new("Part")
			zone.Size = roblox.Vector3.new(50, 50, 50)
			zone.CFrame = roblox.CFrame.new(0, 10, 0)
			zone:SetAttribute(AudioMix.ZONE_ATTRIBUTE, "garage")
			zone:AddTag(AudioMix.ZONE_TAG)
			zone.Parent = ui.env.workspace
			ui.env.advance(1 / 60, 30)
			expect(Audio.getZone()).toBe("garage")
			ui.env.setRaycast(nil)
		end)

		t.it("follows the volume settings and eases ducking", function()
			local ui, Audio = setup()
			local root = audioRoot(ui)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(0.8, 1e-6) -- default engineVolume
			ui.controller("ProfileController").setSetting("engineVolume", 0.4)
			ui.env.flush()
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(0.4, 1e-6)
			Audio.duck("engine", 0.5)
			ui.env.advance(1 / 60, 120)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(0.2, 1e-3)
			Audio.duck("engine", 1)
			ui.env.advance(1 / 60, 120)
			expect(root:FindFirstChild("Bus_engine").Volume).toBeNear(0.4, 1e-3)
		end)

		t.it("creates nothing for ids whose asset is 0 and plays uploaded ones", function()
			local ui, Audio = setup()
			Audio.setManifest({
				engine_test = { asset = 0, bus = "engine", loop = true, baseVolume = 1 },
				click = { asset = 0, bus = "ui", loop = false, baseVolume = 0.6 },
				ui_roblox_click = { asset = 15675059323, bus = "ui", loop = false, baseVolume = 0.6 },
				siren_wail = { asset = 123, bus = "siren", loop = true, baseVolume = 0.9 },
			})
			local part = ui.env.roblox.Instance.new("Part")
			part.Parent = ui.env.workspace
			local handle = Audio.attachLoop(part, "engine_test", "engine")
			expect(handle.isNull).toBe(true)
			handle.play()
			handle.setPitch(1.2)
			handle.destroy()
			expect(#part:GetChildren()).toBe(0)
			expect(Audio.play2D("engine_test").isNull).toBe(true)
			expect(Audio.play2D("never_heard_of_it").isNull).toBe(true)
			Audio.playAt(part, "engine_test", "engine")
			expect(#part:GetChildren()).toBe(0)
			expect(countClass(audioRoot(ui), "AudioPlayer")).toBe(0)

			-- "click" (asset 0) falls back to the Roblox-owned click
			expect(Audio.uiSound("click")).toBe("ui_roblox_click")
			Audio.playUi("click")
			local player = audioRoot(ui):FindFirstChild("Ui_ui_roblox_click")
			expect(player.Asset).toBe("rbxassetid://15675059323")
			expect(wiresFrom(audioRoot(ui), player)[1].TargetInstance.Name).toBe("Bus_ui")

			-- a 3D loop: player -> gain fader -> emitter, all on the part
			local siren = Audio.attachLoop(part, "siren_wail", "siren")
			expect(siren.isNull).toBe(false)
			local loop = part:FindFirstChild("Loop_siren_wail")
			local gain = part:FindFirstChild("Gain_siren")
			local emitter = part:FindFirstChild("Emitter_siren")
			expect(loop.ClassName).toBe("AudioPlayer")
			expect(loop.Looping).toBe(true)
			expect(gain.ClassName).toBe("AudioFader")
			expect(emitter.ClassName).toBe("AudioEmitter")
			expect(wiresFrom(part, loop)[1].TargetInstance).toBe(gain)
			expect(wiresFrom(part, gain)[1].TargetInstance).toBe(emitter)
			local AudioMix = ui.module("Config/AudioMix")
			expect(emitter.AudioInteractionGroup).toBe(AudioMix.INTERACTION_GROUP)
			-- player volume = base volume; group gain = siren bus (setting 0.7 x mix level);
			-- master applies after the world bus (our listener), not per emitter
			expect(loop.Volume).toBeNear(0.9, 1e-6)
			local sirenLevel = 0.7 * 10 ^ (AudioMix.LEVEL_DB.siren / 20)
			expect(gain.Volume).toBeNear(sirenLevel, 1e-6)
			Audio.setBusVolume("siren", 0.35)
			expect(gain.Volume).toBeNear(sirenLevel / 2, 1e-6)
			siren.destroy()
			expect(#part:GetChildren()).toBe(0)

			-- pooled one-shots: round-robin over ONESHOT_VOICES players per id
			Audio.setManifest({ exhaust_pop_1 = { asset = 55, bus = "engine", loop = false, baseVolume = 0.8 } })
			for _ = 1, 7 do
				Audio.playOneShot("exhaust_pop_1", nil, 0.5, 1.1)
			end
			local shots = 0
			for _, item in audioRoot(ui):GetChildren() do
				if item.Name == "Shot_exhaust_pop_1" then
					shots += 1
					expect(item.Volume).toBeNear(0.4, 1e-6)
					expect(item.PlaybackSpeed).toBeNear(1.1, 1e-6)
					expect(wiresFrom(audioRoot(ui), item)[1].TargetInstance.Name).toBe("Bus_engine")
				end
			end
			expect(shots).toBe(Audio.ONESHOT_VOICES)
		end)

		t.it("names every UI cue and resolves the new aliases", function()
			local ui, Audio = setup()
			Audio.setManifest({
				rankup = { asset = 31, bus = "ui", loop = false, baseVolume = 0.7 },
				toast = { asset = 32, bus = "ui", loop = false, baseVolume = 0.6 },
				ui_roblox_click = { asset = 15675059323, bus = "ui", loop = false, baseVolume = 0.6 },
			})
			expect(Audio.uiSound("levelup")).toBe("rankup")
			expect(Audio.uiSound("notify")).toBe("toast")
			expect(Audio.uiSound("back")).toBe("ui_roblox_click")
			for _, cue in { "click", "confirm", "error", "reward", "levelup", "notify", "purchase", "rank" } do
				expect(table.find(Audio.UI_CUES, cue) ~= nil and cue or ("missing cue " .. cue)).toBe(cue)
			end
			print("[measure] UI cues: " .. table.concat(Audio.UI_CUES, ", "))
		end)

		t.it("gives every UI cue its own sound in the manifest", function()
			local ui, Audio = setup()
			local manifest = ui.module("Config/AudioManifest")
			for _, cue in Audio.UI_CUES do
				local first = Audio.UI_ALIASES[cue][1]
				local entry = manifest[first]
				expect(entry ~= nil and cue or ("no sound for cue " .. cue)).toBe(cue)
				expect(entry.bus).toBe("ui")
				expect(entry.loop).toBe(false)
			end
		end)

		t.it("cross-fades scene beds: menu music over the world, ambience by scene", function()
			local ui, Audio = setup()
			Audio.setManifest({
				music_menu = { asset = 41, bus = "music", loop = true, baseVolume = 0.8 },
				amb_hq = { asset = 42, bus = "ambient", loop = true, baseVolume = 0.7 },
				amb_city = { asset = 43, bus = "ambient", loop = true, baseVolume = 0.7 },
			})
			Audio.setScene("hub")
			ui.env.advance(1 / 60, 120)
			local function bed(key)
				for _, b in Audio.beds() do
					if b.key == key then
						return b
					end
				end
				return nil
			end
			expect(bed("amb_hq").gain).toBeNear(1, 1e-6)
			Audio.setUiScene("menu")
			ui.env.advance(1 / 60, 120)
			expect(bed("menu").gain).toBeNear(1, 1e-6)
			expect(bed("amb_hq")).toBeNil() -- faded out and released
			Audio.setUiScene(nil)
			Audio.setScene("drive")
			ui.env.advance(1 / 60, 120)
			expect(bed("menu")).toBeNil()
			expect(bed("amb_city").gain).toBeNear(1, 1e-6)
			expect(Audio.getScene()).toBe("drive")
		end)

		t.it("grows wind and tyre roar with speed, sprays on wet roads, squeals on slip, thumps on landing", function()
			local ui, Audio = setup()
			local manifest = {}
			for _, id in
				{ "wind", "road_rumble", "road_wet", "tire_squeal", "tire_skid", "susp_thump_1", "susp_thump_2" }
			do
				manifest[id] = { asset = 70, bus = "effects", loop = string.sub(id, 1, 4) ~= "susp", baseVolume = 1 }
			end
			manifest.impact_heavy = { asset = 71, bus = "effects", loop = false, baseVolume = 1 }
			Audio.setManifest(manifest)
			local CarEffects = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Audio/CarEffects")
			local fx = CarEffects.new()
			local function drive(speed, slip, grounded, vertical, handbrake)
				local state = {
					speed = speed,
					slip = slip,
					grounded = grounded,
					handbrake = handbrake == true,
				}
				CarEffects.step(fx, state, vertical, 1 / 60)
				return table.clone(fx.levels)
			end
			local slow = drive(40, 0, true, 0)
			local fast = drive(220, 0, true, 0)
			expect(fast.wind).toBeGreaterThan(slow.wind * 4)
			expect(fast.roar).toBeGreaterThan(slow.roar)
			expect(fast.wet).toBe(0)
			expect(fast.squeal).toBe(0)
			expect(fx.loops.wind.player.Volume).toBeNear(fast.wind, 1e-6)
			ui.env.workspace:SetAttribute("Wetness", 1)
			local wet = drive(220, 0, true, 0)
			expect(wet.wet).toBeGreaterThan(0.5)
			expect(wet.roar).toBeLessThan(fast.roar)
			ui.env.workspace:SetAttribute("Wetness", 0)
			local sliding = drive(120, 0.8, true, 0)
			expect(sliding.squeal).toBeGreaterThan(0.9)
			expect(drive(120, 0.8, false, 0).squeal).toBe(0) -- airborne tyres are silent
			-- a landing at 35 studs/s plays a thump
			drive(120, 0, false, -35)
			drive(120, 0, true, 0)
			local root = audioRoot(ui)
			expect(root:FindFirstChild("Shot_susp_thump_1")).toBeTruthy()
			CarEffects.impact(90)
			expect(root:FindFirstChild("Shot_impact_heavy")).toBeTruthy()
			-- tunnels: less wind, more roar
			Audio.setZone("tunnel")
			ui.env.advance(1 / 60, 240)
			local tunnel = drive(220, 0, true, 0)
			expect(tunnel.wind).toBeLessThan(fast.wind)
			expect(tunnel.roar).toBeGreaterThan(fast.roar)
			print(
				string.format(
					"[measure] speed sounds at 40 / 220 studs/s: wind %.2f / %.2f, roar %.2f / %.2f; wet spray %.2f; tunnel wind %.2f roar %.2f",
					slow.wind,
					fast.wind,
					slow.roar,
					fast.roar,
					wet.wet,
					tunnel.wind,
					tunnel.roar
				)
			)
			CarEffects.destroy(fx)
		end)

		t.it("prefers AssetRegistry ids over the manifest", function()
			local ui, Audio = setup()
			Audio.setManifest({ radio_alert = { asset = 0, bus = "radio", loop = false, baseVolume = 1 } })
			local Registry = ui.module("Config/AssetRegistry")
			Registry.Sounds.radio_alert = "rbxassetid://777"
			expect((Audio.resolve("radio_alert"))).toBe("rbxassetid://777")
			Registry.Sounds.radio_alert = nil
			expect((Audio.resolve("radio_alert"))).toBeNil()
		end)

		t.it("the real manifest only ever resolves uploaded ids", function()
			local ui, Audio = setup()
			local manifest = ui.module("Config/AudioManifest")
			local uploaded, pending = 0, 0
			for id, entry in manifest do
				local content = Audio.resolve(id)
				if entry.asset == 0 then
					expect(content).toBeNil()
					pending += 1
				else
					expect(content).toBe("rbxassetid://" .. entry.asset)
					uploaded += 1
				end
			end
			print(
				string.format("[measure] audio manifest: %d ids playable now, %d waiting for upload", uploaded, pending)
			)
		end)
	end)

	t.describe("VehicleAudioController", function()
		local CONTROLLERS =
			{ "ProfileController", "InputController", "AudioController", "VehicleController", "VehicleAudioController" }

		local function fakeManifest(ui: any)
			local Catalog = ui.module("Config/VehicleCatalog")
			local manifest = {}
			local EngineAudio = ui.module("Config/EngineAudio")
			local refs =
				{ idle = 800, low = 1700, mid = 3100, high = 5300, top = 7200, off_low = 1950, off_high = 4200 }
			for _, def in Catalog.all() do
				local _, profile = EngineAudio.resolve(def.id, def.audio)
				for layer, ref in refs do
					manifest[EngineAudio.soundId(profile.bank, layer)] =
						{ asset = 900, bus = "engine", loop = true, baseVolume = 0.85, refRpm = ref }
				end
			end
			manifest.turbo_whistle = { asset = 903, bus = "engine", loop = true, baseVolume = 0.5 }
			manifest.exhaust_pop_1 = { asset = 902, bus = "engine", loop = false, baseVolume = 0.8 }
			for _, id in
				{
					"siren_wail",
					"siren_yelp",
					"siren_phaser",
					"siren_hilo",
					"siren_airhorn",
					"horn_standard",
					"tire_squeal",
					"wind",
					"road_rumble",
				}
			do
				manifest[id] = {
					asset = 901,
					bus = if string.sub(id, 1, 5) == "siren" or string.sub(id, 1, 4) == "horn"
						then "siren"
						else "effects",
					loop = true,
					baseVolume = 0.9,
				}
			end
			ui.controller("AudioController").setManifest(manifest)
		end

		local function remoteCar(ui: any, position: any): any
			local Builder = ui.module("Vehicle/VehicleBuilder")
			local Catalog = ui.module("Config/VehicleCatalog")
			local GameConfig = ui.module("Config/GameConfig")
			local model = Builder.build(Catalog.get("warden"), {}, { plate = "RMT" })
			model:SetAttribute(GameConfig.VehicleAttributes.OwnerUserId, 555)
			model:SetAttribute(GameConfig.VehicleAttributes.VehicleId, "warden")
			model:PivotTo(ui.env.roblox.CFrame.new(position))
			model.Parent = ui.env.workspace
			model:AddTag(GameConfig.Tags.PlayerVehicle)
			return model
		end

		t.it("keeps the older band helpers working", function()
			local ui = UiEnv.new(t)
			local VA = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/VehicleAudioController")
			local refs = { 1500, 3500, 6000 }
			local weights, pitches = VA.bandMix(refs, 1000)
			expect(weights).toEqual({ 1, 0, 0 })
			weights = VA.bandMix(refs, 2500)
			expect(weights[1] ^ 2 + weights[2] ^ 2).toBeNear(1, 1e-9)
			weights, pitches = VA.bandMix(refs, 7000)
			expect(pitches[3]).toBeNear(7000 / 6000, 1e-9)
			expect(VA.estimateRpm(nil, 0)).toBe(850)
			expect(VA.estimateRpm(nil, 100)).toBeGreaterThan(850)
		end)

		t.it("creates nothing with the real manifest while every engine and siren id is still 0", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			ui.sit()
			local remote = remoteCar(ui, ui.env.roblox.Vector3.new(40, 3, 0))
			remote:SetAttribute("LightStage", 3)
			remote:SetAttribute("SirenTone", "wail")
			ui.env.advance(1 / 30, 20)
			local manifest = ui.module("Config/AudioManifest")
			local anyEngine = false
			for id, entry in manifest do
				if string.sub(id, 1, 7) == "engine_" and entry.asset ~= 0 then
					anyEngine = true
				end
			end
			if not anyEngine then
				expect(countClass(ui.env.game, "AudioPlayer")).toBe(0)
				expect(countClass(ui.env.game, "AudioEmitter")).toBe(0)
			end
			expect(ui.env.errors()).toEqual({})
		end)

		t.it("borrows the nearest engine bank while a car's own is not uploaded", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			local EngineVoice =
				ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Audio/EngineVoice")
			local Audio = ui.controller("AudioController")
			local manifest = {}
			for _, layer in { "idle", "low", "mid", "high", "top", "off_low", "off_high" } do
				manifest["engine_v8_" .. layer] =
					{ asset = 900, bus = "engine", loop = true, baseVolume = 0.85, refRpm = 2000 }
			end
			Audio.setManifest(manifest)
			local voice = EngineVoice.new("fury", "v8_muscle", 750, 6500, 250)
			expect(voice.profileId).toBe("v8_super")
			expect(voice.bank).toBe("v8")
			EngineVoice.destroy(voice)
			Audio.setManifest({})
			expect(EngineVoice.new("fury", "v8_muscle", 750, 6500, 250)).toBeNil()
			expect(audioRoot(ui):FindFirstChild("EngineIn")).toBeNil()
		end)

		t.it("steps the engine back for a hit and muffles the cockpit view", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			fakeManifest(ui)
			ui.sit()
			ui.env.advance(1 / 60, 60)
			local root = audioRoot(ui)
			local bus = root:FindFirstChild("Bus_engine")
			local HIT = ui.module("Config/AudioMix").HIT
			local Vehicle = ui.controller("VehicleController")
			local before = bus.Volume
			local function hit(speed: number): (number, number) -- lowest share, seconds below 90 %
				Vehicle.Impact:Fire(speed, ui.env.roblox.Vector3.zero)
				local low, below = 1, 0
				for _ = 1, 180 do
					ui.env.advance(1 / 60, 1)
					local share = bus.Volume / before
					low = math.min(low, share)
					if share < 0.9 then
						below += 1 / 60
					end
				end
				expect(bus.Volume).toBeNear(before, 1e-3)
				return low, below
			end
			local hardLow, hardTime = hit(HIT.full)
			local softLow, softTime = hit(35)
			print(
				string.format(
					"[measure] engine during a hit: %.2f for %.2f s (hard), %.2f for %.2f s (35 studs/s)",
					hardLow,
					hardTime,
					softLow,
					softTime
				)
			)
			expect(hardLow).toBeLessThan(HIT.engine + 0.05)
			expect(hardTime).toBeLessThan(1.1)
			expect(softLow).toBeGreaterThan(hardLow + 0.2)
			expect(softTime).toBeLessThan(hardTime)

			local Camera = ui.controller("CameraController")
			local outside = root:FindFirstChild("Cabin_outside")
			expect(outside.Bypass).toBe(true)
			Camera.setMode("cockpit")
			ui.env.advance(1 / 60, 90)
			expect(outside.Gain).toBeLessThan(-6)
			Camera.setMode("chase")
			ui.env.advance(1 / 60, 90)
			expect(outside.Gain).toBe(0)
		end)

		t.it("plays the local engine 2D and remote cars 3D, swaps siren tones and ducks for the air horn", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			fakeManifest(ui)
			ui.sit()
			ui.env.workspace.CurrentCamera.CFrame = ui.env.roblox.CFrame.new(0, 5, 10)
			local VA = ui.controller("VehicleAudioController")
			ui.env.advance(1 / 30, 3)
			local localVoice = VA.voiceOf(ui.scene.model)
			expect(localVoice).toBeTruthy()
			local engine = localVoice.engine
			expect(engine).toBeTruthy()
			expect(#engine.handles).toBe(7)
			expect(engine.profileId).toBe("v8_sedan")
			expect(engine.bank).toBe("v8")
			expect(ui.controller("AudioController").getScene()).toBe("drive")
			-- 2D: layers -> EngineIn -> overdrive -> tone -> load low-pass -> limiter tremolo -> engine bus
			local root = audioRoot(ui)
			local first = engine.handles[1].player
			expect(first.Parent).toBe(root)
			expect(wiresFrom(root, first)[1].TargetInstance.Name).toBe("EngineIn")
			local input = root:FindFirstChild("EngineIn")
			local drive = wiresFrom(root, input)[1].TargetInstance
			expect(drive.ClassName).toBe("AudioDistortion")
			local tone = wiresFrom(root, drive)[1].TargetInstance
			expect(tone.ClassName).toBe("AudioEqualizer")
			local load = wiresFrom(root, tone)[1].TargetInstance
			expect(load.ClassName).toBe("AudioFilter")
			local tremolo = wiresFrom(root, load)[1].TargetInstance
			expect(tremolo.ClassName).toBe("AudioTremolo")
			expect(wiresFrom(root, tremolo)[1].TargetInstance.Name).toBe("Bus_engine")
			-- rpm and throttle drive the mix
			-- (the chassis sim rewrites DriveState every frame, so pin it)
			local Vehicle = ui.controller("VehicleController")
			local realState = Vehicle.getState
			local pin = { rpm = 5300, throttle = 1 }
			Vehicle.getState = function()
				local state = realState()
				if state then
					state.rpm = pin.rpm
					state.throttle = pin.throttle
					state.shifting = false
				end
				return state
			end
			ui.env.advance(1 / 60, 60)
			local function volumeOf(index)
				return engine.handles[index].player.Volume
			end
			expect(volumeOf(4)).toBeGreaterThan(volumeOf(1)) -- high band over idle
			expect(volumeOf(4)).toBeGreaterThan(volumeOf(7)) -- on-throttle over overrun
			expect(engine.handles[4].player.PlaybackSpeed).toBeNear(5300 / 5300, 0.02)
			local stockHz = load.Frequency
			expect(stockHz).toBeGreaterThan(3000) -- open under load
			pin.throttle = 0
			ui.env.advance(1 / 60, 60)
			expect(volumeOf(7)).toBeGreaterThan(volumeOf(4)) -- overrun loop off throttle
			expect(load.Frequency).toBeLessThan(stockHz * 0.6) -- muffled on the overrun
			-- the garage fits an exhaust and a turbo (attributes written by the server)
			pin.throttle = 1
			ui.env.advance(1 / 60, 60)
			local stockVolume, stockDrive, stockHigh = volumeOf(4), drive.Level, tone.HighGain - tone.MidGain
			expect(engine.inductionHandle).toBeNil()
			ui.scene.model:SetAttribute("Tune_exhaust", 4)
			ui.scene.model:SetAttribute("Tune_turbo", 2)
			ui.env.advance(1 / 60, 60)
			expect(volumeOf(4)).toBeGreaterThan(stockVolume * 1.5) -- louder
			expect(drive.Level).toBeGreaterThan(stockDrive + 0.2) -- more overdrive
			expect(tone.HighGain - tone.MidGain).toBeGreaterThan(stockHigh + 5) -- brighter
			expect(load.Frequency).toBeGreaterThan(stockHz * 2)
			expect(engine.inductionHandle).toBeTruthy()
			ui.scene.model:SetAttribute("Tune_exhaust", nil)
			ui.scene.model:SetAttribute("Tune_turbo", nil)
			ui.env.advance(1 / 60, 60)
			expect(volumeOf(4)).toBeNear(stockVolume, stockVolume * 0.05)
			expect(engine.inductionHandle).toBeNil()
			-- the exhaust voicing of the garage (style attribute)
			local quietBass, quietVolume = tone.LowGain, volumeOf(4)
			ui.scene.model:SetAttribute("Style", "exhaustBass=5;muffler=delete")
			ui.env.advance(1 / 60, 60)
			expect(volumeOf(4)).toBeGreaterThan(quietVolume * 1.2)
			expect(tone.LowGain).toBeGreaterThan(quietBass + 2)
			ui.scene.model:SetAttribute("Style", "")
			ui.env.advance(1 / 60, 60)
			expect(tone.LowGain).toBeNear(quietBass, 0.01)
			-- limiter: tremolo engaged at the redline with the throttle down
			local state = realState()
			pin.rpm = state.redline * 1.02
			pin.throttle = 1
			ui.env.advance(1 / 60, 10)
			expect(tremolo.Bypass).toBe(false)
			pin.rpm = 3000
			ui.env.advance(1 / 60, 10)
			expect(tremolo.Bypass).toBe(true)
			Vehicle.getState = realState

			local remote = remoteCar(ui, ui.env.roblox.Vector3.new(60, 3, 0))
			ui.env.advance(1 / 30, 2)
			local voice = VA.voiceOf(remote)
			expect(voice).toBeTruthy()
			local chassis = remote.PrimaryPart
			expect(countClass(chassis, "AudioEmitter")).toBe(1) -- one engine emitter for every layer
			expect(#voice.engine.handles).toBe(7)
			expect(voice.engine.profileId).toBe("v8_muscle")
			expect(chassis:FindFirstChild("Air_engine").ClassName).toBe("AudioFilter")
			remote:SetAttribute("LightStage", 3)
			remote:SetAttribute("SirenTone", "wail")
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_wail")).toBeTruthy()
			remote:SetAttribute("SirenTone", "yelp")
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_wail")).toBeNil()
			expect(chassis:FindFirstChild("Loop_siren_yelp")).toBeTruthy()
			expect(countClass(chassis, "AudioEmitter")).toBe(2) -- the siren group
			expect(chassis:FindFirstChild("Air_siren").ClassName).toBe("AudioFilter")
			local yelp = chassis:FindFirstChild("Loop_siren_yelp")
			-- other players hear the voicing too
			local pitchBefore = yelp.PlaybackSpeed
			expect(chassis:FindFirstChild("Tone")).toBeNil()
			remote:SetAttribute("Style", "exhaustPop=-4;sirenPitch=6;sirenHigh=3")
			ui.env.advance(1 / 30, 2)
			local tones = {}
			for _, item in chassis:GetChildren() do
				if item.Name == "Tone" then
					table.insert(tones, item.HighGain)
				end
			end
			table.sort(tones)
			expect(tones).toEqual({ -4, 3 })
			expect(yelp.PlaybackSpeed / pitchBefore).toBeNear(2 ^ 0.25, 0.01)
			remote:SetAttribute("Style", "")
			ui.env.advance(1 / 30, 2)
			local before = yelp.Volume
			remote:SetAttribute("Horn", true)
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_airhorn")).toBeTruthy()
			expect(yelp.Volume).toBeNear(before * VA.SIREN_DUCK, 1e-6)
			remote:SetAttribute("Horn", false)
			ui.env.advance(1 / 30, 2)
			-- Doppler: a car closing in sounds higher, a car leaving lower
			chassis.AssemblyLinearVelocity = ui.env.roblox.Vector3.new(-150, 0, 0)
			ui.env.advance(1 / 30, 15)
			local closing = yelp.PlaybackSpeed
			expect(closing).toBeGreaterThan(1.1)
			chassis.AssemblyLinearVelocity = ui.env.roblox.Vector3.new(150, 0, 0)
			ui.env.advance(1 / 30, 15)
			expect(yelp.PlaybackSpeed).toBeLessThan(0.92)
			print(
				string.format(
					"[measure] siren doppler at 150 studs/s: x%.3f closing, x%.3f leaving",
					closing,
					yelp.PlaybackSpeed
				)
			)
			chassis.AssemblyLinearVelocity = ui.env.roblox.Vector3.new(0, 0, 0)
			remote:SetAttribute("LightStage", 1)
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_yelp")).toBeNil()
			expect(chassis:FindFirstChild("Loop_siren_airhorn")).toBeNil()

			-- far away: the remote car's voice is dropped with its instances
			remote:PivotTo(ui.env.roblox.CFrame.new(5000, 3, 0))
			ui.env.advance(1 / 30, 2)
			expect(VA.voiceOf(remote)).toBeNil()
			expect(countClass(chassis, "AudioPlayer")).toBe(0)
		end)
	end)
end
