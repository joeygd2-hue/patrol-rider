-- The activity framework: ActivityCore (pure lifecycle, grades, rewards,
-- cooldown, bests, board position) and ActivityService in the real server
-- boot with a test driver: start gates, countdown, completion paying once
-- per cooldown, boards, leave / despawn / disconnect clean-up, remotes.

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")

	t.describe("ActivityCore", function()
		local env, Activities, ActivityCore
		t.beforeEach(function()
			env = t.newEnv({ side = "server" })
			Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
			ActivityCore = env.require("ReplicatedStorage/Shared/Activity/ActivityCore")
		end)

		t.it("runs countdown -> running -> expired on the clock it is given", function()
			local mode = Activities.get("enforcement")
			local run = ActivityCore.newRun(mode, mode.variants[1], 7, 100, 3)
			expect(run.phase).toBe("countdown")
			expect(run.startedAt).toBe(103)
			expect(ActivityCore.advance(run, 102.9)).toBeNil()
			expect(ActivityCore.advance(run, 103)).toBe("go")
			expect(run.phase).toBe("running")
			run.endsAt = 110
			expect(ActivityCore.advance(run, 109)).toBeNil()
			expect(ActivityCore.advance(run, 110)).toBe("expired")
			expect(ActivityCore.elapsed(run, 105)).toBe(2)
			local state = ActivityCore.toState(run)
			expect(state.modeId).toBe("enforcement")
			expect(state.phase).toBe("running")
			expect(state.boardId).toBe("enforcement")
		end)

		t.it("grades points (higher is better) and times (share of par, lower is better)", function()
			local enforcement = Activities.get("enforcement")
			local g = enforcement.grades
			expect(ActivityCore.grade(enforcement, { result = "completed", value = g.S })).toBe("S")
			expect(ActivityCore.grade(enforcement, { result = "completed", value = g.S - 1 })).toBe("A")
			expect(ActivityCore.grade(enforcement, { result = "completed", value = g.B })).toBe("B")
			expect(ActivityCore.grade(enforcement, { result = "completed", value = 0 })).toBe("C")
			expect(ActivityCore.grade(enforcement, { result = "timeout", value = 99999 })).toBeNil()
			local timeattack = Activities.get("timeattack")
			expect(ActivityCore.grade(timeattack, { result = "completed", value = 60, par = 60 })).toBe("S")
			expect(ActivityCore.grade(timeattack, { result = "completed", value = 66, par = 60 })).toBe("A")
			expect(ActivityCore.grade(timeattack, { result = "completed", value = 75, par = 60 })).toBe("B")
			expect(ActivityCore.grade(timeattack, { result = "completed", value = 120, par = 60 })).toBe("C")
			expect(ActivityCore.grade(timeattack, { result = "completed", value = 50 })).toBeNil() -- no par
			expect(ActivityCore.grade(Activities.get("training"), { result = "completed", value = 1 })).toBeNil()
		end)

		t.it("pays the grade multiplier on the mode's base and nothing ungraded", function()
			local Economy = env.require("ReplicatedStorage/Shared/Config/Economy")
			local mode = Activities.get("challenge")
			local base = Activities.rewardOf(mode, mode.variants[1])
			local s = ActivityCore.reward(mode, mode.variants[1], "S")
			expect(s.credits).toBe(math.floor(base.credits * Economy.ActivityGrade.S + 0.5))
			expect(s.xp).toBe(math.floor(base.xp * Economy.ActivityGrade.S + 0.5))
			local c = ActivityCore.reward(mode, mode.variants[1], "C")
			expect(c.credits).toBeLessThan(s.credits)
			expect(ActivityCore.reward(mode, mode.variants[1], nil).credits).toBe(0)
			-- the cooldown
			expect(ActivityCore.rewardWait(nil, 240, 1000)).toBe(0)
			expect(ActivityCore.rewardWait(900, 240, 1000)).toBe(140)
			expect(ActivityCore.rewardWait(700, 240, 1000)).toBe(0)
			expect(ActivityCore.rewardWait(990, 0, 1000)).toBe(0)
		end)

		t.it("compares bests by score kind and places a value on a board", function()
			expect(ActivityCore.isBetter("time", 50, 55)).toBe(true)
			expect(ActivityCore.isBetter("time", 56, 55)).toBe(false)
			expect(ActivityCore.isBetter("points", 56, 55)).toBe(true)
			expect(ActivityCore.isBetter("points", 10, nil)).toBe(true)
			expect(ActivityCore.isBetter("points", 0 / 0, nil)).toBe(false)
			local entries = {
				{ rank = 1, userId = 1, name = "a", value = 50 },
				{ rank = 2, userId = 2, name = "b", value = 60 },
				{ rank = 3, userId = 3, name = "c", value = 70 },
			}
			expect(ActivityCore.boardPosition(entries, 9, 55, true)).toBe(2)
			expect(ActivityCore.boardPosition(entries, 9, 45, true)).toBe(1)
			expect(ActivityCore.boardPosition(entries, 2, 65, true)).toBe(2) -- own old entry ignored
			expect(ActivityCore.boardPosition(entries, 9, 65, false)).toBe(2)
		end)

		t.it("every mode and variant is well formed", function()
			local Incidents = env.require("ReplicatedStorage/Shared/Config/Incidents")
			local Leaderboards = env.require("ReplicatedStorage/Shared/Progression/Leaderboards")
			local Check = env.require("ReplicatedStorage/Shared/Core/Check")
			local isId = Check.id(48)
			local seen = {}
			for _, mode in Activities.all() do
				expect(isId(mode.id)).toBe(true)
				expect(seen[mode.id]).toBeNil()
				seen[mode.id] = true
				expect(#mode.variants).toBeGreaterOrEqual(1)
				for _, variant in mode.variants do
					expect(isId(variant.id)).toBe(true)
					local boardId = Activities.boardId(mode, variant)
					if mode.board then
						expect(Leaderboards.parse(boardId)).toBeTruthy()
					end
					if variant.scenario then
						expect(Incidents.get(variant.scenario.kind)).toBeTruthy()
					end
				end
			end
			expect(Activities.get("elite").rankGate).toBe(9)
			expect(Activities.variant(Activities.get("timeattack"), "nope")).toBeNil()
		end)
	end)

	t.describe("ActivityService", function()
		local world, ActivityService, DataService, LeaderboardService

		-- A minimal driver: a 20 s untimed run that records what it is told.
		local function testDriver(log: { string }): any
			return {
				countdown = 3,
				begin = function(_player: any, run: any, _deps: any)
					table.insert(log, "begin")
					run.objective = "Test objective"
					run.goal = 3
					return true, nil
				end,
				tick = function(_player: any, run: any, _dt: number, _now: number, event: string?, _deps: any)
					if event then
						table.insert(log, event)
					end
					if run.phase == "running" and run.progress < 3 then
						run.progress += 1
						run.dirty = true
					end
				end,
				stop = function(_player: any, _run: any, reason: string, _deps: any)
					table.insert(log, "stop:" .. reason)
				end,
				checkpoint = function(_player: any, _run: any, index: number, _deps: any)
					table.insert(log, "checkpoint:" .. index)
				end,
			}
		end

		local function boot()
			world = ModesEnv.boot(t)
			ActivityService = world.service("ActivityService")
			DataService = world.service("DataService")
			LeaderboardService = world.service("LeaderboardService")
		end

		t.it("checks the mode, variant, rank gate and the player's state before starting", function()
			boot()
			local log = {}
			ActivityService.register("enforcement", testDriver(log))
			local player = world.officer("Rookie", 701, 2)
			expect(select(2, world.start(player, "nope"))).toBe("unknown_mode")
			expect(select(2, world.start(player, "enforcement", "nope"))).toBe("unknown_variant")
			expect(select(2, world.start(player, "elite"))).toBe("rank")
			expect(select(2, world.start(player, "enforcement"))).toBe("rank") -- rank 2 gate
			world.setRank(player, 2)
			local ok = world.start(player, "enforcement")
			expect(ok).toBe(true)
			expect(select(2, world.start(player, "timeattack"))).toBe("active")
			local state = world.lastState(player)
			expect(state.modeId).toBe("enforcement")
			expect(state.phase).toBe("countdown")
			expect(state.objective).toBe("Test objective")
			expect(log[1]).toBe("begin")
			-- deployed at the variant's spawn
			local WorldService = world.service("WorldService")
			local spawn = WorldService.getSpawn("beltway_north").cframe.Position
			expect((world.root(player).CFrame.Position - spawn).Magnitude).toBeLessThan(10)
			expect(world.service("DispatchService").getStatus(player)).toBe("Available") -- enforcement keeps dispatch
			expect(world.env.errors()).toEqual({})
		end)

		t.it("deploys a player who is not driving and counts down to GO", function()
			boot()
			local log = {}
			ActivityService.register("timeattack", testDriver(log))
			local player = world.walker("Walker", 702)
			expect(world.service("VehicleService").getVehicle(player)).toBeNil()
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			expect(world.service("VehicleService").getVehicle(player)).toBeTruthy()
			expect(world.service("DispatchService").getStatus(player)).toBe("Busy") -- no dispatch offers mid-run
			world.env.advance(0.1, 40)
			expect(table.find(log, "go")).toBeTruthy()
			expect(ActivityService.getRun(player).phase).toBe("running")
			expect(ActivityService.getRun(player).progress).toBe(3)
			expect(world.lastState(player).progress).toBe(3)
		end)

		t.it("pays a graded finish once per cooldown, submits the board and sends results", function()
			boot()
			local log = {}
			ActivityService.register("timeattack", testDriver(log))
			local player = world.officer("Racer", 703, 0)
			local before = DataService.getProfile(player).credits
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			world.env.advance(0.1, 40)
			ActivityService.complete(
				player,
				{ result = "completed", value = 40, par = 40, stats = { { label = "Time", value = "0:40.0" } } }
			)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			expect(state.grade).toBe("S")
			expect(state.newBest).toBe(true)
			expect(state.reward.totalCredits).toBeGreaterThan(0)
			local sum = 0
			for _, line in state.reward.lines do
				sum += line.credits
			end
			expect(sum).toBe(state.reward.totalCredits)
			expect(DataService.getProfile(player).credits).toBe(before + state.reward.totalCredits)
			expect(LeaderboardService.getOwn(player, "timeattack.tunnel_run")).toBe(40)
			expect(DataService.getProfile(player).stats.activity_finished).toBe(1)
			expect(table.find(log, "stop:completed")).toBeTruthy()
			expect(ActivityService.getRun(player)).toBeNil()
			expect(world.service("DispatchService").getStatus(player)).toBe("Available")
			-- a second finish inside the cooldown is a practice run: no pay, board still counts
			local credits = DataService.getProfile(player).credits
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			world.env.advance(0.1, 40)
			ActivityService.complete(player, { result = "completed", value = 38, par = 40 })
			state = world.lastState(player)
			expect(state.reward).toBeNil()
			expect(state.practiceFor).toBeGreaterThan(0)
			expect(DataService.getProfile(player).credits).toBe(credits)
			expect(LeaderboardService.getOwn(player, "timeattack.tunnel_run")).toBe(38)
			local _, bests = world.lastState(player)
			expect(bests["timeattack.tunnel_run"]).toBe(38)
			-- a failed run pays nothing and is not a best
			world.env.advance(1, 200)
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			world.env.advance(0.1, 40)
			credits = DataService.getProfile(player).credits
			ActivityService.complete(player, { result = "timeout" })
			state = world.lastState(player)
			expect(state.result).toBe("timeout")
			expect(state.grade).toBeNil()
			expect(DataService.getProfile(player).credits).toBe(credits)
			expect(world.env.errors()).toEqual({})
		end)

		t.it("ends cleanly on leave, despawn, death of the car and disconnect", function()
			boot()
			local log = {}
			ActivityService.register("timeattack", testDriver(log))
			local player = world.officer("Leaver", 704, 0)
			expect(world.start(player, "timeattack")).toBe(true)
			world.env.fireRemote("LeaveActivity", player)
			world.env.advance(0.1, 1)
			expect(ActivityService.getRun(player)).toBeNil()
			expect(world.lastState(player)).toBeNil()
			expect(table.find(log, "stop:abandoned")).toBeTruthy()
			-- despawn (Return to station)
			expect(world.start(player, "timeattack")).toBe(true)
			world.env.fireRemote("RequestDespawn", player)
			world.env.advance(0.1, 2)
			expect(ActivityService.getRun(player)).toBeNil()
			expect(table.find(log, "stop:despawned")).toBeTruthy()
			-- disconnect
			expect(world.start(player, "timeattack")).toBe(true)
			world.env.removePlayer(player)
			world.env.advance(0.1, 2)
			-- (the car goes first when VehicleService handles the leave before us)
			local stops = 0
			for _, entry in log do
				if entry == "stop:disconnected" or entry == "stop:despawned" then
					stops += 1
				end
			end
			expect(stops).toBe(2)
			expect(ActivityService.isActive(player)).toBe(false)
			expect(world.env.errors()).toEqual({})
		end)

		t.it("forwards checkpoint hints and times out untimed drivers' timed runs", function()
			boot()
			local log = {}
			local driver = testDriver(log)
			local begin = driver.begin
			driver.begin = function(player: any, run: any, deps: any)
				begin(player, run, deps)
				run.endsAt = run.startedAt + 5
				return true, nil
			end
			ActivityService.register("timeattack", driver)
			local player = world.officer("Timer", 705, 0)
			expect(world.start(player, "timeattack")).toBe(true)
			world.env.fireRemote("ActivityCheckpoint", player, 2)
			expect(table.find(log, "checkpoint:2")).toBeTruthy()
			world.env.advance(0.1, 100)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("timeout")
			-- refuses to start while attached to an incident
			local IncidentService = world.service("IncidentService")
			local id = IncidentService.createScripted({ kind = "speeding", player = player, difficulty = 1 })
			expect(id).toBeTruthy()
			expect(select(2, world.start(player, "timeattack"))).toBe("busy")
			-- a joining player gets the initial (empty) state and bests with the profile
			local fresh = world.walker("Fresh", 706)
			local sent = world.env.sent("ActivityState", fresh)
			expect(#sent).toBeGreaterOrEqual(1)
			expect(sent[1].args[1]).toBeNil()
			expect(type(sent[1].args[2])).toBe("table")
		end)
	end)
end
