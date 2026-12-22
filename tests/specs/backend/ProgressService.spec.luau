-- ProgressService: stats, Conduct, daily challenges (rotation, ClaimDaily),
-- duty streak, achievements (once), tutorial, duty time, leaderboards.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Progress, Data

	t.beforeEach(function()
		world = Backend.start(t, { services = { "ProgressService", "EconomyService", "LeaderboardService" } })
		env = world.env
		Progress = world.Progress
		Data = world.Data
	end)

	local function profileOf(player)
		return Data.getProfile(player)
	end

	t.describe("events", function()
		t.it("accumulates stats, keeps top speed as a maximum and splits stop outcomes", function()
			local player = world.join("Rookie", 501)
			Progress.event(player, "arrest")
			Progress.event(player, "arrest", 2)
			Progress.event(player, "top_speed", 200)
			Progress.event(player, "top_speed", 150)
			Progress.event(player, "stop", 1, { outcome = "warning" })
			Progress.event(player, "stop", 1, { outcome = "citation" })
			local stats = profileOf(player).stats
			expect(stats.arrest).toBe(3)
			expect(stats.top_speed).toBe(200)
			expect(stats.stop).toBe(2)
			expect(stats.stop_warning).toBe(1)
			expect(stats.stop_citation).toBe(1)
		end)

		t.it("ignores unknown events and garbage amounts, and caps one call", function()
			local player = world.join("Rookie", 501)
			Progress.event(player, "teleport_hack", 99)
			Progress.event(player, "arrest", -1)
			Progress.event(player, "arrest", 0 / 0)
			Progress.event(player, "arrest", math.huge)
			Progress.event(player, "arrest", 1e9)
			local stats = profileOf(player).stats
			expect(stats.teleport_hack).toBeNil()
			expect(stats.arrest).toBe(10)
		end)

		t.it("moves Conduct up with clean work and down with civilian hits, inside 0..100", function()
			local player = world.join("Rookie", 501)
			local start = profileOf(player).conduct
			Progress.event(player, "clean_arrest")
			expect(profileOf(player).conduct).toBe(start + 2)
			Progress.event(player, "civilian_hit", 10)
			Progress.event(player, "civilian_hit", 10)
			expect(profileOf(player).conduct).toBe(0)
		end)

		t.it("adds driven distance to the car's odometer", function()
			local player = world.join("Rookie", 501)
			local id = profileOf(player).activeVehicle
			Progress.event(player, "distance", 1234, { vehicleId = id })
			expect(profileOf(player).vehicles[id].odometer).toBe(1234)
			expect(profileOf(player).stats.distance).toBe(1234)
		end)

		t.it("feeds the arrest leaderboards", function()
			local player = world.join("Rookie", 501)
			Progress.event(player, "arrest", 2)
			Progress.event(player, "clean_arrest")
			expect(
				world.env.require("ServerScriptService/Server/Services/LeaderboardService").getOwn(player, "arrests")
			).toBe(2)
			expect(profileOf(player).boards.clean_arrests.total).toBe(1)
		end)
	end)

	t.describe("achievements", function()
		t.it("unlocks once, pays once, toasts and records the unlock time", function()
			local player = world.join("Rookie", 501)
			local before = profileOf(player).credits
			env.clearSent()
			Progress.event(player, "arrest")
			local unlockedAt = profileOf(player).achievements.first_arrest
			expect(unlockedAt).toBeNear(env.serverTime(), 2)
			local sent = env.sent("AchievementUnlocked", player)
			expect(#sent).toBe(1)
			expect(sent[1].args[1]).toBe("first_arrest")
			local reward = world.shared("Config/Achievements").list[2]
			expect(reward.id).toBe("first_arrest")
			local credits = profileOf(player).credits
			expect(credits).toBe(before + reward.credits)
			Progress.event(player, "arrest")
			Progress.checkAchievements(player)
			expect(#env.sent("AchievementUnlocked", player)).toBe(1)
			expect(profileOf(player).achievements.first_arrest).toBe(unlockedAt)
			expect(profileOf(player).credits).toBe(credits)
		end)

		t.it("unlocks rank commendations from a rank-up and awards configured badges", function()
			local Achievements = world.shared("Config/Achievements")
			for _, def in Achievements.list do
				if def.id == "rank_3" then
					def.badgeId = 777
				end
			end
			local player = world.join("Rookie", 501)
			world.Economy.grant(player, { xp = 1500, reason = "admin", silent = true })
			env.advance(0.1, 2)
			expect(profileOf(player).achievements.rank_3).toBeTruthy()
			expect(env.services.badges.has(501, 777)).toBe(true)
			-- an unconfigured badge (id 0) is never requested
			for _, call in env.services.badges.calls("AwardBadgeAsync") do
				expect(call.badgeId or call.id).never.toBe(0)
			end
		end)
	end)

	t.describe("daily challenges and streak", function()
		t.it("rolls the same three challenges for everybody on a day, one per bucket", function()
			local a = world.join("A", 501)
			local b = world.join("B", 502)
			local da, db = profileOf(a).daily, profileOf(b).daily
			expect(#da.challenges).toBe(3)
			for index = 1, 3 do
				expect(da.challenges[index].id).toBe(db.challenges[index].id)
			end
			local Daily = world.shared("Progression/Daily")
			local day = Daily.dayIndex(math.floor(env.serverTime()))
			expect(da.day).toBe(day)
			local templates = Daily.templatesFor(day)
			expect(da.challenges[1].id).toBe(templates[1].id)
			-- determinism: same day, same answer, every call
			local again = Daily.templatesFor(day)
			for index = 1, 3 do
				expect(again[index].id).toBe(templates[index].id)
			end
		end)

		t.it("claims a completed challenge exactly once through ClaimDaily", function()
			local player = world.join("Rookie", 501)
			local challenge = profileOf(player).daily.challenges[1]
			local template = world.shared("Config/DailyChallenges").get(challenge.id)
			local _, ok, code = env.invokeRemote("ClaimDaily", player, 1)
			expect(ok).toBe(false)
			expect(code).toBe("not_complete")
			Progress.event(player, template.event, challenge.goal * template.per)
			expect(profileOf(player).daily.challenges[1].progress).toBe(challenge.goal)
			local credits = profileOf(player).credits
			_, ok, code = env.invokeRemote("ClaimDaily", player, 1)
			expect(ok).toBe(true)
			expect(code).toBeNil()
			expect(profileOf(player).credits).toBeGreaterOrEqual(credits + challenge.rewardCredits)
			_, ok, code = env.invokeRemote("ClaimDaily", player, 1)
			expect(ok).toBe(false)
			expect(code).toBe("claimed")
			env.advance(1, 5) -- stay under the remote's rate limit (1/s, burst 3)
			_, ok, code = env.invokeRemote("ClaimDaily", player, 8)
			expect(code).toBe("no_challenge")
		end)

		t.it("pays the duty streak once per UTC day and resets it after a missed day", function()
			local player = world.join("Rookie", 501)
			expect(profileOf(player).daily.streak).toBe(1)
			local streakCredits = world.shared("Config/Economy").Streak.credits
			world.leave(player)
			player = world.join("Rookie", 501) -- same day: no second payment
			expect(profileOf(player).daily.streak).toBe(1)
			local credits = profileOf(player).credits
			world.leave(player)
			env.advance(86400, 1)
			player = world.join("Rookie", 501)
			expect(profileOf(player).daily.streak).toBe(2)
			expect(profileOf(player).credits).toBe(credits + streakCredits[2])
			world.leave(player)
			env.advance(86400 * 2, 1)
			player = world.join("Rookie", 501)
			expect(profileOf(player).daily.streak).toBe(1)
		end)

		t.it("rolls a new set at midnight UTC while the player stays online", function()
			local player = world.join("Rookie", 501)
			local day = profileOf(player).daily.day
			env.advance(61, 1500) -- a little over a day of 61 s steps
			expect(profileOf(player).daily.day).toBeGreaterThan(day)
			expect(profileOf(player).daily.streak).toBe(2)
		end)
	end)

	t.describe("tutorial", function()
		t.it("accepts only the next step, ignores replays and pays completion once", function()
			local player = world.join("Rookie", 501)
			env.fireRemote("TutorialStep", player, "radar") -- skipping ahead
			expect(profileOf(player).tutorial.step).toBe("")
			env.fireRemote("TutorialStep", player, "drive")
			expect(profileOf(player).tutorial.step).toBe("drive")
			env.fireRemote("TutorialStep", player, "drive") -- replay
			expect(profileOf(player).tutorial.step).toBe("drive")
			local credits = profileOf(player).credits
			for _, step in { "lights", "radar", "stop", "pursuit", "arrest" } do
				expect(Progress.advanceTutorial(player, step)).never.toBe("out_of_order")
			end
			expect(profileOf(player).tutorial.completed).toBe(true)
			local paid = profileOf(player).credits - credits
			expect(paid).toBeGreaterOrEqual(world.shared("Config/Economy").Tutorial.credits)
			expect(profileOf(player).achievements.academy_graduate).toBeTruthy()
			expect(Progress.advanceTutorial(player, "arrest")).toBe("finished")
			expect(profileOf(player).credits - credits).toBe(paid)
			local funnel = env.services.analytics.calls("LogOnboardingFunnelStepEvent")
			expect(funnel[1].step).toBe(1) -- joined
			expect(funnel[#funnel].step).toBe(7) -- arrest is the sixth step
		end)

		t.it("lets the tutorial owner veto a client report", function()
			local player = world.join("Rookie", 501)
			Progress.setTutorialValidator(function(_, step)
				return step ~= "drive"
			end)
			expect(Progress.advanceTutorial(player, "drive")).toBe("rejected")
			expect(profileOf(player).tutorial.step).toBe("")
			Progress.setTutorialValidator(nil)
		end)
	end)

	t.it("measures time on duty while a vehicle is deployed", function()
		local player = world.join("Rookie", 501)
		local Vehicles = env.require("ServerScriptService/Server/Services/VehicleService")
		Vehicles.Deployed:Fire(player, nil, "sentinel")
		env.advance(1, 125)
		Vehicles.Removed:Fire(player)
		local seconds = profileOf(player).stats.time_on_duty
		expect(seconds).toBeGreaterOrEqual(124)
		expect(seconds).toBeLessOrEqual(126)
		env.advance(1, 120) -- off duty: nothing added
		expect(profileOf(player).stats.time_on_duty).toBe(seconds)
	end)
end
