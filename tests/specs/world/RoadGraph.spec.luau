-- RoadGraph queries on the ring fixture.

return function(t)
	local expect = t.expect
	local env, RoadGraph, FixturePlans, Vector3

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
		FixturePlans = env.require("ReplicatedStorage/Shared/World/FixturePlans")
		Vector3 = env.roblox.Vector3
	end)

	t.describe("ring fixture", function()
		t.it("is a valid, strongly connected lane graph", function()
			local plan = FixturePlans.ring()
			expect(#plan.lanes).toBe(16)
			expect(RoadGraph.validate(plan)).toEqual({})
		end)

		t.it("validation reports broken plans", function()
			local plan = FixturePlans.ring()
			plan.lanes[3].next = {}
			plan.lanes[5].next = { 99 }
			plan.lanes[1].signalId = 7
			local problems = table.concat(RoadGraph.validate(plan), "\n")
			expect(problems).toContain("dead end")
			expect(problems).toContain("missing successor")
			expect(problems).toContain("signal is missing")
		end)

		t.it("validation detects a graph that is not strongly connected", function()
			local plan = FixturePlans.ring()
			for _, lane in plan.lanes do
				lane.left = nil
				lane.right = nil
			end
			-- the inner loop (even ids) is now unreachable from lane 1
			local problems = table.concat(RoadGraph.validate(plan), "\n")
			expect(problems).toContain("not strongly connected")
			expect(problems).toContain("is not reachable from lane 1")
		end)
	end)

	t.describe("sampling", function()
		t.it("samples position and direction along a lane", function()
			local graph = RoadGraph.new(FixturePlans.ring({ width = 1200, height = 800, cornerRadius = 60 }))
			-- lane 1: outer lane of the north side, heading east at z = -400
			expect(graph:length(1)).toBeNear(1080, 1e-6)
			local start, direction = graph:sample(1, 0)
			expect(start.X).toBeNear(-540, 1e-6)
			expect(start.Z).toBeNear(-400, 1e-6)
			expect(direction.X).toBeNear(1, 1e-6)
			local middle = graph:sample(1, 540)
			expect(middle.X).toBeNear(0, 1e-6)
			local clamped = graph:sample(1, 99999)
			expect(clamped.X).toBeNear(540, 1e-6)
		end)

		t.it("offsets to the right of travel and faces along the lane", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local cframe = graph:sampleCFrame(1, 100, 14)
			-- heading east, right is south (+Z): the inner lane
			expect(cframe.Position.Z).toBeNear(-400 + 14, 1e-6)
			expect(cframe.LookVector.X).toBeNear(1, 1e-6)
		end)

		t.it("corner arcs are smooth quarter turns of the expected length", function()
			local graph = RoadGraph.new(FixturePlans.ring({ cornerRadius = 60 }))
			-- outer NE corner: radius 60 quarter arc approximated by 6 chords
			expect(graph:length(9)).toBeBetween(93, 94.3)
			local _, entering = graph:sample(9, 0)
			local _, leaving = graph:sample(9, graph:length(9))
			expect(entering.X).toBeGreaterThan(0.9)
			expect(leaving.Z).toBeGreaterThan(0.9)
		end)
	end)

	t.describe("nearest", function()
		t.it("finds the lane, distance along it and signed lateral offset", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local hit = graph:nearest(Vector3.new(100, 0, -397))
			expect(hit.laneId).toBe(1)
			expect(hit.s).toBeNear(640, 1e-6)
			expect(hit.lateral).toBeNear(3, 1e-6) -- 3 studs right (south) of the centre line
			expect(hit.distance).toBeNear(3, 1e-6)
			local inner = graph:nearest(Vector3.new(100, 0, -385))
			expect(inner.laneId).toBe(2)
			expect(inner.lateral).toBeNear(1, 1e-6)
		end)

		t.it("returns nil beyond the search distance and ignores other levels", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			expect(graph:nearest(Vector3.new(0, 0, 0), 60)).toBeNil()
			expect(graph:nearest(Vector3.new(100, 40, -400), 60)).toBeNil()
			expect(graph:nearest(Vector3.new(100, 8, -400), 60)).toBeTruthy()
		end)

		t.it("prefers a lane aligned with the travel direction", function()
			local plan = FixturePlans.ring()
			-- turn the inner north lane into an opposing (west-bound) lane
			local reversed = {}
			for index = #plan.lanes[2].points, 1, -1 do
				table.insert(reversed, plan.lanes[2].points[index])
			end
			plan.lanes[2].points = reversed
			local graph = RoadGraph.new(plan)
			-- 6 studs from lane 1 (east-bound), 8 studs from lane 2 (west-bound)
			local point = Vector3.new(0, 0, -394)
			expect(graph:nearest(point, 60).laneId).toBe(1)
			expect(graph:nearest(point, 60, Vector3.new(1, 0, 0)).laneId).toBe(1)
			expect(graph:nearest(point, 60, Vector3.new(-1, 0, 0)).laneId).toBe(2)
		end)
	end)

	t.describe("advance and neighbours", function()
		t.it("walks through successors and loops the ring", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local laneId, s, ended = graph:advance(1, 1000, 100)
			expect(laneId).toBe(9) -- NE corner connector
			expect(s).toBeNear(20, 1e-6)
			expect(ended).toBe(false)
			local total = 0
			for _, id in { 1, 9, 3, 11, 5, 13, 7, 15 } do
				total += graph:length(id)
			end
			local lapLane, lapS = graph:advance(1, 5, total)
			expect(lapLane).toBe(1)
			expect(lapS).toBeNear(5, 1e-6)
		end)

		t.it("stops at a dead end", function()
			local plan = FixturePlans.ring()
			plan.lanes[9].next = {}
			local graph = RoadGraph.new(plan)
			local laneId, s, ended = graph:advance(1, 0, 5000)
			expect(laneId).toBe(9)
			expect(s).toBeNear(graph:length(9), 1e-6)
			expect(ended).toBe(true)
		end)

		t.it("maps a position onto a side-by-side lane proportionally", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			expect(graph:mapToNeighbour(1, 540, 2)).toBeNear(540, 1e-6)
			local onInnerArc = graph:mapToNeighbour(9, graph:length(9) / 2, 10)
			expect(onInnerArc).toBeNear(graph:length(10) / 2, 1e-6)
		end)
	end)

	t.describe("routing", function()
		t.it("finds the shortest-time path including a lane change", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local path = graph:route(1, 5)
			expect(path[1]).toBe(1)
			expect(path[#path]).toBe(5)
			expect(path).toEqual({ 1, 9, 3, 11, 5 })
			local toInner = graph:route(1, 6)
			expect(toInner[#toInner]).toBe(6)
			expect(graph:routeLength(toInner)).toBeGreaterThan(1000)
			-- route to the lane right beside you is just a lane change
			expect(graph:route(1, 2)).toEqual({ 1, 2 })
			expect(graph:routeLength({ 1, 2 })).toBeNear(graph:length(1), 1e-6)
		end)

		t.it("returns nil when unreachable", function()
			local plan = FixturePlans.ring()
			for _, lane in plan.lanes do
				lane.left = nil
				lane.right = nil
			end
			plan.lanes[15].next = {} -- outer loop can no longer return to lane 1
			local graph = RoadGraph.new(plan)
			expect(graph:route(3, 1)).toBeNil()
			expect(graph:route(1, 2)).toBeNil()
		end)
	end)

	t.describe("signals", function()
		t.it("cycles green, yellow, red for the active group", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			-- groups = 2, green 10, yellow 3, allRed 1 -> slot 14 s, cycle 28 s
			expect(graph:signalState(1, 1, 0)).toBe("green")
			expect(graph:signalState(1, 1, 9.9)).toBe("green")
			expect(graph:signalState(1, 1, 10.1)).toBe("yellow")
			expect(graph:signalState(1, 1, 13.5)).toBe("red")
			expect(graph:signalState(1, 1, 20)).toBe("red")
			expect(graph:signalState(1, 2, 0)).toBe("red")
			expect(graph:signalState(1, 2, 15)).toBe("green")
			expect(graph:signalState(1, 1, 28)).toBe("green")
			-- never both green
			for time = 0, 56, 0.5 do
				local a, b = graph:signalState(1, 1, time), graph:signalState(1, 2, time)
				expect(a == "green" and b ~= "red").toBe(false)
				expect(b == "green" and a ~= "red").toBe(false)
			end
		end)

		t.it("reports the controlling signal per lane", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			expect(graph:laneSignal(1, 20)).toBe("red")
			expect(graph:laneSignal(3, 20)).toBe("green") -- uncontrolled
		end)
	end)

	t.describe("naming", function()
		t.it("describes a position for dispatch", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local where = graph:describe(Vector3.new(400, 0, -398))
			expect(where.road).toBe("Ring Road")
			expect(where.cross).toBe("Test Avenue")
			expect(where.district).toBe("Test Grounds")
			expect(where.heading).toBe("eastbound")
			local south = graph:describe(Vector3.new(0, 0, 400))
			expect(south.heading).toBe("westbound")
			expect(south.cross).toBeNil()
		end)

		t.it("names headings with north as -Z", function()
			expect(RoadGraph.headingName(Vector3.new(0, 0, -1))).toBe("northbound")
			expect(RoadGraph.headingName(Vector3.new(0, 0, 1))).toBe("southbound")
			expect(RoadGraph.headingName(Vector3.new(1, 0, 0.2))).toBe("eastbound")
			expect(RoadGraph.headingName(Vector3.new(-1, 0, 0))).toBe("westbound")
		end)
	end)

	t.describe("randomLane", function()
		t.it("picks ordinary lanes roughly in proportion to length and honours predicates", function()
			local graph = RoadGraph.new(FixturePlans.ring())
			local counts = {}
			for index = 0, 999 do
				local laneId = graph:randomLane(index / 1000)
				expect(graph:lane(laneId).connector).toBe(false)
				counts[laneId] = (counts[laneId] or 0) + 1
			end
			-- north/south sides (1080 long) are picked more than east/west (680 long)
			expect(counts[1]).toBeGreaterThan(counts[3])
			local only = graph:randomLane(0.37, function(lane)
				return lane.id == 7
			end)
			expect(only).toBe(7)
			expect(graph:randomLane(0.5, function()
				return false
			end)).toBeNil()
		end)
	end)
end
