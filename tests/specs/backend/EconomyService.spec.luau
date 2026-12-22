-- EconomyService and AnalyticsService: grants with bonuses, rank-ups, spend,
-- atomic purchases, economy analytics, analytics budget and caps.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Economy, Data

	local function start(options)
		world = Backend.start(t, options or { services = { "EconomyService" } })
		env = world.env
		Economy = world.Economy
		Data = world.Data
	end

	t.describe("EconomyService.grant", function()
		t.beforeEach(function()
			start()
		end)

		t.it("returns nil and changes nothing without a loaded profile", function()
			local player = env.addPlayer("Rookie", 501) -- still loading
			expect(Economy.grant(player, { credits = 100, xp = 10, reason = "arrest" })).toBeNil()
		end)

		t.it("pays fixed rewards exactly as given and toasts them", function()
			local player = world.join("Rookie", 501)
			local before = Data.getProfile(player).credits
			env.clearSent()
			local summary = Economy.grant(player, { credits = 400, xp = 100, reason = "daily" })
			expect(summary.totalCredits).toBe(400)
			expect(summary.totalXp).toBe(100)
			expect(Data.getProfile(player).credits).toBe(before + 400)
			expect(Data.getProfile(player).xp).toBe(100)
			local toast = env.lastSent("Notify", player)
			expect(toast.args[1].kind).toBe("reward")
			expect(toast.args[1].body).toContain("+400 Credits")
		end)

		t.it("applies rank pay and Conduct to duty pay once, and itemises them in the summary", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.xp = 6_500 -- Corporal
				profile.conduct = 92 -- Exemplary +10%
			end)
			local before = Data.getProfile(player).credits
			local summary = {
				title = "Arrest",
				result = "resolved",
				lines = { { label = "Arrest", credits = 1000, xp = 220 } },
				totalCredits = 0,
				totalXp = 0,
				rankBefore = 0,
				rankAfter = 0,
			}
			env.clearSent()
			local applied =
				Economy.grant(player, { credits = 1000, xp = 220, reason = "incident_pursuit", summary = summary })
			-- 1000 x Corporal pay grade, then +10% Conduct. XP is never scaled by pay.
			local pay = world.shared("Progression/RankMath").pay(5)
			local graded = math.floor(1000 * pay + 0.5)
			local expected = graded + math.floor(graded * 0.10 + 0.5)
			expect(applied.totalCredits).toBe(expected)
			expect(applied.totalXp).toBe(220)
			expect(Data.getProfile(player).credits).toBe(before + expected)
			expect(#applied.lines).toBe(3) -- arrest + pay grade + conduct
			expect(applied.lines[2].label).toContain("Corporal")
			local sent = env.lastSent("RewardSummary", player)
			expect(sent.args[1].totalCredits).toBe(expected)
			expect(#env.sent("Notify", player)).toBe(0) -- summary replaces the toast
		end)

		t.it("adds the squad bonus to credits and XP", function()
			local player = world.join("Rookie", 501)
			local summary =
				Economy.grant(player, { credits = 1000, xp = 200, reason = "arrest", squadmates = 2, silent = true })
			-- cadet pay 1.0, conduct 70 (no bonus), squad +10%
			expect(summary.totalCredits).toBe(1100)
			expect(summary.totalXp).toBe(220)
		end)

		t.it("clamps garbage amounts and respects the per-grant cap", function()
			local player = world.join("Rookie", 501)
			local before = Data.getProfile(player).credits
			local summary = Economy.grant(player, { credits = -500, xp = 0 / 0, reason = "daily" })
			expect(summary.totalCredits).toBe(0)
			expect(summary.totalXp).toBe(0)
			expect(Data.getProfile(player).credits).toBe(before)
			local capped = Economy.grant(player, { credits = 1e12, xp = 1e12, reason = "admin" })
			local EconomyConfig = world.shared("Config/Economy")
			expect(capped.totalCredits).toBe(EconomyConfig.MaxGrantCredits)
			expect(capped.totalXp).toBe(EconomyConfig.MaxGrantXp)
		end)

		t.it("promotes across rank boundaries exactly at the threshold, firing RankChanged once per grant", function()
			local player = world.join("Rookie", 501)
			local changes = {}
			Economy.RankChanged:Connect(function(who, old, new)
				table.insert(changes, { who, old, new })
			end)
			Economy.grant(player, { xp = 499, reason = "daily", silent = true })
			expect(Economy.getRank(player)).toBe(1)
			expect(#changes).toBe(0)
			env.clearSent()
			local summary = Economy.grant(player, { xp = 1, reason = "daily", silent = true })
			expect(Economy.getRank(player)).toBe(2)
			expect(summary.rankBefore).toBe(1)
			expect(summary.rankAfter).toBe(2)
			expect(#changes).toBe(1)
			expect(changes[1][1]).toBe(player)
			expect(changes[1][3]).toBe(2)
			local toast = env.lastSent("Notify", player)
			expect(toast.args[1].kind).toBe("rank")
			expect(toast.args[1].title).toContain("Trooper")
			-- a big grant skipping ranks fires once with the final rank
			Economy.grant(player, { xp = 20_000, reason = "admin", silent = true })
			expect(#changes).toBe(2)
			expect(changes[2][2]).toBe(2)
			expect(changes[2][3]).toBe(7)
			local progression = env.services.analytics.calls("LogProgressionEvent")
			expect(#progression).toBe(2)
			expect(progression[2].level).toBe(7)
		end)

		t.it("logs credit sources with the right transaction type and ending balance", function()
			local player = world.join("Rookie", 501)
			env.services.analytics.clear()
			Economy.grant(player, { credits = 400, reason = "daily" })
			Economy.grant(player, { credits = 100, reason = "arrest" })
			Economy.grant(player, { xp = 50, reason = "arrest" }) -- no credits: no economy event
			local calls = env.services.analytics.calls("LogEconomyEvent")
			expect(#calls).toBe(2)
			expect(calls[1].transactionType).toBe("TimedReward")
			expect(calls[1].amount).toBe(400)
			expect(calls[2].transactionType).toBe("Gameplay")
			expect(calls[2].endingBalance).toBe(Data.getProfile(player).credits)
		end)
	end)

	t.describe("spend and purchase", function()
		t.beforeEach(function()
			start()
		end)

		t.it("spends only what the balance covers", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 1000
			end)
			expect(Economy.spend(player, 1001, "vehicle")).toBe(false)
			expect(Data.getProfile(player).credits).toBe(1000)
			expect(Economy.spend(player, 1000, "vehicle")).toBe(true)
			expect(Data.getProfile(player).credits).toBe(0)
			expect(Economy.spend(player, -5, "vehicle")).toBe(false)
			expect(Economy.spend(player, 0.5, "vehicle")).toBe(false)
			expect(Economy.spend(player, 0 / 0, "vehicle")).toBe(false)
		end)

		t.it("charges and delivers in one mutation, or not at all", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 700
			end)
			local delivered = 0
			local code = Economy.purchase(player, 800, "item", "paint_white", function()
				delivered += 1
			end)
			expect(code).toBe("insufficient_funds")
			expect(delivered).toBe(0)
			code = Economy.purchase(player, 500, "item", "paint_white", function(profile)
				profile.items.paint_white = true
				delivered += 1
			end)
			expect(code).toBeNil()
			expect(delivered).toBe(1)
			expect(Data.getProfile(player).credits).toBe(200)
			expect(Data.getProfile(player).items.paint_white).toBe(true)
			local sink = env.services.analytics.calls("LogEconomyEvent")
			expect(sink[#sink].transactionType).toBe("Shop")
			expect(sink[#sink].itemSku).toBe("paint_white")
			expect(sink[#sink].endingBalance).toBe(200)
		end)
	end)

	t.describe("AnalyticsService", function()
		t.beforeEach(function()
			start({ services = { "AnalyticsService" } })
		end)

		t.it("sends nothing from Studio unless asked to", function()
			local player = world.join("Rookie", 501)
			world.Analytics.sendInStudio = false
			world.Analytics.custom(player, "Probe", 1)
			expect(#env.services.analytics.calls()).toBe(0)
			expect(#world.Analytics.recent()).toBe(1)
		end)

		t.it("maps custom fields to the three platform keys with string values", function()
			local player = world.join("Rookie", 501)
			world.Analytics.custom(
				player,
				"PursuitEnded",
				42,
				{ outcome = "caught", level = "3", zone = "harbor", extra = "x" }
			)
			local call = env.services.analytics.calls("LogCustomEvent")[1]
			expect(call.value).toBe(42)
			local count = 0
			for key, value in call.customFields do
				count += 1
				expect(string.match(key, "^CustomField0[123]$")).toBeTruthy()
				expect(type(value)).toBe("string")
			end
			expect(count).toBe(3)
		end)

		t.it("starts a new funnel session at step 1 and skips repeated steps", function()
			local player = world.join("Rookie", 501)
			world.Analytics.funnel(player, "FirstPursuit", 1, "Started")
			world.Analytics.funnel(player, "FirstPursuit", 2, "Lights")
			world.Analytics.funnel(player, "FirstPursuit", 2, "Lights")
			world.Analytics.funnel(player, "FirstPursuit", 1, "Started")
			local calls = env.services.analytics.calls("LogFunnelStepEvent")
			expect(#calls).toBe(3)
			expect(calls[1].funnelSessionId).toBe(calls[2].funnelSessionId)
			expect(calls[3].funnelSessionId).never.toBe(calls[1].funnelSessionId)
			world.Analytics.funnel(player, "Onboarding", 1, "Joined")
			world.Analytics.funnel(player, "Onboarding", 1, "Joined")
			world.Analytics.funnel(player, "Onboarding", 0, "bad")
			expect(#env.services.analytics.calls("LogOnboardingFunnelStepEvent")).toBe(1)
		end)

		t.it("stays inside its per-minute budget and recovers after a minute", function()
			local player = world.join("Rookie", 501)
			for _ = 1, 200 do
				world.Analytics.custom(player, "Spam", 1)
			end
			local sent = #env.services.analytics.calls("LogCustomEvent")
			expect(sent).toBe(70) -- 60 + 10 per player, one player
			expect(world.Analytics.droppedCount()).toBe(130)
			env.advance(1, 61)
			world.Analytics.custom(player, "Spam", 1)
			expect(#env.services.analytics.calls("LogCustomEvent")).toBe(71)
		end)

		t.it("caps the number of distinct custom event names", function()
			local player = world.join("Rookie", 501)
			for index = 1, 95 do
				world.Analytics.custom(player, "Event" .. index, 1)
			end
			expect(#env.services.analytics.calls("LogCustomEvent")).toBe(70) -- budget first
			env.advance(1, 61)
			world.Analytics.custom(player, "Event95", 1) -- the 95th name was refused
			world.Analytics.custom(player, "Event1", 1)
			expect(#env.services.analytics.calls("LogCustomEvent")).toBe(71)
		end)
	end)
end
