-- Mode and tutorial screens on the client with every input device: the Modes
-- page from the menu (rank gates, START through StartActivity, gamepad
-- focus), the activity HUD strip and countdown, the results card, the
-- tutorial instruction card (key glyphs / touch), SKIP, the graduation card,
-- the new-recruit banner and the first-shift auto start.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"TrafficController",
		"DispatchController",
		"PursuitController",
		"RadarController",
		"HudController",
		"DispatchUiController",
		"RadarUiController",
		"MinimapController",
		"GarageUiController",
		"SettingsUiController",
		"ActivityController",
		"ActivityUiController",
		"TutorialController",
		"MenuController",
		"TutorialUiController",
	}

	local function setup(options: { [string]: any }?)
		local opts = options or {}
		local ui = UiEnv.new(t, { drive = opts.drive, reducedMotion = true })
		ui.start(CONTROLLERS)
		ui.profile(opts.profile)
		if opts.device then
			ui.device(opts.device)
		end
		return ui
	end

	local function graduate(p: any)
		p.tutorial.completed = true
	end

	local function state(ui: any, fields: { [string]: any }): any
		local now = ui.env.serverTime()
		local base: { [string]: any } = {
			modeId = "timeattack",
			variantId = "tunnel_run",
			title = "Time Attack - Tunnel Run",
			phase = "running",
			startedAt = now - 5,
			endsAt = now + 60,
			objective = "Hit every gate in order",
			progress = 1,
			goal = 6,
			score = 0,
			scoreKind = "time",
		}
		for key, value in fields do
			base[key] = value
		end
		return base
	end

	t.it("builds every mode screen without errors on keyboard, gamepad and touch", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui = setup({ device = device })
			for _, name in { "Activity", "Modes", "Tutorial", "TutorialBanner" } do
				local gui = ui.gui(name)
				expect(gui).toBeTruthy()
				expect(gui.ResetOnSpawn).toBe(false)
			end
			print(
				string.format(
					"[measure] %s: Activity %d, Modes %d, Tutorial %d instances",
					device,
					#ui.gui("Activity"):GetDescendants(),
					#ui.gui("Modes"):GetDescendants(),
					#ui.gui("Tutorial"):GetDescendants()
				)
			)
			expect(ui.env.errors()).toEqual({})
		end
	end)

	t.it("opens the Modes page from the menu with rank gates and starts a mode", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui = setup({ device = device, profile = graduate })
			local Menu = ui.controller("MenuController")
			local main = ui.find(ui.gui("Menu"), "Main")
			expect(ui.find(main, "Modes").Visible).toBe(true)
			ui.click(ui.find(main, "Modes"))
			expect(Menu.getState()).toBe("modes")
			local page = ui.gui("Modes")
			expect(page.Enabled).toBe(true)
			expect(ui.hasText(page, "TIME ATTACK")).toBe(true)
			expect(ui.hasText(page, "ELITE PURSUIT")).toBe(true)
			expect(ui.hasText(page, "RANK 9")).toBe(true)
			if device == "gamepad" then
				expect(ui.env.game:GetService("GuiService").SelectedObject).toBe(ui.find(page, "Mode1"))
			end
			-- a locked mode says so and does not start
			ui.click(ui.find(page, "Mode5"))
			expect(ui.find(page, "GateText").Text).toContain("rank 9")
			local asked = nil
			ui.env.onInvoke("StartActivity", function(modeId, variantId)
				asked = { modeId, variantId }
				return true, true
			end)
			ui.click(ui.find(page, "Start"))
			expect(asked).toBeNil()
			-- Time Attack, second route
			ui.click(ui.find(page, "Mode2"))
			ui.click(ui.find(page, "Variant2"))
			ui.click(ui.find(page, "Start"))
			expect(asked[1]).toBe("timeattack")
			expect(asked[2]).toBe("tunnel_run")
			expect(page.Enabled).toBe(false)
			expect(Menu.getState()).toBe("hidden")
			expect(ui.env.errors()).toEqual({})
		end
	end)

	t.it("Back returns to the menu and the Menu action steps back too", function()
		local ui = setup({ profile = graduate })
		local Menu = ui.controller("MenuController")
		ui.click(ui.find(ui.gui("Menu"), "Modes"))
		ui.click(ui.find(ui.gui("Modes"), "Back"))
		expect(Menu.getState()).toBe("main")
		expect(ui.gui("Modes").Enabled).toBe(false)
		ui.click(ui.find(ui.gui("Menu"), "Modes"))
		ui.press("Menu")
		expect(Menu.getState()).toBe("main")
		expect(ui.gui("Modes").Enabled).toBe(false)
	end)

	t.it("shows the HUD strip, the countdown and the results card while driving", function()
		for _, device in { "keyboard", "touch" } do
			local ui = setup({ drive = "sentinel", device = device, profile = graduate })
			ui.sit()
			local Vector3 = ui.env.roblox.Vector3
			local gui = ui.gui("Activity")
			ui.env.receive(
				"ActivityState",
				state(
					ui,
					{
						phase = "countdown",
						startedAt = ui.env.serverTime() + 2.5,
						checkpoints = { Vector3.new(0, 0, -600), Vector3.new(0, 0, -1200) },
						nextCheckpoint = 1,
					}
				),
				{}
			)
			ui.env.advance(1 / 60, 10)
			expect(ui.shown(ui.find(gui, "Strip"))).toBe(true)
			expect(ui.find(gui, "Countdown").Text).toBe("3")
			expect(ui.find(gui, "Title").Text).toBe("TIME ATTACK - TUNNEL RUN")
			expect(ui.find(gui, "Distance").Text).toContain("GATE 1/2")
			-- client-side gates exist in the world, two of them
			local gates = ui.env.workspace:FindFirstChild("ActivityGates")
			expect(gates).toBeTruthy()
			expect(#gates:GetChildren()).toBe(2)
			-- running: a time counts up
			ui.env.receive(
				"ActivityState",
				state(ui, { checkpoints = { Vector3.new(0, 0, -600), Vector3.new(0, 0, -1200) }, nextCheckpoint = 2 }),
				{}
			)
			ui.env.advance(1 / 60, 10)
			expect(ui.find(gui, "Timer").Text).toContain(":")
			expect(#gates:GetChildren()).toBe(1)
			-- the menu hides the strip
			ui.press("Menu")
			expect(ui.shown(ui.find(gui, "Strip"))).toBe(false)
			ui.press("Menu")
			-- finished: the results card
			ui.env.receive(
				"ActivityState",
				state(ui, {
					phase = "finished",
					result = "completed",
					grade = "A",
					best = 61.2,
					newBest = true,
					score = 61.2,
					boardId = "timeattack.tunnel_run",
					boardRank = 4,
					stats = { { label = "Time", value = "1:01.2" } },
					reward = {
						title = "x",
						result = "completed",
						lines = { { label = "Grade A", credits = 384, xp = 84 } },
						totalCredits = 384,
						totalXp = 84,
						rankBefore = 1,
						rankAfter = 1,
					},
				}),
				{ ["timeattack.tunnel_run"] = 61.2 }
			)
			ui.env.advance(1 / 60, 10)
			local card = ui.find(gui, "Results")
			expect(ui.shown(card)).toBe(true)
			expect(ui.find(card, "Grade").Text).toBe("A")
			expect(ui.hasText(card, "NEW PERSONAL BEST")).toBe(true)
			expect(ui.hasText(card, "WEEKLY BOARD  #4")).toBe(true)
			expect(ui.hasText(card, "+$384")).toBe(true)
			expect(ui.shown(ui.find(gui, "Strip"))).toBe(false)
			expect(#gates:GetChildren()).toBe(0)
			ui.click(ui.find(card, "Close"))
			expect(ui.shown(card)).toBe(false)
			-- a failed run: the Decline action dismisses the card (gamepad / keyboard while driving)
			ui.env.receive("ActivityState", state(ui, { phase = "finished", result = "timeout" }), {})
			ui.env.advance(1 / 60, 5)
			expect(ui.shown(card)).toBe(true)
			expect(ui.find(card, "Result").Text).toBe("TIME UP")
			expect(ui.find(card, "Grade").Text).toBe("")
			ui.press("Decline")
			expect(ui.shown(card)).toBe(false)
			expect(ui.env.errors()).toEqual({})
		end
	end)

	t.it("guides the tutorial with key glyphs, SKIP, the banner and the graduation card", function()
		local ui = setup({ drive = "sentinel" })
		-- a new recruit on the main menu sees the banner
		expect(ui.shown(ui.find(ui.gui("TutorialBanner"), "Banner"))).toBe(false) -- not until a frame passes
		ui.env.advance(1 / 60, 10)
		expect(ui.shown(ui.find(ui.gui("TutorialBanner"), "Banner"))).toBe(true)
		-- entering the car starts the first shift (once)
		local starts = 0
		ui.env.onInvoke("StartActivity", function(modeId)
			if modeId == "training" then
				starts += 1
			end
			return true, true
		end)
		ui.sit()
		ui.env.advance(1 / 60, 5)
		expect(starts).toBe(1)
		ui.env.receive(
			"ActivityState",
			state(
				ui,
				{
					modeId = "training",
					variantId = "academy",
					title = "Training",
					endsAt = nil,
					step = "lights",
					progress = 1,
					scoreKind = "none",
				}
			),
			{}
		)
		ui.env.advance(1 / 60, 10)
		local card = ui.find(ui.gui("Tutorial"), "Card")
		expect(ui.shown(card)).toBe(true)
		expect(ui.find(card, "Counter").Text).toBe("STEP 2 / 6")
		expect(ui.find(card, "Title").Text).toBe("LIGHTS ON")
		local binding = ui.controller("InputController").getBindingText("LightsUp")
		expect(binding).never.toBe("")
		expect(ui.find(ui.find(card, "KeyRow"), "Text").Text).toBe(binding)
		-- the activity strip stays hidden for training (the card replaces it)
		expect(ui.shown(ui.find(ui.gui("Activity"), "Strip"))).toBe(false)
		ui.device("touch")
		ui.env.advance(1 / 60, 10)
		expect(ui.find(card, "Caption").Text).toBe("USE THE ON-SCREEN BUTTON")
		-- the hint appears after a while
		expect(ui.find(card, "Hint").Visible).toBe(false)
		ui.env.advance(0.5, 30)
		expect(ui.find(card, "Hint").Visible).toBe(true)
		-- SKIP leaves the activity
		ui.env.clearFired()
		ui.click(ui.find(card, "Skip"))
		expect(#ui.env.fired("LeaveActivity")).toBe(1)
		-- graduation
		ui.env.receive(
			"ActivityState",
			state(
				ui,
				{
					modeId = "training",
					variantId = "academy",
					title = "Training",
					phase = "finished",
					result = "completed",
					stats = { { label = "Shift time", value = "0:54" } },
				}
			),
			{}
		)
		ui.env.advance(1 / 60, 5)
		local grad = ui.find(ui.gui("Tutorial"), "Graduation")
		expect(ui.shown(grad)).toBe(true)
		expect(ui.find(grad, "Title").Text).toBe("ACADEMY COMPLETE")
		expect(ui.find(grad, "Bonus").Text).toContain("27,000")
		expect(ui.hasText(grad, "GARAGE")).toBe(true)
		-- no activity results card for training
		expect(ui.shown(ui.find(ui.gui("Activity"), "Results"))).toBe(false)
		ui.click(ui.find(grad, "Continue"))
		expect(ui.shown(grad)).toBe(false)
		expect(ui.env.errors()).toEqual({})
	end)
end
