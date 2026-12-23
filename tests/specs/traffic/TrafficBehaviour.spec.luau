-- Behaviour specs for the pure traffic model: signals, personalities,
-- emergency yielding, pull-over, overrides, fleeing, crashes, flow recovery,
-- lane-change safety.

return function(t)
	local expect = t.expect
	local DT = 1 / 20
	local env, TrafficModel, TrafficCheck, FixturePlans, RoadGraph, WorldData, Units

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		TrafficModel = env.require("ReplicatedStorage/Shared/Traffic/TrafficModel")
		TrafficCheck = env.require("ReplicatedStorage/Shared/Traffic/TrafficCheck")
		FixturePlans = env.require("ReplicatedStorage/Shared/World/FixturePlans")
		RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
	end)

	-- Ring with one lane per side (no lane changes) and optionally no signal.
	local function singleLaneRing(keepSignal: boolean?)
		local plan = FixturePlans.ring({ width = 3000, height = 1200 })
		for _, lane in plan.lanes do
			lane.left = nil
			lane.right = nil
			if not keepSignal then
				lane.control = nil
				lane.signalId = nil
				lane.signalGroup = nil
			end
		end
		return RoadGraph.new(plan)
	end

	local function run(model, seconds: number, now: number?, each: ((number) -> ())?): number
		local time = now or 0
		for step = 1, math.floor(seconds / DT) do
			time += DT
			model.step(DT, time)
			if each then
				each(step)
			end
		end
		return time
	end

	-- Lanes of a stretch of the Bay Route, left (1) to right (3).
	local function highway()
		local graph = WorldData.get().graph
		return graph, t.load("specs/map/support/Stretch").find(graph, { lanes = 3, length = 4000, exit = false })
	end

	t.describe("signals", function()
		t.it("queues at red, never crosses a red line, and discharges on green", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local model = TrafficModel.new(graph, { seed = 3 })
			for k = 0, 9 do
				model.add({ laneId = 1 + (k % 2), s = 40 + math.floor(k / 2) * 70 })
			end
			local stoppedAtRed, crossedOnRed, crossings = 0, 0, 0
			local front = {}
			run(model, 120, 0, function()
				local state = graph:laneSignal(1, model.now)
				for k = 1, model.count() do
					local i = model.slots[k]
					local lane = model.laneId[i]
					if lane == 1 or lane == 2 then
						local length = graph:length(lane)
						if state == "red" and model.speed[i] < 0.5 and length - model.s[i] < 30 then
							stoppedAtRed += 1
						end
						-- the front bumper crosses the stop line
						local over = model.s[i] + model.length[i] / 2 > length
						if over and front[i] ~= lane then
							front[i] = lane
							crossings += 1
							if state == "red" then
								crossedOnRed += 1
							end
						end
					else
						front[i] = nil
					end
				end
			end)
			print(
				string.format(
					"signal: %d crossings, %d stopped-at-red samples, %d red crossings",
					crossings,
					stoppedAtRed,
					crossedOnRed
				)
			)
			expect(stoppedAtRed).toBeGreaterThan(0)
			expect(crossings).toBeGreaterThan(20)
			expect(crossedOnRed).toBe(0)
			expect(model.stats.redViolations).toBe(0)
		end)

		t.it("lets a car with runSignals (or a fleeing car) through a red light", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local model = TrafficModel.new(graph, { seed = 4 })
			-- the signal is red for group 1 from t = 14 to 28 (two groups, 14 s slots)
			local slot = model.add({ laneId = 1, s = graph:length(1) - 300, personality = "normal" })
			model.setOverride(slot, { runSignals = true })
			local crossedOnRed = false
			run(model, 10, 14, function()
				if model.laneId[slot] ~= 1 and graph:laneSignal(1, model.now) == "red" then
					crossedOnRed = true
				end
			end)
			expect(crossedOnRed).toBe(true)
		end)
	end)

	t.describe("personalities", function()
		t.it("have measurably different free speeds and following gaps", function()
			local graph = singleLaneRing(false)
			local limit = graph:lane(1).speedLimit
			local results = {}
			for index, p in TrafficModel.new(graph).P do
				-- free speed: alone on the ring
				local model = TrafficModel.new(graph, { seed = 10 + index })
				local slot = model.add({ laneId = 1, s = 20, personality = p.name })
				local sum, n = 0, 0
				run(model, 60, 0, function(step)
					if step > 400 and not graph:lane(model.laneId[slot]).connector then
						sum += model.speed[slot]
						n += 1
					end
				end)
				local free = sum / n
				-- following: behind a slow leader
				local follow = TrafficModel.new(graph, { seed = 20 + index })
				local leader = follow.add({ laneId = 1, s = 400, personality = "normal" })
				follow.setOverride(leader, { maxSpeed = 40 })
				local car = follow.add({ laneId = 1, s = 150, personality = p.name })
				local gapSum, gapN = 0, 0
				run(follow, 60, 0, function(step)
					if step > 800 and follow.laneId[car] == follow.laneId[leader] then
						gapSum += follow.s[leader] - follow.s[car] - follow.length[car]
						gapN += 1
					end
				end)
				results[p.name] = { free = free, gap = gapSum / math.max(gapN, 1) }
				print(
					string.format(
						"%-10s free %5.1f studs/s (%+5.1f mph vs limit)  gap at 40 studs/s %5.1f studs",
						p.name,
						free,
						Units.toMph(free - limit),
						gapSum / math.max(gapN, 1)
					)
				)
			end
			local over = Units.toMph(results.speeder.free - limit)
			expect(over).toBeBetween(9, 26)
			expect(results.cautious.free).toBeLessThan(results.normal.free)
			expect(results.normal.free).toBeLessThan(results.impatient.free)
			expect(results.normal.free).toBeLessThan(results.aggressive.free)
			expect(results.aggressive.gap).toBeLessThan(results.normal.gap)
			expect(results.impatient.gap).toBeLessThan(results.normal.gap)
			expect(results.normal.gap).toBeLessThan(results.cautious.gap)
			expect(results.aggressive.gap).toBeGreaterThan(0)
		end)

		t.it("distracted drivers wander laterally inside their lane", function()
			local graph = singleLaneRing(false)
			local model = TrafficModel.new(graph, { seed = 2 })
			local slot = model.add({ laneId = 1, s = 20, personality = "distracted" })
			local maxLateral = 0
			run(model, 30, 0, function()
				maxLateral = math.max(maxLateral, math.abs(model.lateral[slot]))
			end)
			expect(maxLateral).toBeGreaterThan(0.4)
			expect(maxLateral).toBeLessThan(2)
		end)
	end)

	t.describe("emergency vehicles", function()
		t.it("highway: cars ahead of a Code 3 unit move right and slow, then resume", function()
			local graph, section = highway()
			local model = TrafficModel.new(graph, { seed = 6 })
			local slots = {}
			for index, laneId in { section[1], section[2], section[1] } do
				slots[index] =
					model.add({ laneId = laneId, s = 300 + index * 120, personality = "normal", speed = 100 })
			end
			run(model, 2, 0)
			local before = {}
			for index, slot in slots do
				before[index] = model.laneId[slot]
			end
			-- a unit 250 studs behind the first car, closing at 160 studs/s, lights + siren
			local unitLane, unitS = section[1], model.s[slots[1]] - 250
			local minSpeed = math.huge
			local now = 2
			for _ = 1, 160 do
				model.clearObstacles()
				local lane, s = graph:advance(unitLane, unitS, 160 * DT)
				unitLane, unitS = lane, s
				model.addObstacle(unitLane, unitS, 0, 160, 3)
				now += DT
				model.step(DT, now)
				minSpeed = math.min(minSpeed, model.speed[slots[1]])
			end
			local movedRight = 0
			for index, slot in slots do
				local lane = graph:lane(model.laneId[slot])
				if lane.left ~= nil and model.laneId[slot] ~= before[index] then
					movedRight += 1
				end
			end
			expect(movedRight).toBeGreaterOrEqual(2)
			expect(minSpeed).toBeLessThan(90)
			-- the unit is long gone: traffic resumes
			model.clearObstacles()
			run(model, 20, now)
			for _, slot in slots do
				expect(model.emergencyMode[slot]).toBe(0)
				-- back at its own desired speed (one may have taken an exit)
				expect(model.speed[slot]).toBeGreaterThan(model.desiredSpeed(slot) * 0.8)
			end
			expect((TrafficCheck.overlaps(model))).toBe(0)
		end)

		t.it("street: a car pulls to the kerb and stops for Code 3, ignores Code 0", function()
			-- the ring's outer lane as a city street (the map has none)
			local plan = FixturePlans.ring({ width = 3000, height = 1200 })
			for _, lane in plan.lanes do
				lane.class = "Street"
				lane.control = nil
				lane.signalId = nil
				lane.signalGroup = nil
			end
			local graph = RoadGraph.new(plan)
			local streetLane = nil
			for id, lane in graph.plan.lanes do
				if not lane.connector and lane.right == nil and graph:length(id) > 600 then
					streetLane = id
					break
				end
			end
			expect(streetLane).toBeTruthy()
			local model = TrafficModel.new(graph, { seed = 7 })
			local slot = model.add({ laneId = streetLane, s = 200, personality = "normal" })
			local now = run(model, 1, 0)
			-- lights off: nothing happens
			for _ = 1, 40 do
				model.clearObstacles()
				model.addObstacle(model.laneId[slot], math.max(0, model.s[slot] - 80), 0, model.speed[slot] + 5, 0)
				now += DT
				model.step(DT, now)
			end
			expect(model.emergencyMode[slot]).toBe(0)
			expect(model.speed[slot]).toBeGreaterThan(30)
			-- Code 3 behind: kerb and stop
			for _ = 1, 200 do
				model.clearObstacles()
				model.addObstacle(model.laneId[slot], math.max(0, model.s[slot] - 80), 0, 10, 3)
				now += DT
				model.step(DT, now)
			end
			expect(model.emergencyMode[slot]).toBe(2)
			expect(model.speed[slot]).toBeLessThan(0.5)
			expect(model.lateral[slot]).toBeNear(4.5, 0.3)
			-- unit gone: it pulls away again
			model.clearObstacles()
			run(model, 8, now)
			expect(model.emergencyMode[slot]).toBe(0)
			expect(model.speed[slot]).toBeGreaterThan(15)
		end)
	end)

	t.describe("pull-over, overrides, crashes", function()
		t.it("pulls over to the highway shoulder with indicator then hazards, and rejoins on release", function()
			local graph, section = highway()
			local model = TrafficModel.new(graph, { seed = 8 })
			local slot = model.add({ laneId = section[2], s = 200, personality = "normal", speed = 100 })
			model.pullOver(slot)
			local indicated = false
			local now = run(model, 30, 0, function()
				if bit32.band(model.flags[slot], 4) ~= 0 then
					indicated = true
				end
			end)
			expect(indicated).toBe(true)
			expect(model.pullState[slot]).toBe(2)
			expect(graph:lane(model.laneId[slot]).right).toBeNil()
			expect(model.lateral[slot]).toBeNear(11, 0.6)
			expect(model.speed[slot]).toBeLessThan(0.3)
			expect(bit32.band(model.flags[slot], 8 + 32)).toBe(8 + 32)
			expect(bit32.band(model.flags[slot], 4)).toBe(0)
			model.release(slot)
			local signalledLeft = false
			run(model, 15, now, function()
				if bit32.band(model.flags[slot], 2) ~= 0 then
					signalledLeft = true
				end
			end)
			expect(signalledLeft).toBe(true)
			expect(math.abs(model.lateral[slot])).toBeLessThan(0.5)
			expect(model.speed[slot]).toBeGreaterThan(60)
		end)

		t.it("followers squeeze past a car stopped at the kerb on a single-lane street", function()
			local graph = singleLaneRing(false)
			local model = TrafficModel.new(graph, { seed = 9 })
			local stopped = model.add({ laneId = 3, s = 300, personality = "normal" })
			local follower = model.add({ laneId = 3, s = 120, personality = "normal" })
			model.pullOver(stopped)
			local now = run(model, 20, 0)
			expect(model.pullState[stopped]).toBe(2)
			run(model, 20, now)
			-- the follower got past (it is now ahead or on a later lane)
			local passed = model.laneId[follower] ~= 3 or model.s[follower] > model.s[stopped]
			expect(passed).toBe(true)
			expect((TrafficCheck.overlaps(model))).toBe(0)
		end)

		t.it("applies speedFactor, maxSpeed and weave overrides and the speed scale", function()
			local graph = singleLaneRing(false)
			local model = TrafficModel.new(graph, { seed = 12 })
			local limit = graph:lane(1).speedLimit
			local a = model.add({ laneId = 1, s = 50, personality = "normal" })
			model.setOverride(a, { speedFactor = 1.5 })
			run(model, 1)
			expect(model.desiredSpeed(a)).toBeNear(limit * 1.5 + model.P[1].speedOffset, 0.5)
			model.setOverride(a, { speedFactor = 1.5, maxSpeed = 60 })
			run(model, 1)
			expect(model.desiredSpeed(a)).toBeNear(60, 0.01)
			model.setSpeedScale(a, 0.5)
			run(model, 1)
			expect(model.desiredSpeed(a)).toBeNear(30, 0.01)
			model.setSpeedScale(a, 1)
			model.setOverride(a, { weave = 1 })
			local maxLateral = 0
			run(model, 20, 3, function()
				maxLateral = math.max(maxLateral, math.abs(model.lateral[a]))
			end)
			expect(maxLateral).toBeGreaterThan(1)
			model.setOverride(a, nil)
			expect(model.override[a]).toBe(false)
		end)

		t.it("a crashed car stops with hazards and traffic flows around it, then recovers", function()
			local plan = FixturePlans.ring({ width = 3000, height = 1200 })
			for _, lane in plan.lanes do
				lane.control = nil
				lane.signalId = nil
				lane.signalGroup = nil
			end
			local graph = RoadGraph.new(plan)
			local model = TrafficModel.new(graph, { seed = 13 })
			for k = 0, 29 do
				model.add({ laneId = 1 + (k % 8), s = 30 + math.floor(k / 8) * 160 })
			end
			local function meanSpeed(): number
				local total = 0
				for k = 1, model.count() do
					total += model.speed[model.slots[k]]
				end
				return total / model.count()
			end
			local now = run(model, 60)
			local baseline = meanSpeed()
			-- crash a car in the left (outer) lane of a straight
			local victim = nil
			for k = 1, model.count() do
				local i = model.slots[k]
				if model.laneId[i] == 3 and model.s[i] > 200 and model.s[i] < 600 then
					victim = i
				end
			end
			victim = victim or model.slots[1]
			model.crash(victim)
			local overlaps = 0
			now = run(model, 40, now, function()
				overlaps += TrafficCheck.overlaps(model)
			end)
			expect(model.speed[victim]).toBeLessThan(0.3)
			expect(bit32.band(model.flags[victim], 8 + 16)).toBe(8 + 16)
			local during = meanSpeed()
			model.remove(victim)
			run(model, 60, now, function()
				overlaps += TrafficCheck.overlaps(model)
			end)
			local after = meanSpeed()
			print(
				string.format("flow: baseline %.1f, with crash %.1f, recovered %.1f studs/s", baseline, during, after)
			)
			expect(overlaps).toBe(0)
			expect(after).toBeGreaterThan(baseline * 0.85)
		end)
	end)

	t.describe("fleeing and lane-change safety", function()
		t.it("a fleeing car threads through highway traffic without overlaps, and nearby cars brake", function()
			local graph, section = highway()
			local model = TrafficModel.new(graph, { seed = 14 })
			for k = 0, 23 do
				-- staggered: one car every 230 studs per lane, lanes offset (no artificial wall)
				model.add({ laneId = section[1 + (k % 3)], s = 300 + k * 57 })
			end
			local suspect = model.add({ laneId = section[2], s = 60, personality = "aggressive", speed = 120 })
			model.setOverride(suspect, { maxSpeed = 260, aggression = 1, routeBias = "highway" })
			model.setFleeing(suspect, true)
			-- progress along the road: start offset + distance travelled
			local progress = {}
			for k = 1, model.count() do
				local i = model.slots[k]
				progress[i] = model.s[i]
			end
			local overlaps, sumSuspect, sumOthers, n, braked = 0, 0, 0, 0, 0
			run(model, 30, 0, function()
				overlaps += TrafficCheck.overlaps(model)
				sumSuspect += model.speed[suspect]
				for k = 1, model.count() do
					local i = model.slots[k]
					progress[i] += model.speed[i] * DT
					if i ~= suspect then
						sumOthers += model.speed[i] / (model.count() - 1)
						if model.fleeNear[i] > 0 then
							braked += 1
						end
					end
				end
				n += 1
			end)
			local overtaken = 0
			for i, value in progress do
				if i ~= suspect and value < progress[suspect] then
					overtaken += 1
				end
			end
			print(
				string.format(
					"flee: suspect %.1f studs/s vs traffic %.1f, overtook %d of %d cars, lane changes %d, brake samples %d",
					sumSuspect / n,
					sumOthers / n,
					overtaken,
					model.count() - 1,
					model.stats.laneChanges,
					braked
				)
			)
			expect(overlaps).toBe(0)
			expect(overtaken).toBeGreaterOrEqual(12) -- threaded through at least half the pack
			expect(sumSuspect / n).toBeGreaterThan(sumOthers / n)
			expect(braked).toBeGreaterThan(0)
			expect(bit32.band(model.flags[suspect], 64)).toBe(64)
		end)

		t.it("two cars merging into one lane from both sides keep apart", function()
			local graph, section = highway()
			local model = TrafficModel.new(graph, { seed = 1 })
			local LaneChange = env.require("ReplicatedStorage/Shared/Traffic/TrafficLaneChange")
			-- the faster car behind has just started to move right into lane 2 ...
			local behind = model.add({ laneId = section[1], s = 200, personality = "normal", speed = 150 })
			local ahead = model.add({ laneId = section[3], s = 270, personality = "normal", speed = 115 })
			model.step(DT, DT)
			LaneChange.execute(model, behind, section[2], 1, model.s[behind])
			run(model, 0.4, DT)
			-- ... and the car ahead moves left into the same lane
			LaneChange.execute(model, ahead, section[2], -1, model.s[ahead])
			local overlaps, closest = 0, math.huge
			run(model, 5, 0.5, function()
				overlaps += TrafficCheck.overlaps(model)
				if model.laneId[behind] == model.laneId[ahead] then
					closest = math.min(closest, model.s[ahead] - model.s[behind])
				end
			end)
			print(string.format("merging from both sides: closest %.1f studs centre to centre", closest))
			expect(overlaps).toBe(0)
			expect(closest).toBeGreaterThan(20)
			expect(model.stats.clampEvents).toBe(0)
		end)

		t.it("a lane change never moves a car sideways in one step, also where an exit splits off", function()
			local graph = WorldData.get().graph
			local LaneChange = env.require("ReplicatedStorage/Shared/Traffic/TrafficLaneChange")
			local info = TrafficModel.new(graph, { seed = 1 }).info
			local tested = 0
			for id, lane in graph.plan.lanes do
				if lane.class == "Highway" and lane.right and info.exitLane[lane.right] and tested < 6 then
					tested += 1
					for _, s in { 20, 60, 150, 300 } do
						local model = TrafficModel.new(graph, { seed = 1 })
						local slot = model.add({ laneId = id, s = s, personality = "normal", speed = 110 })
						model.step(DT, DT)
						local before = graph:sampleCFrame(id, model.s[slot], model.lateral[slot]).Position
						LaneChange.execute(
							model,
							slot,
							lane.right,
							1,
							graph:mapToNeighbour(id, model.s[slot], lane.right)
						)
						local after =
							graph:sampleCFrame(model.laneId[slot], model.s[slot], model.lateral[slot]).Position
						local _, along = graph:sample(model.laneId[slot], model.s[slot])
						local move = after - before
						expect(math.abs(move.X * along.Z - move.Z * along.X)).toBeLessThan(0.1)
					end
				end
			end
			expect(tested).toBeGreaterThan(3)
		end)

		t.it("every lane change keeps both new gaps above the jam distance", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local model = TrafficModel.new(graph, { seed = 15 })
			for k = 0, 39 do
				model.add({ laneId = 1 + (k % 8), s = 20 + math.floor(k / 8) * 55 })
			end
			run(model, 300)
			print(
				string.format(
					"lane changes %d, smallest new leader gap %.1f, follower gap %.1f studs",
					model.stats.laneChanges,
					model.stats.minChangeGapLeader,
					model.stats.minChangeGapFollower
				)
			)
			expect(model.stats.laneChanges).toBeGreaterThan(10)
			expect(model.stats.minChangeGapLeader).toBeGreaterOrEqual(3.5)
			expect(model.stats.minChangeGapFollower).toBeGreaterOrEqual(3.5)
		end)
	end)
end
