-- PursuitLogic scenarios driven with synthetic officer observations:
-- winning, not winning, visual contact, levels, co-op and determinism.

return function(t)
	local expect = t.expect
	local PursuitSim = t.load("specs/pursuit/PursuitSim")
	local env, PursuitLogic, PursuitConfig, Rng, Units, Vector3

	-- flee top speed by difficulty, mph (Config/Incidents uses the same table)
	local TOP_MPH = { 120, 142, 165, 188, 210 }

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		PursuitLogic = env.require("ReplicatedStorage/Shared/Pursuit/PursuitLogic")
		PursuitConfig = env.require("ReplicatedStorage/Shared/Config/PursuitConfig")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		Vector3 = env.roblox.Vector3
	end)

	local function newSim(options: any): any
		local opts = options or {}
		opts.difficulty = opts.difficulty or 1
		opts.topSpeed = opts.topSpeed or Units.fromMph(TOP_MPH[opts.difficulty])
		return PursuitSim.new(PursuitLogic, Rng, Vector3, opts)
	end

	t.describe("lifecycle", function()
		t.it("starts Reported and moves to Responding when a unit accepts", function()
			local state = PursuitLogic.new({ difficulty = 2, topSpeed = 200, rng = Rng.new(1) })
			expect(state.phase).toBe("Reported")
			expect(state.mode).toBe("call")
			expect(PursuitLogic.attachedCount(state)).toBe(0)
			local events = PursuitLogic.respond(state, 11)
			expect(state.phase).toBe("Responding")
			expect(events).toEqual({ { kind = "phase", phase = "Responding" } })
			expect(PursuitLogic.attachedCount(state)).toBe(1)
			-- a second unit attaching does not repeat the transition
			expect(PursuitLogic.respond(state, 12)).toEqual({})
			expect(PursuitLogic.attachedCount(state)).toBe(2)
		end)

		t.it("clamps the difficulty and keeps a detached officer's record", function()
			local state = PursuitLogic.new({ difficulty = 9, topSpeed = 200, rng = Rng.new(1) })
			expect(state.difficulty).toBe(5)
			local officer = PursuitLogic.attach(state, 7)
			officer.contribution = 12
			PursuitLogic.detach(state, 7)
			expect(PursuitLogic.attachedCount(state)).toBe(0)
			expect(PursuitLogic.attach(state, 7).contribution).toBe(12)
		end)

		t.it("flees or complies according to the compliance roll", function()
			local fled = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(1) })
			local result, events = PursuitLogic.initiate(fled, 1, { odds = 0 })
			expect(result).toBe("flee")
			expect(fled.phase).toBe("Pursuit")
			expect(fled.mode).toBe("pursuit")
			expect(events[1]).toEqual({ kind = "pursuit_started", level = 1 })

			local complied = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(1) })
			local second = PursuitLogic.initiate(complied, 1, { odds = 1 })
			expect(second).toBe("comply")
			expect(complied.phase).toBe("Stopping")
			expect(complied.mode).toBe("stop")
			-- a stop cannot be initiated twice
			expect((PursuitLogic.initiate(complied, 1, { odds = 0 }))).toBeNil()
		end)

		t.it("does nothing once the incident is over", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			PursuitLogic.cancel(sim.state)
			expect(sim.state.phase).toBe("Failed")
			expect(sim.state.outcome).toBe("cancelled")
			expect(sim:step(0.1)).toEqual({})
			expect((PursuitLogic.pulse(sim.state, 1))).toBe(false)
			expect(PursuitLogic.respond(sim.state, 2)).toEqual({})
		end)
	end)

	t.describe("winning", function()
		t.it("a clean close tail wins inside the tuned window at every difficulty", function()
			local windows = { { 45, 62 }, { 51, 69 }, { 55, 74 }, { 60, 82 }, { 68, 94 } }
			local previous = 0
			for difficulty = 1, 5 do
				local sim = newSim({ difficulty = difficulty })
				sim:officer(1, PursuitSim.tail(40))
				sim:start()
				sim:run(400)
				expect(sim.state.outcome).toBe("arrested")
				expect(sim.state.phase).toBe("Resolved")
				expect(sim.time).toBeBetween(windows[difficulty][1], windows[difficulty][2])
				expect(sim.time).toBeGreaterThan(previous)
				previous = sim.time
				print(
					string.format(
						"[measure] solo clean tail (40 studs) D%d: arrested after %.1f s, peak level %d",
						difficulty,
						sim.time,
						sim.state.peakLevel
					)
				)
			end
		end)

		t.it("a looser tail still wins, later", function()
			for difficulty = 1, 5 do
				local close = newSim({ difficulty = difficulty })
				close:officer(1, PursuitSim.tail(40))
				close:start()
				close:run(600)

				-- 70 studs back and a lane across: inside the zone, not ideal
				local loose = newSim({ difficulty = difficulty })
				loose:officer(1, PursuitSim.tail(70, 24))
				loose:start()
				loose:run(600)
				expect(loose.state.outcome).toBe("arrested")
				expect(loose.time).toBeGreaterThan(close.time)
				print(
					string.format(
						"[measure] solo loose tail (70 back, 24 across) D%d: arrested after %.1f s, peak level %d",
						difficulty,
						loose.time,
						loose.state.peakLevel
					)
				)
			end
		end)

		t.it("hanging back never wins", function()
			for _, along in { 131, 250, 500 } do
				local sim = newSim({ difficulty = 1 })
				sim:officer(1, PursuitSim.tail(along))
				sim:start()
				local floor = PursuitConfig.Assets.resolveFloor * PursuitConfig.Resolve.max
				local lowest = math.huge
				for _ = 1, 9000 do -- 15 minutes
					sim:step(0.1)
					lowest = math.min(lowest, sim.state.resolve)
					expect(sim.state.arrestProgress).toBe(0)
				end
				expect(PursuitLogic.isActive(sim.state)).toBe(true)
				expect(sim.state.outcome).toBeNil()
				expect(sim:count("stopping")).toBe(0)
				expect(sim:count("first_contact")).toBe(0)
				-- dispatch assets wear the suspect down but cannot finish the job
				expect(lowest).toBeGreaterOrEqual(floor - 1e-9)
			end
		end)

		t.it("contact never helps", function()
			local clean = newSim({ difficulty = 2 })
			clean:officer(1, PursuitSim.tail(40))
			clean:start()

			local rough = newSim({ difficulty = 2 })
			rough:officer(1, PursuitSim.tail(40))
			rough:start()

			local cleanDone, roughDone = nil, nil
			for step = 1, 6000 do
				if PursuitLogic.isActive(clean.state) then
					clean:step(0.1)
					if not PursuitLogic.isActive(clean.state) then
						cleanDone = clean.time
					end
				end
				if PursuitLogic.isActive(rough.state) then
					if step % 50 == 20 then
						rough:record(PursuitLogic.contact(rough.state, 1, "suspect"))
					end
					rough:step(0.1)
					if not PursuitLogic.isActive(rough.state) then
						roughDone = rough.time
					end
				end
				if PursuitLogic.isFleeing(clean.state) and PursuitLogic.isFleeing(rough.state) then
					-- ramming never takes Resolve off or fills the arrest bar
					expect(rough.state.resolve).toBeGreaterOrEqual(clean.state.resolve - 1e-9)
					expect(rough.state.arrestProgress).toBeLessOrEqual(clean.state.arrestProgress + 1e-9)
				end
			end
			expect(cleanDone).toBeTruthy()
			expect(roughDone).toBeTruthy()
			expect(roughDone).toBeGreaterThan(cleanDone)
			expect(rough.state.officers[1].cleanScore).toBe(0)
			expect(rough.state.officers[1].contacts).toBeGreaterThan(3)
			print(
				string.format(
					"[measure] D2 clean tail %.1f s vs the same tail with a suspect contact every 5 s %.1f s",
					cleanDone,
					roughDone
				)
			)
		end)

		t.it("a contact takes the officer's pressure away for a moment and nothing from the suspect", function()
			local sim = newSim({ difficulty = 1 })
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			sim:run(5)
			local before = sim.state.resolve
			PursuitLogic.contact(sim.state, 1, "traffic")
			expect(sim.state.resolve).toBe(before)
			sim:run(PursuitConfig.Pressure.contactLockout - 0.2)
			expect(sim.state.resolve).toBe(before)
			expect(sim.state.unitsInContact).toBe(0)
			sim:run(1)
			expect(sim.state.resolve).toBeLessThan(before)
		end)
	end)

	t.describe("visual contact", function()
		t.it("losing visual leads to grace, search and escape", function()
			local sim = newSim({ difficulty = 1 })
			sim:officer(1, function(self: any): any
				if self.time <= 5 then
					return PursuitSim.tail(40)(self)
				end
				return PursuitSim.hidden(600)(self)
			end)
			sim:start()
			local visual = PursuitConfig.Visual
			local resolveAtLoss = nil
			while sim.time < 20 do
				sim:step(0.1)
				if sim.state.visual == "search" and not resolveAtLoss then
					resolveAtLoss = sim.state.resolve
				end
			end
			expect(sim:times("visual_grace")[1]).toBeBetween(5, 5.3)
			local lostAt = sim:times("visual_lost")[1]
			expect(lostAt).toBeBetween(5 + visual.graceSeconds, 5.4 + visual.graceSeconds)
			expect(sim.state.visual).toBe("search")
			expect(sim.state.lastKnown).toBeTruthy()
			-- a little comes back during the grace period: nobody presses the suspect
			local drained = PursuitConfig.Resolve.max - PursuitConfig.Resolve.drainByDifficulty[1] * 5
			local alone = visual.graceSeconds + 0.4 - PursuitConfig.Resolve.apartAfter
			expect(resolveAtLoss).toBeBetween(
				drained - 0.3,
				drained + 0.3 + math.max(0, alone) * PursuitConfig.Resolve.apartPerSecond
			)

			local hud = PursuitLogic.hud(sim.state, 1, 1)
			expect(hud.visual).toBe("search")
			expect(hud.escapeTimer).toBeNear(lostAt + visual.searchSeconds - sim.time, 0.21)
			expect(hud.searchRadius).toBeGreaterThan(visual.ringBase)
			expect(hud.lastKnown).toBeTruthy()
			-- Resolve regenerates while nobody can see the suspect
			expect(sim.state.resolve).toBeGreaterThan(resolveAtLoss + 5)

			sim:run(100)
			expect(sim.state.outcome).toBe("escaped")
			expect(sim.state.phase).toBe("Failed")
			expect(sim:times("escaped")[1]).toBeBetween(
				lostAt + visual.searchSeconds - 0.2,
				lostAt + visual.searchSeconds + 0.3
			)
		end)

		t.it("an officer who stops driving loses visual too", function()
			local sim = newSim({ difficulty = 1 })
			sim:officer(1, function(self: any): any
				return if self.time <= 5 then PursuitSim.tail(40)(self) else nil
			end)
			sim:start()
			sim:run(100)
			expect(sim.state.outcome).toBe("escaped")
		end)

		t.it("regaining visual resumes the pursuit", function()
			local sim = newSim({ difficulty = 1 })
			sim:officer(1, function(self: any): any
				if self.time <= 5 or self.time > 30 then
					return PursuitSim.tail(40)(self)
				end
				return PursuitSim.hidden(600)(self)
			end)
			sim:start()
			sim:run(29)
			expect(sim.state.visual).toBe("search")
			local regenerated = sim.state.resolve
			sim:run(2)
			expect(sim.state.visual).toBe("solid")
			expect(sim.state.phase).toBe("Pursuit")
			local regained = sim:times("visual_regained", "value", 1)
			expect(#regained).toBe(1)
			expect(regained[1]).toBeBetween(30, 30.3)
			sim:run(300)
			expect(sim.state.outcome).toBe("arrested")
			expect(regenerated).toBeGreaterThan(80) -- most of the early work was undone
			expect(sim.state.visualLosses).toBe(1)
		end)

		t.it("a short loss inside the grace period is not announced", function()
			local sim = newSim({ difficulty = 1 })
			sim:officer(1, function(self: any): any
				if self.time > 5 and self.time <= 7 then
					return PursuitSim.hidden(100)(self)
				end
				return PursuitSim.tail(40)(self)
			end)
			sim:start()
			sim:run(12)
			expect(sim:count("visual_grace")).toBe(1)
			expect(sim:count("visual_lost")).toBe(0)
			expect(sim:count("visual_regained", "value", 0)).toBe(1)
			expect(sim:count("visual_regained", "value", 1)).toBe(0)
		end)

		t.it("the air unit holds visual, halves the search and re-acquires once", function()
			local sim = newSim({ difficulty = 3 })
			sim:officer(1, function(self: any): any
				return if self.time <= 12 then PursuitSim.tail(40)(self) else nil
			end)
			sim:start(3)
			sim:run(200)
			local air = PursuitConfig.Assets.air
			local visual = PursuitConfig.Visual
			expect(sim:times("asset", "asset", "air")[1]).toBeBetween(air.arrival - 0.1, air.arrival + 0.3)
			local holdAt = sim:times("asset", "asset", "air_hold")[1]
			expect(holdAt).toBeBetween(12, 12.3)
			local graceAt = sim:times("visual_grace")[1]
			expect(graceAt).toBeNear(holdAt + air.holdSeconds, 0.3)
			local lostAt = sim:times("visual_lost")[1]
			expect(lostAt).toBeNear(graceAt + visual.graceSeconds, 0.3)
			local reacquiredAt = sim:times("asset", "asset", "air_reacquire")[1]
			expect(reacquiredAt).toBeNear(lostAt + visual.searchSeconds * air.searchFactor, 0.3)
			-- second loss: the air unit has used its re-acquire, the full search runs out
			local secondLost = sim:times("visual_lost")[2]
			expect(secondLost).toBeNear(reacquiredAt + air.holdSeconds + visual.graceSeconds, 0.5)
			expect(sim:times("escaped")[1]).toBeNear(secondLost + visual.searchSeconds, 0.5)
			expect(sim:count("asset", "asset", "air_reacquire")).toBe(1)
			expect(sim.state.outcome).toBe("escaped")
		end)

		t.it("the air unit cannot hold or find a suspect under cover", function()
			local sim = newSim({ difficulty = 3 })
			sim:officer(1, function(self: any): any
				if self.time <= 12 then
					return PursuitSim.tail(40)(self)
				end
				self.covered = true
				return nil
			end)
			sim:start(3)
			sim:run(200)
			local visual = PursuitConfig.Visual
			expect(sim:count("asset", "asset", "air_hold")).toBe(0)
			expect(sim:count("asset", "asset", "air_reacquire")).toBe(0)
			expect(sim:times("escaped")[1]).toBeNear(12 + visual.graceSeconds + visual.searchSeconds, 0.6)
		end)
	end)

	t.describe("levels and assets", function()
		t.it("levels fire on schedule, never closer than 60 s, with their assets", function()
			local sim = newSim({ difficulty = 4 })
			sim:officer(1, PursuitSim.tail(250)) -- visual, no pressure
			sim:start()
			sim:run(300)
			local levels = sim:times("level")
			expect(#levels).toBe(4)
			local schedule = PursuitConfig.Levels.times
			for index, time in levels do
				expect(time).toBeBetween(schedule[index + 1] - 0.1, schedule[index + 1] + 0.3)
				if index > 1 then
					expect(time - levels[index - 1]).toBeGreaterOrEqual(PursuitConfig.Levels.minGap - 1e-6)
				end
			end
			expect(sim.state.level).toBe(5)
			expect(sim.state.phase).toBe("Escalated")
			expect(sim:times("phase", "phase", "Escalated")[1]).toBeNear(levels[2], 1e-6)

			local assets = PursuitConfig.Assets
			local function at(asset: string): number
				return sim:times("asset", "asset", asset)[1]
			end
			expect(at("ai_unit_enroute")).toBeNear(levels[1], 1e-6)
			expect(at("ai_unit")).toBeNear(levels[1] + assets.aiUnit.arrival, 0.3)
			expect(at("air_enroute")).toBeNear(levels[2], 1e-6)
			expect(at("air")).toBeNear(levels[2] + assets.air.arrival, 0.3)
			expect(at("roadblock_set")).toBeNear(levels[3] + assets.roadblock.setup, 0.3)
			expect(at("roadblock_hit")).toBeNear(at("roadblock_set") + assets.roadblock.reach, 0.3)
			expect(at("strip_set")).toBeNear(levels[4] + assets.strip.setup, 0.3)
			expect(at("strip_hit")).toBeNear(at("strip_set") + assets.strip.reach, 0.3)
			-- roadblocks repeat, at least a minute apart
			local roadblocks = sim:times("asset", "asset", "roadblock_set")
			expect(#roadblocks).toBeGreaterOrEqual(2)
			expect(roadblocks[2] - roadblocks[1]).toBeGreaterOrEqual(60)
		end)

		t.it("requested escalation still keeps level-ups a minute apart", function()
			local sim = newSim({ difficulty = 4 })
			sim:officer(1, PursuitSim.tail(250))
			sim:start()
			for _ = 1, 3000 do
				PursuitLogic.escalate(sim.state)
				sim:step(0.1)
			end
			local levels = sim:times("level")
			expect(#levels).toBe(4)
			expect(levels[1]).toBeLessThan(1)
			for index = 2, #levels do
				local gap = levels[index] - levels[index - 1]
				expect(gap).toBeGreaterOrEqual(PursuitConfig.Levels.minGap - 1e-6)
				expect(gap).toBeLessThan(PursuitConfig.Levels.minGap + 0.3)
			end
		end)

		t.it("a scripted start at level 4 brings that level's assets and escalates on schedule", function()
			local sim = newSim({ difficulty = 5 })
			sim:officer(1, PursuitSim.tail(250))
			sim:start(4)
			expect(sim.state.level).toBe(4)
			expect(sim.state.phase).toBe("Escalated")
			sim:run(260)
			expect(sim:count("asset", "asset", "ai_unit")).toBe(1)
			expect(sim:count("asset", "asset", "air")).toBe(1)
			expect(sim:times("asset", "asset", "roadblock_set")[1]).toBeNear(PursuitConfig.Assets.roadblock.setup, 0.3)
			expect(sim:times("level")[1]).toBeBetween(239.9, 240.3)
			expect(sim.state.peakLevel).toBe(5)
		end)

		t.it("roadblocks and strips slow the suspect and take Resolve, down to the asset floor", function()
			local sim = newSim({ difficulty = 4 })
			-- visual, but too far back for the AI unit to be in play
			sim:officer(1, PursuitSim.tail(400))
			sim:start()
			sim:run(167.5)
			local before = sim.state.resolve
			local factorBefore = sim.state.speedFactor
			sim:run(1.5)
			expect(sim:count("asset", "asset", "roadblock_hit")).toBe(1)
			-- (the suspect is alone meanwhile and recovers a little)
			local recovered = 1.5 * PursuitConfig.Resolve.apartPerSecond
			expect(sim.state.resolve).toBeBetween(
				before - PursuitConfig.Assets.roadblock.chunk - 1e-6,
				before - PursuitConfig.Assets.roadblock.chunk + recovered
			)
			expect(sim.state.speedFactor).toBeNear(factorBefore * PursuitConfig.Assets.roadblock.slowFactor, 1e-6)
			sim:run(PursuitConfig.Assets.roadblock.slowSeconds + 0.5)
			expect(sim.state.speedFactor).toBeGreaterThan(factorBefore * 0.9)

			sim:run(900)
			local floor = PursuitConfig.Assets.resolveFloor * PursuitConfig.Resolve.max
			expect(sim.state.resolve).toBeNear(floor, 1e-6)
			expect(sim.state.assets.strips).toBeGreaterThan(2)
			expect(sim.state.effects.lasting).toBeNear(PursuitConfig.Assets.strip.lastingMin, 1e-6)
			expect(PursuitLogic.isActive(sim.state)).toBe(true)
		end)

		t.it("the AI unit adds pressure only while an officer is near", function()
			local function drainedBetween(along: number): number
				local sim = newSim({ difficulty = 2, tactics = false })
				sim:officer(1, PursuitSim.tail(along))
				sim:start(2)
				sim:run(10) -- AI unit arrives at 8 s
				local before = sim.state.resolve
				sim:run(5)
				return before - sim.state.resolve
			end
			local config = PursuitConfig
			local rate = config.Resolve.drainByDifficulty[2]
			-- officer out of the zone but near: only the AI unit presses
			expect(drainedBetween(200)).toBeNear(rate * config.Assets.aiUnit.weight * 5, 0.05)
			-- officer too far for the AI unit to be in play
			expect(drainedBetween(400)).toBe(0)
			-- with a perfect tail the AI unit is the second, discounted presser
			expect(drainedBetween(40)).toBeNear(
				rate * (1 + config.Assets.aiUnit.weight * config.Pressure.teamFalloff) * 5,
				0.05
			)
		end)
	end)

	t.describe("co-op", function()
		t.it("two officers drain faster than one, but less than twice as fast", function()
			local function timeToHalf(count: number): number
				local sim = newSim({ difficulty = 3 })
				for id = 1, count do
					sim:officer(id, PursuitSim.tail(40, (id - 1) * 8))
				end
				sim:start()
				local half = PursuitConfig.Resolve.max / 2
				while sim.state.resolve > half do
					sim:step(0.1)
				end
				return sim.time
			end
			local one, two, three, four = timeToHalf(1), timeToHalf(2), timeToHalf(3), timeToHalf(4)
			expect(two).toBeLessThan(one)
			expect(two).toBeGreaterThan(one / 2)
			expect(three).toBeLessThan(two)
			expect(three).toBeGreaterThan(one / 3)
			expect(four).toBeLessThan(three)
			expect(four).toBeGreaterThan(one / 4)
			print(
				string.format(
					"[measure] D3 seconds to take Resolve to 50%%: 1 unit %.1f, 2 units %.1f, 3 units %.1f, 4 units %.1f",
					one,
					two,
					three,
					four
				)
			)
		end)

		t.it("a co-op pursuit ends sooner and credits both officers", function()
			local solo = newSim({ difficulty = 5 })
			solo:officer(1, PursuitSim.tail(40))
			solo:start()
			solo:run(600)

			local duo = newSim({ difficulty = 5 })
			duo:officer(1, PursuitSim.tail(40))
			duo:officer(2, PursuitSim.tail(55, 14))
			duo:start()
			duo:run(600)
			expect(duo.state.outcome).toBe("arrested")
			expect(duo.time).toBeLessThan(solo.time)
			expect(duo.state.officers[1].contribution).toBeGreaterThan(0)
			expect(duo.state.officers[2].contribution).toBeGreaterThan(0)
			print(string.format("[measure] D5 clean tail: solo %.1f s, two units %.1f s", solo.time, duo.time))
		end)
	end)

	t.describe("determinism", function()
		local function scenario(seed: number): (string, any)
			local sim = newSim({ difficulty = 3, seed = seed, stopFleeChance = 0.3 })
			local noise = Rng.new(4242)
			sim:officer(1, function(self: any): any
				return {
					along = 20 + noise:Range(0, 90),
					lateral = noise:Range(-25, 25),
					relativeSpeed = noise:Range(-40, 40),
					speed = self.suspectSpeed,
					lineOfSight = noise:Chance(0.93),
				}
			end)
			sim:officer(2, PursuitSim.tail(60, 12))
			local state = sim.state
			sim:record(PursuitLogic.respond(state, 1))
			sim:record(PursuitLogic.respond(state, 2))
			local result, events = PursuitLogic.initiate(state, 1, { odds = 0.5 })
			sim:record(events)
			sim.suspectSpeed = state.topSpeed * 0.9
			for step = 1, 4000 do
				if not PursuitLogic.isActive(state) then
					break
				end
				if step % 70 == 0 then
					sim:record(select(2, PursuitLogic.pulse(state, 2)))
				end
				if step == 150 then
					sim:record(select(2, PursuitLogic.dart(state, 2)))
					sim:record(PursuitLogic.contact(state, 1, "world"))
				end
				if step % 90 == 45 then
					sim:record(PursuitLogic.pass(state, 2, if step % 180 == 45 then "precision" else "close"))
				end
				if state.mode == "stop" and state.stop.ready then
					sim:record(select(2, PursuitLogic.concludeStop(state, 2, "citation")))
				end
				sim:step(0.1)
			end
			return result .. "\n" .. sim:transcript() .. string.format("\n%.9f %.9f", state.resolve, state.elapsed), sim
		end

		t.it("the same seed and inputs give the same events and state", function()
			local first = scenario(77)
			local second = scenario(77)
			expect(first).toBe(second)
			expect(#first).toBeGreaterThan(200)
		end)

		t.it("the seed decides the compliance roll and nothing else is random", function()
			local outcomes: { [string]: number } = { comply = 0, flee = 0 }
			for seed = 1, 40 do
				local transcript = scenario(seed)
				local result = string.match(transcript, "^(%a+)")
				outcomes[result] += 1
			end
			expect(outcomes.comply).toBeGreaterThan(5)
			expect(outcomes.flee).toBeGreaterThan(5)
		end)
	end)
end
