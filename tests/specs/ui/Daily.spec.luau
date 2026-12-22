-- DAILY ORDERS page: one click from the menu's DAILY link; three cards with
-- difficulty, progress, rewards and one action; a server-clock reset timer;
-- the duty streak; touch sizes and the phone fit.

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
		"GarageUiController",
		"SettingsUiController",
		"DailyUiController",
		"MenuController",
	}

	local function setup(device: string?)
		local ui = UiEnv.new(t, { reducedMotion = true })
		ui.start(CONTROLLERS)
		ui.profile(function(p)
			p.daily.streak = 3
			p.daily.challenges = {
				{ id = "stops", goal = 3, progress = 3, rewardCredits = 400, rewardXp = 100, claimed = false },
				{ id = "distance", goal = 10, progress = 4, rewardCredits = 700, rewardXp = 160, claimed = false },
				{ id = "arrests", goal = 2, progress = 2, rewardCredits = 1100, rewardXp = 240, claimed = true },
			}
		end)
		if device then
			ui.device(device)
		end
		return ui, ui.controller("MenuController"), ui.controller("DailyUiController")
	end

	t.it("formats the timer, the difficulty and a glyph for every kind of order", function()
		local ui = setup()
		local Views = ui.module("UI/DailyViews")
		expect(Views.clock(0)).toBe("00:00:00")
		expect(Views.clock(3661)).toBe("01:01:01")
		expect(Views.clock(86399.7)).toBe("23:59:59")
		expect(Views.clock(-4)).toBe("00:00:00")
		expect(Views.bucketStyle("easy")).toBe("EASY")
		expect(Views.bucketStyle("medium")).toBe("MEDIUM")
		expect(Views.bucketStyle("hard")).toBe("HARD")
		local Icons = ui.module("UI/Icons")
		local kinds = {}
		for _, kind in Icons.KINDS do
			kinds[kind] = true
		end
		for _, template in ui.module("Config/DailyChallenges").templates do
			local kind = Views.iconFor(template.event)
			if not kinds[kind] then
				error(template.id .. " has no glyph: " .. kind)
			end
		end
	end)

	t.it("opens from the DAILY link and shows each order with one action", function()
		local ui, Menu, Daily = setup()
		local claimed
		ui.env.onInvoke("ClaimDaily", function(index)
			claimed = index
			return true, true
		end)
		ui.click(ui.find(ui.gui("Menu"), "Daily"))
		expect(Menu.getState()).toBe("daily")
		expect(Daily.isOpen()).toBe(true)
		local gui = ui.gui("Daily")
		expect(gui.Enabled).toBe(true)
		local Challenges = ui.module("Config/DailyChallenges")
		local first = ui.find(gui, "Order1")
		expect(ui.find(first, "Title").Text).toBe(Challenges.describe("stops", 3))
		expect(ui.find(first, "Difficulty").Text).toBe("EASY")
		expect(ui.find(first, "Progress").Text).toBe("3 / 3")
		expect(ui.find(first, "Credits").Text).toContain("400")
		expect(ui.find(first, "Xp").Text).toContain("100")
		expect(ui.find(first, "Claim").Visible).toBe(true)
		expect(ui.find(first, "Stamp").Visible).toBe(false)
		local second = ui.find(gui, "Order2")
		expect(ui.find(second, "Progress").Text).toBe("4 / 10")
		expect(ui.find(second, "Claim").Visible).toBe(false)
		expect(ui.find(second, "Stamp").Visible).toBe(false)
		local third = ui.find(gui, "Order3")
		expect(ui.find(third, "Claim").Visible).toBe(false)
		expect(ui.find(third, "Stamp").Visible).toBe(true)
		ui.click(ui.find(first, "Claim"))
		ui.env.advance(1 / 60, 2)
		expect(claimed).toBe(1)
		-- BACK returns to the menu; MENU closes from the page too
		ui.click(ui.find(gui, "Back"))
		expect(Menu.getState()).toBe("main")
		expect(gui.Enabled).toBe(false)
		ui.click(ui.find(ui.gui("Menu"), "Daily"))
		ui.press("Menu")
		expect(Menu.getState()).toBe("main")
		expect(Daily.isOpen()).toBe(false)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("counts down to the server's midnight in monospaced digits", function()
		local ui, _, Daily = setup()
		Daily.open()
		local timer = ui.find(ui.gui("Daily"), "Timer")
		local DailyMath = ui.module("Progression/Daily")
		local Views = ui.module("UI/DailyViews")
		local expected = math.floor(DailyMath.secondsUntilRollover(ui.env.workspace:GetServerTimeNow()))
		expect(timer.Text).toBe("NEW ORDERS IN  " .. Views.clock(expected))
		expect(timer.FontFace).toEqual(ui.module("UI/Theme").Font.Mono)
		local before = timer.Text
		ui.env.advance(1 / 60, 70)
		expect(timer.Text ~= before).toBe(true)
	end)

	t.it("shows the duty streak and what each day pays", function()
		local ui, _, Daily = setup()
		Daily.open()
		local gui = ui.gui("Daily")
		local Rewards = ui.module("Progression/Rewards")
		local Theme = ui.module("UI/Theme")
		local rank = ui.controller("ProfileController").get().rank
		expect(ui.find(gui, "StreakTitle").Text).toBe("DUTY STREAK  3 DAYS")
		expect(ui.find(gui, "StreakNext").Text).toContain(ui.module("UI/Format").plusCredits(Rewards.streak(4, rank)))
		for day = 1, 7 do
			local pip = ui.find(gui, "Day" .. day)
			expect(pip:FindFirstChild("Pay").Text).toBe(ui.module("UI/Format").plusCredits(Rewards.streak(day, rank)))
			expect(pip.BackgroundTransparency).toBeNear(if day <= 3 then 0 else 0.3, 1e-6)
		end
		expect(ui.find(gui, "Day3").BackgroundColor3).toEqual(Theme.Color.ProgressDeep)
	end)

	t.it("puts gamepad focus on the first CLAIM, keeps buttons thumb-sized and fits a phone", function()
		local ui, _, Daily = setup("gamepad")
		Daily.open()
		local gui = ui.gui("Daily")
		local GuiService = ui.env.game:GetService("GuiService")
		expect(GuiService.SelectedObject).toBe(ui.find(ui.find(gui, "Order1"), "Claim"))
		Daily.close()
		expect(GuiService.SelectedObject).toBe(nil)
		local Views = ui.module("UI/DailyViews")
		expect(Views.CLAIM_HEIGHT).toBeGreaterOrEqual(44)
		expect(ui.find(gui, "Back").Size.Y.Offset).toBeGreaterOrEqual(44)
		-- 844 x 390 phone: root ~1612 x 745; shell inset 96, padding 32 / 24, title 60
		local contentW = 1612 - 96 - 64
		local contentH = 745 - 96 - 48 - 60
		local cardH = contentH - Views.STREAK_HEIGHT - Views.GAP
		local cardW = (contentW - Views.GAP * (Views.CARDS - 1)) / Views.CARDS
		-- title (76 + 64) above the bar, rewards and CLAIM (56 + 14 + 36 + 18 + 10)
		expect(cardH - 48).toBeGreaterOrEqual(76 + 64 + Views.CLAIM_HEIGHT + 14 + 36 + 18 + 10)
		expect(cardW).toBeGreaterThan(300)
		local count = #gui:GetDescendants()
		print(string.format("[measure] daily orders: %d instances", count))
		expect(count).toBeLessThan(300)
	end)
end
