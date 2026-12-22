-- Dispatch column (transcript, offer card, active card, calls board) and the
-- radio (cues, voiced dispatcher lines, TTS budget and cache, radio chain).

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"DispatchController",
		"DispatchUiController",
		"RadioController",
	}

	local function incident(env: any, fields: { [string]: any }?): any
		local base = {
			id = 7,
			kind = "speeding",
			title = "Speeding vehicle",
			phase = "Reported",
			priority = 2,
			origin = "dispatch",
			position = env.roblox.Vector3.new(400, 0, 0),
			road = "Ring Road",
			district = "Downtown",
			heading = "northbound",
			vehicleColor = "blue",
			vehicleClass = "coupe",
			plate = "7KM241",
			units = {},
			createdAt = env.serverTime(),
			expiresAt = env.serverTime() + 12,
			difficulty = 2,
			resolve = 1,
			payout = 220,
			offeredTo = { 900 },
		}
		for key, value in fields or {} do
			base[key] = value
		end
		return base
	end

	local function line(fields: { [string]: any }): any
		local base = { id = 1, speaker = "dispatch", voice = "delta", priority = 1, text = "", segments = {} }
		for key, value in fields do
			base[key] = value
		end
		return base
	end

	local function setup(options: { [string]: any }?)
		local opts = options or {}
		local ui = UiEnv.new(t, { drive = opts.drive, controllers = CONTROLLERS, reducedMotion = true })
		ui.profile(opts.profile)
		if opts.drive then
			ui.sit()
		end
		return ui, ui.controller("DispatchUiController")
	end

	t.describe("dispatch column", function()
		t.it("builds for keyboard, gamepad and touch and shows only while driving", function()
			for _, device in { "keyboard", "gamepad", "touch" } do
				local ui = setup({ drive = "sentinel" })
				ui.device(device)
				local gui = ui.gui("Dispatch")
				expect(gui.Enabled).toBe(true)
				expect(gui.ResetOnSpawn).toBe(false)
				expect(ui.env.errors()).toEqual({})
				local accept = ui.find(gui, "Accept")
				if device == "touch" then
					expect(accept.Key.Visible).toBe(false)
				else
					expect(accept.Key.Visible).toBe(true)
				end
			end
			local onFoot = setup()
			expect(onFoot.gui("Dispatch").Enabled).toBe(false)
		end)

		t.it("shows the transcript with speaker tags, escapes text and keeps the last four lines", function()
			local ui = setup()
			local gui = ui.gui("Dispatch")
			ui.env.receive("DispatchLine", line({ text = "Silent alarm from the register." }))
			ui.env.receive("DispatchLine", line({ speaker = "unit", text = "Copy, en route." }))
			ui.env.flush()
			local transcript = ui.find(gui, "Transcript")
			expect(transcript.Visible).toBe(true)
			expect(ui.find(transcript, "Line1").Text).toContain("DISPATCH:</b>")
			expect(ui.find(transcript, "Line1").Text).toContain("Silent alarm from the register.")
			expect(ui.find(transcript, "Line2").Text).toContain("YOU:</b>")
			ui.env.receive("DispatchLine", line({ text = "Units <near> Ring & Main" }))
			for index = 1, 4 do
				ui.env.receive("DispatchLine", line({ text = "update " .. index }))
			end
			ui.env.flush()
			expect(ui.find(transcript, "Line4").Text).toContain("update 4")
			expect(ui.find(transcript, "Line1").Text).toContain("update 1")
			-- quiet spell: the transcript fades away; subtitles off hides it at once
			ui.env.advance(0.5, 32)
			expect(transcript.Visible).toBe(false)
			ui.env.receive("DispatchLine", line({ text = "Units <near> Ring & Main" }))
			ui.env.flush()
			expect(ui.find(transcript, "Line4").Text).toContain("&lt;near&gt; Ring &amp; Main")
			ui.controller("ProfileController").setSetting("subtitles", false)
			ui.env.flush()
			expect(transcript.Visible).toBe(false)
		end)

		t.it("runs the offer countdown, answers with Accept and hides on expiry", function()
			local ui, Dispatch = setup()
			local gui = ui.gui("Dispatch")
			ui.env.receive("IncidentUpdate", incident(ui.env))
			ui.env.flush()
			local card = ui.find(gui, "Offer")
			expect(card.Visible).toBe(true)
			expect(ui.find(card, "Title").Text).toBe("SPEEDING VEHICLE")
			expect(ui.hasText(card, "CODE 2")).toBe(true)
			expect(ui.find(card, "Vehicle").Text).toContain("Blue coupe")
			expect(ui.find(card, "Vehicle").Text).toContain("7KM241")
			expect(ui.find(card, "Payout").Text).toBe("EST. $220")
			expect(ui.find(card, "Seconds").Text).toBe("12")
			ui.env.advance(0.25, 20) -- 5 s
			expect(ui.find(card, "Seconds").Text).toBe("7")
			expect(ui.find(card, "Countdown").Fill.Size.X.Scale).toBeNear(7 / 12, 0.03)

			ui.env.clearFired()
			ui.click(ui.find(card, "Accept"))
			local sent = ui.env.fired("RespondIncident")
			expect(#sent).toBe(1)
			expect(sent[1].args[1]).toBe(7)
			expect(sent[1].args[2]).toBe(true)
			expect(card.Visible).toBe(false)

			-- a second offer that nobody answers disappears when it runs out
			ui.env.receive("IncidentUpdate", incident(ui.env, { id = 8, expiresAt = ui.env.serverTime() + 12 }))
			ui.env.flush()
			expect(card.Visible).toBe(true)
			ui.env.advance(0.5, 26)
			expect(card.Visible).toBe(false)
			expect(Dispatch).toBeTruthy()
		end)

		t.it("declines with the Decline button", function()
			local ui = setup()
			local gui = ui.gui("Dispatch")
			ui.env.receive("IncidentUpdate", incident(ui.env))
			ui.env.flush()
			ui.env.clearFired()
			ui.click(ui.find(gui, "Decline"))
			local sent = ui.env.fired("RespondIncident")
			expect(sent[1].args[2]).toBe(false)
			expect(ui.find(gui, "Offer").Visible).toBe(false)
		end)

		t.it("shows the active incident with phase, level and units", function()
			local ui = setup()
			local gui = ui.gui("Dispatch")
			ui.env.receive(
				"IncidentUpdate",
				incident(ui.env, { phase = "Pursuit", level = 2, units = { 900, 901 }, offeredTo = {} })
			)
			ui.env.flush()
			local card = ui.find(gui, "Active")
			expect(card.Visible).toBe(true)
			expect(ui.hasText(card, "PURSUIT L2")).toBe(true)
			expect(ui.find(card, "Units").Text).toBe("2 UNITS")
			ui.env.receive("IncidentClosed", 7, { result = "resolved", duration = 60 })
			ui.env.flush()
			expect(card.Visible).toBe(false)
		end)

		t.it("toggles the MDT calls board with Map and attaches to a call", function()
			local ui, Dispatch = setup({ drive = "sentinel" })
			local gui = ui.gui("Dispatch")
			ui.env.receive(
				"IncidentUpdate",
				incident(ui.env, { id = 11, offeredTo = {}, units = { 901 }, phase = "Responding" })
			)
			ui.env.flush()
			ui.press("Map")
			expect(Dispatch.isCallsOpen()).toBe(true)
			local board = ui.find(gui, "Calls")
			expect(board.Visible).toBe(true)
			expect(ui.find(board, "Call1").Visible).toBe(true)
			expect(ui.find(board, "Empty").Visible).toBe(false)
			ui.env.clearFired()
			ui.click(ui.find(board, "Call1"):FindFirstChild("Attach"))
			local sent = ui.env.fired("RespondIncident")
			expect(sent[1].args[1]).toBe(11)
			expect(Dispatch.isCallsOpen()).toBe(false)
			ui.press("Map")
			ui.env.clearFired()
			ui.click(ui.find(board, "Request"))
			expect(#ui.env.fired("RequestCall")).toBe(1)
		end)

		t.it("puts gamepad selection on the calls board and releases it on close", function()
			local ui, Dispatch = setup({ drive = "sentinel" })
			ui.device("gamepad")
			local GuiService = ui.env.game:GetService("GuiService")
			Dispatch.toggleCalls(true)
			expect(GuiService.SelectedObject).toBeTruthy()
			expect(GuiService.SelectedObject.Name).toBe("Request")
			Dispatch.toggleCalls(false)
			expect(GuiService.SelectedObject).toBeNil()
		end)
	end)

	t.describe("radio", function()
		local function radioSetup(manifest: any?)
			local ui = setup()
			ui.controller("AudioController").setManifest(manifest or {
				radio_alert = { asset = "rbxassetid://101", bus = "radio" },
				radio_squelch = { asset = "rbxassetid://102", bus = "radio" },
				radio_chirp = { asset = "rbxassetid://103", bus = "radio" },
				radio_click = { asset = 0, bus = "radio" },
				radio_static = { asset = "rbxassetid://104", bus = "radio", loop = true },
			})
			return ui, ui.controller("RadioController")
		end

		local function speeches(ui: any): { any }
			local found = {}
			for _, item in ui.env.game:GetService("SoundService"):GetDescendants() do
				if item:IsA("AudioTextToSpeech") then
					table.insert(found, item)
				end
			end
			return found
		end

		t.it("voices dispatcher lines through the radio chain with a string VoiceId and no auto-translation", function()
			local ui, Radio = radioSetup()
			ui.env.receive("DispatchLine", line({ text = "All units, code four.", priority = 3, tone = "alert" }))
			ui.env.advance(1 / 60, 2)
			local list = speeches(ui)
			expect(#list).toBe(1)
			local speech = list[1]
			expect(speech.AutoLocalize).toBe(false)
			expect(speech.VoiceId).toBeType("string")
			expect(speech.VoiceId).toBe("4") -- Dispatcher Delta
			expect(speech:GetAttribute("TestLoads")).toBe(1)
			-- Speech -> Bandpass -> Distortion -> radio bus
			local wire = speech:FindFirstChildOfClass("Wire")
			expect(wire.SourceInstance).toBe(speech)
			local filter = wire.TargetInstance
			expect(filter.ClassName).toBe("AudioFilter")
			expect(filter.FilterType).toBe(ui.env.roblox.Enum.AudioFilterType.Bandpass)
			local toBus
			for _, item in filter.Parent:GetChildren() do
				if item:IsA("Wire") and item.SourceInstance.ClassName == "AudioDistortion" then
					toBus = item
				end
			end
			expect(toBus.TargetInstance.Name).toBe("Bus_radio")
			-- the alert tone leads, then the voice plays, then the channel frees up
			expect(Radio.isBusy()).toBe(true)
			ui.env.advance(0.1, 100)
			expect(Radio.stats().voiced).toBe(1)
			expect(Radio.isBusy()).toBe(false)
		end)

		t.it("never voices the player's own lines or system lines", function()
			local ui, Radio = radioSetup()
			ui.env.receive("DispatchLine", line({ speaker = "unit", text = "Copy, en route." }))
			ui.env.receive("DispatchLine", line({ speaker = "system", text = "", segments = { "status.EnRoute" } }))
			ui.env.advance(0.1, 60)
			expect(#speeches(ui)).toBe(0)
			expect(Radio.stats().generated).toBe(0)
		end)

		t.it("reuses generated speech for identical lines and respects the generation budget", function()
			local ui, Radio = radioSetup()
			ui.env.receive("DispatchLine", line({ text = "Code four, resume patrol." }))
			ui.env.advance(0.1, 80)
			ui.env.receive("DispatchLine", line({ text = "Code four, resume patrol." }))
			ui.env.advance(0.1, 80)
			expect(Radio.stats().generated).toBe(1)
			expect(Radio.stats().cacheHits).toBe(1)
			expect(Radio.stats().voiced).toBe(2)

			-- a burst of new lines: only the bucket's tokens are generated, the
			-- rest are subtitle-only
			for index = 1, 8 do
				ui.env.receive("DispatchLine", line({ text = "Unit " .. index .. ", report your position." }))
				ui.env.advance(0.1, 2)
			end
			ui.env.advance(0.1, 120)
			local stats = Radio.stats()
			expect(stats.generated).toBeLessOrEqual(1 + Radio.BURST + 1)
			expect(stats.budgetSkips).toBeGreaterThan(0)
			print(
				string.format(
					"[measure] radio burst of 8 new lines: %d generated, %d subtitle-only",
					stats.generated - 1,
					stats.budgetSkips
				)
			)
		end)

		t.it("does not generate speech when the radio bus is muted", function()
			local ui, Radio = radioSetup()
			ui.controller("ProfileController").setSetting("radioVolume", 0)
			ui.env.flush()
			ui.env.receive("DispatchLine", line({ text = "All units, be advised." }))
			ui.env.advance(0.1, 60)
			expect(Radio.stats().generated).toBe(0)
		end)

		t.it("falls back to subtitles when generation fails", function()
			local ui, Radio = radioSetup()
			ui.env.game:GetService("SoundService"):SetAttribute("TestFail", true)
			ui.env.receive("DispatchLine", line({ text = "Dispatch to all units." }))
			ui.env.advance(0.1, 60)
			expect(Radio.stats().voiced).toBe(0)
			expect(Radio.stats().subtitleOnly).toBe(1)
			expect(Radio.isBusy()).toBe(false)
		end)
	end)
end
