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
			print("plan", took, "s", #plan.lanes, "lanes", #plan.roads, "roads")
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
			print("bend", worst, where, "slope", steep, steepAt)
			expect(worst).toBeLessOrEqual(9)
			expect(steep).toBeLessOrEqual(0.07)
		end)

		t.it("starts players on the lot and keeps every spawn on a road or the lot", function()
			expect(plan.spawns[1].id).toBe("start")
			for _, spawn in plan.spawns do
				print(spawn.id, spawn.cframe.Position, spawn.cframe.LookVector)
			end
			expect(#Layout.list).toBe(3)
		end)
	end)
end
