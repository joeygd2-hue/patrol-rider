-- The patrol staging area: every player's first view of the city.

return function(t)
	local expect = t.expect
	local shared

	local function city()
		if not shared then
			local env = t.newEnv({ side = "server" })
			local function need(path)
				return env.require("ReplicatedStorage/Shared/" .. path)
			end
			shared = {
				env = env,
				plan = need("World/WorldData").get().plan,
				Staging = need("World/Build/Staging"),
				ST = need("Config/WorldConfig").Staging,
			}
			for _, block in shared.plan.blocks do
				if block.kind == "Staging" then
					shared.block = block
				end
			end
		end
		return shared
	end

	local function onPad(w, cframe)
		local pad = w.env.roblox.CFrame.new(w.block.center) * w.env.roblox.CFrame.Angles(0, w.block.rotation, 0)
		return pad:PointToObjectSpace(cframe.Position), pad:VectorToObjectSpace(cframe.LookVector)
	end

	t.it("has a bay for most of a full server, all on the pad, none in another's way", function()
		local w = city()
		local starts = w.Staging.starts(w.block)
		expect(#starts).toBe(w.ST.starts.rows * w.ST.starts.count)
		expect(#starts).toBeGreaterOrEqual(16)
		for i, start in starts do
			local at, look = onPad(w, start)
			expect(math.abs(at.X) + 11).toBeLessThan(w.ST.length / 2)
			expect(math.abs(at.Z) + 5).toBeLessThan(w.ST.depth / 2)
			expect(look.X).toBeGreaterThan(0.9) -- with the traffic
			expect(look.Z).toBeLessThan(-0.1) -- a little toward the road: nobody is boxed in
			for j = i + 1, #starts do
				local offset = start:PointToObjectSpace(starts[j].Position)
				expect(math.abs(offset.X) > 8.5 or math.abs(offset.Z) > 22).toBe(true)
			end
		end
	end)

	t.it("shows the menu's car clear of the bays, the parked cruisers and the waiting players", function()
		local w = city()
		local show, home = w.Staging.show(w.plan), w.Staging.home(w.plan)
		local at = onPad(w, show)
		expect(math.abs(at.X)).toBeLessThan(w.ST.length / 2)
		for _, start in w.Staging.starts(w.block) do
			expect((start.Position - show.Position).Magnitude).toBeGreaterThan(12)
		end
		-- parked cruisers stand ahead of the first bay's driver and behind the car
		for _, stall in w.ST.stalls.parked do
			local x = w.ST.stalls.from + (stall - 0.5) * w.ST.stalls.width
			expect(x).toBeGreaterThan(w.ST.show.along + 14)
			expect(x).toBeLessThan(w.ST.length / 2)
		end
		-- characters wait behind the menu camera, so they never stand in its picture
		local MenuSide = 15 + 6 -- studs from the car to the camera, and some
		expect(onPad(w, home).X).toBeLessThan(at.X - MenuSide)
		expect(math.abs(onPad(w, home).Z)).toBeLessThan(w.ST.depth / 2 - 4)
	end)

	t.it("opens onto the road: no rail, wall or marker post between the pad and the lanes", function()
		local w = city()
		local RoadMath = w.env.require("ReplicatedStorage/Shared/World/Build/RoadMath")
		local cells = RoadMath.classCells(w.plan, "Ramp")
		local WorldConfig = w.env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local pad = w.env.roblox.CFrame.new(w.block.center) * w.env.roblox.CFrame.Angles(0, w.block.rotation, 0)
		local checked = 0
		for _, road in w.plan.roads do
			if road.class == "Highway" and road.lanesPerDirection == WorldConfig.Highway.lanes then
				for _, run in RoadMath.runs(road.points, 0.6) do
					local a, b = run.a, run.b
					local direction = (b - a).Unit
					for _, span in RoadMath.guardrailSpans(a, b, road.width / 2, cells) do
						for s = span[1], span[2], 4 do
							local rail = a + direction * s + RoadMath.rightOf(a, b) * (road.width / 2)
							local p = pad:PointToObjectSpace(rail)
							if math.abs(p.Z) < w.ST.depth / 2 + 14 then
								checked += 1
								-- the pad itself is open; a rail may start at the thin end of a taper
								expect(math.abs(p.X)).toBeGreaterThan(w.ST.length / 2)
							end
						end
					end
				end
			end
		end
		print(string.format("%d rail samples beside the staging area", checked))
		expect(checked).toBeGreaterThan(0)
	end)
end
