-- Pursuit Challenge and Elite Pursuit: the scenario score, and runs in the
-- server boot on scripted (unpaid) incidents: a clean arrest is graded and
-- posted to the board and only the activity pays; the time limit fails the
-- run and cancels the incident; Elite is gated at rank 9 and starts at
-- level 4 with the asset ladder scheduled.

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")

	t.describe("PursuitScenario score", function()
		t.it("rewards fast and clean arrests", function()
			local env = t.newEnv({ side = "server" })
			local PursuitScenario = env.require("ReplicatedStorage/Shared/Activity/PursuitScenario")
			local Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
			local tuning = Activities.Pursuit
			expect(PursuitScenario.score(150, 0, 1)).toBe(tuning.base + tuning.time + tuning.clean)
			expect(PursuitScenario.score(150, 150, 0)).toBe(tuning.base)
			expect(PursuitScenario.score(150, 300, 0)).toBe(tuning.base) -- clamped
			expect(PursuitScenario.score(150, 50, 1)).toBeGreaterThan(PursuitScenario.score(150, 90, 1))
			expect(PursuitScenario.score(150, 50, 1)).toBeGreaterThan(PursuitScenario.score(150, 50, 0.5))
			-- a measured D2 clean tail (52 s in docs/reports/pursuit.md) grades S in a 150 s scenario
			local grades = Activities.get("challenge").grades
			expect(PursuitScenario.score(150, 52, 1)).toBeGreaterOrEqual(grades.S)
			expect(#PursuitScenario.stats(52, 1, 2, 1700)).toBe(4)
		end)
	end)

	t.describe("runs in the server", function()
		local world, ActivityService, IncidentService, DataService, LeaderboardService, CFrame

		local function boot()
			world = ModesEnv.boot(t)
			ActivityService = world.service("ActivityService")
			IncidentService = world.service("IncidentService")
			DataService = world.service("DataService")
			LeaderboardService = world.service("LeaderboardService")
			CFrame = world.CFrame
		end

		-- Clean 40-stud tail on the scenario's suspect until the run ends.
		local function chase(player: any, limit: number): number
			local TrafficService = world.service("TrafficService")
			local elapsed = 0
			while ActivityService.getRun(player) and elapsed < limit do
				local run = ActivityService.getRun(player)
				local record = run.machine.record
				if record and record.carId and not record.closed then
					local cframe, velocity = TrafficService.getPose(record.carId)
					if cframe then
						world.place(player, cframe * CFrame.new(0, 0, 40), velocity)
					end
					if record.state.phase == "Stopping" then
						world.env.fireRemote("PursuitAction", player, record.id, "secure")
					end
				end
				world.env.advance(0.05, 2)
				elapsed += 0.1
			end
			return elapsed
		end

		t.it("grades a clean Pursuit Challenge arrest; only the activity pays", function()
			boot()
			local player = world.officer("Chaser", 1101, 0)
			world.setRank(player, 3)
			DataService.update(player, function(profile: any)
				profile.tutorial.completed = true
				profile.stats.arrest = 5 -- no first-arrest commendation in the sum
				profile.achievements.first_arrest = 1
			end)
			expect(world.start(player, "challenge", "rush_hour")).toBe(true)
			world.lights(player, 3)
			local before = DataService.getProfile(player).credits
			world.env.advance(0.1, 32)
			local run = ActivityService.getRun(player)
			expect(run.machine.incidentId).toBeTruthy()
			local record = run.machine.record
			expect(record.difficulty).toBe(2)
			expect(record.state.mode).toBe("pursuit")
			local seconds = chase(player, 200)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			expect(state.grade).toBeTruthy()
			print(
				string.format(
					"[measure] pursuit challenge rush_hour (D2, clean 40-stud tail): %.1f s, score %d, grade %s, paid %d cr / %d XP",
					seconds,
					state.score,
					state.grade,
					state.reward.totalCredits,
					state.reward.totalXp
				)
			)
			-- the scripted incident paid nothing: the credit change is exactly the activity's reward
			expect(DataService.getProfile(player).credits - before).toBe(state.reward.totalCredits)
			expect(DataService.getProfile(player).stats.arrest).toBe(5)
			expect(LeaderboardService.getOwn(player, "challenge.rush_hour")).toBe(state.score)
			expect(world.env.errors()).toEqual({})
		end)

		t.it("fails on the time limit and cancels the scripted incident", function()
			boot()
			local player = world.officer("Slow", 1102, 0)
			world.setRank(player, 3)
			local Activities = world.shared("Config/Activities")
			Activities.get("challenge").variants[1].scenario.timeLimit = 20
			expect(world.start(player, "challenge", "rush_hour")).toBe(true)
			world.env.advance(0.1, 32)
			local id = ActivityService.getRun(player).machine.incidentId
			expect(IncidentService.getIncident(id)).toBeTruthy()
			world.env.advance(0.1, 220) -- parked: the suspect drives off, the clock runs out
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result == "timeout" or state.result == "failed").toBe(true)
			expect(state.grade).toBeNil()
			expect(state.reward).toBeNil()
			world.env.advance(0.1, 5)
			expect(IncidentService.getIncident(id)).toBeNil()
			expect(IncidentService.getActiveFor(player)).toBeNil()
			-- leaving mid-run cancels it too
			Activities.get("challenge").variants[1].scenario.timeLimit = 150
			world.env.advance(1, 5)
			expect(world.start(player, "challenge", "rush_hour")).toBe(true)
			world.env.advance(0.1, 32)
			id = ActivityService.getRun(player).machine.incidentId
			world.env.fireRemote("LeaveActivity", player)
			world.env.advance(0.1, 3)
			expect(IncidentService.getIncident(id)).toBeNil()
			expect(world.env.errors()).toEqual({})
		end)

		t.it("gates Elite Pursuit at rank 9 and starts it at level 4 with the asset ladder", function()
			boot()
			local player = world.officer("Elite", 1103, 0)
			world.setRank(player, 8)
			expect(select(2, world.start(player, "elite", "vault_run"))).toBe("rank")
			world.setRank(player, 9)
			expect(world.start(player, "elite", "vault_run")).toBe(true)
			world.lights(player, 3)
			world.env.advance(0.1, 32)
			local record = ActivityService.getRun(player).machine.record
			expect(record).toBeTruthy()
			expect(record.def.id).toBe("robbery_getaway")
			expect(record.difficulty).toBe(4)
			expect(record.state.level).toBe(4)
			local assets = record.state.assets
			expect(assets.aiUnit or assets.aiUnitAt ~= nil).toBe(true)
			expect(assets.air or assets.airAt ~= nil).toBe(true)
			expect(assets.roadblockSetAt ~= nil or assets.roadblockHitAt ~= nil).toBe(true)
			local seconds = chase(player, 300)
			local state = world.lastState(player)
			print(
				string.format(
					"[measure] elite vault_run (D4, start L4, clean 40-stud tail): %s after %.1f s, score %s, paid %s cr",
					tostring(state.result),
					seconds,
					tostring(state.score),
					tostring(state.reward and state.reward.totalCredits)
				)
			)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			expect(state.reward.totalCredits).toBeGreaterThan(0)
			expect(world.env.errors()).toEqual({})
		end)
	end)
end
