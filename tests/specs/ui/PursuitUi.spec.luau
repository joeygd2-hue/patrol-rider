-- Pursuit HUD: appears only during a stop / pursuit, shows Resolve, gap,
-- level, warnings, arrest ring, secure prompt, gadgets, combo toasts; the
-- reward card adds up.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"DispatchController",
		"PursuitController",
		"PursuitUiController",
	}

	local seq = 0
	local function hud(fields: { [string]: any }?): any
		seq += 1
		local base = {
			incidentId = 5,
			phase = "Pursuit",
			resolve = 0.64,
			distance = 120,
			inContact = true,
			pulseCharge = 0.5,
			elapsed = 84,
			cleanScore = 1,
			suspectSpeed = 130,
			unitsInContact = 2,
			seq = seq,
			mode = "pursuit",
			level = 2,
			visual = "solid",
			gap = 0.2,
			air = "overhead",
			focus = 0.4,
			combo = 0,
			multiplier = 1,
			dartReady = true,
		}
		for key, value in fields or {} do
			base[key] = value
		end
		return base
	end

	local function setup(device: string?)
		local ui = UiEnv.new(t, { controllers = CONTROLLERS, reducedMotion = true })
		ui.profile()
		if device then
			ui.device(device)
		end
		local Codec = ui.module("Pursuit/PursuitHudCodec")
		local function send(fields: { [string]: any }?)
			ui.env.receive("PursuitHud", Codec.encode(hud(fields)))
			ui.env.advance(1 / 30, 4) -- let the smoothing settle a little
		end
		return ui, ui.controller("PursuitUiController"), send
	end

	t.it("builds for every device and stays hidden outside a pursuit", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui = setup(device)
			local gui = ui.gui("Pursuit")
			expect(gui.ResetOnSpawn).toBe(false)
			expect(ui.find(gui, "Pursuit").Visible).toBe(false)
			expect(ui.find(gui, "Reward").Visible).toBe(false)
			expect(ui.env.errors()).toEqual({})
		end
	end)

	t.it("shows the pursuit panel top-centre with level, timer, chips, resolve and gap", function()
		local ui, Pursuit, send = setup()
		local gui = ui.gui("Pursuit")
		send()
		Pursuit.refresh()
		local panel = ui.find(gui, "Pursuit")
		expect(panel.Visible).toBe(true)
		expect(panel.AnchorPoint.X).toBe(0.5)
		expect(panel.Position.X.Scale).toBe(0.5)
		expect(ui.find(panel, "Mode").Text).toBe("PURSUIT")
		expect(ui.find(panel, "LevelLabel").Text).toBe("L2")
		expect(ui.find(panel, "Timer").Text).toBe("1:24")
		expect(ui.hasText(panel, "AIR OVERHEAD")).toBe(true)
		expect(ui.hasText(panel, "2 IN CONTACT")).toBe(true)
		expect(ui.find(panel, "ResolveValue").Text).toBe("64%")
		expect(ui.find(panel, "Resolve").Fill.Size.X.Scale).toBeNear(0.64, 0.02)
		expect(ui.find(panel, "GapCaption").Text).toBe("VISUAL")
		expect(ui.find(panel, "GapValue").Text).toContain("MPH")
		expect(ui.find(panel, "Warning").Visible).toBe(false)
		-- gadgets: pulse at 50 %, dart ready, key glyphs on keyboard
		local gadgets = ui.find(gui, "Gadgets")
		expect(gadgets.Visible).toBe(true)
		expect(ui.find(gadgets, "Gadget1"):FindFirstChild("State", true).Text).toBe("50%")
		expect(ui.find(gadgets, "Gadget2"):FindFirstChild("State", true).Text).toBe("READY")
		expect(ui.find(gadgets, "Gadget1"):FindFirstChild("Key", true).Visible).toBe(true)
	end)

	t.it("warns LOSING SUSPECT during the grace period and SEARCHING after", function()
		local ui, Pursuit, send = setup()
		local gui = ui.gui("Pursuit")
		send({ visual = "grace", escapeTimer = 4.2, gap = 1, inContact = false })
		Pursuit.refresh()
		local warning = ui.find(gui, "Warning")
		expect(warning.Visible).toBe(true)
		expect(warning.Text).toBe("LOSING SUSPECT  5")
		expect(ui.find(gui, "GapCaption").Text).toBe("VISUAL LOST")
		send({ visual = "search", escapeTimer = 23, gap = 1, inContact = false })
		Pursuit.refresh()
		expect(warning.Text).toBe("SEARCHING  ·  0:23")
		expect(ui.find(gui, "Gap").Fill.Size.X.Scale).toBe(0)
	end)

	t.it("calls out the suspect's moves: announced, under way, and the opening after a mistake", function()
		local ui, Pursuit, send = setup()
		local Color = ui.module("UI/Theme").Color
		local gui = ui.gui("Pursuit")
		send({ driver = "BRAWLER" })
		Pursuit.refresh()
		local strip = ui.find(gui, "Move")
		expect(strip.Visible).toBe(false)
		expect(ui.find(gui, "ResolveCaption").Text).toBe("BRAWLER  ·  RESOLVE")
		local cases = {
			{ move = "brake", side = 0, text = "BRAKE CHECK" },
			{ move = "cut", side = -1, text = "<<  CUTTING LEFT" },
			{ move = "juke", side = 1, text = "FAKE RIGHT  >>" },
			{ move = "swipe", side = 1, text = "RAMMING RIGHT  >>" },
			{ move = "exit", side = 1, text = "TAKING THE EXIT  >>" },
			{ move = "run", side = 0, text = "FLOORING IT" },
		}
		for _, case in cases do
			send({ move = case.move, moveSide = case.side, moveNow = false })
			Pursuit.refresh()
			expect(strip.Visible).toBe(true)
			expect(ui.find(strip, "Text").Text).toBe(case.text)
			expect(strip.BackgroundColor3).toBe(Color.Warning)
			send({ move = case.move, moveSide = case.side, moveNow = true })
			Pursuit.refresh()
			expect(strip.BackgroundColor3).toBe(Color.Pursuit)
		end
		send({ move = "slip", moveSide = 1, moveNow = true })
		Pursuit.refresh()
		expect(ui.find(strip, "Text").Text).toBe("LOST CONTROL  ·  CLOSE IN")
		expect(strip.BackgroundColor3).toBe(Color.Success)
		-- the strip stays inside the panel, above the gadget buttons
		local panel, gadgets = ui.find(gui, "Pursuit"), ui.find(gui, "Gadgets")
		expect(panel.Position.Y.Offset + panel.Size.Y.Offset).toBeLessOrEqual(gadgets.Position.Y.Offset)
		-- nothing to call out once the suspect is out of sight
		send({ move = "run", visual = "grace", escapeTimer = 3 })
		Pursuit.refresh()
		expect(strip.Visible).toBe(false)
		expect(ui.find(gui, "Warning").Visible).toBe(true)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("opens the arrest ring and the secure prompt, and sends secure / warning / citation", function()
		local ui, Pursuit, send = setup()
		local gui = ui.gui("Pursuit")
		send({ resolve = 0.2, arrestOpen = true, arrestProgress = 0.5 })
		Pursuit.refresh()
		local ring = ui.find(gui, "Arrest")
		expect(ring.Visible).toBe(true)
		expect(ui.find(ring, "Value").Text).toBe("50%")
		send({ resolve = 0.1, arrestOpen = true, arrestProgress = 1, canSecure = true, secureProgress = 0.4 })
		Pursuit.refresh()
		local prompt = ui.find(gui, "Secure")
		expect(prompt.Visible).toBe(true)
		expect(ui.find(gui, "Gadgets").Visible).toBe(false)
		expect(ui.find(prompt, "Warning").Visible).toBe(false)
		ui.env.clearFired()
		ui.click(ui.find(prompt, "Primary"))
		local sent = ui.env.fired("PursuitAction")
		expect(sent[1].args[2]).toBe("secure")

		send({ mode = "stop", phase = "Stopping", canSecure = true, arrestOpen = false })
		Pursuit.refresh()
		expect(ui.find(gui, "Mode").Text).toBe("TRAFFIC STOP")
		expect(ui.find(prompt, "Warning").Visible).toBe(true)
		expect(ui.find(prompt, "Primary").Label.Text).toBe("CITATION")
		ui.env.clearFired()
		ui.click(ui.find(prompt, "Warning"))
		ui.click(ui.find(prompt, "Primary"))
		local actions = ui.env.fired("PursuitAction")
		expect(actions[1].args[2]).toBe("warning")
		expect(actions[2].args[2]).toBe("citation")
	end)

	t.it("fires gadgets from the slots", function()
		local ui, Pursuit, send = setup("touch")
		send({ pulseCharge = 1 })
		Pursuit.refresh()
		ui.env.clearFired()
		ui.click(ui.find(ui.gui("Pursuit"), "Gadget1"))
		expect(ui.env.fired("PursuitAction")[1].args[2]).toBe("pulse")
		expect(ui.find(ui.gui("Pursuit"), "Gadget1"):FindFirstChild("Key", true).Visible).toBe(false)
	end)

	t.it("shows Precision combo toasts with the multiplier and hides them again", function()
		local ui, Pursuit, send = setup()
		local Config = ui.module("Config/PursuitConfig")
		local label = Config.Precision.precision.label
		send({ combo = 3, multiplier = 1.3, toasts = { { seq = 1, label = label, credits = 40, xp = 20 } } })
		local toast = ui.find(ui.gui("Pursuit"), "Combo")
		expect(toast.Visible).toBe(true)
		expect(ui.find(toast, "Label").Text).toBe(string.upper(label))
		expect(ui.find(toast, "Amount").Text).toBe("+$40   +20 XP")
		expect(ui.find(toast, "Counter").Text).toBe("x3 COMBO  ·  1.3x PAYOUT")
		ui.env.advance(0.1, 25)
		expect(toast.Visible).toBe(false)
		expect(Pursuit).toBeTruthy()
	end)

	t.it("hides the HUD when the packets stop", function()
		local ui, Pursuit, send = setup()
		send()
		Pursuit.refresh()
		expect(ui.find(ui.gui("Pursuit"), "Pursuit").Visible).toBe(true)
		ui.env.advance(0.25, 12)
		expect(ui.find(ui.gui("Pursuit"), "Pursuit").Visible).toBe(false)
	end)

	t.describe("reward card", function()
		local summary = {
			title = "Stolen vehicle",
			result = "resolved",
			lines = {
				{ label = "Arrest", credits = 300, xp = 120 },
				{ label = "Clean pursuit", credits = 120, xp = 40 },
				{ label = "Precision x3", credits = 92, xp = 35 },
			},
			totalCredits = 512,
			totalXp = 195,
			rankBefore = 4,
			rankAfter = 5,
			grade = "A",
			newBest = true,
		}

		t.it("lists every line, the total, the grade and the promotion; the lines sum to the total", function()
			local ui = setup()
			local card = ui.find(ui.gui("Pursuit"), "Reward")
			ui.env.receive("RewardSummary", summary)
			ui.env.flush()
			expect(card.Visible).toBe(true)
			expect(ui.find(card, "Title").Text).toBe("STOLEN VEHICLE")
			expect(ui.find(card, "Grade").Text).toBe("A")
			local credits, xp = 0, 0
			for index = 1, 8 do
				local row = ui.find(card, "Line" .. index)
				if row.Visible then
					credits += tonumber((string.gsub(row.Credits.Text, "[^%d%-]", ""))) :: number
					xp += tonumber((string.gsub(row.Xp.Text, "[^%d%-]", ""))) :: number
				end
			end
			expect(credits).toBe(512)
			expect(xp).toBe(195)
			expect(ui.find(card, "Total").Credits.Text).toBe("+$512")
			expect(ui.find(card, "Total").Xp.Text).toBe("+195 XP")
			local RankMath = ui.module("Progression/RankMath")
			expect(ui.find(card, "RankUp").Visible).toBe(true)
			expect(ui.find(card, "RankUp").Text).toContain(string.upper(RankMath.title(5)))
			expect(ui.find(card, "Best").Visible).toBe(true)
			ui.click(ui.find(card, "Close"))
			expect(card.Visible).toBe(false)
		end)

		t.it("adds an Adjustments line when the server total differs from the lines", function()
			local ui, Pursuit = setup()
			local lines = Pursuit.rewardLines({
				title = "x",
				result = "resolved",
				lines = { { label = "Arrest", credits = 300, xp = 100 } },
				totalCredits = 345,
				totalXp = 100,
				rankBefore = 1,
				rankAfter = 1,
			})
			expect(#lines).toBe(2)
			expect(lines[2].label).toBe("Adjustments")
			expect(lines[2].credits).toBe(45)
			expect(lines[2].xp).toBe(0)
			local sum = 0
			for _, line in lines do
				sum += line.credits
			end
			expect(sum).toBe(345)
		end)

		t.it("closes itself after a while", function()
			local ui = setup()
			ui.env.receive("RewardSummary", summary)
			ui.env.flush()
			local card = ui.find(ui.gui("Pursuit"), "Reward")
			expect(card.Visible).toBe(true)
			ui.env.advance(0.5, 26)
			expect(card.Visible).toBe(false)
		end)
	end)
end
