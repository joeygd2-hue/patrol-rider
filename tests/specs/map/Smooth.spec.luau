-- The road surface as the wheels meet it: every lane of the network is walked
-- with rays straight down onto the server's own parts. No hole under a wheel,
-- no step and no kink a driver would feel (the bumps at the joints were the
-- top complaint about a reference game). tools/vehicle/roadscan.luau prints
-- the places, sampled more finely.

return function(t)
	local expect = t.expect
	local GAP = 6.5 -- studs between two samples

	t.it("has road under every lane, without steps or kinks", function()
		local env = t.newEnv({ side = "server" })
		local HighSpeed = t.load("sim/HighSpeed")
		local scene, graph = HighSpeed.network(env, t.load("sim/RoadScene"))
		local walked, holes, step, kink = 0, 0, 0, 0
		for id, lane in graph.plan.lanes do
			if lane.private then
				continue -- the way across the start lot, which Staging lays
			end
			local length = graph:length(id)
			walked += length
			-- pairs of samples 0.5 studs apart: a step is height the lane's own
			-- slope does not explain
			local side = if id % 2 == 0 then 3 else -3
			local lastY: number?, lastSlope: number? = nil, nil
			for s = 1, length - 2, GAP do
				local a = graph:sampleCFrame(id, s, side).Position
				local b = graph:sampleCFrame(id, s + 0.5, side).Position
				local ya, yb = scene:ground(a.X, a.Z, a.Y + 6), scene:ground(b.X, b.Z, b.Y + 6)
				if ya < a.Y - 1 or yb < b.Y - 1 then
					holes += 1
					lastY, lastSlope = nil, nil
					continue
				end
				step = math.max(step, math.abs((yb - ya) - (b.Y - a.Y)))
				local slope = if lastY then (ya - lastY) / GAP else nil
				if slope and lastSlope then
					kink = math.max(kink, math.abs(slope - lastSlope))
				end
				lastY, lastSlope = ya, slope
			end
		end
		print(
			string.format(
				"[measure] %.0f studs of lane: %d holes, worst step %.3f studs, worst slope change %.2f %%",
				walked,
				holes,
				step,
				kink * 100
			)
		)
		expect(walked).toBeGreaterThan(600000)
		expect(holes).toBe(0)
		expect(step).toBeLessThan(0.06)
		expect(kink).toBeLessThan(0.03)
	end)
end
