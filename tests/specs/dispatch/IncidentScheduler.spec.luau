-- IncidentScheduler (call / ambient timing, server limits) and the pure
-- IncidentView translations.

return function(t)
	local expect = t.expect
	local env, IncidentScheduler, IncidentView, PursuitConfig, Rng, DispatchComposer

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		IncidentScheduler = env.require("ReplicatedStorage/Shared/Pursuit/IncidentScheduler")
		IncidentView = env.require("ReplicatedStorage/Shared/Pursuit/IncidentView")
		PursuitConfig = env.require("ReplicatedStorage/Shared/Config/PursuitConfig")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
		DispatchComposer = env.require("ReplicatedStorage/Shared/Dispatch/DispatchComposer")
	end)

	t.describe("IncidentScheduler", function()
		t.it("offers the first call sooner, then every 90-180 s", function()
			local settings = PursuitConfig.Schedule
			local scheduler = IncidentScheduler.new(settings, Rng.new(4))
			for id = 1, 50 do
				scheduler:add(id, 100)
				local first = scheduler:nextCallAt(id) - 100
				expect(first).toBeBetween(settings.firstCall[1], settings.firstCall[2])
				expect(scheduler:callDue(id, 100 + first - 0.01)).toBe(false)
				expect(scheduler:callDue(id, 100 + first)).toBe(true)
				scheduler:offered(id, 200)
				expect(scheduler:nextCallAt(id) - 200).toBeBetween(settings.callInterval[1], settings.callInterval[2])
			end
		end)

		t.it("lets Request call force a call at most every 20 s", function()
			local scheduler = IncidentScheduler.new(PursuitConfig.Schedule, Rng.new(1))
			scheduler:add(9, 0)
			local ok = scheduler:request(9, 1)
			expect(ok).toBe(true)
			expect(scheduler:callDue(9, 1)).toBe(true)
			scheduler:offered(9, 1)
			local again, wait = scheduler:request(9, 11)
			expect(again).toBe(false)
			expect(wait).toBeNear(10, 1e-6)
			expect((scheduler:request(9, 21))).toBe(true)
			expect((scheduler:request(77, 21))).toBe(false) -- unknown officer
		end)

		t.it("keeps a 45 s gap after an ambient violation", function()
			local scheduler = IncidentScheduler.new(PursuitConfig.Schedule, Rng.new(1))
			scheduler:add(3, 0)
			expect(scheduler:ambientReady(3, 0)).toBe(true)
			scheduler:ambientEnded(3, 10)
			expect(scheduler:ambientReady(3, 54)).toBe(false)
			expect(scheduler:ambientReady(3, 55)).toBe(true)
			scheduler:remove(3)
			expect(scheduler:ambientReady(3, 100)).toBe(false)
		end)

		t.it("scales the server-wide limits with the player count", function()
			expect(IncidentScheduler.maxActive(1)).toBe(2)
			expect(IncidentScheduler.maxActive(8)).toBe(6)
			expect(IncidentScheduler.maxOpenCalls(1)).toBe(1)
			expect(IncidentScheduler.maxOpenCalls(4)).toBe(1)
			expect(IncidentScheduler.maxOpenCalls(9)).toBe(2)
		end)
	end)

	t.describe("IncidentView", function()
		t.it("voices every asset and only known update kinds", function()
			local known = {}
			for _, kind in DispatchComposer.updateKinds do
				known[kind] = true
			end
			for _, asset in
				{
					"ai_unit_enroute",
					"ai_unit",
					"air_enroute",
					"air",
					"air_hold",
					"air_reacquire",
					"roadblock_set",
					"roadblock_hit",
					"strip_set",
					"strip_hit",
				}
			do
				local radio = IncidentView.radio({ kind = "asset", asset = asset })
				expect(radio).toBeTruthy()
				expect(known[radio.kind]).toBe(true)
			end
			for _, kind in
				{
					"pursuit_started",
					"level",
					"first_contact",
					"visual_lost",
					"arrest_open",
					"stopping",
					"bolted",
				}
			do
				local radio = IncidentView.radio({ kind = kind })
				expect(radio.form).toBe("update")
				expect(known[radio.kind]).toBe(true)
			end
			for _, kind in { "stop_complied", "stop_fled", "stop_abandoned" } do
				local radio = IncidentView.radio({ kind = kind })
				expect(radio.form).toBe("stop")
				expect(table.find(DispatchComposer.stopOutcomes, radio.kind)).toBeTruthy()
			end
			expect(IncidentView.radio({ kind = "stop_done", label = "citation" }).kind).toBe("citation")
			-- silent ones
			expect(IncidentView.radio({ kind = "toast" })).toBeNil()
			expect(IncidentView.radio({ kind = "visual_regained", value = 0 })).toBeNil()
			expect(IncidentView.radio({ kind = "resolve_step", value = 1 })).toBeNil()
		end)

		t.it("maps every outcome to a replicated result and a Code 4 phrase", function()
			for outcome, expected in
				{
					arrested = { "resolved", "custody" },
					warning = { "resolved", "stop" },
					citation = { "resolved", "stop" },
					escaped = { "escaped", "lost" },
					abandoned = { "expired", "cancelled" },
					cancelled = { "cancelled", "cancelled" },
				}
			do
				local result, phrase = IncidentView.result(outcome)
				expect(result).toBe(expected[1])
				expect(phrase).toBe(expected[2])
				expect(table.find(DispatchComposer.clearResults, phrase)).toBeTruthy()
			end
		end)
	end)
end
