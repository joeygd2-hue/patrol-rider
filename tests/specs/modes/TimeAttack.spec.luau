-- Time Attack: routes generated from the road graph (every gate on a lane),
-- the checkpoint machine (order, skipped gates, impossible splits, false
-- starts, interpolated splits, client hints) and full runs in the server
-- boot: a clean run posts a time and a personal best; teleports and false
-- starts are rejected.

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")

	t.describe("Routes", function()
		t.it("builds every route on real lanes, deterministically", function()
			local env = t.newEnv({ side = "server" })
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
			local Routes = env.require("ReplicatedStorage/Shared/Activity/Routes")
			local data = WorldData.get()
			local graph, plan = data.graph, data.plan
			local mode = Activities.get("timeattack")
			expect(#mode.variants).toBeBetween(4, 6)
			for _, variant in mode.variants do
				local start
				for _, spawn in plan.spawns do
					if spawn.id == variant.spawn then
						start = spawn.cframe
					end
				end
				local route = Routes.build(graph, plan, variant, start)
				expect(route).toBeTruthy()
				expect(#route.gates).toBe(variant.route.gates)
				local again = Routes.build(graph, plan, variant, start)
				expect(again.length).toBe(route.length)
				for index, gate in route.gates do
					expect(gate).toEqual(again.gates[index])
					local hit = graph:nearest(gate, 3, nil)
					expect(hit).toBeTruthy() -- on a lane centre line
					local from = if index > 1 then route.gates[index - 1] else start.Position
					local straight = (gate - from).Magnitude
					local road = route.distances[index] - (route.distances[index - 1] or 0)
					expect(straight).toBeGreaterThan(road * 0.3) -- no doubling back
					expect(straight).toBeLessOrEqual(road + 25)
				end
				print(
					string.format(
						"[measure] route %s: %d gates, %.0f studs, S time %.1f s",
						variant.id,
						#route.gates,
						route.length,
						route.par
					)
				)
				if variant.id == "tunnel_run" or variant.id == "beltway_sprint" then
					expect(route.tunnel).toBe(true)
				end
				if variant.id == "interchange_run" then
					local ramp = false
					for _, laneId in route.lanes do
						ramp = ramp or graph:lane(laneId).class == "Ramp"
					end
					expect(ramp).toBe(true)
					local last = graph:lane(graph:nearest(route.gates[#route.gates], 3, nil).laneId)
					expect(last.class).never.toBe("Highway")
				end
				if variant.id == "downtown_circuit" then
					local downtown = 0
					for _, gate in route.gates do
						if graph:districtAt(gate) == "Downtown" then
							downtown += 1
						end
					end
					expect(downtown).toBeGreaterOrEqual(3)
				end
			end
		end)
	end)

	t.describe("TimeAttack machine", function()
		local env, TimeAttack, Activities, Vector3
		t.beforeEach(function()
			env = t.newEnv({ side = "server" })
			TimeAttack = env.require("ReplicatedStorage/Shared/Activity/TimeAttack")
			Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
			Vector3 = env.roblox.Vector3
		end)

		local function gates(): { any }
			return { Vector3.new(0, 0, -1000), Vector3.new(0, 0, -2000), Vector3.new(0, 0, -3000) }
		end

		t.it("takes gates in order with interpolated splits and finishes", function()
			local m = TimeAttack.new(gates(), 200, 15)
			local start = Vector3.new(0, 0, 0)
			expect(TimeAttack.observe(m, start, 0, 0, start)).toBeNil()
			-- driving through gate 2 from the side (gate 1 skipped) does nothing
			expect(TimeAttack.observe(m, Vector3.new(500, 0, -2000), 20, 0, start)).toBeNil()
			expect(TimeAttack.observe(m, Vector3.new(-100, 0, -2000), 23, 0, start)).toBeNil()
			expect(m.nextGate).toBe(1)
			m = TimeAttack.new(gates(), 200, 15)
			TimeAttack.observe(m, Vector3.new(0, 0, -900), 9, 0, start)
			expect(TimeAttack.observe(m, Vector3.new(0, 0, -1100), 10, 0, start)).toBe("gate")
			-- crossing half way through the segment: 9.5 s
			expect(m.splits[1]).toBeNear(9.25 + 0.25, 0.3)
			TimeAttack.observe(m, Vector3.new(0, 0, -1900), 15, 0, start)
			expect(TimeAttack.observe(m, Vector3.new(0, 0, -2050), 15.4, 0, start)).toBe("gate")
			TimeAttack.observe(m, Vector3.new(0, 0, -2900), 20, 0, start)
			expect(TimeAttack.observe(m, Vector3.new(0, 0, -3010), 20.2, 0, start)).toBe("finish")
			expect(#m.splits).toBe(3)
			local stats = TimeAttack.stats(m)
			expect(stats[1].label).toBe("Time")
		end)

		t.it("rejects impossible splits and honours client hints only for the next gate", function()
			local start = Vector3.new(0, 0, 0)
			local m = TimeAttack.new(gates(), 200, 15)
			TimeAttack.observe(m, start, 0, 0, start)
			-- 1000 studs in 1 s with a 200 studs/s car
			expect(TimeAttack.observe(m, Vector3.new(0, 0, -1000), 1, 0, start)).toBe("rejected")
			expect(m.rejected).toBe("impossible_split")
			expect(TimeAttack.observe(m, Vector3.new(0, 0, -2000), 20, 0, start)).toBeNil()

			local h = TimeAttack.new(gates(), 200, 15)
			expect(TimeAttack.hint(h, 2, Vector3.new(0, 0, -2000), 20, 0, start)).toBeNil() -- not the next gate
			local far = Activities.TimeAttack.gateRadius + Activities.TimeAttack.clientSlack + 10
			expect(TimeAttack.hint(h, 1, Vector3.new(far, 0, -1000), 10, 0, start)).toBeNil() -- the server pose is not there
			expect(TimeAttack.hint(h, 1, Vector3.new(30, 0, -1000), 10, 0, start)).toBe("gate")
			expect(h.splits[1]).toBe(10)
		end)

		t.it("calls a false start only beyond the allowance", function()
			local start = Vector3.new(10, 0, 10)
			expect(TimeAttack.falseStart(start, Vector3.new(15, 3, 12))).toBe(false)
			expect(TimeAttack.falseStart(start, Vector3.new(10, 0, 10 + Activities.FalseStartDistance + 1))).toBe(true)
			expect(TimeAttack.falseStart(nil, start)).toBe(false)
		end)
	end)

	t.describe("runs in the server", function()
		local world, ActivityService, VehicleService, LeaderboardService, DataService, CFrame, Vector3

		local function boot()
			world = ModesEnv.boot(t)
			ActivityService = world.service("ActivityService")
			VehicleService = world.service("VehicleService")
			LeaderboardService = world.service("LeaderboardService")
			DataService = world.service("DataService")
			CFrame, Vector3 = world.CFrame, world.Vector3
		end

		-- Drives through the run's gates (straight lines between them) at up to
		-- `share` of the car's top speed, accelerating at 30 studs/s².
		local function drive(player: any, share: number, hints: boolean): number
			local run = ActivityService.getRun(player)
			local gates = run.checkpoints
			local top = run.machine.topSpeed * share
			local position = world.root(player).CFrame.Position
			local speed = 0
			local elapsed = 0
			local hinted = {}
			for index, gate in gates do
				local target = Vector3.new(gate.X, position.Y, gate.Z)
				while (target - position).Magnitude > 1 and elapsed < 400 do
					speed = math.min(top, speed + 30 * 0.1)
					local direction = (target - position).Unit
					local move = math.min((target - position).Magnitude, speed * 0.1)
					position += direction * move
					world.place(player, CFrame.lookAt(position, position + direction), direction * speed)
					if hints and not hinted[index] and (target - position).Magnitude < 50 then
						hinted[index] = true
						world.env.fireRemote("ActivityCheckpoint", player, index)
					end
					world.env.advance(0.05, 2)
					elapsed += 0.1
					if not ActivityService.getRun(player) then
						return elapsed
					end
				end
			end
			world.env.advance(0.05, 4)
			return elapsed
		end

		t.it("a clean run posts a time, a grade and a personal best", function()
			boot()
			local player = world.officer("Racer", 1001, 0)
			expect(world.start(player, "timeattack", "beltway_sprint")).toBe(true)
			world.env.advance(0.1, 31)
			expect(ActivityService.getRun(player).phase).toBe("running")
			local seconds = drive(player, 0.85, true)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			expect(state.score).toBeBetween(seconds - 3, seconds + 1)
			expect(state.grade).toBeTruthy()
			expect(state.newBest).toBe(true)
			expect(LeaderboardService.getOwn(player, "timeattack.beltway_sprint")).toBeNear(state.score, 0.01)
			print(
				string.format(
					"[measure] time attack beltway_sprint at 85%% of the starter's top speed: %.1f s, grade %s, paid %d cr",
					state.score,
					state.grade,
					state.reward.totalCredits
				)
			)
			expect(world.env.errors()).toEqual({})
		end)

		t.it("rejects a teleport to a gate and a false start", function()
			boot()
			local player = world.officer("Cheater", 1002, 0)
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			world.env.advance(0.1, 31)
			local run = ActivityService.getRun(player)
			-- straight to gate 3: gates 1 and 2 were skipped, nothing counts
			local gate3 = run.checkpoints[3]
			world.place(player, CFrame.new(gate3 + Vector3.new(0, 2, 0)))
			world.env.advance(0.05, 4)
			world.env.fireRemote("ActivityCheckpoint", player, 3)
			expect(run.machine.nextGate).toBe(1)
			-- straight to gate 1 half a second after GO: impossible split
			world.place(player, CFrame.new(run.checkpoints[1] + Vector3.new(0, 2, 0)))
			world.env.advance(0.05, 4)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("rejected")
			expect(LeaderboardService.getOwn(player, "timeattack.tunnel_run")).toBeNil()
			-- a false start: rolling forward during the countdown
			world.env.advance(1, 5)
			expect(world.start(player, "timeattack", "tunnel_run")).toBe(true)
			local start = world.root(player).CFrame
			world.place(player, start * CFrame.new(0, 0, -120), start.LookVector * 40)
			world.env.advance(0.1, 31)
			state = world.lastState(player)
			expect(state.result).toBe("false_start")
			expect(DataService.getProfile(player).stats.activity_finished or 0).toBe(0)
			local _ = VehicleService
		end)
	end)
end
