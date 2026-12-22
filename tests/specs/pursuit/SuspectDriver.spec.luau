-- SuspectDriver: the evasive moves of a fleeing suspect. Every move is
-- announced first, staying in position beats it, losing contact does not,
-- and a suspect under strain makes mistakes.

return function(t)
	local expect = t.expect
	local PursuitSim = t.load("specs/pursuit/PursuitSim")
	local env, PursuitLogic, SuspectDriver, SuspectConfig, PursuitConfig, Rng, Units, Vector3

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		PursuitLogic = env.require("ReplicatedStorage/Shared/Pursuit/PursuitLogic")
		SuspectDriver = env.require("ReplicatedStorage/Shared/Pursuit/SuspectDriver")
		SuspectConfig = env.require("ReplicatedStorage/Shared/Config/SuspectConfig")
		PursuitConfig = env.require("ReplicatedStorage/Shared/Config/PursuitConfig")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		Vector3 = env.roblox.Vector3
	end)

	local OPEN = {
		highway = true,
		left = true,
		right = true,
		leftClear = true,
		rightClear = true,
		exitIn = nil,
		exitCuts = 1,
	}

	local function newSim(options: any): any
		options.difficulty = options.difficulty or 3
		options.topSpeed = options.topSpeed or Units.fromMph(140)
		options.road = options.road or OPEN
		return PursuitSim.new(PursuitLogic, Rng, Vector3, options)
	end

	local function labels(sim: any, kind: string): { [string]: number }
		local out = {}
		for _, entry in sim.log do
			if entry.event.kind == kind then
				local label = entry.event.label or ""
				out[label] = (out[label] or 0) + 1
			end
		end
		return out
	end

	t.describe("temperament", function()
		t.it("is drawn by difficulty, the same for the same seed", function()
			local seen: { [number]: { [string]: number } } = {}
			for difficulty = 1, 5 do
				seen[difficulty] = {}
				for seed = 1, 400 do
					local style = SuspectDriver.pickStyle(Rng.new(seed), difficulty)
					expect(SuspectDriver.pickStyle(Rng.new(seed), difficulty)).toBe(style)
					expect(SuspectConfig.Styles[style]).toBeTruthy()
					seen[difficulty][style] = (seen[difficulty][style] or 0) + 1
				end
			end
			-- beginners meet scared drivers, never the best ones; and the reverse
			expect(seen[1].rookie).toBeGreaterThan(100)
			expect(seen[1].ace).toBeNil()
			expect(seen[5].rookie).toBeNil()
			expect(seen[5].ace).toBeGreaterThan(60)
			-- every style of the config is in the draw order and the other way round
			local count = 0
			for id in SuspectConfig.Styles do
				count += 1
				expect(table.find(SuspectConfig.StyleOrder, id)).toBeTruthy()
			end
			expect(#SuspectConfig.StyleOrder).toBe(count)
		end)

		t.it("follows the incident when that says who is driving", function()
			local Incidents = env.require("ReplicatedStorage/Shared/Config/Incidents")
			for kind, style in SuspectConfig.ByIncident do
				expect(Incidents.get(kind)).toBeTruthy()
				expect(SuspectDriver.pickStyle(Rng.new(1), 5, kind)).toBe(style)
			end
		end)
	end)

	t.describe("moves", function()
		t.it("are always announced before the car does anything", function()
			for difficulty = 1, 5 do
				local sim = newSim({ difficulty = difficulty, seed = 11, style = "weaver" })
				sim:officer(1, PursuitSim.tail(40))
				sim:start()
				local driver = sim.state.driver
				local toldAt, seq = nil, driver.commandSeq
				local moves = 0
				while sim.time < 60 and PursuitLogic.isFleeing(sim.state) do
					local before = driver.stage
					sim:step(0.05)
					if before == "idle" and driver.stage == "tell" then
						toldAt = sim.time
					end
					if driver.commandSeq ~= seq then
						seq = driver.commandSeq
						moves += 1
						expect(toldAt).toBeTruthy()
						expect(sim.time - toldAt).toBeGreaterOrEqual(SuspectConfig.Tell[difficulty] - 1e-6)
						toldAt = nil
					end
				end
				expect(moves).toBeGreaterThan(2)
			end
		end)

		t.it("come only while an officer is near and in sight", function()
			for _, policy in { PursuitSim.hidden(60), PursuitSim.tail(SuspectConfig.Audience + 40) } do
				local sim = newSim({ seed = 4, style = "ghost" })
				sim.state.driver.breakPause = math.huge -- (the breakaway has its own spec)
				sim:officer(1, policy)
				sim:start()
				sim:run(25)
				expect(sim:count("move")).toBe(0)
			end
		end)

		t.it("a brake check needs somebody right behind, a swipe somebody beside", function()
			local function run(along: number, lateral: number): { [string]: number }
				local total: { [string]: number } = {}
				for seed = 1, 12 do
					local sim = newSim({ seed = seed, style = "brawler" })
					sim:officer(1, PursuitSim.tail(along, lateral))
					sim:start()
					sim:run(60)
					for label, n in labels(sim, "move") do
						total[label] = (total[label] or 0) + n
					end
				end
				return total
			end
			local behind = run(40, 0)
			expect(behind.brake).toBeGreaterThan(5)
			expect(behind.swipe).toBeNil()
			local beside = run(5, 14)
			expect(beside.swipe).toBeGreaterThan(5)
			expect(beside.brake).toBeNil()
		end)

		t.it("a swipe goes at the officer, and hitting them then is not the officer's fault", function()
			for _, side in { -1, 1 } do
				local sim = newSim({ seed = 5, style = "brawler" })
				sim:officer(1, PursuitSim.tail(5, 14 * side))
				sim:start()
				local swiped = false
				while sim.time < 90 and PursuitLogic.isFleeing(sim.state) and not swiped do
					sim:step(0.05)
					local driver = sim.state.driver
					if driver.move == "swipe" and driver.stage == "act" then
						swiped = true
						expect(driver.side).toBe(side)
						local contacts = sim.state.officers[1].contacts
						sim:record(PursuitLogic.contact(sim.state, 1, "suspect"))
						expect(sim.state.officers[1].contacts).toBe(contacts)
					end
				end
				expect(swiped).toBe(true)
			end
		end)

		t.it("stop when the suspect gives up", function()
			local sim = newSim({ seed = 8, difficulty = 1, pressSecure = false })
			sim:officer(1, PursuitSim.tail(30))
			sim:start()
			sim:run(200)
			local stoppedAt = sim:times("stopping")[1]
			expect(stoppedAt).toBeTruthy()
			for _, at in sim:times("move") do
				expect(at).toBeLessOrEqual(stoppedAt)
			end
		end)

		t.it("the same seed makes the same moves", function()
			local function moves(seed: number): string
				local sim = newSim({ seed = seed, style = "ace" })
				sim:officer(1, PursuitSim.tail(40))
				sim:start()
				sim:run(60)
				local out = {}
				for _, entry in sim.log do
					if entry.event.kind == "move" then
						table.insert(out, string.format("%.1f %s %d", entry.time, entry.event.label, entry.event.value))
					end
				end
				return table.concat(out, "\n")
			end
			expect(moves(3)).toBe(moves(3))
			expect(moves(3) == moves(4)).toBe(false)
		end)
	end)

	t.describe("what a move is worth", function()
		t.it("staying on through it costs the suspect Resolve and pays the officer", function()
			local sim = newSim({ seed = 2, style = "ace" })
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			while sim:count("move_beaten") == 0 and sim.time < 60 do
				local before, focus = sim.state.resolve, sim.state.officers[1].focus
				sim:step(0.05)
				if sim:count("move_beaten") == 1 then
					local label = next(labels(sim, "move_beaten")) :: string
					local drain = PursuitConfig.Resolve.drainByDifficulty[3] * 0.05
					expect(before - sim.state.resolve).toBeNear(SuspectConfig.Beaten.resolve[label], drain + 1e-6)
					expect(sim.state.officers[1].focus).toBeGreaterThan(focus + SuspectConfig.Beaten.focus - 0.01)
				end
			end
			expect(sim:count("move_beaten")).toBe(1)
			expect(labels(sim, "toast")[SuspectConfig.Beaten.label]).toBe(1)
		end)

		t.it("shaken off, the suspect recovers and nobody is paid", function()
			local sim = newSim({ seed = 2, style = "ace" })
			-- falls out of the pressure zone whenever the car does something
			sim:officer(1, function(self: any): any
				local driver = self.state.driver
				return PursuitSim.tail(if driver.stage == "idle" or driver.stage == "tell" then 40 else 200)(self)
			end)
			sim:start()
			sim:run(40)
			expect(sim:count("move_won")).toBeGreaterThan(1)
			expect(sim:count("move_beaten")).toBe(0)
			expect(labels(sim, "toast")[SuspectConfig.Beaten.label]).toBeNil()
		end)

		t.it("a contact during the move spoils it", function()
			local sim = newSim({ seed = 2, style = "runner" })
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			local hits = 0
			while sim.time < 40 do
				local driver = sim.state.driver
				if driver.stage == "act" and driver.move ~= "swipe" and driver.left < 0.6 and hits < driver.moves then
					hits = driver.moves
					sim:record(PursuitLogic.contact(sim.state, 1, "suspect"))
				end
				sim:step(0.05)
			end
			expect(hits).toBeGreaterThan(1)
			expect(sim:count("move_beaten")).toBe(0)
		end)

		t.it("a slip is an opening: pressure counts more until it is over", function()
			local slips = 0
			for seed = 1, 20 do
				local sim = newSim({ seed = seed, style = "rookie", difficulty = 1 })
				sim:officer(1, PursuitSim.tail(40))
				sim:start()
				while sim.time < 50 and PursuitLogic.isFleeing(sim.state) do
					local driver = sim.state.driver
					local open = driver.opening > 0.05
					local before, moves = sim.state.resolve, sim:count("move_beaten")
					sim:step(0.05)
					if open and before > 5 and moves == sim:count("move_beaten") then
						local rate = (before - sim.state.resolve) / 0.05
						expect(rate).toBeGreaterThan(PursuitConfig.Resolve.drainByDifficulty[1] * 1.4)
						if PursuitLogic.isFleeing(sim.state) and driver.opening > 0 then
							expect(PursuitLogic.hud(sim.state, 1, 1).move).toBeTruthy()
						end
					end
				end
				slips += sim:count("slip")
			end
			expect(slips).toBeGreaterThan(8)
		end)
	end)

	t.describe("getting away", function()
		t.it("a suspect with everybody far behind floors it, and never beyond its top speed", function()
			local sim = newSim({ seed = 6, style = "runner" })
			sim:officer(1, PursuitSim.tail(SuspectConfig.Breakaway.gap + 30))
			sim:start()
			local fastest = 0
			for _ = 1, 400 do
				sim:step(0.05)
				fastest = math.max(fastest, sim.state.speedFactor)
			end
			expect(labels(sim, "move").run).toBeGreaterThan(0)
			expect(fastest).toBeLessOrEqual(1 + 1e-9)
		end)

		t.it("dives into an exit at the last moment, announced", function()
			local road = table.clone(OPEN)
			local sim = newSim({ seed = 3, style = "ghost", road = road })
			sim:officer(1, PursuitSim.tail(60))
			sim:start()
			local exits, tries = 0, 0
			for _ = 1, 12 do
				-- an exit comes up from far ahead
				local left = 2500
				while left > 0 do
					road.exitIn = left
					sim:step(0.05)
					left -= sim.suspectSpeed * 0.05
				end
				tries += 1
				road.exitIn = nil
				sim.state.resolve = PursuitConfig.Resolve.max
				exits = labels(sim, "move").exit or 0
			end
			expect(exits).toBeGreaterThan(2)
			expect(exits).toBeLessOrEqual(tries)
		end)

		t.it("out of sight it blends in with the traffic", function()
			local sim = newSim({ seed = 9 })
			sim:officer(1, function(self: any): any
				return if self.time < 6 then PursuitSim.tail(60)(self) else PursuitSim.hidden(900)(self)
			end)
			sim:start()
			sim:run(6)
			local chased = sim.state.speedFactor
			sim:run(PursuitConfig.Visual.graceSeconds + SuspectConfig.Hiding.after + 2)
			expect(sim.state.visual).toBe("search")
			expect(sim.state.speedFactor).toBeLessThan(chased * 0.9)
		end)
	end)

	t.describe("on the HUD", function()
		t.it("the packet carries driver, move, side and whether it has begun", function()
			local Codec = env.require("ReplicatedStorage/Shared/Pursuit/PursuitHudCodec")
			for _, id in SuspectConfig.StyleOrder do
				for _, move in { "run", "brake", "cut", "juke", "swipe", "exit", "slip" } do
					local sim = newSim({ style = id })
					sim:officer(1, PursuitSim.tail(40))
					sim:start()
					sim:run(1)
					local hud = PursuitLogic.hud(sim.state, 1, 1)
					hud.move, hud.moveSide, hud.moveNow = move, -1, true
					hud.toasts = { { seq = 1, label = SuspectConfig.Beaten.label, credits = 25, xp = 12 } }
					local decoded = Codec.decode(Codec.encode(hud))
					expect(decoded.driver).toBe(SuspectConfig.Styles[id].label)
					expect(decoded.move).toBe(move)
					expect(decoded.moveSide).toBe(-1)
					expect(decoded.moveNow).toBe(true)
					expect(decoded.toasts).toEqual(hud.toasts)
				end
			end
		end)
	end)
end
