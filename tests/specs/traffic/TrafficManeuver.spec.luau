-- Evasive moves in the traffic model on the real map: each does what its
-- name says, none drives through another car, a yielding suspect gets to the
-- shoulder even in dense traffic.

return function(t)
	local expect = t.expect
	local DT = 1 / 20
	local Stretch = t.load("specs/map/support/Stretch")
	local env, TrafficModel, TrafficCheck, TrafficConfig, graph, Units
	local lanes -- a stretch of the Bay Route, left to right

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		TrafficModel = env.require("ReplicatedStorage/Shared/Traffic/TrafficModel")
		TrafficCheck = env.require("ReplicatedStorage/Shared/Traffic/TrafficCheck")
		TrafficConfig = env.require("ReplicatedStorage/Shared/Config/TrafficConfig")
		graph = env.require("ReplicatedStorage/Shared/World/WorldData").get().graph
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		lanes = Stretch.find(graph, { lanes = 3, length = 4000, exit = false })
	end)

	-- A fleeing car in the middle lane of the Bay Route, at speed.
	local function suspect(options: any?): (any, number)
		local o = options or {}
		local model = TrafficModel.new(graph, { seed = o.seed or 5 })
		local slot = model.add({ laneId = o.lane or lanes[2], s = o.s or 300, personality = "aggressive" })
		model.setFleeing(slot, true)
		model.setOverride(slot, { maxSpeed = o.top or Units.fromMph(130), aggression = 1, accel = 20 })
		model.speed[slot] = o.speed or Units.fromMph(110)
		return model, slot
	end

	local time = 0
	local function step(model: any, seconds: number, each: (() -> ())?)
		for _ = 1, math.floor(seconds / DT + 0.5) do
			time += DT
			model.step(DT, time)
			if each then
				each()
			end
		end
	end

	t.it("needs a fleeing car", function()
		local model = TrafficModel.new(graph, { seed = 1 })
		local slot = model.add({ laneId = lanes[2], s = 300 })
		step(model, 0.1)
		expect(model.begin(slot, { kind = "run", seconds = 2, side = 0 })).toBe(false)
	end)

	t.it("run pulls away harder, brake stabs and recovers", function()
		local model, slot = suspect()
		step(model, 0.5)
		local before = model.speed[slot]
		expect(model.begin(slot, { kind = "brake", seconds = 0.9, side = 0, power = 36, floor = 0.65 })).toBe(true)
		local slowest = before
		step(model, 1, function()
			slowest = math.min(slowest, model.speed[slot])
		end)
		expect(before - slowest).toBeGreaterThan(20)
		expect(slowest).toBeGreaterThan(before * 0.6)
		expect(model.maneuver[slot]).toBe(false)

		local plainModel, plain = suspect({ speed = 120 })
		local runModel, running = suspect({ speed = 120 })
		step(plainModel, 0.1)
		step(runModel, 0.1)
		expect(runModel.begin(running, { kind = "run", seconds = 5, side = 0, power = 38 })).toBe(true)
		step(plainModel, 2)
		step(runModel, 2)
		expect(runModel.speed[running]).toBeGreaterThan(plainModel.speed[plain] + 8)
	end)

	t.it("cut changes one lane, juke jumps the wrong way first", function()
		for _, side in { -1, 1 } do
			local model, slot = suspect()
			step(model, 0.2)
			model.begin(slot, { kind = "cut", seconds = 1.6, side = side, changeTime = 0.9 })
			step(model, 1.6)
			expect(model.laneId[slot]).toBe(lanes[2 + side])

			local juker, j = suspect()
			step(juker, 0.2)
			juker.begin(j, { kind = "juke", seconds = 1.8, side = side, changeTime = 0.85 })
			local wrong = 0
			step(juker, 1.8, function()
				if juker.laneId[j] == lanes[2] then
					wrong = math.max(wrong, -side * juker.lateral[j])
				end
			end)
			expect(wrong).toBeGreaterThan(TrafficConfig.Maneuver.JukeOffset * 0.5)
			expect(juker.laneId[j]).toBe(lanes[2 + side])
		end
	end)

	t.it("does not cut into a car that is alongside", function()
		local model, slot = suspect()
		local other = model.add({ laneId = lanes[3], s = 302, personality = "calm" })
		model.speed[other] = model.speed[slot]
		model.setOverride(other, { maxSpeed = model.speed[slot] })
		step(model, 0.05)
		model.begin(slot, { kind = "cut", seconds = 0.8, side = 1, changeTime = 0.8 })
		step(model, 0.4, function()
			expect(TrafficCheck.overlaps(model)).toBe(0)
		end)
		expect(model.laneId[slot]).toBe(lanes[2])
		expect(model.begin(slot, { kind = "swipe", seconds = 1.1, side = 1 })).toBe(false)
	end)

	t.it("a swipe lunges sideways and comes back, a slip slides and slows", function()
		local model, slot = suspect()
		step(model, 0.2)
		expect(model.begin(slot, { kind = "swipe", seconds = 1.1, side = 1 })).toBe(true)
		local furthest = 0
		step(model, 1.1, function()
			furthest = math.max(furthest, model.lateral[slot])
		end)
		expect(furthest).toBeGreaterThan(TrafficConfig.Maneuver.SwipeOffset * 0.6)
		step(model, 1.5)
		expect(math.abs(model.lateral[slot])).toBeLessThan(1.5)

		local before = model.speed[slot]
		model.begin(slot, { kind = "slip", seconds = 2.2, side = 1, power = 24, floor = 0.55 })
		step(model, 1.5)
		expect(model.speed[slot]).toBeLessThan(before - 25)
	end)

	t.it("a lane change under way or a bend never makes it jump", function()
		local model, slot = suspect({ seed = 9 })
		local lx, lz = nil, nil
		local kinds = { "run", "cut", "juke", "brake", "swipe", "slip" }
		local index = 0
		step(model, 60, function()
			index += 1
			if index % 40 == 0 then
				local kind = kinds[index / 40 % #kinds + 1]
				model.begin(slot, {
					kind = kind,
					seconds = 1.5,
					side = if index % 80 == 0 then 1 else -1,
					power = 30,
					floor = 0.6,
					changeTime = 0.8,
				})
			end
			local x, z = model.posX[slot], model.posZ[slot]
			if lx then
				local dx, dz = x - lx, z - lz
				local sideways = math.abs(dx * -model.dirZ[slot] + dz * model.dirX[slot])
				expect(sideways).toBeLessThan(2)
			end
			lx, lz = x, z
		end)
	end)

	t.it("takes corners no faster than a car can", function()
		-- the suspect dives into the tightest ramp at full speed
		local tightest, ramp = 0, 0
		for id, lane in graph.plan.lanes do
			if lane.class == "Ramp" and graph:length(id) > 800 then
				local first, last = select(2, graph:sample(id, 0)), select(2, graph:sample(id, graph:length(id) / 2))
				local turned = math.acos(math.clamp(first:Dot(last), -1, 1))
				if turned > tightest then
					tightest, ramp = turned, id
				end
			end
		end
		expect(tightest).toBeGreaterThan(1)
		-- it arrives on the extra lane before the ramp
		local before = nil
		for id, lane in graph.plan.lanes do
			before = if table.find(lane.next, ramp) then id else before
		end
		local model, slot = suspect({ lane = before, s = 40, speed = Units.fromMph(125) })
		local limit = TrafficConfig.Flee.CornerGrip
		local exited = false
		local worst = 0
		local heading = nil
		step(model, 20, function()
			exited = exited or model.laneId[slot] == ramp
			-- sideways acceleration = speed x turn rate, over a second (the
			-- lane is a chain of short straights: a shorter window sees its corners)
			local now = math.atan2(model.dirX[slot], model.dirZ[slot])
			if heading and #heading >= 20 then
				local turned = math.abs((now - heading[1] + math.pi) % (2 * math.pi) - math.pi)
				if exited then
					worst = math.max(worst, model.speed[slot] * turned)
				end
				table.remove(heading, 1)
			end
			heading = heading or {}
			table.insert(heading :: any, now)
		end)
		expect(exited).toBe(true)
		expect(worst).toBeGreaterThan(5) -- it did go round a bend
		expect(worst).toBeLessOrEqual(limit * 1.3)
	end)

	t.it("traffic makes room for a suspect who gives up, also in a rolling block", function()
		-- a police car holds everybody to one speed; the suspect is in the
		-- innermost lane with cars alongside in every other lane
		local model, slot = suspect({ lane = lanes[1], speed = 80, top = 80 })
		for index, lane in lanes do
			for k = -4, 4 do
				if index ~= 1 or k ~= 0 then
					local other = model.add({ laneId = lane, s = 300 + k * 45 + (index - 1) * 9, personality = "calm" })
					if other then
						model.speed[other] = 80
						model.setOverride(other, { maxSpeed = 80 })
					end
				end
			end
		end
		step(model, 0.5)
		model.pullOver(slot)
		local stoppedAfter = nil
		local began = time
		step(model, 60, function()
			expect(TrafficCheck.overlaps(model)).toBe(0)
			if not stoppedAfter and model.pullState[slot] == 2 then
				stoppedAfter = time - began
			end
		end)
		expect(stoppedAfter).toBeTruthy()
		expect(stoppedAfter).toBeLessThan(40)
	end)
end
