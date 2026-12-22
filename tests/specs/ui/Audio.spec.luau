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

		t.it("builds bus faders wired master -> device output", function()
			local ui, Audio = setup()
			local root = audioRoot(ui)
			expect(root).toBeTruthy()
			local master = root:FindFirstChild("Bus_master")
			local output = root:FindFirstChild("Output")
			expect(output.ClassName).toBe("AudioDeviceOutput")
			expect(wiresFrom(root, master)[1].TargetInstance).toBe(output)
			for _, bus in Audio.BUSES do
				if bus ~= "master" then
					local fader = root:FindFirstChild("Bus_" .. bus)
					expect(fader.ClassName).toBe("AudioFader")
					expect(wiresFrom(root, fader)[1].TargetInstance).toBe(master)
				end
			end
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
			local gain = part:FindFirstChild("Gain_siren_wail")
			local emitter = part:FindFirstChild("Emitter_siren_wail")
			expect(loop.ClassName).toBe("AudioPlayer")
			expect(loop.Looping).toBe(true)
			expect(gain.ClassName).toBe("AudioFader")
			expect(emitter.ClassName).toBe("AudioEmitter")
			expect(wiresFrom(part, loop)[1].TargetInstance).toBe(gain)
			expect(wiresFrom(part, gain)[1].TargetInstance).toBe(emitter)
			-- gain = base volume x siren bus (0.7) x master (1)
			expect(gain.Volume).toBeNear(0.9 * 0.7, 1e-6)
			Audio.setBusVolume("master", 0.5)
			expect(gain.Volume).toBeNear(0.9 * 0.7 * 0.5, 1e-6)
			siren.destroy()
			expect(#part:GetChildren()).toBe(0)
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
			for _, def in Catalog.all() do
				for band, ref in { low = 1500, mid = 3500, high = 6000 } do
					manifest["engine_" .. def.audio .. "_" .. band] =
						{ asset = 900, bus = "engine", loop = true, baseVolume = 0.85, refRpm = ref }
				end
			end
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
				manifest[id] = { asset = 901, bus = "siren", loop = true, baseVolume = 0.9 }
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

		t.it("cross-fades the bands with equal power and pitches them by rpm", function()
			local ui = UiEnv.new(t)
			local VA = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/VehicleAudioController")
			local refs = { 1500, 3500, 6000 }
			local weights, pitches = VA.bandMix(refs, 1000)
			expect(weights).toEqual({ 1, 0, 0 })
			weights = VA.bandMix(refs, 2500)
			expect(weights[1] ^ 2 + weights[2] ^ 2).toBeNear(1, 1e-9)
			expect(weights[1]).toBeNear(weights[2], 1e-9)
			weights, pitches = VA.bandMix(refs, 7000)
			expect(weights).toEqual({ 0, 0, 1 })
			expect(pitches[3]).toBeNear(7000 / 6000, 1e-9)
			expect(pitches[1]).toBe(2) -- clamped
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

		t.it("plays the local engine 2D and remote cars 3D, swaps siren tones and ducks for the air horn", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			fakeManifest(ui)
			ui.sit()
			ui.env.workspace.CurrentCamera.CFrame = ui.env.roblox.CFrame.new(0, 5, 10)
			local VA = ui.controller("VehicleAudioController")
			local localVoice = VA.voiceOf(ui.scene.model)
			ui.env.advance(1 / 30, 3)
			localVoice = VA.voiceOf(ui.scene.model)
			expect(localVoice).toBeTruthy()
			expect(#localVoice.bands).toBe(3)
			-- 2D: the engine loops live in the audio folder, wired into the engine bus
			local root = audioRoot(ui)
			local band = localVoice.bands[1].handle.player
			expect(band.Parent).toBe(root)
			expect(wiresFrom(root, band)[1].TargetInstance.Name).toBe("Bus_engine")
			-- rpm drives the mix
			-- (the chassis sim rewrites DriveState every frame, so pin the rpm)
			local Vehicle = ui.controller("VehicleController")
			local realState = Vehicle.getState
			Vehicle.getState = function()
				local state = realState()
				if state then
					state.rpm = 6000
				end
				return state
			end
			ui.env.advance(1 / 30, 2)
			expect(localVoice.bands[3].handle.player.Volume).toBeGreaterThan(localVoice.bands[1].handle.player.Volume)

			local remote = remoteCar(ui, ui.env.roblox.Vector3.new(60, 3, 0))
			ui.env.advance(1 / 30, 2)
			local voice = VA.voiceOf(remote)
			expect(voice).toBeTruthy()
			local chassis = remote.PrimaryPart
			expect(countClass(chassis, "AudioEmitter")).toBe(3)
			remote:SetAttribute("LightStage", 3)
			remote:SetAttribute("SirenTone", "wail")
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_wail")).toBeTruthy()
			remote:SetAttribute("SirenTone", "yelp")
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_wail")).toBeNil()
			expect(chassis:FindFirstChild("Loop_siren_yelp")).toBeTruthy()
			local gain = chassis:FindFirstChild("Gain_siren_yelp")
			local before = gain.Volume
			remote:SetAttribute("Horn", true)
			ui.env.advance(1 / 30, 2)
			expect(chassis:FindFirstChild("Loop_siren_airhorn")).toBeTruthy()
			expect(gain.Volume).toBeNear(before * VA.SIREN_DUCK, 1e-6)
			remote:SetAttribute("Horn", false)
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
