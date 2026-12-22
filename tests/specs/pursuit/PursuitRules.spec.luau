-- PursuitLogic rules: arrest progress and the standstill confirm, gadgets,
-- precision / focus, the traffic-stop branch, payouts and the geometry helpers.

return function(t)
	local expect = t.expect
	local PursuitSim = t.load("specs/pursuit/PursuitSim")
	local env, PursuitLogic, PursuitConfig, PursuitRewards, PursuitPressure, Rng, Units, Vector3, CFrame

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		PursuitLogic = env.require("ReplicatedStorage/Shared/Pursuit/PursuitLogic")
		PursuitRewards = env.require("ReplicatedStorage/Shared/Pursuit/PursuitRewards")
		PursuitPressure = env.require("ReplicatedStorage/Shared/Pursuit/PursuitPressure")
		PursuitConfig = env.require("ReplicatedStorage/Shared/Config/PursuitConfig")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		Vector3 = env.roblox.Vector3
		CFrame = env.roblox.CFrame
	end)

	local function newSim(options: any): any
		local opts = options or {}
		opts.difficulty = opts.difficulty or 1
		opts.topSpeed = opts.topSpeed or Units.fromMph(120)
		return PursuitSim.new(PursuitLogic, Rng, Vector3, opts)
	end

	-- A pursuit whose suspect has already been worn down to `resolve`.
	local function wornDown(resolve: number, policy: any, options: any): any
		local sim = newSim(options)
		sim:officer(1, policy)
		sim:start()
		sim.state.resolve = resolve
		return sim
	end

	t.describe("pressure zone", function()
		t.it("weights position, sideways offset and speed match", function()
			local zone = PursuitConfig.Pressure
			local function weight(along: number, lateral: number, relative: number, sight: boolean?): number
				return PursuitPressure.weight(PursuitConfig, along, lateral, relative, sight ~= false)
			end
			expect(weight(40, 0, 0)).toBe(1)
			expect(weight(zone.behindNear, zone.lateralNear, zone.speedNear)).toBe(1)
			expect(weight(-10, 12, 0)).toBe(1) -- alongside, slightly ahead
			expect(weight(zone.behindMax, 0, 0)).toBeNear(zone.distanceFloor, 1e-9)
			expect(weight(40, zone.lateralMax, 0)).toBeNear(zone.lateralFloor, 1e-9)
			expect(weight(40, 0, -zone.speedMargin)).toBeNear(zone.speedFloor, 1e-9)
			-- outside the zone
			expect(weight(zone.behindMax + 1, 0, 0)).toBe(0)
			expect(weight(-zone.aheadMax - 1, 0, 0)).toBe(0)
			expect(weight(40, zone.lateralMax + 1, 0)).toBe(0)
			expect(weight(40, 0, zone.speedMargin + 1)).toBe(0) -- flying past
			expect(weight(40, 0, 0, false)).toBe(0) -- no line of sight
		end)

		t.it("discounts each additional officer", function()
			local entries = {
				{ id = 3, weight = 0.5, share = 0 },
				{ id = 1, weight = 1, share = 0 },
				{ id = 2, weight = 1, share = 0 },
			}
			local total = PursuitPressure.team(PursuitConfig, entries)
			local falloff = PursuitConfig.Pressure.teamFalloff
			expect(total).toBeNear(1 + falloff + 0.5 * falloff * falloff, 1e-9)
			expect(entries[1].id).toBe(1)
			expect(entries[3].id).toBe(3)
		end)
	end)

	t.describe("arrest progress", function()
		t.it("stays closed above 35% Resolve", function()
			local sim = wornDown(60, PursuitSim.tail(40))
			sim.fixedSpeed = 30
			sim:run(5)
			expect(sim.state.arrestOpen).toBe(false)
			expect(sim.state.arrestProgress).toBe(0)
		end)

		t.it("pauses while the suspect is fast", function()
			local sim = wornDown(20, PursuitSim.tail(40))
			sim.fixedSpeed = sim.state.topSpeed * 0.9
			sim:run(20)
			expect(sim.state.arrestOpen).toBe(true)
			expect(sim.state.arrestProgress).toBe(0)
			expect(sim:count("arrest_open")).toBe(1)
			-- it slows: the bar fills; it accelerates away: the bar holds
			sim.fixedSpeed = 40
			sim:run(3)
			local filled = sim.state.arrestProgress
			expect(filled).toBeNear(3 * PursuitConfig.Arrest.fillPerSecond, 0.02)
			sim.fixedSpeed = sim.state.topSpeed * 0.9
			sim:run(3)
			expect(sim.state.arrestProgress).toBeNear(filled, 1e-9)
		end)

		t.it("needs an officer inside the box-in radius and decays without one", function()
			-- in the pressure zone, but outside the box-in radius
			local outside = PursuitConfig.Arrest.radius + 20
			local sim = wornDown(20, PursuitSim.tail(outside))
			sim.fixedSpeed = 40
			sim:run(10)
			expect(sim.state.unitsInContact).toBe(1)
			expect(sim.state.arrestProgress).toBe(0)

			sim:officer(1, PursuitSim.tail(40))
			sim:run(4)
			local filled = sim.state.arrestProgress
			expect(filled).toBeGreaterThan(0.4)
			sim:officer(1, PursuitSim.tail(outside))
			sim:run(4)
			expect(sim.state.arrestProgress).toBeNear(filled - 4 * PursuitConfig.Arrest.decayPerSecond, 0.01)
			expect(sim.state.phase).toBe("Pursuit")
		end)

		t.it("fills faster with more officers around, up to a cap", function()
			local function fillTime(count: number): number
				local sim = newSim()
				for id = 1, count do
					sim:officer(id, PursuitSim.tail(40, (id - 1) * 6))
				end
				sim:start()
				sim.state.resolve = 0
				sim.fixedSpeed = 30
				local started = sim.time
				while sim.state.phase ~= "Stopping" do
					sim:step(0.1)
				end
				return sim.time - started
			end
			local one, two, five = fillTime(1), fillTime(2), fillTime(5)
			expect(one).toBeNear(1 / PursuitConfig.Arrest.fillPerSecond, 0.3)
			expect(two).toBeLessThan(one)
			expect(five).toBeNear(one / PursuitConfig.Arrest.maxUnitFactor, 0.3)
		end)

		t.it("a full bar makes the suspect yield, then needs a standstill confirm", function()
			local sim = wornDown(0, PursuitSim.tail(40), { pressSecure = false })
			sim.fixedSpeed = 30
			while sim.state.phase ~= "Stopping" do
				sim:step(0.1)
			end
			expect(sim:count("stopping")).toBe(1)
			expect(sim.state.speedFactor).toBe(0)

			-- still rolling: asking to secure does not start the confirm
			expect(PursuitLogic.secure(sim.state, 1)).toBe(true)
			sim:run(6)
			expect(sim.state.phase).toBe("Stopping")
			expect(sim.state.confirm).toBe(0)
			expect(PursuitLogic.hud(sim.state, 1, 1).canSecure).toBe(false)

			-- standstill: the confirm runs for 2.5 s
			sim.fixedSpeed = 0
			sim:run(PursuitConfig.Arrest.confirmSeconds - 0.3)
			expect(sim.state.phase).toBe("Stopping")
			expect(PursuitLogic.hud(sim.state, 1, 1).canSecure).toBe(true)
			expect(PursuitLogic.hud(sim.state, 1, 1).secureProgress).toBeGreaterThan(0.8)
			sim:run(0.5)
			expect(sim.state.phase).toBe("Resolved")
			expect(sim.state.outcome).toBe("arrested")
			expect(sim:count("arrested")).toBe(1)
			expect(sim:count("secure_started")).toBe(1)
		end)

		t.it("the confirm restarts if the officer leaves the radius", function()
			local position = 40
			local sim = wornDown(0, function(self: any): any
				return PursuitSim.tail(position)(self)
			end, { pressSecure = false })
			sim.fixedSpeed = 30
			while sim.state.phase ~= "Stopping" do
				sim:step(0.1)
			end
			sim.fixedSpeed = 0
			PursuitLogic.secure(sim.state, 1)
			sim:run(2)
			expect(sim.state.confirm).toBeGreaterThan(1.5)
			position = 200
			sim:run(1)
			expect(sim.state.confirm).toBe(0)
			position = 40
			sim:run(2)
			expect(sim.state.phase).toBe("Stopping")
			sim:run(0.8)
			expect(sim.state.phase).toBe("Resolved")
		end)

		t.it("secures by itself after a few seconds in position", function()
			local sim = wornDown(0, PursuitSim.tail(40), { pressSecure = false })
			sim.fixedSpeed = 30
			while sim.state.phase ~= "Stopping" do
				sim:step(0.1)
			end
			sim.fixedSpeed = 0
			local arrest = PursuitConfig.Arrest
			sim:run(arrest.autoSecureDelay + arrest.confirmSeconds - 0.4)
			expect(sim.state.phase).toBe("Stopping")
			sim:run(0.8)
			expect(sim.state.phase).toBe("Resolved")
		end)

		t.it("securing is refused before the suspect has yielded", function()
			local sim = wornDown(50, PursuitSim.tail(40))
			sim:run(1)
			expect(PursuitLogic.secure(sim.state, 1)).toBe(false)
			expect(PursuitLogic.secure(sim.state, 99)).toBe(false)
		end)

		t.it("a yielded suspect left alone drives off again", function()
			local position = 40
			local sim = wornDown(0, function(self: any): any
				return PursuitSim.tail(position)(self)
			end, { pressSecure = false })
			sim.fixedSpeed = 30
			while sim.state.phase ~= "Stopping" do
				sim:step(0.1)
			end
			sim.fixedSpeed = nil
			position = 300
			sim:run(PursuitConfig.Arrest.boltSeconds - 0.5)
			expect(sim.state.phase).toBe("Stopping")
			local guard = 0
			while sim:count("bolted") == 0 and guard < 20 do
				sim:step(0.1)
				guard += 1
			end
			expect(sim:count("bolted")).toBe(1)
			expect(sim.state.phase).toBe("Pursuit")
			expect(sim.state.arrestProgress).toBe(PursuitConfig.Arrest.boltProgress)
			expect(sim.state.resolve).toBe(PursuitConfig.Arrest.boltResolve)
			expect(sim.state.speedFactor).toBeGreaterThan(0)
		end)
	end)

	t.describe("pulse disabler", function()
		t.it("needs line of sight inside range to start a lock", function()
			local range = PursuitConfig.Gadgets.pulse.range
			local far = newSim()
			far:officer(1, PursuitSim.tail(range + 10))
			far:start()
			far:run(1)
			expect((PursuitLogic.pulse(far.state, 1))).toBe(false)

			local blind = newSim()
			blind:officer(1, PursuitSim.hidden(80))
			blind:start()
			blind:run(1)
			expect((PursuitLogic.pulse(blind.state, 1))).toBe(false)

			local near = newSim()
			near:officer(1, PursuitSim.tail(range - 10))
			near:start()
			near:run(1)
			local ok, events = PursuitLogic.pulse(near.state, 1)
			expect(ok).toBe(true)
			expect(events).toEqual({ { kind = "pulse_lock", officer = 1 } })
			-- already locking
			expect((PursuitLogic.pulse(near.state, 1))).toBe(false)
		end)

		t.it("a completed lock cuts power, takes a Resolve chunk and starts the cooldown", function()
			local pulse = PursuitConfig.Gadgets.pulse
			-- in range, outside the pressure zone: only the gadget acts
			local sim = newSim({ tactics = false })
			sim:officer(1, PursuitSim.tail(150))
			sim:start()
			sim:run(1)
			local resolveBefore = sim.state.resolve
			local factorBefore = sim.state.speedFactor
			PursuitLogic.pulse(sim.state, 1)
			sim:run(pulse.lockSeconds - 0.3)
			expect(sim:count("pulse_hit")).toBe(0)
			expect(PursuitLogic.hud(sim.state, 1, 1).pulseLock).toBeGreaterThan(0.8)
			sim:run(0.5)
			expect(sim:count("pulse_hit")).toBe(1)
			-- (nobody presses at this distance, so it recovers a little meanwhile)
			expect(sim.state.resolve).toBeBetween(resolveBefore - pulse.chunk - 1e-9, resolveBefore - pulse.chunk + 0.5)
			expect(sim.state.speedFactor).toBeNear(factorBefore * pulse.cutFactor, 1e-9)
			expect(sim.state.officers[1].contribution).toBeGreaterThan(pulse.chunk - 1e-9)

			-- cooldown ring
			expect((PursuitLogic.pulse(sim.state, 1))).toBe(false)
			local hud = PursuitLogic.hud(sim.state, 1, 1)
			expect(hud.pulseCharge).toBeLessThan(0.1)
			expect(hud.pulseLock).toBeNil()
			sim:run(pulse.cutSeconds + 0.2)
			expect(sim.state.speedFactor).toBeNear(factorBefore, 1e-9)
			sim:run(pulse.cooldown - pulse.cutSeconds - 1)
			expect((PursuitLogic.pulse(sim.state, 1))).toBe(false)
			sim:run(1.2)
			expect(PursuitLogic.hud(sim.state, 1, 1).pulseCharge).toBe(1)
			expect((PursuitLogic.pulse(sim.state, 1))).toBe(true)
		end)

		t.it("the lock breaks without line of sight or out of range", function()
			local pulse = PursuitConfig.Gadgets.pulse
			for _, breaker in { PursuitSim.hidden(100), PursuitSim.tail(pulse.range + 30) } do
				local policy = PursuitSim.tail(100)
				local sim = newSim()
				sim:officer(1, function(self: any): any
					return policy(self)
				end)
				sim:start()
				sim:run(1)
				local resolve = sim.state.resolve
				PursuitLogic.pulse(sim.state, 1)
				sim:run(1)
				policy = breaker
				sim:run(0.3)
				expect(sim:count("pulse_broken")).toBe(1)
				policy = PursuitSim.tail(150)
				sim:run(pulse.lockSeconds + 1)
				expect(sim:count("pulse_hit")).toBe(0)
				expect(sim.state.resolve).toBeGreaterThan(resolve - pulse.chunk)
				-- short re-arm instead of the full cooldown
				expect((PursuitLogic.pulse(sim.state, 1))).toBe(false)
				sim:run(pulse.breakCooldown)
				expect((PursuitLogic.pulse(sim.state, 1))).toBe(true)
			end
		end)

		t.it("a contact breaks the lock", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(100))
			sim:start()
			sim:run(1)
			PursuitLogic.pulse(sim.state, 1)
			sim:run(1)
			local events = PursuitLogic.contact(sim.state, 1, "world")
			expect(events[1].kind).toBe("pulse_broken")
			sim:run(5)
			expect(sim:count("pulse_hit")).toBe(0)
		end)
	end)

	t.describe("tracker dart", function()
		t.it("is fired from close behind, once per officer", function()
			local range = PursuitConfig.Gadgets.dart.range
			local position = range + 20
			local sim = newSim()
			sim:officer(1, function(self: any): any
				return PursuitSim.tail(position)(self)
			end)
			sim:start()
			sim:run(1)
			expect((PursuitLogic.dart(sim.state, 1))).toBe(false) -- too far
			position = -10
			sim:run(0.1)
			expect((PursuitLogic.dart(sim.state, 1))).toBe(false) -- ahead of the suspect
			position = 60
			sim:run(0.1)
			local ok, events = PursuitLogic.dart(sim.state, 1)
			expect(ok).toBe(true)
			expect(events[1].kind).toBe("dart_hit")
			expect(PursuitLogic.hud(sim.state, 1, 1).dartReady).toBe(false)
			expect((PursuitLogic.dart(sim.state, 1))).toBe(false) -- one per pursuit
		end)

		t.it("keeps the suspect from being lost for 60 seconds", function()
			local duration = PursuitConfig.Gadgets.dart.duration
			local visual = PursuitConfig.Visual
			local sim = newSim()
			sim:officer(1, function(self: any): any
				return if self.time <= 5 then PursuitSim.tail(60)(self) else nil
			end)
			sim:start()
			sim:run(4)
			expect((PursuitLogic.dart(sim.state, 1))).toBe(true)
			sim:run(duration - 1)
			expect(sim:count("visual_grace")).toBe(0)
			expect(sim.state.visual).toBe("solid")
			local resolve = sim.state.resolve
			sim:run(3)
			expect(sim:times("visual_grace")[1]).toBeNear(4 + duration, 0.4)
			sim:run(visual.graceSeconds + visual.searchSeconds + 2)
			expect(sim.state.outcome).toBe("escaped")
			-- no regeneration while the dart held
			expect(resolve).toBeLessThan(PursuitConfig.Resolve.max)
		end)
	end)

	t.describe("precision and focus", function()
		t.it("clean passes pay toasts and raise the arrest multiplier up to the cap", function()
			local precision = PursuitConfig.Precision
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			sim:run(1)
			local close = PursuitLogic.pass(sim.state, 1, "close")
			expect(close).toEqual({
				{ kind = "toast", officer = 1, label = "CLOSE PASS", credits = 15, xp = 10, value = 1 },
			})
			local sharp = PursuitLogic.pass(sim.state, 1, "precision")
			expect(sharp[1].label).toBe("PRECISION")
			expect(sharp[1].credits).toBe(40)
			expect(sharp[1].xp).toBe(20)
			expect(sharp[1].value).toBe(2)
			local officer = sim.state.officers[1]
			expect(officer.multiplier).toBeNear(1 + precision.close.multiplier + precision.precision.multiplier, 1e-9)
			for _ = 1, 40 do
				PursuitLogic.pass(sim.state, 1, "precision")
			end
			expect(officer.multiplier).toBe(precision.multiplierCap)
			expect(officer.combo).toBe(42)
		end)

		t.it("any contact resets the combo and the multiplier", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			sim:run(1)
			for _ = 1, 5 do
				PursuitLogic.pass(sim.state, 1, "close")
			end
			local officer = sim.state.officers[1]
			expect(officer.combo).toBe(5)
			PursuitLogic.contact(sim.state, 1, "world")
			expect(officer.combo).toBe(0)
			expect(officer.multiplier).toBe(1)
			expect(officer.bestCombo).toBe(5)
			-- a wall costs part of the clean bonus, a car all of it
			expect(officer.cleanScore).toBeNear(1 - PursuitConfig.Clean.worldPenalty, 1e-9)
			PursuitLogic.contact(sim.state, 1, "traffic")
			expect(officer.cleanScore).toBe(0)
			expect(officer.contacts).toBe(1)
			expect(officer.worldHits).toBe(1)
		end)

		t.it("passes do not count outside a live pursuit", function()
			local state = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(1) })
			PursuitLogic.respond(state, 1)
			expect(PursuitLogic.pass(state, 1, "close")).toEqual({})
			expect(PursuitLogic.contact(state, 1, "world")).toEqual({})
		end)

		t.it("focus charges from clean pressure and is spent as a boost window", function()
			local focus = PursuitConfig.Focus
			local sim = newSim({ difficulty = 5, topSpeed = Units.fromMph(210) })
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			expect((PursuitLogic.boost(sim.state, 1))).toBe(false) -- nothing to spend
			sim:run(8)
			local officer = sim.state.officers[1]
			expect(officer.focus).toBeNear(8 * focus.perSecond, 0.02)
			sim:run(4)
			expect(officer.focus).toBeGreaterThan(focus.boostCost)
			local before = officer.focus
			local ok, events = PursuitLogic.boost(sim.state, 1)
			expect(ok).toBe(true)
			expect(events[1].kind).toBe("boost")
			expect(officer.focus).toBeNear(before - focus.boostCost, 1e-9)
			expect(PursuitLogic.hud(sim.state, 1, 1).boost).toBe(focus.boostSeconds)
			expect((PursuitLogic.boost(sim.state, 1))).toBe(false) -- already boosting
			sim:run(focus.boostSeconds + 0.2)
			expect(officer.boostLeft).toBe(0)
			-- a contact halves what is banked and ends a boost
			sim:run(15)
			PursuitLogic.boost(sim.state, 1)
			local banked = officer.focus
			PursuitLogic.contact(sim.state, 1, "world")
			expect(officer.focus).toBeNear(banked * focus.contactFactor, 1e-9)
			expect(officer.boostLeft).toBe(0)
		end)

		t.it("hanging back charges no focus", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(250))
			sim:start()
			sim:run(60)
			expect(sim.state.officers[1].focus).toBe(0)
		end)
	end)

	t.describe("traffic stop", function()
		local function stopSim(options: any): any
			local sim = newSim(options)
			sim.suspectSpeed = 110
			return sim
		end

		t.it("comply -> pulled over -> stand behind -> warning or citation", function()
			for _, choice in { "warning", "citation" } do
				local sim = stopSim()
				sim:officer(1, PursuitSim.tail(40))
				sim:record(PursuitLogic.respond(sim.state, 1))
				local result, events = PursuitLogic.initiate(sim.state, 1, { odds = 1 })
				sim:record(events)
				expect(result).toBe("comply")
				expect(sim.state.speedFactor).toBe(0)
				expect(sim:count("stop_complied")).toBe(1)

				-- still slowing down: not ready, cannot conclude
				sim:run(1)
				expect((PursuitLogic.concludeStop(sim.state, 1, choice))).toBe(false)
				expect(PursuitLogic.hud(sim.state, 1, 5).canSecure).toBe(false)

				sim:run(3)
				expect(sim:count("stop_ready")).toBe(1)
				local hud = PursuitLogic.hud(sim.state, 1, 5)
				expect(hud.mode).toBe("stop")
				expect(hud.canSecure).toBe(true)
				expect(hud.incidentId).toBe(5)
				expect((PursuitLogic.concludeStop(sim.state, 1, "arrest"))).toBe(false)
				local ok, done = PursuitLogic.concludeStop(sim.state, 1, choice)
				expect(ok).toBe(true)
				expect(done[1]).toEqual({ kind = "stop_done", officer = 1, label = choice })
				expect(sim.state.phase).toBe("Resolved")
				expect(sim.state.outcome).toBe(choice)
			end
		end)

		t.it("the officer must be stopped behind the car", function()
			local sim = stopSim()
			-- rolling past at speed inside the radius never counts
			sim:officer(1, function(): any
				return { along = 30, lateral = 10, relativeSpeed = 60, speed = 60, lineOfSight = true }
			end)
			PursuitLogic.initiate(sim.state, 1, { odds = 1 })
			sim:run(20)
			expect(sim:count("stop_ready")).toBe(0)
			expect(sim.state.phase).toBe("Stopping")
		end)

		t.it("a driver nobody attends to drives off", function()
			local waiting = stopSim()
			waiting:officer(1, PursuitSim.tail(200)) -- nearby, never walks up
			PursuitLogic.initiate(waiting.state, 1, { odds = 1 })
			waiting:run(PursuitConfig.Stop.timeout - 1)
			expect(waiting.state.phase).toBe("Stopping")
			waiting:run(2)
			expect(waiting.state.phase).toBe("Failed")
			expect(waiting.state.outcome).toBe("abandoned")
			expect(waiting:count("stop_abandoned")).toBe(1)

			local gone = stopSim()
			gone:officer(1, PursuitSim.tail(PursuitConfig.Stop.leaveRange + 100))
			PursuitLogic.initiate(gone.state, 1, { odds = 1 })
			gone:run(8)
			expect(gone.state.outcome).toBe("abandoned")
		end)

		t.it("a complying driver may change their mind and run", function()
			local sim = stopSim({ stopFleeChance = 1 })
			sim:officer(1, PursuitSim.tail(40))
			sim:record(select(2, PursuitLogic.initiate(sim.state, 1, { odds = 1 })))
			sim:run(12)
			expect(sim:count("stop_ready")).toBe(1)
			expect(sim:count("stop_fled")).toBe(1)
			expect(sim:count("pursuit_started")).toBe(1)
			expect(sim.state.mode).toBe("pursuit")
			expect(sim.state.phase).toBe("Pursuit")
			expect(sim.state.speedFactor).toBeGreaterThan(0)
			local fledAfter = sim:times("stop_fled")[1] - sim:times("stop_ready")[1]
			expect(fledAfter).toBeBetween(1.4, 4.2)
		end)

		t.it("forced outcomes override the roll", function()
			local fled = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(5) })
			expect((PursuitLogic.initiate(fled, 1, { odds = 1, forceFlee = true }))).toBe("flee")
			local complied = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(5), stopFleeChance = 1 })
			expect((PursuitLogic.initiate(complied, 1, { odds = 0, forceComply = true }))).toBe("comply")
			expect(complied.stop.fleeAt).toBeNil()
		end)

		t.it("complies at about the configured odds", function()
			local complied = 0
			for seed = 1, 600 do
				local state = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(seed) })
				if PursuitLogic.initiate(state, 1, { odds = 0.55 }) == "comply" then
					complied += 1
				end
			end
			expect(complied / 600).toBeBetween(0.49, 0.61)
		end)
	end)

	t.describe("payout", function()
		local context = {
			title = "Speeding",
			arrest = { credits = 220, xp = 110 },
			warning = { credits = 50, xp = 40 },
			citation = { credits = 90, xp = 50 },
		}

		local function sums(summary: any)
			local credits, xp = 0, 0
			for _, line in summary.lines do
				expect(line.credits % 1).toBe(0)
				expect(line.xp % 1).toBe(0)
				expect(line.label).toBeType("string")
				credits += line.credits
				xp += line.xp
			end
			expect(summary.totalCredits).toBe(credits)
			expect(summary.totalXp).toBe(xp)
			expect(summary.totalCredits).toBeGreaterOrEqual(0)
			expect(summary.totalXp).toBeGreaterOrEqual(0)
		end

		local function label(summary: any, prefix: string): any
			for _, line in summary.lines do
				if string.sub(line.label, 1, #prefix) == prefix then
					return line
				end
			end
			return nil
		end

		local function arrested(difficulty: number, setup: ((sim: any) -> ())?): any
			local sim = newSim({ difficulty = difficulty })
			sim:officer(1, PursuitSim.tail(40))
			if setup then
				setup(sim)
			end
			sim:start()
			sim:run(600)
			expect(sim.state.outcome).toBe("arrested")
			return sim
		end

		t.it("a clean solo arrest adds up: base + level + clean + quick stop", function()
			local sim = arrested(2)
			local summary = PursuitRewards.summary(sim.state, 1, context)
			sums(summary)
			local reward = PursuitConfig.Reward
			local base = math.floor(220 * reward.difficultyScale[2] + 0.5)
			local baseXp = math.floor(110 * reward.xpScale[2] + 0.5)
			expect(summary.result).toBe("resolved")
			expect(summary.grade).toBe("S")
			expect(summary.lines[1]).toEqual({ label = "Arrest: Speeding", credits = base, xp = baseXp })
			expect(label(summary, "Pursuit level 2").credits).toBe(math.floor(base * reward.levelBonus + 0.5))
			expect(label(summary, "Clean pursuit").credits).toBe(math.floor(base * reward.cleanBonus + 0.5))
			expect(label(summary, "Quick stop").credits).toBe(math.floor(base * reward.speedBonus + 0.5))
			expect(label(summary, "Contact penalty")).toBeNil()
			expect(label(summary, "Assist share")).toBeNil()
			expect(PursuitRewards.primary(sim.state)).toBe(1)
			expect(PursuitRewards.share(sim.state, 1)).toBe(1)
			print(
				string.format(
					"[measure] D2 clean solo arrest of a 220-credit incident pays %d credits / %d xp",
					summary.totalCredits,
					summary.totalXp
				)
			)
		end)

		t.it("pays more at higher difficulty", function()
			local previous = 0
			for difficulty = 1, 5 do
				local summary = PursuitRewards.summary(arrested(difficulty).state, 1, context)
				sums(summary)
				expect(summary.totalCredits).toBeGreaterThan(previous)
				previous = summary.totalCredits
			end
		end)

		t.it("contact removes the clean bonus and costs a penalty", function()
			local clean = PursuitRewards.summary(arrested(2).state, 1, context)
			local rough = arrested(2, function(sim: any)
				local inner = PursuitSim.tail(40)
				local hits = 0
				sim:officer(1, function(self: any): any
					if hits < 2 and self.time > 5 + hits * 10 then
						hits += 1
						PursuitLogic.contact(self.state, 1, "suspect")
					end
					return inner(self)
				end)
			end)
			local summary = PursuitRewards.summary(rough.state, 1, context)
			sums(summary)
			expect(label(summary, "Clean pursuit")).toBeNil()
			local penalty = label(summary, "Contact penalty")
			local base = math.floor(220 * PursuitConfig.Reward.difficultyScale[2] + 0.5)
			expect(penalty.credits).toBe(-math.floor(base * 2 * PursuitConfig.Reward.contactPenalty + 0.5))
			expect(summary.totalCredits).toBeLessThan(clean.totalCredits)
			expect(summary.grade).never.toBe("S")
		end)

		t.it("the contact penalty is capped and the total never goes negative", function()
			local sim = arrested(1)
			sim.state.officers[1].contacts = 40
			sim.state.officers[1].cleanScore = 0
			sim.state.pursuitTime = 9999
			sim.state.peakLevel = 1
			local summary = PursuitRewards.summary(sim.state, 1, context)
			sums(summary)
			expect(summary.totalCredits).toBe(220 - math.floor(220 * PursuitConfig.Reward.contactPenaltyCap + 0.5))
			expect(summary.grade).toBe("C")
		end)

		t.it("precision passes add a multiplier line", function()
			local sim = arrested(1, function(target: any)
				local inner = PursuitSim.tail(40)
				local passes = 0
				target:officer(1, function(self: any): any
					if passes < 6 and self.time > 2 + passes * 3 then
						passes += 1
						PursuitLogic.pass(self.state, 1, "precision")
					end
					return inner(self)
				end)
			end)
			local summary = PursuitRewards.summary(sim.state, 1, context)
			sums(summary)
			local line = label(summary, "Precision x1.30")
			expect(line).toBeTruthy()
			expect(line.credits).toBe(math.floor(220 * 0.3 + 0.5))
		end)

		t.it("a late assist is paid at least the floor, the primary in full", function()
			local sim = newSim({ difficulty = 3, topSpeed = Units.fromMph(165) })
			sim:officer(1, PursuitSim.tail(40))
			sim:officer(2, function(self: any): any
				return if self.time > 40 then PursuitSim.tail(50, 14)(self) else nil
			end)
			sim:start()
			sim:run(600)
			expect(sim.state.outcome).toBe("arrested")
			local primary = PursuitRewards.summary(sim.state, 1, context)
			local assist = PursuitRewards.summary(sim.state, 2, context)
			sums(primary)
			sums(assist)
			local floor = PursuitConfig.Credit.floor
			local share = PursuitRewards.share(sim.state, 2)
			expect(PursuitRewards.primary(sim.state)).toBe(1)
			expect(share).toBeGreaterThan(floor)
			expect(share).toBeLessThan(1)
			expect(label(primary, "Assist share")).toBeNil()
			expect(label(assist, "Assist share").credits).toBeLessThan(0)
			expect(assist.totalCredits).toBeLessThan(primary.totalCredits)
			expect(assist.totalCredits).toBeGreaterOrEqual(math.floor(primary.totalCredits * floor))
			expect(assist.totalCredits).toBeNear(primary.totalCredits * share, 2)
			print(
				string.format(
					"[measure] D3 arrest: primary %d credits, unit joining at 40 s %d credits (share %.0f%%)",
					primary.totalCredits,
					assist.totalCredits,
					share * 100
				)
			)
		end)

		t.it("an attached officer who never took part is paid nothing", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:officer(2, function(): any
				return nil
			end)
			sim:start()
			sim:run(600)
			local bystander = PursuitRewards.summary(sim.state, 2, context)
			sums(bystander)
			expect(PursuitRewards.share(sim.state, 2)).toBe(0)
			expect(bystander.totalCredits).toBe(0)
			expect(bystander.totalXp).toBe(0)
			expect(bystander.grade).toBeNil()
		end)

		t.it("squadmates on the same pursuit add the squad bonus, capped", function()
			local sim = arrested(1)
			local solo = PursuitRewards.summary(sim.state, 1, context)
			for mates, percent in { 5, 10, 15, 20, 20, 20 } do
				local squad = PursuitRewards.summary(sim.state, 1, {
					title = context.title,
					arrest = context.arrest,
					squadMates = mates,
				})
				sums(squad)
				local line = label(squad, string.format("Squad bonus +%d%%", percent))
				expect(line).toBeTruthy()
				expect(line.credits).toBe(math.floor(solo.totalCredits * percent / 100 + 0.5))
			end
		end)

		t.it("an escape pays no credits and a little experience for the effort", function()
			local sim = newSim({ difficulty = 2 })
			sim:officer(1, function(self: any): any
				return if self.time <= 20 then PursuitSim.tail(40)(self) else nil
			end)
			sim:start()
			sim:run(600)
			expect(sim.state.outcome).toBe("escaped")
			local summary = PursuitRewards.summary(sim.state, 1, context)
			sums(summary)
			expect(summary.result).toBe("escaped")
			expect(summary.totalCredits).toBe(0)
			expect(summary.grade).toBeNil()
		end)

		t.it("a citation pays more than a warning", function()
			local function stop(choice: string): any
				local sim = newSim()
				sim.suspectSpeed = 100
				sim:officer(1, PursuitSim.tail(40))
				PursuitLogic.initiate(sim.state, 1, { odds = 1 })
				sim:run(5)
				expect((PursuitLogic.concludeStop(sim.state, 1, choice))).toBe(true)
				local summary = PursuitRewards.summary(sim.state, 1, context)
				sums(summary)
				return summary
			end
			local warning, citation = stop("warning"), stop("citation")
			expect(warning.totalCredits).toBe(50)
			expect(warning.totalXp).toBe(40)
			expect(citation.totalCredits).toBe(90)
			expect(citation.totalXp).toBe(50)
			expect(warning.result).toBe("resolved")
		end)

		t.it("abandoned and cancelled incidents pay nothing", function()
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			sim:run(3)
			PursuitLogic.cancel(sim.state)
			local summary = PursuitRewards.summary(sim.state, 1, context)
			sums(summary)
			expect(summary.result).toBe("cancelled")
			expect(summary.totalCredits + summary.totalXp).toBe(0)
			expect(PursuitRewards.summary(sim.state, 404, context).result).toBe("cancelled")
		end)
	end)

	t.describe("observer", function()
		local PursuitObserver

		t.beforeEach(function()
			PursuitObserver = env.require("ReplicatedStorage/Shared/Pursuit/PursuitObserver")
		end)

		t.it("measures along / lateral / relative speed in the suspect's frame", function()
			-- suspect at the origin heading east (+X) at 150
			local suspect = CFrame.lookAt(Vector3.new(0, 2, 0), Vector3.new(10, 2, 0))
			local officer = CFrame.lookAt(Vector3.new(-40, 2, 12), Vector3.new(0, 2, 12))
			local observation =
				PursuitObserver.observe(9, officer, Vector3.new(160, 0, 0), suspect, Vector3.new(150, 0, 0), true)
			expect(observation.id).toBe(9)
			expect(observation.along).toBeNear(40, 1e-6)
			expect(observation.lateral).toBeNear(12, 1e-6) -- +Z is to the right of +X travel
			expect(observation.relativeSpeed).toBeNear(10, 1e-6)
			expect(observation.speed).toBeNear(160, 1e-6)
			expect(observation.distance).toBeNear(math.sqrt(40 * 40 + 12 * 12), 1e-6)
			expect(observation.lineOfSight).toBe(true)

			local ahead = PursuitObserver.observe(
				9,
				CFrame.new(30, 2, -5),
				Vector3.new(0, 0, 0),
				suspect,
				Vector3.new(150, 0, 0),
				false
			)
			expect(ahead.along).toBeNear(-30, 1e-6)
			expect(ahead.lateral).toBeNear(-5, 1e-6)
			expect(ahead.relativeSpeed).toBeNear(-150, 1e-6)
		end)

		t.it("never produces NaN for a stationary, level suspect", function()
			local suspect = CFrame.new(0, 2, 0)
			local observation = PursuitObserver.observe(
				1,
				CFrame.new(0, 2, 30),
				Vector3.new(0, 0, 0),
				suspect,
				Vector3.new(0, 0, 0),
				true
			)
			expect(observation.along).toBeFinite()
			expect(observation.lateral).toBeFinite()
			expect(observation.relativeSpeed).toBeFinite()
		end)

		t.it("knows when an officer is in position behind a car", function()
			local target = CFrame.lookAt(Vector3.new(0, 2, 0), Vector3.new(10, 2, 0))
			local velocity = Vector3.new(120, 0, 0)
			local function behind(position: any, facing: any): boolean
				return PursuitObserver.isBehind(CFrame.lookAt(position, position + facing), target, velocity, 140, 0.3)
			end
			expect(behind(Vector3.new(-60, 2, 5), Vector3.new(1, 0, 0))).toBe(true)
			expect(behind(Vector3.new(-200, 2, 0), Vector3.new(1, 0, 0))).toBe(false) -- too far
			expect(behind(Vector3.new(60, 2, 0), Vector3.new(1, 0, 0))).toBe(false) -- in front
			expect(behind(Vector3.new(-60, 2, 0), Vector3.new(-1, 0, 0))).toBe(false) -- facing the other way
			expect(behind(Vector3.new(-60, 2, 0), Vector3.new(0, 0, 1))).toBe(false) -- crossing
		end)
	end)

	t.describe("close passes", function()
		local PursuitPasses, tracker

		t.beforeEach(function()
			PursuitPasses = env.require("ReplicatedStorage/Shared/Pursuit/PursuitPasses")
			tracker = PursuitPasses.new(PursuitConfig.Precision)
		end)

		-- Officer drives east along z = 0; one civilian sits at x = 300 in lane `side`.
		local function drive(speed: number, side: number, civilianSpeed: number?): { any }
			local found = {}
			local carSpeed = civilianSpeed or 100
			for step = 0, 60 do
				local now = step * 0.1
				local position = Vector3.new(speed * now, 2, 0)
				tracker:update(
					1,
					now,
					CFrame.lookAt(position, position + Vector3.new(1, 0, 0)),
					Vector3.new(speed, 0, 0),
					{
						{
							id = 7,
							position = Vector3.new(300 + carSpeed * now, 2, side),
							velocity = Vector3.new(carSpeed, 0, 0),
						},
					}
				)
				for _, pass in tracker:settle(now) do
					table.insert(found, pass)
				end
			end
			return found
		end

		t.it("pays a close pass one lane across and a precision pass tighter than that", function()
			local function only(passes, kind)
				expect(#passes).toBe(1)
				expect(passes[1].officer).toBe(1)
				expect(passes[1].car).toBe(7)
				expect(passes[1].kind).toBe(kind)
				return passes[1].gap
			end
			local wide = only(drive(230, 14), "close")
			tracker = PursuitPasses.new(PursuitConfig.Precision)
			expect(only(drive(230, -9), "precision")).toBeLessThan(wide)
		end)

		t.it("ignores wide passes, slow officers, non-overtakes and overlaps", function()
			expect(drive(230, 28)).toEqual({}) -- two lanes across
			tracker = PursuitPasses.new(PursuitConfig.Precision)
			expect(drive(110, 9)).toEqual({}) -- below the speed floor
			tracker = PursuitPasses.new(PursuitConfig.Precision)
			expect(drive(230, 9, 215)).toEqual({}) -- barely faster than the car
			tracker = PursuitPasses.new(PursuitConfig.Precision)
			expect(drive(230, 3)).toEqual({}) -- that is a collision, not a pass
		end)

		t.it("a contact inside the settle window cancels the pass", function()
			local settle = PursuitConfig.Precision.settleSeconds
			local found = {}
			for step = 0, 60 do
				local now = step * 0.1
				local position = Vector3.new(230 * now, 2, 0)
				tracker:update(
					1,
					now,
					CFrame.lookAt(position, position + Vector3.new(1, 0, 0)),
					Vector3.new(230, 0, 0),
					{
						{ id = 7, position = Vector3.new(300 + 100 * now, 2, 9), velocity = Vector3.new(100, 0, 0) },
					}
				)
				-- the pass happens at about 2.3 s; the crash is reported shortly after
				if math.abs(now - (2.4 + settle / 2)) < 0.05 then
					tracker:cancel(1)
				end
				for _, pass in tracker:settle(now) do
					table.insert(found, pass)
				end
			end
			expect(found).toEqual({})
		end)

		t.it("the same car does not pay the same officer twice in quick succession", function()
			local found = {}
			for lap = 0, 1 do
				for step = 0, 40 do
					local now = lap * 4.1 + step * 0.1
					local position = Vector3.new(230 * step * 0.1, 2, 0)
					tracker:update(
						1,
						now,
						CFrame.lookAt(position, position + Vector3.new(1, 0, 0)),
						Vector3.new(230, 0, 0),
						{
							{
								id = 7,
								position = Vector3.new(300 + 100 * step * 0.1, 2, 9),
								velocity = Vector3.new(100, 0, 0),
							},
						}
					)
					for _, pass in tracker:settle(now) do
						table.insert(found, pass)
					end
				end
			end
			expect(#found).toBe(1)
		end)
	end)

	t.describe("hud", function()
		t.it("is nil before a stop or pursuit and complete afterwards", function()
			local state = PursuitLogic.new({ difficulty = 1, topSpeed = 190, rng = Rng.new(1) })
			PursuitLogic.respond(state, 1)
			expect(PursuitLogic.hud(state, 1, 3)).toBeNil()

			local sim = newSim({ difficulty = 4 })
			sim:officer(1, PursuitSim.tail(45, 6))
			sim:start()
			sim:run(20)
			local hud = PursuitLogic.hud(sim.state, 1, 3)
			expect(hud.incidentId).toBe(3)
			expect(hud.phase).toBe("Pursuit")
			expect(hud.mode).toBe("pursuit")
			expect(hud.resolve).toBeBetween(0.6, 0.8)
			expect(hud.distance).toBeNear(math.sqrt(45 * 45 + 36), 1e-6)
			expect(hud.inContact).toBe(true)
			expect(hud.unitsInContact).toBe(1)
			expect(hud.gap).toBe(0)
			expect(hud.level).toBe(1)
			expect(hud.elapsed).toBeNear(20, 0.2)
			expect(hud.cleanScore).toBe(1)
			expect(hud.visual).toBe("solid")
			expect(hud.escapeTimer).toBeNil()
			expect(hud.suspectSpeed).toBeGreaterThan(100)
			expect(hud.focus).toBeGreaterThan(0.5)
			expect(hud.pulseCharge).toBe(1)
			expect(hud.dartReady).toBe(true)
			expect(PursuitLogic.hud(sim.state, 2, 3)).toBeNil() -- not attached
		end)

		t.it("packs into a small buffer and survives the round trip", function()
			local PursuitHudCodec = env.require("ReplicatedStorage/Shared/Pursuit/PursuitHudCodec")
			local sim = newSim({ difficulty = 4 })
			sim:officer(1, function(self: any): any
				return if self.time <= 5 then PursuitSim.tail(45)(self) else nil
			end)
			sim:start(3)
			sim:run(4)
			PursuitLogic.pulse(sim.state, 1)
			sim:run(0.5)
			local locking = PursuitLogic.hud(sim.state, 1, 77)
			expect(locking.pulseLock).toBeGreaterThan(0)
			sim:run(35.5) -- air-assisted search: every optional field is present
			expect(sim.state.visual).toBe("search")
			local hud = PursuitLogic.hud(sim.state, 1, 123456)
			hud.seq = 4321
			hud.toasts = {
				{ seq = 1, label = "PRECISION", credits = 40, xp = 20 },
				{ seq = 2, label = "CLOSE PASS", credits = 15, xp = 10 },
				{ seq = 3, label = "PRECISION", credits = 40, xp = 20 },
			}
			expect(hud.lastKnown).toBeTruthy()

			local packet = PursuitHudCodec.encode(hud)
			local size = buffer.len(packet)
			print(string.format("[measure] PursuitHud packet with three toasts: %d bytes", size))
			expect(size).toBeLessOrEqual(PursuitHudCodec.maxSize)
			expect(PursuitHudCodec.maxSize).toBeLessThan(200)

			local decoded = PursuitHudCodec.decode(packet)
			for key, value in hud do
				local got = decoded[key]
				if type(value) == "number" then
					expect(got).toBeNear(value, math.max(1e-3, math.abs(value) * 1e-4))
				elseif typeof(value) == "Vector3" then
					expect((got - value).Magnitude).toBeLessThan(0.01)
				elseif type(value) == "table" then
					expect(got).toEqual(value)
				else
					expect(got).toBe(value)
				end
			end
			-- optional fields stay absent
			expect(decoded.escapeTimer).toBeNil() -- the air unit is about to re-acquire
			expect(decoded.air).toBe("searching")
			expect(decoded.pulseLock).toBeNil()
			expect(PursuitHudCodec.decode(PursuitHudCodec.encode(locking)).pulseLock).toBeNear(locking.pulseLock, 1e-3)
		end)

		t.it("rejects packets that are not a HUD snapshot", function()
			local PursuitHudCodec = env.require("ReplicatedStorage/Shared/Pursuit/PursuitHudCodec")
			expect(PursuitHudCodec.decode(nil)).toBeNil()
			expect(PursuitHudCodec.decode({ resolve = 1 })).toBeNil()
			expect(PursuitHudCodec.decode(buffer.create(10))).toBeNil()
			expect(PursuitHudCodec.decode(buffer.create(120))).toBeNil() -- version 0
			local sim = newSim()
			sim:officer(1, PursuitSim.tail(40))
			sim:start()
			sim:run(1)
			local packet = PursuitHudCodec.encode(PursuitLogic.hud(sim.state, 1, 1))
			buffer.writeu8(packet, 15, 3) -- claims toasts it does not carry
			expect(PursuitHudCodec.decode(packet)).toBeNil()
			-- hostile numbers are clamped, never thrown on
			local odd = PursuitLogic.hud(sim.state, 1, 1)
			odd.resolve = 0 / 0
			odd.distance = math.huge
			odd.level = -5
			local safe = PursuitHudCodec.decode(PursuitHudCodec.encode(odd))
			expect(safe.resolve).toBe(0)
			expect(safe.distance).toBe(0)
			expect(safe.level).toBe(0)
		end)
	end)
end
