-- Long-run simulation specs for the pure traffic model: zero overlaps over
-- 10 simulated minutes on the ring fixture and on the real city plan, signal
-- obedience, flow recovery, lane-change safety.

return function(t)
	local expect = t.expect
	local DT = 1 / 20

	local function load(env)
		return {
			TrafficModel = env.require("ReplicatedStorage/Shared/Traffic/TrafficModel"),
			TrafficCheck = env.require("ReplicatedStorage/Shared/Traffic/TrafficCheck"),
			FixturePlans = env.require("ReplicatedStorage/Shared/World/FixturePlans"),
			RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph"),
			WorldData = env.require("ReplicatedStorage/Shared/World/WorldData"),
		}
	end

	-- Places `count` cars spread over the given lanes with clear gaps.
	local function populate(model, graph, laneIds, count, spacing)
		local placed = 0
		local cursor = {}
		for round = 1, 200 do
			for _, laneId in laneIds do
				if placed >= count then
					return placed
				end
				local s = (cursor[laneId] or 20) + (round == 1 and 0 or 0)
				if s < graph:length(laneId) - 20 then
					local slot = model.add({ laneId = laneId, s = s })
					if slot then
						placed += 1
					end
					cursor[laneId] = s + spacing
				end
			end
		end
		return placed
	end

	-- Runs `seconds` of simulation, checking overlaps every `every` steps.
	local function run(model, TrafficCheck, seconds, startTime, every)
		local steps = math.floor(seconds / DT)
		local overlapSamples, worst = 0, nil
		local now = startTime or 0
		for step = 1, steps do
			now += DT
			model.step(DT, now)
			if step % (every or 1) == 0 then
				local count, details = TrafficCheck.overlaps(model)
				if count > 0 then
					overlapSamples += count
					worst = worst or { step = step, details = details }
				end
			end
		end
		return overlapSamples, worst, now
	end

	local function describeWorst(worst)
		if not worst then
			return "none"
		end
		local d = worst.details[1]
		return string.format(
			"step %d: slots %d/%d lanes %d/%d dist %.2f",
			worst.step,
			d.a,
			d.b,
			d.laneA,
			d.laneB,
			d.distance
		)
	end

	t.describe("TrafficModel long runs", function()
		t.it("ring fixture: 10 minutes, 44 cars, zero overlaps, traffic keeps flowing", function()
			local env = t.newEnv({ side = "server" })
			local m = load(env)
			local plan = m.FixturePlans.ring()
			local graph = m.RoadGraph.new(plan)
			local model = m.TrafficModel.new(graph, { seed = 11 })
			local placed = populate(model, graph, { 1, 2, 3, 4, 5, 6, 7, 8 }, 44, 60)
			expect(placed).toBe(44)
			local started = os.clock()
			local overlaps, worst = run(model, m.TrafficCheck, 600, 0, 1)
			local elapsed = os.clock() - started
			local totalSpeed, stopped = 0, 0
			for k = 1, model.count() do
				local i = model.slots[k]
				totalSpeed += model.speed[i]
				if model.speed[i] < 1 then
					stopped += 1
				end
			end
			print(
				string.format(
					"ring: 44 cars x 600 s in %.2f s, overlaps %d (%s), lane changes %d, mean speed %.1f, red violations %d",
					elapsed,
					overlaps,
					describeWorst(worst),
					model.stats.laneChanges,
					totalSpeed / model.count(),
					model.stats.redViolations
				)
			)
			expect(overlaps).toBe(0)
			expect(model.stats.redViolations).toBe(0)
			expect(model.stats.laneChanges).toBeGreaterThan(20)
			expect(model.count()).toBe(44)
		end)

		t.it("the real map: 10 minutes, 70 cars, zero overlaps, nobody stuck", function()
			local env = t.newEnv({ side = "server" })
			local m = load(env)
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			local graph = m.WorldData.get().graph
			local model = m.TrafficModel.new(graph, { seed = 5 })
			local rng = Rng.new(3)
			local info = model.info
			local placed = 0
			for _ = 1, 4000 do
				if placed >= 70 then
					break
				end
				local laneId = graph:randomLane(rng:NextNumber(), function(lane)
					return info.spawnable[lane.id]
				end)
				if laneId then
					local s = rng:Range(20, graph:length(laneId) - 20)
					if model.isFree(graph:sample(laneId, s), 50) then
						model.add({ laneId = laneId, s = s })
						placed += 1
					end
				end
			end
			expect(placed).toBe(70)
			local stoppedFor, worstStop, transitions, lastLane = {}, 0, 0, {}
			local overlaps, worst, inLot = 0, nil, 0
			local now = 1000
			local started = os.clock()
			for step = 1, 12000 do
				now += DT
				model.step(DT, now)
				for k = 1, model.count() do
					local i = model.slots[k]
					stoppedFor[i] = if model.speed[i] < 0.5 then (stoppedFor[i] or 0) + DT else 0
					worstStop = math.max(worstStop, stoppedFor[i])
					if model.laneId[i] ~= lastLane[i] then
						inLot += if graph:lane(model.laneId[i]).private then 1 else 0
						transitions += 1
						lastLane[i] = model.laneId[i]
					end
				end
				local count, details = m.TrafficCheck.overlaps(model)
				if count > 0 then
					overlaps += count
					worst = worst or { step = step, details = details }
				end
			end
			local totalSpeed = 0
			for k = 1, model.count() do
				totalSpeed += model.speed[model.slots[k]]
			end
			print(
				string.format(
					"map: 70 cars x 600 s in %.2f s, overlaps %d (%s), lane transitions %d, lane changes %d, stop signs served %d, longest stop %.1f s, mean speed %.1f studs/s, hard clamps %d, red violations %d",
					os.clock() - started,
					overlaps,
					describeWorst(worst),
					transitions,
					model.stats.laneChanges,
					model.stats.stopsServed,
					worstStop,
					totalSpeed / model.count(),
					model.stats.clampEvents,
					model.stats.redViolations
				)
			)
			expect(overlaps).toBe(0)
			expect(model.stats.redViolations).toBe(0)
			expect(worstStop).toBeLessThan(5) -- nothing on the expressway makes a car wait
			expect(inLot).toBe(0) -- the start lot is for players
			expect(transitions).toBeGreaterThan(800)
			expect(totalSpeed / model.count()).toBeGreaterThan(70)
		end)
	end)
end
