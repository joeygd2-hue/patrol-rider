-- HighwayRun: the arithmetic of a highway run, without a server.

return function(t)
	local expect = t.expect
	local env, HighwayRun, Config, Units

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		HighwayRun = env.require("ReplicatedStorage/Shared/Highway/HighwayRun")
		Config = env.require("ReplicatedStorage/Shared/Config/HighwayConfig")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
	end)

	t.it("pays more for speed, for a smaller gap, for a longer combo and for lights and siren", function()
		local fast, slow = Units.fromMph(160), Units.fromMph(80)
		local function first(gap, speed, code3)
			return HighwayRun.pass(HighwayRun.new(), gap, speed, code3)
		end
		expect(first(12, fast, false)).toBeGreaterThan(first(12, slow, false) * 2)
		expect(first(7, fast, false)).toBeGreaterThan(first(12, fast, false) * 1.5)
		expect(first(12, fast, true)).toBeNear(first(12, fast, false) * Config.CODE3, 1)
		local run = HighwayRun.new()
		local before = HighwayRun.pass(run, 12, fast, false)
		for _ = 1, 20 do
			HighwayRun.pass(run, 12, fast, false)
		end
		expect(HighwayRun.pass(run, 12, fast, false)).toBeGreaterThan(before * 2.5)
	end)

	t.it("shows factors that never leave their limits", function()
		expect(HighwayRun.speedFactor(0)).toBe(1)
		expect(HighwayRun.speedFactor(Units.fromMph(135))).toBeBetween(6, 9)
		expect(HighwayRun.speedFactor(1e6)).toBe(Config.Speed.max)
		expect(HighwayRun.gapFactor(50)).toBe(1)
		expect(HighwayRun.gapFactor(0)).toBe(Config.Close.max)
		expect(HighwayRun.comboFactor(0)).toBe(1)
		expect(HighwayRun.comboFactor(1e9)).toBe(Config.Combo.max)
	end)

	t.it("ends well without a pass for a while or when the car slows down, not before", function()
		local fast = Units.fromMph(120)
		local run = HighwayRun.new()
		expect(HighwayRun.step(run, 60, fast)).toBeNil() -- nothing to end
		HighwayRun.pass(run, 12, fast, false)
		expect(HighwayRun.step(run, Config.Run.hold - 0.5, fast)).toBeNil()
		HighwayRun.pass(run, 12, fast, false) -- the clock starts again
		expect(HighwayRun.step(run, Config.Run.hold - 0.5, fast)).toBeNil()
		expect(HighwayRun.view(run, fast, false).hold).toBeLessThan(0.1)
		expect(HighwayRun.step(run, 0.6, fast)).toBe("banked")
		HighwayRun.reset(run)
		expect(HighwayRun.active(run)).toBe(false)
		HighwayRun.pass(run, 12, fast, false)
		expect(HighwayRun.step(run, 1, 10)).toBeNil()
		expect(HighwayRun.step(run, 1, fast)).toBeNil() -- one short braking is fine
		expect(HighwayRun.step(run, 1, 10)).toBeNil()
		expect(HighwayRun.step(run, 2.1, 10)).toBe("banked")
	end)

	t.it("pays by the root of the points, half after a crash, never above the cap", function()
		local credits, xp = HighwayRun.pay(90000, false)
		expect(credits).toBe(600)
		expect(xp).toBe(75)
		expect((HighwayRun.pay(90000, true))).toBe(300)
		local most, mostXp = HighwayRun.pay(1e15, false)
		expect(most).toBe(Config.Pay.maxCredits)
		expect(mostXp).toBe(Config.Pay.maxXp)
		expect((HighwayRun.pay(0, false))).toBe(0)
	end)
end
