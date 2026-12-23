-- The lane plan of the expressway network (World/Map).

return function(t)
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Layout = env.require("ReplicatedStorage/Shared/World/Map/Layout")
	local MapPlan = env.require("ReplicatedStorage/Shared/World/Map/MapPlan")
	local RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
	local started = os.clock()
	local plan = MapPlan.generate(1)
	local took = os.clock() - started

	t.describe("the lane plan", function()
		t.it("is a valid graph in which every lane reaches every other", function()
			expect(took).toBeLessThan(2)
			expect(RoadGraph.validate(plan)).toEqual({})
		end)

		t.it("has smooth lanes: no kink and no step in height", function()
			local worst, where, steep, steepAt = 0, "", 0, ""
			for _, lane in plan.lanes do
				for index = 2, #lane.points do
					local b = lane.points[index] - lane.points[index - 1]
					local slope = math.abs(b.Y) / env.roblox.Vector3.new(b.X, 0, b.Z).Magnitude
					if slope > steep then
						steep, steepAt = slope, `{lane.roadName} lane {lane.id} point {index}`
					end
					if index > 2 then
						local a = lane.points[index - 1] - lane.points[index - 2]
						local turn = math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
						if turn > worst then
							worst, where = turn, `{lane.roadName} lane {lane.id} point {index}`
						end
					end
				end
			end
			expect(worst).toBeLessOrEqual(9)
			expect(steep).toBeLessOrEqual(0.07)
		end)

		t.it("starts players on the lot and keeps every spawn on a road or the lot", function()
			expect(plan.spawns[1].id).toBe("start")
			for _, spawn in plan.spawns do
				local p = spawn.cframe.Position
				if spawn.kind == "Highway" then
					local hit = plan and RoadGraph.new(plan):nearest(p, 40, spawn.cframe.LookVector)
					expect(hit).toBeTruthy()
				else
					local flat = env.roblox.Vector3.new(p.X - Layout.lot.centre.X, 0, p.Z - Layout.lot.centre.Z)
					expect(math.abs(flat:Dot(Layout.lot.forward))).toBeLessThan(Layout.lot.length / 2)
					expect(math.abs(flat:Dot(Layout.lot.right))).toBeLessThan(Layout.lot.depth / 2)
				end
			end
			expect(#Layout.list).toBe(3)
		end)

		t.it("leaves room beside every lane for a car that is pulled over", function()
			local Config = env.require("ReplicatedStorage/Shared/Config/TrafficConfig")
			local info = env.require("ReplicatedStorage/Shared/Traffic/TrafficLanes").build(RoadGraph.new(plan))
			local least = math.huge
			for id, lane in plan.lanes do
				if lane.right == nil then
					expect(lane.shoulder).toBeTruthy()
					-- the car's right side to the wall
					least = math.min(least, lane.width / 2 + lane.shoulder - info.shoulder[id] - 3.5)
					expect(info.shoulder[id]).toBeGreaterThan(6)
				end
			end
			expect(least).toBeGreaterOrEqual(0.3)
			expect(Config.Model.ShoulderOffset).toBe(11)
		end)

		t.it("keeps every lane short enough for the traffic snapshots", function()
			local graph = RoadGraph.new(plan)
			for id in plan.lanes do
				expect(graph:length(id)).toBeLessThan(12000)
			end
		end)

		t.it("marks the way into the start lot as private and nothing else", function()
			local names = {}
			for _, lane in plan.lanes do
				if lane.private then
					table.insert(names, lane.roadName)
				end
			end
			table.sort(names)
			expect(names).toEqual({ "Bay Route", "Patrol Yard", "Patrol Yard", "Patrol Yard" })
		end)
	end)
end
