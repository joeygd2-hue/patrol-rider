-- IncidentService in the harness: the real server boot, fake players, the
-- traffic service, remotes fired as a client would. Officer cars are placed
-- by the test (no physics offline); everything else is the shipped code.

return function(t)
	local expect = t.expect
	local env, IncidentService, TrafficService, VehicleService, DispatchService, DataService
	local PursuitHudCodec, VehicleCatalog, Vector3, CFrame

	local function bootWorld()
		env = t.newEnv({ side = "server" })
		env.boot()
		local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
		local frames = 0
		while not WorldService.isReady() and frames < 400 do
			env.advance(1 / 60)
			frames += 1
		end
		IncidentService = env.require("ServerScriptService/Server/Services/IncidentService")
		TrafficService = env.require("ServerScriptService/Server/Services/TrafficService")
		VehicleService = env.require("ServerScriptService/Server/Services/VehicleService")
		DispatchService = env.require("ServerScriptService/Server/Services/DispatchService")
		DataService = env.require("ServerScriptService/Server/Services/DataService")
		PursuitHudCodec = env.require("ReplicatedStorage/Shared/Pursuit/PursuitHudCodec")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Vector3 = env.roblox.Vector3
		CFrame = env.roblox.CFrame
	end

	-- A player with a deployed starter car, lights at `stage`.
	local function officer(name: string, userId: number, stage: number?): any
		local player = env.addPlayer(name, userId)
		env.advance(0.1, 1)
		local _, deployed = env.invokeRemote("RequestDeploy", player, VehicleCatalog.starterIds[1])
		expect(deployed).toBe(true)
		local root = VehicleService.getVehicle(player).PrimaryPart
		root.AssemblyLinearVelocity = Vector3.zero
		if stage then
			env.fireRemote("SetEmergency", player, stage, "wail")
		end
		return player
	end

	-- Puts the player's car `along` studs behind the car (and `lateral` to its right), matching its velocity.
	local function place(player: any, carId: number, along: number, lateral: number?)
		local cframe, velocity = TrafficService.getPose(carId)
		local root = VehicleService.getVehicle(player).PrimaryPart
		root.CFrame = cframe * CFrame.new(lateral or 0, 0, along)
		root.AssemblyLinearVelocity = velocity
	end

	local function park(player: any, position: any)
		local root = VehicleService.getVehicle(player).PrimaryPart
		root.CFrame = CFrame.new(position)
		root.AssemblyLinearVelocity = Vector3.zero
	end

	local function closedEvents(): { any }
		local out = {}
		for _, sent in env.sent("IncidentClosed") do
			table.insert(out, { id = sent.args[1], outcome = sent.args[2] })
		end
		return out
	end

	local function lastUpdate(id: number): any
		local found = nil
		for _, sent in env.sent("IncidentUpdate") do
			if sent.args[1].id == id then
				found = sent.args[1]
			end
		end
		return found
	end

	local function linesTo(player: any): { any }
		local out = {}
		for _, sent in env.sent("DispatchLine", player) do
			table.insert(out, sent.args[1])
		end
		return out
	end

	-- Follows the suspect in a clean close tail until the incident closes. Returns seconds simulated.
	local function chase(player: any, id: number, along: number, limit: number): number
		local elapsed = 0
		while IncidentService.getIncident(id) and elapsed < limit do
			local record = IncidentService.getRecord(id)
			place(player, record.carId, along)
			if record.state.phase == "Stopping" then
				env.fireRemote("PursuitAction", player, id, "secure")
			end
			env.advance(0.05, 2)
			elapsed += 0.1
		end
		return elapsed
	end

	t.describe("dispatch calls", function()
		t.it("offer -> accept -> pursuit -> arrest pays and returns the unit to service", function()
			bootWorld()
			local player = officer("Rookie", 501, 3)
			local creditsBefore = DataService.getProfile(player).credits
			env.fireRemote("RequestCall", player)
			env.advance(0.1, 2)
			local offered = nil
			for _, sent in env.sent("IncidentUpdate") do
				local incident = sent.args[1]
				if incident.offeredTo and incident.offeredTo[1] == 501 then
					offered = incident
				end
			end
			expect(offered).toBeTruthy()
			expect(offered.phase).toBe("Reported")
			expect(offered.expiresAt).toBeTruthy()
			local id = offered.id
			env.advance(0.1, 30) -- the call goes out on the radio
			local call = nil
			for _, line in linesTo(player) do
				if line.incidentId == id and line.speaker == "dispatch" then
					call = line
				end
			end
			expect(call).toBeTruthy()
			expect(string.find(call.text, "Rookie", 1, true)).toBeNil()

			env.fireRemote("RespondIncident", player, id, true)
			env.advance(0.1, 2)
			expect(DispatchService.getStatus(player)).toBe("EnRoute")
			expect(IncidentService.getActiveFor(player).id).toBe(id)
			expect(lastUpdate(id).phase).toBe("Responding")

			-- arrive close behind it with lights on: the stop starts by itself and,
			-- as the officer's first stop, the driver runs
			local record = IncidentService.getRecord(id)
			place(player, record.carId, 40)
			for _ = 1, 10 do
				place(player, record.carId, 40)
				env.advance(0.05, 2)
			end
			expect(record.state.mode).toBe("pursuit")
			expect(DispatchService.getStatus(player)).toBe("OnScene")
			local carriedOut = 0
			local maneuver = TrafficService.maneuver
			TrafficService.maneuver = function(...)
				local ok = maneuver(...)
				carriedOut += if ok then 1 else 0
				return ok
			end
			local seconds = chase(player, id, 40, 300)
			print(
				string.format(
					"[measure] harness pursuit (D%d, clean 40-stud tail): closed after %.1f s",
					record.difficulty,
					seconds
				)
			)
			local closed = closedEvents()
			expect(#closed).toBe(1)
			expect(closed[1].outcome.result).toBe("resolved")

			local summary = env.lastSent("RewardSummary", player).args[1]
			expect(summary.totalCredits).toBeGreaterThan(0)
			local sum = 0
			for _, line in summary.lines do
				sum += line.credits
			end
			expect(sum).toBe(summary.totalCredits)
			-- a first arrest also unlocks the "first_arrest" commendation, which pays separately
			local Achievements = env.require("ReplicatedStorage/Shared/Config/Achievements")
			local commendation = Achievements.get("first_arrest")
			expect(DataService.getProfile(player).achievements.first_arrest).toBeTruthy()
			expect(DataService.getProfile(player).credits).toBe(
				creditsBefore + summary.totalCredits + commendation.credits
			)
			expect(DataService.getProfile(player).stats.arrest).toBe(1)
			expect(DispatchService.getStatus(player)).toBe("Busy")
			expect(IncidentService.getActiveFor(player)).toBeNil()

			-- the suspect fought back, announced on the HUD before it moved
			expect(record.state.driver.moves).toBeGreaterThan(1)
			expect(carriedOut).toBeGreaterThan(0)
			local told, done = 0, 0
			for _, sent in env.sent("PursuitHud", player) do
				local hud = PursuitHudCodec.decode(sent.args[1])
				if hud.move and hud.moveNow then
					done += 1
				elseif hud.move then
					told += 1
				end
			end
			expect(told).toBeGreaterThan(0)
			expect(done).toBeGreaterThan(0)

			-- HUD packets decode and are ordered
			local last = 0
			local packets = env.sent("PursuitHud", player)
			expect(#packets).toBeGreaterThan(100)
			for _, sent in packets do
				local hud = PursuitHudCodec.decode(sent.args[1])
				expect(hud).toBeTruthy()
				expect(hud.incidentId).toBe(id)
				expect(hud.seq).toBeGreaterThan(last)
				last = hud.seq
			end
			env.advance(0.1, 100)
			expect(DispatchService.getStatus(player)).toBe("Available")
			-- the arrested car is handed back to traffic after the hold
			expect(TrafficService.getCar(record.carId)).toBeNil()
			expect(env.errors()).toEqual({})
		end)

		t.it("passes a declined call to the next officer and lets it lapse after that", function()
			bootWorld()
			local first = officer("Alpha", 601, 2)
			local second = officer("Bravo", 602, 2)
			env.fireRemote("RequestCall", first)
			env.advance(0.1, 2)
			local id = nil
			for _, sent in env.sent("IncidentUpdate") do
				if sent.args[1].offeredTo and sent.args[1].offeredTo[1] == 601 then
					id = sent.args[1].id
				end
			end
			expect(id).toBeTruthy()
			env.fireRemote("RespondIncident", first, id, false)
			env.advance(0.1, 2)
			expect(lastUpdate(id).offeredTo[1]).toBe(602)
			-- the first officer cannot grab it back while it is offered to the second
			env.fireRemote("RespondIncident", first, id, true)
			env.advance(0.1, 1)
			expect(IncidentService.getActiveFor(first)).toBeNil()
			-- the second lets the card run out: nobody is left, the call closes
			env.advance(0.1, 130)
			local closed = closedEvents()
			expect(#closed).toBe(1)
			expect(closed[1].outcome.result).toBe("expired")
			expect(IncidentService.getActiveFor(second)).toBeNil()
			expect(env.errors()).toEqual({})
		end)
	end)

	t.describe("InitiateStop", function()
		t.it("rejects stops the server cannot confirm", function()
			bootWorld()
			local player = officer("Rookie", 701, 0)
			local walker = env.addPlayer("Walker", 702)
			env.advance(0.1, 1)
			local carId = TrafficService.spawnSuspect({ near = Vector3.new(0, 0, 0), minDistance = 300 })
			env.advance(0.1, 2)
			local lastAlong = 40

			local function stop(who: any, id: number): (any, any)
				env.advance(0.6, 2) -- stay under the remote's rate limit
				if who == player and TrafficService.getCar(id) then
					place(player, id, lastAlong)
				end
				local ok, accepted, detail = env.invokeRemote("InitiateStop", who, id)
				expect(ok).toBe(true)
				return accepted, detail
			end

			local accepted, code = stop(player, 4321)
			expect(accepted).toBe(false)
			expect(code).toBe("no_car")
			accepted, code = stop(walker, carId)
			expect(code).toBe("not_driving")
			accepted, code = stop(player, carId)
			expect(code).toBe("lights")
			env.fireRemote("SetEmergency", player, 2, "wail")
			env.advance(0.05, 1)
			lastAlong = -60 -- ahead of it
			accepted, code = stop(player, carId)
			expect(code).toBe("position")
			lastAlong = 400 -- too far back
			accepted, code = stop(player, carId)
			expect(code).toBe("position")
			lastAlong = 40
			accepted, code = stop(player, carId) -- doing the limit
			expect(accepted).toBe(false)
			expect(code).toBe("not_violator")
			-- spam is rate limited, not an error
			for _ = 1, 30 do
				env.invokeRemote("InitiateStop", player, carId)
			end
			expect(env.errors()).toEqual({})
			expect(#closedEvents()).toBe(0)
			expect(IncidentService.getActiveFor(player)).toBeNil()
		end)

		t.it("accepts a radar lock as evidence when the driver brakes for the patrol car", function()
			bootWorld()
			local player = officer("Radar", 880, 2)
			local carId = TrafficService.spawnSuspect({ near = Vector3.new(900, 0, -4800), minDistance = 200 })
			local car = TrafficService.getCar(carId)
			car.override = { speedFactor = 1.6 }
			for _ = 1, 120 do
				env.advance(0.1, 1)
				if car.speed > car.speedLimit + 20 then
					break
				end
			end
			place(player, carId, 80)
			local _, locked = env.invokeRemote("RadarLock", player, carId, "front")
			expect(locked).toBe(true)
			car.override = { speedFactor = 0.8 }
			for _ = 1, 100 do
				env.advance(0.1, 1)
				if car.speed < car.speedLimit then
					break
				end
			end
			expect(car.speed).toBeLessThan(car.speedLimit + 1)
			place(player, carId, 50)
			local _, accepted = env.invokeRemote("InitiateStop", player, carId)
			expect(accepted).toBe(true)
			-- an old reading, or somebody else's, is no evidence
			local other = officer("Rookie", 881, 2)
			local second = TrafficService.spawnSuspect({ near = Vector3.new(1800, 0, -4800), minDistance = 200 })
			env.advance(0.1, 5)
			place(other, second, 50)
			local _, refused, code = env.invokeRemote("InitiateStop", other, second)
			expect(refused).toBe(false)
			expect(code).toBe("not_violator")
		end)

		t.it("always makes an officer's first stop flee, and validates a speeder", function()
			bootWorld()
			for index = 1, 3 do
				local player = officer("Cadet" .. index, 800 + index, 2)
				-- on the northern Beltway (no signals or queues to hold the speeder back;
				-- downtown spawns depended on the traffic RNG, which moves with the HQ spawn)
				local carId =
					TrafficService.spawnSuspect({ near = Vector3.new(index * 900, 0, -4800), minDistance = 200 })
				local car = TrafficService.getCar(carId)
				car.override = { speedFactor = 1.6 }
				-- up to speed: a real speeder
				for _ = 1, 120 do
					env.advance(0.1, 1)
					if car.speed > car.speedLimit + 20 then
						break
					end
				end
				place(player, carId, 50)
				local ok, accepted, id = env.invokeRemote("InitiateStop", player, carId)
				expect(ok).toBe(true)
				expect(accepted).toBe(true)
				local record = IncidentService.getRecord(id)
				expect(record.def.id).toBe("speeding")
				expect(record.origin).toBe("radar")
				expect(record.state.mode).toBe("pursuit")
				expect(TrafficService.getCar(carId).fleeing).toBe(true)
			end
			expect(env.errors()).toEqual({})
		end)
	end)

	t.describe("traffic stops", function()
		t.it("pulls a complying driver over and pays a citation once the officer stands behind it", function()
			bootWorld()
			local player = officer("Rookie", 951, 2)
			local PursuitLogic = env.require("ReplicatedStorage/Shared/Pursuit/PursuitLogic")
			local id = IncidentService.createScripted({ kind = "speeding", player = player })
			local record = IncidentService.getRecord(id)
			-- the compliance roll itself is covered by the PursuitLogic specs; force it here
			local result = PursuitLogic.initiate(record.state, 951, { forceComply = true })
			expect(result).toBe("comply")
			local creditsBefore = DataService.getProfile(player).credits
			for _ = 1, 100 do
				place(player, record.carId, 35)
				env.advance(0.05, 2)
				if record.state.stop and record.state.stop.ready then
					break
				end
			end
			expect(TrafficService.getCar(record.carId).pulledOver).toBe(true)
			expect(record.state.stop.ready).toBe(true)
			env.fireRemote("PursuitAction", player, id, "citation")
			env.advance(0.1, 2)
			local closed = closedEvents()
			expect(#closed).toBe(1)
			expect(closed[1].outcome.result).toBe("resolved")
			local summary = env.lastSent("RewardSummary", player).args[1]
			-- pay is in Economy units: the incident's relative value times Config/Economy
			local IncidentView = env.require("ReplicatedStorage/Shared/Pursuit/IncidentView")
			local Economy = env.require("ReplicatedStorage/Shared/Config/Economy")
			expect(summary.totalCredits).toBe(IncidentView.rewardContext(record.def, nil).citation.credits)
			expect(IncidentView.rewardContext(record.def, nil).citation.credits).toBe(Economy.Stop.citation.credits)
			local Achievements = env.require("ReplicatedStorage/Shared/Config/Achievements")
			local commendation = Achievements.get("first_stop")
			expect(DataService.getProfile(player).credits).toBe(
				creditsBefore + summary.totalCredits + commendation.credits
			)
			expect(DataService.getProfile(player).stats.stop).toBe(1)
			-- released back to traffic after a short delay
			env.advance(0.1, 40)
			expect(TrafficService.getCar(record.carId)).toBeNil()
			expect(env.errors()).toEqual({})
		end)
	end)

	t.describe("membership and abuse", function()
		t.it("cleans up when the only officer leaves mid-pursuit", function()
			bootWorld()
			local player = officer("Rookie", 901, 3)
			local id = IncidentService.createScripted({ kind = "evading", player = player, flee = true })
			expect(id).toBeTruthy()
			local record = IncidentService.getRecord(id)
			local carId = record.carId
			for _ = 1, 20 do
				place(player, carId, 45)
				env.advance(0.05, 2)
			end
			expect(record.state.mode).toBe("pursuit")
			expect(#env.sent("PursuitHud", player)).toBeGreaterThan(5)
			env.fireRemote("LeaveIncident", player, id)
			env.advance(0.1, 1)
			expect(IncidentService.getActiveFor(player)).toBeNil()
			expect(DispatchService.getStatus(player)).toBe("Available")
			env.clearSent()
			env.advance(0.1, 120)
			local closed = closedEvents()
			expect(#closed).toBe(1)
			expect(closed[1].outcome.result).toBe("cancelled")
			expect(TrafficService.getCar(carId)).toBeNil()
			expect(#env.sent("PursuitHud", player)).toBe(0)
			expect(#env.sent("RewardSummary", player)).toBe(0)
			expect(env.errors()).toEqual({})
		end)

		t.it("cleans up when a pursuing player disconnects", function()
			bootWorld()
			local player = officer("Rookie", 902, 3)
			local id = IncidentService.createScripted({ kind = "evading", player = player, flee = true })
			env.advance(0.1, 5)
			env.removePlayer(player)
			env.advance(0.1, 130)
			expect(IncidentService.getIncident(id)).toBeNil()
			expect(env.errors()).toEqual({})
		end)

		t.it("shrugs off remote spam and false contact reports", function()
			bootWorld()
			local player = officer("Rookie", 903, 3)
			local other = officer("Other", 904, 3)
			local id = IncidentService.createScripted({ kind = "evading", player = player, flee = true })
			local record = IncidentService.getRecord(id)
			for _ = 1, 10 do
				place(player, record.carId, 45)
				env.advance(0.05, 2)
			end
			local resolveBefore = record.state.resolve
			for index = 1, 60 do
				env.fireRemote("PursuitAction", player, id + 1, "pulse")
				env.fireRemote("PursuitAction", other, id, "secure")
				env.fireRemote("RespondIncident", other, 999999, true)
				env.fireRemote("LeaveIncident", other, id)
				env.fireRemote("ReportContact", player, "suspect", 4000 + index, 80) -- not the suspect
				env.fireRemote("RequestCall", other)
				env.fireRemote("PursuitAction", player, id, "warning") -- not a stop
			end
			place(player, record.carId, 45)
			env.advance(0.05, 1)
			local officerRecord = record.state.officers[903]
			expect(officerRecord.cleanScore).toBe(1)
			expect(officerRecord.contacts).toBe(0)
			expect(record.state.officers[904]).toBeNil()
			expect(IncidentService.getActiveFor(player).id).toBe(id)
			expect(record.state.resolve).toBeLessOrEqual(resolveBefore)

			-- a real contact (cars touching) only ever costs the reporter
			env.advance(1, 1)
			place(player, record.carId, 12)
			local resolveAtContact = record.state.resolve
			env.fireRemote("ReportContact", player, "suspect", record.carId, 40)
			expect(officerRecord.contacts).toBe(1)
			expect(officerRecord.cleanScore).toBe(0)
			expect(record.state.resolve).toBe(resolveAtContact)
			expect(env.errors()).toEqual({})
		end)

		t.it("lets a second officer attach to a pursuit from the board", function()
			bootWorld()
			local first = officer("Alpha", 911, 3)
			local second = officer("Bravo", 912, 3)
			local id = IncidentService.createScripted({ kind = "evading", player = first, flee = true })
			env.advance(0.1, 150) -- the opening calls are over
			env.fireRemote("RespondIncident", second, id, true)
			env.advance(0.1, 1)
			expect(IncidentService.getActiveFor(second).id).toBe(id)
			expect(#lastUpdate(id).units).toBe(2)
			env.advance(0.1, 200)
			local attachLine = false
			for _, line in linesTo(first) do
				if string.find(line.text, DispatchService.getCallSign(second), 1, true) then
					attachLine = true
				end
			end
			expect(attachLine).toBe(true)
			expect(env.errors()).toEqual({})
		end)
	end)
end
