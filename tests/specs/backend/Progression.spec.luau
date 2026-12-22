-- Pure progression / economy logic (Shared/Progression + its Config modules).

return function(t)
	local expect = t.expect
	local env
	local function shared(name)
		return env.require("ReplicatedStorage/Shared/" .. name)
	end

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
	end)

	t.describe("Ranks and RankMath", function()
		t.it("has the twelve titles of the design in order", function()
			local Ranks = shared("Config/Ranks")
			local titles = {}
			for _, rank in Ranks.list do
				table.insert(titles, rank.title)
			end
			expect(titles).toEqual({
				"Cadet",
				"Trooper",
				"Trooper First Class",
				"Senior Trooper",
				"Corporal",
				"Sergeant",
				"Staff Sergeant",
				"Lieutenant",
				"Captain",
				"Major",
				"Commander",
				"Colonel",
			})
		end)

		t.it("uses the observed competitor thresholds for ranks 5 to 8 and grows smoothly", function()
			local Ranks = shared("Config/Ranks")
			expect(Ranks.list[5].xp).toBe(6500)
			expect(Ranks.list[6].xp).toBe(11000)
			expect(Ranks.list[7].xp).toBe(17000)
			expect(Ranks.list[8].xp).toBe(25000)
			-- every step is bigger than the one before, and no step more than doubles
			local previousStep = 0
			for index = 2, #Ranks.list do
				local step = Ranks.list[index].xp - Ranks.list[index - 1].xp
				expect(step).toBeGreaterThan(previousStep)
				if previousStep > 0 then
					expect(step / previousStep).toBeLessOrEqual(2)
				end
				previousStep = step
			end
			-- pay grades never go down and start at 1
			expect(Ranks.list[1].pay).toBe(1)
			for index = 2, #Ranks.list do
				expect(Ranks.list[index].pay).toBeGreaterThan(Ranks.list[index - 1].pay)
			end
		end)

		t.it("puts every threshold boundary on the right side", function()
			local Ranks = shared("Config/Ranks")
			local RankMath = shared("Progression/RankMath")
			expect(RankMath.count).toBe(12)
			for index, rank in Ranks.list do
				expect(RankMath.rankForXp(rank.xp)).toBe(index)
				if index > 1 then
					expect(RankMath.rankForXp(rank.xp - 1)).toBe(index - 1)
				end
				expect(RankMath.rankForXp(rank.xp + 0.9)).toBe(index)
				expect(RankMath.xpForRank(index)).toBe(rank.xp)
				expect(RankMath.title(index)).toBe(rank.title)
			end
		end)

		t.it("survives garbage XP", function()
			local RankMath = shared("Progression/RankMath")
			expect(RankMath.rankForXp(-500)).toBe(1)
			expect(RankMath.rankForXp(0 / 0)).toBe(1)
			expect(RankMath.rankForXp(math.huge)).toBe(12)
			expect(RankMath.rankForXp(1e30)).toBe(12)
			expect(RankMath.clampRank(0)).toBe(1)
			expect(RankMath.clampRank(99)).toBe(12)
			expect(RankMath.clampRank(0 / 0)).toBe(1)
			expect(RankMath.title(-3)).toBe("Cadet")
		end)

		t.it("reports progress inside a rank", function()
			local RankMath = shared("Progression/RankMath")
			local progress = RankMath.progress(7000)
			expect(progress.rank).toBe(5)
			expect(progress.title).toBe("Corporal")
			expect(progress.xpIntoRank).toBe(500)
			expect(progress.xpForNextRank).toBe(4500)
			expect(progress.isMax).toBe(false)
			expect(progress.prestige).toBe(0)
			local zero = RankMath.progress(0)
			expect(zero.rank).toBe(1)
			expect(zero.xpIntoRank).toBe(0)
			expect(zero.xpForNextRank).toBe(500)
		end)

		t.it("counts prestige after Colonel without changing the rank", function()
			local Ranks = shared("Config/Ranks")
			local RankMath = shared("Progression/RankMath")
			local step = Ranks.Prestige.xpPerLevel
			expect(RankMath.prestigeForXp(99999)).toBe(0)
			expect(RankMath.prestigeForXp(100000)).toBe(0)
			expect(RankMath.prestigeForXp(100000 + step - 1)).toBe(0)
			expect(RankMath.prestigeForXp(100000 + step)).toBe(1)
			expect(RankMath.prestigeForXp(100000 + step * 3 + 5)).toBe(3)
			expect(RankMath.prestigeForXp(1e12)).toBe(Ranks.Prestige.max)

			local progress = RankMath.progress(100000 + step + 250)
			expect(progress.rank).toBe(12)
			expect(progress.isMax).toBe(true)
			expect(progress.prestige).toBe(1)
			expect(progress.xpIntoRank).toBe(250)
			expect(progress.xpForNextRank).toBe(step)

			local capped = RankMath.progress(Ranks.MaxXp)
			expect(capped.prestige).toBe(Ranks.Prestige.max)
			expect(capped.xpForNextRank).toBe(0)
		end)
	end)

	t.describe("Rewards", function()
		t.it("pays more for harder, longer, cleaner arrests", function()
			local Rewards = shared("Progression/Rewards")
			local previousCredits, previousXp = 0, 0
			for difficulty = 1, 5 do
				local credits, xp = Rewards.arrestBase(difficulty)
				expect(credits).toBeGreaterThan(previousCredits)
				expect(xp).toBeGreaterThan(previousXp)
				previousCredits, previousXp = credits, xp
			end
			local plain = Rewards.arrest({ difficulty = 3 })
			local long = Rewards.arrest({ difficulty = 3, level = 4 })
			local clean = Rewards.arrest({ difficulty = 3, cleanScore = 1 })
			local half = Rewards.arrest({ difficulty = 3, cleanScore = 0.5 })
			-- amounts follow Config/Economy (re-tuned with tools/economy)
			local Economy = shared("Config/Economy")
			local baseCredits, baseXp = Economy.Arrest.credits[3], Economy.Arrest.xp[3]
			local function round(x)
				return math.floor(x + 0.5)
			end
			expect(plain.credits).toBe(baseCredits)
			expect(plain.xp).toBe(baseXp)
			expect(long.credits).toBe(baseCredits + round(baseCredits * 3 * Economy.PursuitLevel.perLevel)) -- per level above 1
			expect(clean.credits).toBe(baseCredits + round(baseCredits * Economy.Clean.credits))
			expect(clean.xp).toBe(baseXp + round(baseXp * Economy.Clean.xp))
			expect(half.credits).toBeGreaterThan(plain.credits)
			expect(half.credits).toBeLessThan(clean.credits)
		end)

		t.it("itemises an arrest so the lines add up to the total", function()
			local Rewards = shared("Progression/Rewards")
			local reward = Rewards.arrest({ difficulty = 5, level = 5, cleanScore = 1, passes = 40, share = 0.6 })
			local credits, xp = 0, 0
			for _, line in reward.lines do
				credits += line.credits
				xp += line.xp
			end
			expect(credits).toBe(reward.credits)
			expect(xp).toBe(reward.xp)
			expect(#reward.lines).toBe(4)
			expect(reward.credits % 1).toBe(0)
		end)

		t.it("caps the precision combo, the squad bonus and the share floor", function()
			local Rewards = shared("Progression/Rewards")
			expect(Rewards.precisionMultiplier(0)).toBe(1)
			expect(Rewards.precisionMultiplier(5)).toBeNear(1.10)
			expect(Rewards.precisionMultiplier(15)).toBeNear(1.30)
			expect(Rewards.precisionMultiplier(500)).toBeNear(1.30)
			expect(Rewards.squadBonus(0)).toBe(0)
			expect(Rewards.squadBonus(1)).toBeNear(0.05)
			expect(Rewards.squadBonus(4)).toBeNear(0.20)
			expect(Rewards.squadBonus(15)).toBeNear(0.20)
			expect(Rewards.squadBonus(-3)).toBe(0)
			expect(Rewards.share(nil)).toBe(1)
			expect(Rewards.share(0)).toBe(0.25)
			expect(Rewards.share(0.7)).toBe(0.7)
			expect(Rewards.share(9)).toBe(1)
			expect(Rewards.levelMultiplier(99)).toBeNear(1.32)
		end)

		t.it("never produces NaN, negative or fractional payouts from garbage", function()
			local Rewards = shared("Progression/Rewards")
			local nan = 0 / 0
			local reward =
				Rewards.arrest({ difficulty = nan, level = nan, cleanScore = nan, passes = -math.huge, share = nan })
			expect(reward.credits).toBeFinite()
			expect(reward.credits).toBeGreaterThan(0)
			local Economy = shared("Config/Economy")
			expect(Rewards.arrest({ difficulty = 99 }).credits).toBe(Economy.Arrest.credits[5])
			expect(Rewards.arrest({ difficulty = -4 }).credits).toBe(Economy.Arrest.credits[1])
			local final = Rewards.finalize(nan, -50, { rank = nan, conduct = nan, squadmates = nan })
			expect(final.credits).toBe(0)
			expect(final.xp).toBe(0)
			expect(Rewards.activity("Z", -100, 0 / 0).credits).toBe(0)
		end)

		t.it("finalize applies rank pay and conduct to credits, squad to both", function()
			local Rewards = shared("Progression/Rewards")
			local RankMath = shared("Progression/RankMath")
			-- Cadet in good standing, solo: nothing changes
			local base = Rewards.finalize(1000, 200, { rank = 1, conduct = 70 })
			expect(base.credits).toBe(1000)
			expect(base.xp).toBe(200)
			expect(#base.lines).toBe(0)

			-- rank pay scales credits only
			local sergeant = Rewards.finalize(1000, 200, { rank = 6, conduct = 70 })
			expect(sergeant.credits).toBe(math.floor(1000 * RankMath.pay(6) + 0.5))
			expect(sergeant.xp).toBe(200)

			-- conduct tiers
			expect(Rewards.finalize(1000, 200, { rank = 1, conduct = 95 }).credits).toBe(1100)
			expect(Rewards.finalize(1000, 200, { rank = 1, conduct = 80 }).credits).toBe(1050)
			expect(Rewards.finalize(1000, 200, { rank = 1, conduct = 10 }).credits).toBe(900)
			expect(Rewards.finalize(1000, 200, { rank = 1, conduct = 10 }).xp).toBe(200)

			-- squad: +5% per mate, capped at +20%, on credits and XP
			local squad = Rewards.finalize(1000, 200, { rank = 1, conduct = 70, squadmates = 2 })
			expect(squad.credits).toBe(1100)
			expect(squad.xp).toBe(220)
			local big = Rewards.finalize(1000, 200, { rank = 1, conduct = 70, squadmates = 11 })
			expect(big.credits).toBe(1200)
			expect(big.xp).toBe(240)

			-- lines explain the difference
			local all = Rewards.finalize(1000, 200, { rank = 6, conduct = 95, squadmates = 4 })
			local credits, xp = 1000, 200
			for _, line in all.lines do
				credits += line.credits
				xp += line.xp
			end
			expect(credits).toBe(all.credits)
			expect(xp).toBe(all.xp)
			expect(#all.lines).toBe(3)
		end)

		t.it("pays the stop, pass, escape and streak amounts from the config", function()
			local Rewards = shared("Progression/Rewards")
			local Economy = shared("Config/Economy")
			expect(Rewards.stop("citation").credits).toBeGreaterThan(Rewards.stop("warning").credits)
			expect(Rewards.stop("warning").xp).toBeGreaterThan(Rewards.stop("citation").xp)
			expect(Rewards.pass("close").credits).toBe(15)
			expect(Rewards.pass("close").xp).toBe(10)
			expect(Rewards.pass("precision").credits).toBe(40)
			expect(Rewards.escape(3).credits).toBe(0)
			expect(Rewards.escape(3).xp).toBe(math.floor(Economy.Arrest.xp[3] * Economy.Escape.xpShare + 0.5))
			expect(Rewards.streak(1, 1)).toBe(Economy.Streak.credits[1])
			expect(Rewards.streak(99, 1)).toBe(Economy.Streak.credits[#Economy.Streak.credits])
			expect(Rewards.activity("S", 1000, 100).credits).toBe(1500)
			expect(Rewards.activity(nil, 1000, 100).credits).toBe(1000)
		end)
	end)

	t.describe("Conduct", function()
		t.it("rises with clean work, falls with civilian hits and stays in 0..100", function()
			local Conduct = shared("Progression/Conduct")
			expect(Conduct.apply(70, "clean_arrest")).toBe(72)
			expect(Conduct.apply(70, "civilian_hit")).toBe(66)
			expect(Conduct.apply(70, "civilian_hit", 3)).toBe(58)
			expect(Conduct.apply(70, "stop", 1, { outcome = "warning" })).toBe(72)
			expect(Conduct.apply(70, "stop", 1, { outcome = "citation" })).toBe(71)
			expect(Conduct.apply(70, "distance", 5000)).toBe(70)
			expect(Conduct.apply(99.5, "clean_arrest")).toBe(100)
			expect(Conduct.apply(1, "civilian_hit")).toBe(0)
			expect(Conduct.apply(0 / 0, "arrest")).toBeFinite()
			expect(Conduct.apply(70, "civilian_hit", 0 / 0)).toBe(70)
			-- one report cannot wipe the score: the multiplier is capped
			expect(Conduct.apply(100, "civilian_hit", 1e9)).toBe(60)
		end)

		t.it("maps to tiers with a small pay bonus", function()
			local Rewards = shared("Progression/Rewards")
			expect(Rewards.conductTier(100).title).toBe("Exemplary")
			expect(Rewards.conductTier(90).bonus).toBeNear(0.10)
			expect(Rewards.conductTier(89.9).title).toBe("Commended")
			expect(Rewards.conductTier(70).bonus).toBe(0)
			expect(Rewards.conductTier(24).bonus).toBeLessThan(0)
			expect(Rewards.conductTier(-50).title).toBe("Under review")
		end)
	end)

	t.describe("Daily challenges", function()
		t.it("rolls three challenges, one per bucket, the same for everyone on a day", function()
			local Daily = shared("Progression/Daily")
			local first = Daily.templatesFor(20700)
			local again = Daily.templatesFor(20700)
			expect(#first).toBe(3)
			expect(first[1].bucket).toBe("easy")
			expect(first[2].bucket).toBe("medium")
			expect(first[3].bucket).toBe("hard")
			for index = 1, 3 do
				expect(first[index].id).toBe(again[index].id)
			end
			-- two players of different rank get the same challenges, different goals
			local rookie = Daily.roll(20700, 1)
			local veteran = Daily.roll(20700, 10)
			for index = 1, 3 do
				expect(rookie[index].id).toBe(veteran[index].id)
				expect(veteran[index].goal).toBeGreaterOrEqual(rookie[index].goal)
				expect(veteran[index].rewardCredits).toBeGreaterThan(rookie[index].rewardCredits)
				expect(rookie[index].progress).toBe(0)
				expect(rookie[index].claimed).toBe(false)
			end
		end)

		t.it("is stable across environments (same day, same set)", function()
			local Daily = shared("Progression/Daily")
			local ids = {}
			for day = 20000, 20013 do
				local set = Daily.templatesFor(day)
				table.insert(ids, set[1].id .. "/" .. set[2].id .. "/" .. set[3].id)
			end
			env = t.newEnv({ side = "client" })
			local ClientDaily = shared("Progression/Daily")
			for offset = 0, 13 do
				local set = ClientDaily.templatesFor(20000 + offset)
				expect(set[1].id .. "/" .. set[2].id .. "/" .. set[3].id).toBe(ids[offset + 1])
			end
		end)

		t.it("uses every template of a bucket before repeating one", function()
			local Daily = shared("Progression/Daily")
			local DailyChallenges = shared("Config/DailyChallenges")
			local counts = { easy = 0, medium = 0, hard = 0 }
			for _, template in DailyChallenges.templates do
				counts[template.bucket] += 1
			end
			for bucketIndex, bucket in { "easy", "medium", "hard" } do
				local size = counts[bucket]
				local start = size * 5000 -- first day of a cycle
				local seen = {}
				for day = start, start + size - 1 do
					local id = Daily.templatesFor(day)[bucketIndex].id
					expect(seen[id]).toBeNil()
					seen[id] = true
				end
			end
			-- and the rotation actually changes from day to day
			local different = 0
			for day = 20000, 20029 do
				if Daily.templatesFor(day)[2].id ~= Daily.templatesFor(day + 1)[2].id then
					different += 1
				end
			end
			expect(different).toBeGreaterThan(20)
		end)

		t.it("day index flips at UTC midnight", function()
			local Daily = shared("Progression/Daily")
			expect(Daily.dayIndex(86400 * 100 - 1)).toBe(99)
			expect(Daily.dayIndex(86400 * 100)).toBe(100)
			expect(Daily.secondsUntilRollover(86400 * 100 + 10)).toBe(86390)
		end)

		t.it("advances matching challenges, clamps at the goal and reports completion once", function()
			local Daily = shared("Progression/Daily")
			local challenges = {
				{ id = "arrests", goal = 2, progress = 0, rewardCredits = 700, rewardXp = 160, claimed = false },
				{ id = "distance", goal = 5, progress = 0, rewardCredits = 400, rewardXp = 100, claimed = false },
				{ id = "top_speed", goal = 130, progress = 0, rewardCredits = 700, rewardXp = 160, claimed = false },
			}
			expect(#Daily.applyEvent(challenges, "arrest", 1)).toBe(0)
			expect(challenges[1].progress).toBe(1)
			local done = Daily.applyEvent(challenges, "arrest", 5)
			expect(#done).toBe(1)
			expect(challenges[1].progress).toBe(2)
			expect(#Daily.applyEvent(challenges, "arrest", 1)).toBe(0) -- already complete

			-- distance arrives in studs, progress is in miles
			local Units = shared("Core/Units")
			Daily.applyEvent(challenges, "distance", Units.metersToStuds(1609.344) * 2.5)
			expect(challenges[2].progress).toBeNear(2.5, 0.01)

			-- top speed keeps the maximum, in mph
			Daily.applyEvent(challenges, "top_speed", Units.fromMph(100))
			Daily.applyEvent(challenges, "top_speed", Units.fromMph(80))
			expect(challenges[3].progress).toBeNear(100, 0.01)

			-- garbage amounts are ignored
			Daily.applyEvent(challenges, "distance", 0 / 0)
			Daily.applyEvent(challenges, "distance", -500)
			Daily.applyEvent(challenges, "distance", math.huge)
			expect(challenges[2].progress).toBeNear(2.5, 0.01)
		end)

		t.it("tracks the duty streak", function()
			local Daily = shared("Progression/Daily")
			expect({ Daily.streakAfter(0, 0, 100) }).toEqual({ 1, true }) -- first ever day
			expect({ Daily.streakAfter(100, 1, 100) }).toEqual({ 1, false }) -- same day again
			expect({ Daily.streakAfter(100, 1, 101) }).toEqual({ 2, true })
			expect({ Daily.streakAfter(101, 6, 102) }).toEqual({ 7, true })
			expect({ Daily.streakAfter(101, 6, 103) }).toEqual({ 1, true }) -- missed a day
			expect({ Daily.streakAfter(105, 3, 100) }).toEqual({ 3, false }) -- clock went backwards
		end)

		t.it("every template has text, four goals and a known bucket reward", function()
			local DailyChallenges = shared("Config/DailyChallenges")
			local Economy = shared("Config/Economy")
			for _, template in DailyChallenges.templates do
				expect(#template.goals).toBe(4)
				for index = 2, 4 do
					expect(template.goals[index]).toBeGreaterOrEqual(template.goals[index - 1])
				end
				expect(template.per).toBeGreaterThan(0)
				expect(Economy.Daily[template.bucket]).toBeTruthy()
				expect(DailyChallenges.describe(template.id, template.goals[1])).toContain(tostring(template.goals[1]))
			end
			expect(DailyChallenges.describe("nope", 3)).toBe("Daily challenge")
		end)
	end)

	t.describe("AchievementLogic", function()
		local function view(overrides)
			local base = { stats = {}, rank = 1, conduct = 70, streak = 0, tutorialCompleted = false }
			for key, value in overrides or {} do
				base[key] = value
			end
			return base
		end

		t.it("unlocks by stat, rank, conduct, streak and tutorial", function()
			local Logic = shared("Progression/AchievementLogic")
			local Achievements = shared("Config/Achievements")
			local function ids(list)
				local found = {}
				for _, def in list do
					found[def.id] = true
				end
				return found
			end
			expect(next(ids(Logic.newlyUnlocked(view(), {})))).toBeNil()
			local first = ids(Logic.newlyUnlocked(view({ stats = { arrest = 1 } }), {}))
			expect(first.first_arrest).toBe(true)
			expect(first.arrests_10).toBeNil()
			expect(ids(Logic.newlyUnlocked(view({ rank = 5 }), {})).rank_5).toBe(true)
			expect(ids(Logic.newlyUnlocked(view({ rank = 5 }), {})).rank_3).toBe(true)
			expect(ids(Logic.newlyUnlocked(view({ rank = 5 }), {})).rank_8).toBeNil()
			expect(ids(Logic.newlyUnlocked(view({ tutorialCompleted = true }), {})).academy_graduate).toBe(true)
			expect(ids(Logic.newlyUnlocked(view({ streak = 7 }), {})).streak_7).toBe(true)
			-- conduct needs the arrest count too
			expect(ids(Logic.newlyUnlocked(view({ conduct = 95 }), {})).conduct_exemplary).toBeNil()
			expect(ids(Logic.newlyUnlocked(view({ conduct = 95, stats = { arrest = 25 } }), {})).conduct_exemplary).toBe(
				true
			)
			-- already unlocked ones are not reported again
			local again = ids(Logic.newlyUnlocked(view({ stats = { arrest = 1 } }), { first_arrest = 1800000000 }))
			expect(again.first_arrest).toBeNil()
			expect(Achievements.get("first_arrest").funnel).toBe(true)
			expect(Achievements.get("rank_5").funnel).toBe(true)
		end)

		t.it("every achievement is well formed and badge ids default to not configured", function()
			local Achievements = shared("Config/Achievements")
			local Logic = shared("Progression/AchievementLogic")
			expect(#Achievements.list).toBeGreaterOrEqual(20)
			for _, def in Achievements.list do
				expect(def.badgeId).toBe(0)
				expect(def.goal).toBeGreaterThan(0)
				expect(def.credits).toBeGreaterOrEqual(0)
				expect(def.xp).toBeGreaterOrEqual(0)
				expect(#def.name).toBeGreaterThan(0)
				expect(#def.description).toBeGreaterThan(0)
				if def.kind == "stat" then
					expect(def.stat).toBeType("string")
				end
				local current, goal = Logic.progress(def, view())
				expect(current).toBeLessOrEqual(goal)
				expect(Logic.isMet(def, view())).toBe(false)
			end
		end)
	end)

	t.describe("SettingsSchema", function()
		t.it("accepts valid values and normalises numbers", function()
			local Schema = shared("Progression/SettingsSchema")
			expect({ Schema.validate("transmission", "manual") }).toEqual({ true, "manual" })
			expect({ Schema.validate("speedUnit", "kph") }).toEqual({ true, "kph" })
			expect({ Schema.validate("radarAudio", false) }).toEqual({ true, false })
			expect({ Schema.validate("engineVolume", 0.456) }).toEqual({ true, 0.46 })
			expect({ Schema.validate("radarThreshold", 20.4) }).toEqual({ true, 20 })
			expect({ Schema.validate("radarTheme", "ice-blue_2") }).toEqual({ true, "ice-blue_2" })
		end)

		t.it("clamps out-of-range numbers and rejects garbage", function()
			local Schema = shared("Progression/SettingsSchema")
			expect({ Schema.validate("masterVolume", 1e9) }).toEqual({ true, 1 })
			expect({ Schema.validate("masterVolume", -5) }).toEqual({ true, 0 })
			expect({ Schema.validate("radarThreshold", 1e6) }).toEqual({ true, 60 })
			expect({ Schema.validate("radarThreshold", -3) }).toEqual({ true, 1 })
			expect((Schema.validate("masterVolume", 0 / 0))).toBe(false)
			expect((Schema.validate("masterVolume", math.huge))).toBe(false)
			expect((Schema.validate("masterVolume", "loud"))).toBe(false)
			expect((Schema.validate("transmission", "cvt"))).toBe(false)
			expect((Schema.validate("transmission", true))).toBe(false)
			expect((Schema.validate("radarAudio", 1))).toBe(false)
			expect((Schema.validate("radarTheme", "<b>bold</b>"))).toBe(false)
			expect((Schema.validate("radarTheme", string.rep("x", 25)))).toBe(false)
			expect((Schema.validate("radarTheme", ""))).toBe(false)
			expect((Schema.validate("credits", 999999))).toBe(false)
			expect((Schema.validate(42, true))).toBe(false)
			expect((Schema.validate("cameraMode", { "chase" }))).toBe(false)
		end)

		t.it("covers exactly the keys of Types.Settings", function()
			local Schema = shared("Progression/SettingsSchema")
			local expected = {
				"transmission",
				"speedUnit",
				"cameraMode",
				"masterVolume",
				"engineVolume",
				"sirenVolume",
				"radioVolume",
				"ambientVolume",
				"musicVolume",
				"uiVolume",
				"radarTheme",
				"radarAudio",
				"radarThreshold",
				"dispatcher",
				"subtitles",
				"reducedFlashing",
				"cameraShake",
				"steeringAssist",
				"tractionControl",
				"sky",
				"graphicsLow",
				"graphicsChosen",
				"hudStyle",
				"hudScale",
			}
			local defaults = Schema.defaults()
			local count = 0
			for _ in defaults do
				count += 1
			end
			expect(count).toBe(#expected)
			for _, key in expected do
				expect(defaults[key]).never.toBeNil()
				local ok, value = Schema.validate(key, defaults[key])
				expect(ok).toBe(true)
				expect(value).toBe(defaults[key])
			end
			expect(Schema.defaults()).never.toBe(Schema.defaults())
		end)

		t.it("sanitises a whole table and applies patches key by key", function()
			local Schema = shared("Progression/SettingsSchema")
			local settings = Schema.sanitize({ speedUnit = "kph", engineVolume = 7, cameraMode = 12, hacked = true })
			expect(settings.speedUnit).toBe("kph")
			expect(settings.engineVolume).toBe(1)
			expect(settings.cameraMode).toBe("near")
			expect(settings.hacked).toBeNil()
			expect(Schema.sanitize("nonsense").transmission).toBe("auto")

			local changed =
				Schema.applyPatch(settings, { speedUnit = "mph", uiVolume = 0.25, bogus = 1, transmission = "auto" })
			expect(changed).toEqual({ "speedUnit", "uiVolume" })
			expect(settings.uiVolume).toBe(0.25)
			expect(#Schema.applyPatch(settings, "garbage")).toBe(0)
		end)
	end)

	t.describe("PlateRules", function()
		t.it("normalises case and spacing and enforces charset and length", function()
			local Plates = shared("Progression/PlateRules")
			expect(Plates.normalize("  mhp   7  ")).toBe("MHP 7")
			expect(Plates.normalize("unit12")).toBe("UNIT12")
			expect({ Plates.normalize("A") }).toEqual({ nil, "too_short" })
			expect({ Plates.normalize("   ") }).toEqual({ nil, "too_short" })
			expect({ Plates.normalize("ABCDEFGHI") }).toEqual({ nil, "too_long" })
			expect({ Plates.normalize("AB-12") }).toEqual({ nil, "invalid_chars" })
			expect({ Plates.normalize("<b>X") }).toEqual({ nil, "invalid_chars" })
			expect({ Plates.normalize("ÄB12") }).toEqual({ nil, "invalid_chars" })
			expect(Plates.normalize("ABCD1234")).toBe("ABCD1234")
		end)

		t.it("recognises filtered output", function()
			local Plates = shared("Progression/PlateRules")
			expect(Plates.passedFilter("MHP 7", "MHP 7")).toBe(true)
			expect(Plates.passedFilter("BAD 7", "### 7")).toBe(false)
			expect(Plates.passedFilter("MHP 7", "MHP 8")).toBe(false)
		end)

		t.it("generates stable, vowel-free default plates", function()
			local Plates = shared("Progression/PlateRules")
			local plate = Plates.generate(501, "sentinel")
			expect(plate).toBe(Plates.generate(501, "sentinel"))
			expect(#plate).toBeLessOrEqual(8)
			local distinct = {}
			local count = 0
			for userId = 1, 200 do
				local generated = Plates.generate(userId, "sentinel")
				expect(string.find(generated, "[AEIOUY]")).toBeNil()
				expect(string.match(generated, "^%d%u%u%u %d%d%d$")).toBeTruthy()
				if not distinct[generated] then
					distinct[generated] = true
					count += 1
				end
			end
			expect(count).toBeGreaterThan(190)
			expect(Plates.generate(501, "dart")).never.toBe(plate)
		end)
	end)

	t.describe("Leaderboards", function()
		t.it("starts a new week on Monday 00:00 UTC", function()
			local Boards = shared("Progression/Leaderboards")
			-- 2026-12-21 00:00:00 UTC is a Monday.
			local monday = 1797811200
			expect(os.date("!%A", monday)).toBe("Monday")
			local week = Boards.weekIndex(monday)
			expect(Boards.weekIndex(monday - 1)).toBe(week - 1)
			expect(Boards.weekIndex(monday + 6 * 86400 + 86399)).toBe(week)
			expect(Boards.weekIndex(monday + 7 * 86400)).toBe(week + 1)
			expect(Boards.weekStart(week)).toBe(monday)
			expect(Boards.secondsUntilReset(monday + 10)).toBe(7 * 86400 - 10)
		end)

		t.it("parses board ids and builds short store names", function()
			local Boards = shared("Progression/Leaderboards")
			local arrests = Boards.parse("arrests")
			expect(arrests.scope).toBe("weekly")
			expect(arrests.base).toBe("arrests")
			expect(Boards.parse("clean_arrests.alltime").scope).toBe("alltime")
			local attack = Boards.parse("timeattack.loop_a.weekly")
			expect(attack.base).toBe("timeattack.loop_a")
			expect(attack.def.kind).toBe("best_low")
			expect(Boards.parse("timeattack")).toBeNil() -- a family board needs a variant
			expect(Boards.parse("arrests.extra")).toBeNil()
			expect(Boards.parse("nonsense")).toBeNil()
			expect(Boards.parse("timeattack.a.b.weekly")).toBeNil()
			expect(Boards.parse("")).toBeNil()

			expect(Boards.storeName(arrests, 2971)).toBe("LB_arrests_w2971")
			expect(Boards.storeName(Boards.parse("arrests.alltime"), 2971)).toBe("LB_arrests_all")
			local longest = Boards.parse("timeattack." .. string.rep("x", 20) .. ".weekly")
			expect(#Boards.storeName(longest, 99999)).toBeLessOrEqual(50)
		end)

		t.it("encodes values and merges by board kind", function()
			local Boards = shared("Progression/Leaderboards")
			local sum, low, high = Boards.boards.arrests, Boards.boards.timeattack, Boards.boards.challenge
			expect(Boards.encode(low, 83.4567)).toBe(83457)
			expect(Boards.decode(low, 83457)).toBeNear(83.457)
			expect(Boards.encode(sum, 0 / 0)).toBe(0)
			expect(Boards.encode(sum, -5)).toBe(0)
			expect(Boards.merge(sum, 4, 1)).toBe(5)
			expect(Boards.merge(sum, nil, 1)).toBe(1)
			expect(Boards.merge(low, nil, 90000)).toBe(90000)
			expect(Boards.merge(low, 90000, 85000)).toBe(85000)
			expect(Boards.merge(low, 85000, 99000)).toBe(85000)
			expect(Boards.merge(high, 500, 300)).toBe(500)
			expect(Boards.merge(high, 500, 900)).toBe(900)
			expect(Boards.ascending(low)).toBe(true)
			expect(Boards.ascending(sum)).toBe(false)
		end)
	end)

	t.describe("TutorialFlow", function()
		t.it("only accepts the next step", function()
			local Flow = shared("Progression/TutorialFlow")
			local steps = Flow.defaultSteps
			expect(Flow.judge(steps, "", false, steps[1])).toBe("advance")
			expect(Flow.judge(steps, "", false, steps[2])).toBe("out_of_order")
			expect(Flow.judge(steps, steps[1], false, steps[2])).toBe("advance")
			expect(Flow.judge(steps, steps[2], false, steps[1])).toBe("repeat")
			expect(Flow.judge(steps, steps[2], false, steps[2])).toBe("repeat")
			expect(Flow.judge(steps, steps[2], false, steps[#steps])).toBe("out_of_order")
			expect(Flow.judge(steps, steps[#steps - 1], false, steps[#steps])).toBe("complete")
			expect(Flow.judge(steps, steps[2], false, "teleport")).toBe("unknown")
			expect(Flow.judge(steps, steps[#steps], true, steps[1])).toBe("finished")
			expect(Flow.nextStep(steps, steps[#steps])).toBeNil()
			-- a stored step that no longer exists restarts instead of soft-locking
			expect(Flow.nextStep(steps, "removed_step")).toBe(steps[1])
			expect(Flow.judge(steps, "removed_step", false, steps[1])).toBe("advance")
		end)
	end)
end
