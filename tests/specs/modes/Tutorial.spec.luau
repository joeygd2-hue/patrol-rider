-- The guided first shift: TutorialScript (pure) and TutorialService in the
-- real server boot with real traffic, radar and incidents. The officer's car
-- is moved by a simple kinematic driver (no physics offline): accelerating
-- at 16 studs/s² to at most 70 studs/s on the street and 140 studs/s when
-- chasing, with reaction delays before each action. The measured number is
-- the time from pressing PATROL to "pursuit active".

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")

	t.describe("TutorialScript", function()
		local env, TutorialScript, Vector3
		t.beforeEach(function()
			env = t.newEnv({ side = "server" })
			TutorialScript = env.require("ReplicatedStorage/Shared/Activity/TutorialScript")
			Vector3 = env.roblox.Vector3
		end)

		local function facts(overrides: { [string]: any }?): any
			local base: { [string]: any } = {
				position = nil,
				lightStage = 0,
				lockCarId = nil,
				lockTime = nil,
				speederExists = false,
				incidentMode = nil,
				incidentClosed = false,
				incidentOutcome = nil,
			}
			for key, value in overrides or {} do
				base[key] = value
			end
			return base
		end

		t.it("walks drive -> lights -> radar -> stop -> pursuit -> arrest on server facts only", function()
			local marker = Vector3.new(100, 0, 0)
			local m = TutorialScript.new(0, marker)
			expect(TutorialScript.step(m)).toBe("drive")
			local actions, done = TutorialScript.observe(m, facts({ position = Vector3.new(0, 0, 0) }), 1)
			expect(#done).toBe(0)
			actions, done = TutorialScript.observe(m, facts({ position = Vector3.new(80, 2, 0) }), 5)
			expect(done).toEqual({ "drive" })
			expect(TutorialScript.step(m)).toBe("lights")
			actions, done = TutorialScript.observe(m, facts({ lightStage = 1 }), 6)
			expect(#done).toBe(0)
			actions, done = TutorialScript.observe(m, facts({ lightStage = 2 }), 7)
			expect(done).toEqual({ "lights" })
			expect(actions).toEqual({ "spawn_speeder" })
			TutorialScript.speederPlaced(m, 42, 7)
			-- a lock on another car, or one taken before the step, does not count
			actions, done = TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 41, lockTime = 8 }), 8)
			expect(#done).toBe(0)
			actions, done = TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 42, lockTime = 2 }), 8)
			expect(#done).toBe(0)
			actions, done = TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 42, lockTime = 9 }), 9)
			expect(done).toEqual({ "radar" })
			expect(actions).toEqual({ "create_incident" })
			TutorialScript.incidentCreated(m, 7, 9)
			actions, done = TutorialScript.observe(m, facts({ speederExists = true, incidentMode = "call" }), 10)
			expect(#done).toBe(0)
			actions, done = TutorialScript.observe(m, facts({ speederExists = true, incidentMode = "pursuit" }), 11)
			expect(done).toEqual({ "stop", "pursuit" })
			expect(m.pursuitAt).toBe(11)
			expect(TutorialScript.completed(m, "pursuit")).toBe(true)
			expect(TutorialScript.completed(m, "arrest")).toBe(false)
			actions, done = TutorialScript.observe(
				m,
				facts({ incidentMode = "pursuit", incidentClosed = true, incidentOutcome = "arrested" }),
				50
			)
			expect(done).toEqual({ "arrest" })
			expect(actions).toEqual({ "finish" })
			expect(TutorialScript.step(m)).toBe("done")
		end)

		t.it("re-places a vanished speeder and gives a second runner after an escape", function()
			local m = TutorialScript.new(0, Vector3.new(0, 0, 0))
			TutorialScript.observe(m, facts({ position = Vector3.new(0, 0, 0) }), 1)
			TutorialScript.observe(m, facts({ lightStage = 3 }), 2)
			TutorialScript.speederPlaced(m, nil, 2) -- no lane found
			local actions = TutorialScript.observe(m, facts({ lightStage = 3 }), 3)
			expect(#actions).toBe(0) -- waits for the retry time
			actions = TutorialScript.observe(m, facts({ lightStage = 3 }), 4.1)
			expect(actions).toEqual({ "spawn_speeder" })
			TutorialScript.speederPlaced(m, 5, 4.1)
			TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 5, lockTime = 5 }), 5)
			TutorialScript.incidentCreated(m, 1, 5)
			-- the suspect is gone before the stop: back to the radar step with a new speeder
			actions = TutorialScript.observe(
				m,
				facts({ incidentMode = "call", incidentClosed = true, incidentOutcome = "cancelled" }),
				6
			)
			expect(actions).toEqual({ "spawn_speeder" })
			expect(TutorialScript.step(m)).toBe("radar")
			TutorialScript.speederPlaced(m, 6, 6)
			TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 6, lockTime = 7 }), 7)
			TutorialScript.incidentCreated(m, 2, 7)
			TutorialScript.observe(m, facts({ speederExists = true, incidentMode = "pursuit" }), 8)
			expect(TutorialScript.step(m)).toBe("arrest")
			-- escape: a new runner a few seconds later, the shift stays at "arrest"
			actions = TutorialScript.observe(
				m,
				facts({ incidentMode = "pursuit", incidentClosed = true, incidentOutcome = "escaped" }),
				60
			)
			expect(#actions).toBe(0)
			expect(m.escapes).toBe(1)
			actions = TutorialScript.observe(m, facts({}), 63.9)
			expect(#actions).toBe(0)
			actions = TutorialScript.observe(m, facts({}), 64.1)
			expect(actions).toEqual({ "retry" })
			expect(TutorialScript.retried(m, 3, 64.1)).toEqual({})
			expect(TutorialScript.step(m)).toBe("arrest")
		end)

		t.it("a first driver that complied and was let go still leads to a pursuit", function()
			local m = TutorialScript.new(0, Vector3.new(0, 0, 0))
			TutorialScript.observe(m, facts({ position = Vector3.new(0, 0, 0) }), 1)
			TutorialScript.observe(m, facts({ lightStage = 3 }), 2)
			TutorialScript.speederPlaced(m, 5, 2)
			TutorialScript.observe(m, facts({ speederExists = true, lockCarId = 5, lockTime = 3 }), 3)
			TutorialScript.incidentCreated(m, 1, 3)
			local _, done = TutorialScript.observe(m, facts({ speederExists = true, incidentMode = "stop" }), 4)
			expect(done).toEqual({ "stop" })
			TutorialScript.observe(
				m,
				facts({ incidentMode = "stop", incidentClosed = true, incidentOutcome = "warning" }),
				20
			)
			local actions = TutorialScript.observe(m, facts({}), 25)
			expect(actions).toEqual({ "retry" })
			expect(TutorialScript.retried(m, 2, 25)).toEqual({ "pursuit" })
			expect(TutorialScript.step(m)).toBe("arrest")
		end)
	end)

	t.describe("TutorialService", function()
		local world, ActivityService, TutorialService, TrafficService, IncidentService, DataService
		local Vector3, CFrame

		local function boot()
			world = ModesEnv.boot(t)
			ActivityService = world.service("ActivityService")
			TutorialService = world.service("TutorialService")
			TrafficService = world.service("TrafficService")
			IncidentService = world.service("IncidentService")
			DataService = world.service("DataService")
			Vector3, CFrame = world.Vector3, world.CFrame
		end

		-- Kinematic officer: moves toward targetFn() each 0.1 s.
		local function newDriver(player: any): any
			local root = world.root(player)
			local driver = { position = root.CFrame.Position, speed = 0, look = root.CFrame.LookVector }
			function driver.step(target: any, maxSpeed: number, follow: any?)
				local offset = target - driver.position
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local distance = flat.Magnitude
				driver.speed = math.min(maxSpeed, driver.speed + 16 * 0.1)
				local velocity = Vector3.zero
				if distance > 0.5 then
					local direction = flat.Unit
					local move = math.min(distance, driver.speed * 0.1)
					driver.position += direction * move
					driver.look = direction
					velocity = direction * driver.speed
				end
				if follow and distance < 8 then
					driver.position = target
					velocity = follow
					driver.speed = follow.Magnitude
					if follow.Magnitude > 1 then
						driver.look = follow.Unit
					end
				end
				world.place(player, CFrame.lookAt(driver.position, driver.position + driver.look), velocity)
				world.env.advance(0.05, 2)
			end
			return driver
		end

		local function stepOf(machine: any): string
			return world.shared("Activity/TutorialScript").step(machine)
		end

		-- Plays the first shift like a new player until `stopAt(machine)` or the shift ends.
		local function play(player: any, stopAt: ((any) -> boolean)?, limit: number?): number
			local driver = newDriver(player)
			local elapsed = 0
			local lightsAt, lockAt = nil, nil
			while elapsed < (limit or 400) do
				local machine = TutorialService.getMachine(player)
				if not machine or (stopAt and stopAt(machine)) then
					break
				end
				local step = stepOf(machine)
				if step == "drive" then
					driver.step(machine.marker + Vector3.new(0, 2, 0), 70)
				elseif step == "lights" then
					lightsAt = lightsAt or elapsed + 1.5 -- reading the card, pressing Q twice
					if elapsed >= lightsAt then
						world.lights(player, 3)
					end
					driver.step(driver.position, 0)
				else
					local carId = machine.speederId
					local record = if machine.incidentId then IncidentService.getRecord(machine.incidentId) else nil
					if record and record.carId then
						carId = record.carId
					end
					local cframe, velocity = nil, nil
					if carId then
						cframe, velocity = TrafficService.getPose(carId)
					end
					if cframe then
						local behind = (cframe * CFrame.new(0, 0, if step == "radar" then 90 else 45)).Position
						-- close to the starter car's 211 studs/s (132 mph): slower, the suspect gets away on the highway
						driver.step(behind, 205, velocity)
						if step == "radar" then
							lockAt = lockAt or elapsed + 1
							if elapsed >= lockAt then
								world.env.invokeRemote("RadarLock", player, carId, "front")
								lockAt = elapsed + 0.5
							end
						end
						if record and record.state.phase == "Stopping" and record.state.mode == "pursuit" then
							world.env.fireRemote("PursuitAction", player, record.id, "secure")
						end
					else
						driver.step(driver.position, 0)
					end
				end
				elapsed += 0.1
			end
			return elapsed
		end

		t.it("puts a new player in a pursuit within 60 s and graduates them on the arrest", function()
			boot()
			local player = world.officer("Recruit", 801, 0)
			local profile = DataService.getProfile(player)
			expect(profile.tutorial.completed).toBe(false)
			local creditsBefore = profile.credits
			expect(world.start(player, "training")).toBe(true)
			-- kept the car at HQ (no redeploy), no countdown, marker shown
			local state = world.lastState(player)
			expect(state.modeId).toBe("training")
			expect(state.phase).toBe("running")
			expect(state.step).toBe("drive")
			expect(state.target).toBeTruthy()
			-- a client report of a step it has not done is refused
			world.env.fireRemote("TutorialStep", player, "drive")
			expect(DataService.getProfile(player).tutorial.step).toBe("")
			local toPursuit = play(player, function(machine: any): boolean
				return machine.pursuitAt ~= nil
			end, 120)
			local machine = TutorialService.getMachine(player)
			expect(machine.pursuitAt).toBeTruthy()
			local measured = machine.pursuitAt - machine.startedAt
			print(
				string.format(
					"[measure] tutorial: PATROL -> pursuit active in %.1f s of game time (loop %.1f s)",
					measured,
					toPursuit
				)
			)
			expect(measured).toBeLessThan(60)
			expect(DataService.getProfile(player).tutorial.step).toBe("pursuit")
			local record = IncidentService.getRecord(machine.incidentId)
			expect(record.difficulty).toBe(1)
			-- the pursuit to the arrest
			local more = play(player, nil, 300)
			state = world.lastState(player)
			print(
				string.format("[measure] tutorial: whole first shift %.1f s (pursuit %.1f s)", toPursuit + more, more)
			)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			profile = DataService.getProfile(player)
			expect(profile.tutorial.completed).toBe(true)
			expect(profile.stats.arrest).toBe(1)
			local Economy = world.shared("Config/Economy")
			expect(profile.credits - creditsBefore).toBeGreaterThan(Economy.Tutorial.credits)
			print(
				string.format(
					"[measure] tutorial: first shift paid %d credits (graduation %d + arrest + commendations)",
					profile.credits - creditsBefore,
					Economy.Tutorial.credits
				)
			)
			-- the arrest reward card came from the incident
			expect(world.env.lastSent("RewardSummary", player)).toBeTruthy()
			expect(ActivityService.getRun(player)).toBeNil()
			expect(world.env.errors()).toEqual({})
		end)

		t.it("SKIP records the skip; a replay from the Modes page pays nothing", function()
			boot()
			local player = world.officer("Skipper", 802, 0)
			expect(world.start(player, "training")).toBe(true)
			world.env.fireRemote("LeaveActivity", player)
			world.env.advance(0.1, 2)
			expect(DataService.getProfile(player).tutorial.step).toBe("skipped")
			expect(DataService.getProfile(player).tutorial.completed).toBe(false)
			-- a graduate replays it: no graduation pay, an unpaid incident
			DataService.update(player, function(profile: any)
				profile.tutorial.completed = true
			end)
			local credits = DataService.getProfile(player).credits
			expect(world.start(player, "training")).toBe(true)
			expect(TutorialService.isReplay(player)).toBe(true)
			play(player, nil, 400)
			local state = world.lastState(player)
			expect(state.result).toBe("completed")
			expect(DataService.getProfile(player).credits).toBe(credits)
			expect(DataService.getProfile(player).stats.arrest or 0).toBe(0)
			expect(world.env.errors()).toEqual({})
		end)
	end)
end
