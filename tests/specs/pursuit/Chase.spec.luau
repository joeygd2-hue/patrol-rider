-- Whole pursuits on the real map with real traffic and a simulated officer
-- (tests/sim/Chase.luau). A few seeds only: the full table is made with
-- tools/pursuit/chase.luau and kept in docs/reports/pursuit.md.

return function(t)
	local expect = t.expect

	t.it("suspects fight back, traffic stays whole, every chase ends", function()
		local env = t.newEnv({ side = "server" })
		local Chase = t.load("sim/Chase")
		local TrafficCheck = env.require("ReplicatedStorage/Shared/Traffic/TrafficCheck")
		local cases = {
			{ difficulty = 1, car = "sentinel", skill = "good" },
			{ difficulty = 3, car = "warden", skill = "good" },
			{ difficulty = 5, car = "vantor", skill = "average" },
		}
		for _, case in cases do
			local caught, moves, seconds = 0, 0, 0
			for seed = 1, 2 do
				local chase = Chase.new(env, {
					seed = seed,
					difficulty = case.difficulty,
					car = case.car,
					skill = case.skill,
				})
				local step = chase.step
				local samples = 0
				chase.step = function(self: any, index: number)
					step(self, index)
					samples += 1
					if samples % 10 == 0 then
						expect(TrafficCheck.overlaps(self.model)).toBe(0)
					end
				end
				chase:run(600)
				expect(chase.PursuitLogic.isActive(chase.state)).toBe(false)
				caught += if chase.state.outcome == "arrested" then 1 else 0
				moves += chase.state.driver.moves
				seconds += chase.time
			end
			expect(moves).toBeGreaterThan(3)
			expect(seconds / 2).toBeBetween(40, 420)
			print(
				string.format(
					"[measure] chase D%d %s, %s officer: %d of 2 caught, %.0f s, %.1f moves",
					case.difficulty,
					case.car,
					case.skill,
					caught,
					seconds / 2,
					moves / 2
				)
			)
		end
	end)
end
