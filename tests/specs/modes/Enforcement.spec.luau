-- Highway Enforcement: the pure scoring machine, and a shift in the real
-- server boot (real traffic, radar and incidents): verified speeders, a
-- false reading, a stop with radar evidence, the timer ending the shift,
-- the score on the weekly board and the reward.

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")

	t.describe("Enforcement machine", function()
		local env, Enforcement, Activities, Units
		t.beforeEach(function()
			env = t.newEnv({ side = "server" })
			Enforcement = env.require("ReplicatedStorage/Shared/Activity/Enforcement")
			Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
			Units = env.require("ReplicatedStorage/Shared/Core/Units")
		end)

		t.it("judges radar locks once per car: verified, false reading or neither", function()
			local m = Enforcement.new()
			expect(Enforcement.lock(m, 1, Units.fromMph(18), 10)).toBe("verified")
			expect(Enforcement.lock(m, 1, Units.fromMph(18), 11)).toBeNil() -- same car again
			expect(Enforcement.lock(m, 2, Units.fromMph(18), 11)).toBeNil() -- not a newer record
			expect(Enforcement.lock(m, 2, Units.fromMph(5), 12)).toBeNil() -- over, but under the margin
			expect(Enforcement.lock(m, 3, -2, 13)).toBe("false_reading")
			expect(Enforcement.lock(m, 3, -2, 14)).toBeNil()
			expect(m.counts.verified).toBe(1)
			expect(m.counts.falseReadings).toBe(1)
		end)

		t.it("scores stops and arrests, penalises missing evidence and weighs accuracy", function()
			local points = Activities.Enforcement.points
			local m = Enforcement.new()
			Enforcement.lock(m, 10, Units.fromMph(20), 1)
			Enforcement.lock(m, 11, Units.fromMph(25), 2)
			Enforcement.incidentSeen(m, 100, 10, nil)
			Enforcement.incidentSeen(m, 101, 11, nil)
			Enforcement.incidentSeen(m, 102, 99, nil) -- never verified
			expect(Enforcement.incidentClosed(m, 100, "citation")).toBe("stop")
			expect(Enforcement.incidentClosed(m, 100, "citation")).toBeNil() -- once
			expect(Enforcement.incidentClosed(m, 101, "arrested")).toBe("arrest")
			expect(Enforcement.incidentClosed(m, 102, "warning")).toBe("stop")
			expect(Enforcement.incidentClosed(m, 999, "warning")).toBeNil() -- not ours
			local raw, accuracy, final = Enforcement.score(m)
			local expectedRaw = 2 * points.verified + 2 * points.stop + points.arrest + points.unverifiedStop
			expect(raw).toBe(expectedRaw)
			expect(accuracy).toBeNear(5 / 6, 1e-9)
			local floor = Activities.Enforcement.accuracyFloor
			expect(final).toBe(math.floor(expectedRaw * (floor + (1 - floor) * 5 / 6) + 0.5))
			-- a perfect shift keeps every point; a sloppy one never goes negative
			local clean = Enforcement.new()
			Enforcement.lock(clean, 1, Units.fromMph(20), 1)
			expect(select(3, Enforcement.score(clean))).toBe(points.verified)
			local sloppy = Enforcement.new()
			for id = 1, 5 do
				Enforcement.lock(sloppy, id, -1, id)
			end
			expect(select(3, Enforcement.score(sloppy))).toBe(0)
			expect(#Enforcement.stats(m)).toBe(6)
		end)
	end)

	t.describe("a shift in the server", function()
		t.it("verifies, stops, ends on the timer and posts the score", function()
			local world = ModesEnv.boot(t)
			local Activities = world.shared("Config/Activities")
			Activities.get("enforcement").variants[1].duration = 90 -- a short shift for the test
			local ActivityService = world.service("ActivityService")
			local TrafficService = world.service("TrafficService")
			local IncidentService = world.service("IncidentService")
			local DataService = world.service("DataService")
			local LeaderboardService = world.service("LeaderboardService")
			local Units = world.shared("Core/Units")
			local CFrame, Vector3 = world.CFrame, world.Vector3
			local player = world.officer("Trooper", 901, 2)
			world.setRank(player, 2)
			DataService.update(player, function(profile: any)
				profile.stats.stop = 3 -- not a first stop (those always flee)
				profile.tutorial.completed = true
			end)
			expect(world.start(player, "enforcement")).toBe(true)
			world.lights(player, 2) -- the shift's fresh car starts with the lights off
			world.env.advance(0.1, 35) -- countdown
			expect(ActivityService.getRun(player).phase).toBe("running")

			-- finds cars near the officer: a speeder and a legal one
			local function findCar(predicate: (any) -> boolean): any
				local cframe = world.root(player).CFrame
				for _, car in TrafficService.getCarsNear(cframe.Position, 5000) do
					if not car.info.suspect and predicate(car) then
						return car
					end
				end
				return nil
			end
			local margin = Activities.Enforcement.verifyMargin
			local function waitFor(predicate: (any) -> boolean): any
				for _ = 1, 300 do
					local car = findCar(predicate)
					if car then
						return car
					end
					world.env.advance(0.1, 1)
				end
				return nil
			end
			local function tail(carId: number, along: number)
				local cframe, velocity = TrafficService.getPose(carId)
				world.place(player, cframe * CFrame.new(0, 0, along), velocity)
			end
			-- a false reading on a legal car
			local legal = waitFor(function(car: any): boolean
				return car.speed > 25 and car.speed < car.speedLimit - 2
			end)
			expect(legal).toBeTruthy()
			tail(legal.id, 80)
			local _, okLegal = world.env.invokeRemote("RadarLock", player, legal.id, "front")
			expect(okLegal).toBe(true)
			world.env.advance(0.1, 3)
			-- verify the speeder, then stop it
			local speeder = waitFor(function(car: any): boolean
				return car.speed > car.speedLimit + margin + Units.fromMph(2)
			end)
			expect(speeder).toBeTruthy()
			tail(speeder.id, 80)
			local _, okSpeeder = world.env.invokeRemote("RadarLock", player, speeder.id, "front")
			expect(okSpeeder).toBe(true)
			world.env.advance(0.1, 3)
			local run = ActivityService.getRun(player)
			expect(run.machine.counts.verified).toBe(1)
			expect(run.machine.counts.falseReadings).toBe(1)
			tail(speeder.id, 50)
			local _, started, incidentId = world.env.invokeRemote("InitiateStop", player, speeder.id)
			expect(started).toBe(true)
			local record = IncidentService.getRecord(incidentId)
			local elapsed = 0
			while IncidentService.getIncident(incidentId) and elapsed < 80 do
				if record.state.mode == "stop" then
					tail(speeder.id, 30)
					world.place(player, world.root(player).CFrame, Vector3.zero)
					if record.state.stop and record.state.stop.ready then
						world.env.fireRemote("PursuitAction", player, incidentId, "citation")
					end
				else
					tail(record.carId, 40)
					if record.state.phase == "Stopping" then
						world.env.fireRemote("PursuitAction", player, incidentId, "secure")
					end
				end
				world.env.advance(0.05, 2)
				elapsed += 0.1
			end
			expect(IncidentService.getIncident(incidentId)).toBeNil()
			run = ActivityService.getRun(player)
			local counts = run.machine.counts
			expect(counts.stops + counts.arrests).toBe(1)
			expect(counts.unverifiedStops).toBe(0)
			print(string.format("[measure] enforcement: stop resolved as %s in %.1f s", record.state.outcome, elapsed))
			-- the timer ends the shift
			world.env.advance(0.5, 200)
			local state = world.lastState(player)
			expect(state.phase).toBe("finished")
			expect(state.result).toBe("completed")
			expect(state.score).toBeGreaterThan(0)
			expect(state.grade).toBeTruthy()
			expect(LeaderboardService.getOwn(player, "enforcement")).toBe(state.score)
			expect(state.reward.totalCredits).toBeGreaterThan(0)
			print(
				string.format(
					"[measure] enforcement: shift score %d, grade %s, paid %d cr / %d XP",
					state.score,
					state.grade,
					state.reward.totalCredits,
					state.reward.totalXp
				)
			)
			expect(world.env.errors()).toEqual({})
		end)
	end)
end
