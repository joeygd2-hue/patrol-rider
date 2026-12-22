-- CityPlan: the generated Meridian City plan satisfies the world contract.

return function(t)
	local expect = t.expect
	local SEED = 20261221

	-- The plan is pure data, so it is generated once and shared by the tests.
	local cache = nil
	local function world()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local CityPlan = env.require("ReplicatedStorage/Shared/World/CityPlan")
		local RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local Units = env.require("ReplicatedStorage/Shared/Core/Units")
		local started = os.clock()
		local plan = CityPlan.generate(SEED)
		local elapsed = os.clock() - started
		cache = {
			env = env,
			CityPlan = CityPlan,
			RoadGraph = RoadGraph,
			WorldConfig = WorldConfig,
			Units = Units,
			plan = plan,
			graph = RoadGraph.new(plan),
			elapsed = elapsed,
			Vector3 = env.roblox.Vector3,
		}
		return cache
	end

	local function round(n)
		return math.floor(n * 100 + 0.5)
	end

	-- Canonical text of everything in a plan (order-sensitive).
	local function serialize(plan)
		local parts = {}
		local function add(...)
			for index = 1, select("#", ...) do
				table.insert(parts, tostring((select(index, ...))))
			end
		end
		local function vec(v)
			add(round(v.X), round(v.Y), round(v.Z))
		end
		for _, lane in plan.lanes do
			add("L", lane.id, lane.roadId, lane.class, lane.width, round(lane.speedLimit), lane.roadName, lane.district)
			add(lane.left, lane.right, lane.connector, lane.turn, lane.control, lane.signalId, lane.signalGroup)
			add(lane.elevated, lane.tunnel, table.concat(lane.next, ","))
			for _, point in lane.points do
				vec(point)
			end
		end
		for _, road in plan.roads do
			add("R", road.id, road.name, road.class, road.width, road.lanesPerDirection, road.oneWay, #road.points)
			add(table.concat(road.laneIds, ","))
		end
		for _, signal in plan.signals do
			add("S", signal.id, signal.groups, signal.green, signal.yellow, signal.allRed, round(signal.offset))
		end
		for _, intersection in plan.intersections do
			add(
				"I",
				intersection.id,
				intersection.radius,
				table.concat(intersection.roadNames, "/"),
				intersection.signalId
			)
			vec(intersection.position)
		end
		for _, block in plan.blocks do
			add("B", block.id, block.kind, block.district, round(block.rotation))
			vec(block.center)
			vec(block.size)
		end
		for _, poi in plan.pois do
			add("P", poi.id, poi.kind, poi.name, poi.district)
			vec(poi.cframe.Position)
		end
		for _, spawn in plan.spawns do
			add("W", spawn.id, spawn.kind)
			vec(spawn.cframe.Position)
			vec(spawn.cframe.LookVector)
		end
		return table.concat(parts, "|")
	end

	t.describe("validity and determinism", function()
		t.it("passes RoadGraph.validate", function()
			local w = world()
			expect(w.RoadGraph.validate(w.plan)).toEqual({})
		end)

		t.it("is identical for the same seed and still valid for another seed", function()
			local w = world()
			local again = w.CityPlan.generate(SEED)
			expect(serialize(again) == serialize(w.plan)).toBe(true)
			local other = w.CityPlan.generate(SEED + 1)
			expect(w.RoadGraph.validate(other)).toEqual({})
			expect(#other.lanes).toBe(#w.plan.lanes)
			expect(serialize(other) == serialize(w.plan)).toBe(false)
		end)

		t.it("generates well under a second and stays well under 3,000 lanes", function()
			local w = world()
			-- measured again now that modules are loaded
			local started = os.clock()
			w.CityPlan.generate(SEED)
			local elapsed = os.clock() - started
			print(
				string.format(
					"CityPlan.generate: %.3f s (first call %.3f s), %d lanes",
					elapsed,
					w.elapsed,
					#w.plan.lanes
				)
			)
			expect(elapsed).toBeLessThan(0.5)
			expect(#w.plan.lanes).toBeLessThan(2200)
		end)

		t.it("has dense ids and fills names, districts and road membership", function()
			local plan = world().plan
			for index, road in plan.roads do
				expect(road.id).toBe(index)
				for _, laneId in road.laneIds do
					expect(plan.lanes[laneId].roadId).toBe(index)
				end
			end
			for _, lane in plan.lanes do
				expect(lane.roadName ~= "").toBe(true)
				expect(lane.district ~= "").toBe(true)
				if not lane.connector then
					expect(lane.roadId).toBeGreaterThan(0)
				end
			end
			for _, block in plan.blocks do
				expect(block.size.X).toBeGreaterThan(0)
				expect(block.size.Z).toBeGreaterThan(0)
			end
		end)
	end)

	t.describe("geometry", function()
		t.it("never puts opposite-direction lanes closer than a lane width", function()
			local w = world()
			local plan = w.plan
			local width = w.WorldConfig.LaneWidth
			local CELL = 32
			local samples = {}
			local cells = {}
			for _, lane in plan.lanes do
				if lane.connector then
					continue
				end
				local points = lane.points
				for index = 2, #points do
					local a, b = points[index - 1], points[index]
					local length = (b - a).Magnitude
					local direction = (b - a) / length
					local steps = math.max(1, math.ceil(length / 8))
					for step = 0, steps do
						local p = a + (b - a) * (step / steps)
						table.insert(samples, { lane = lane.id, p = p, d = direction })
						local key = math.floor(p.X / CELL) * 100000 + math.floor(p.Z / CELL)
						cells[key] = cells[key] or {}
						table.insert(cells[key], #samples)
					end
				end
			end
			local violations, closest = 0, math.huge
			local example = nil
			for _, sample in samples do
				local cx, cz = math.floor(sample.p.X / CELL), math.floor(sample.p.Z / CELL)
				for dx = -1, 1 do
					for dz = -1, 1 do
						local bucket = cells[(cx + dx) * 100000 + (cz + dz)]
						if bucket then
							for _, otherIndex in bucket do
								local other = samples[otherIndex]
								if other.lane ~= sample.lane and math.abs(other.p.Y - sample.p.Y) < 8 then
									local dot = other.d.X * sample.d.X + other.d.Z * sample.d.Z
									if dot < -0.5 then
										local gap =
											math.sqrt((other.p.X - sample.p.X) ^ 2 + (other.p.Z - sample.p.Z) ^ 2)
										closest = math.min(closest, gap)
										if gap < width - 0.01 then
											violations += 1
											example = example
												or string.format(
													"lanes %d/%d at %s",
													sample.lane,
													other.lane,
													tostring(sample.p)
												)
										end
									end
								end
							end
						end
					end
				end
			end
			print(string.format("closest opposing lanes: %.2f studs (%d samples)", closest, #samples))
			expect(example).toBeNil()
			expect(violations).toBe(0)
		end)

		t.it("puts every spawn on a lane, facing its travel direction, the staging area first", function()
			local w = world()
			local plan, graph = w.plan, w.graph
			expect(plan.spawns[1].id).toBe("start")
			expect(plan.spawns[1].kind).toBe("Staging")
			local kinds = {}
			for _, spawn in plan.spawns do
				kinds[spawn.kind] = (kinds[spawn.kind] or 0) + 1
				if spawn.kind == "Staging" then
					continue -- in the motor pool yard (Staging.spec)
				end
				local position = spawn.cframe.Position
				local look = spawn.cframe.LookVector
				local reach = w.WorldConfig.LaneWidth
				local hit = graph:nearest(position, 60, look)
				expect(hit).toBeTruthy()
				local lanePoint, direction = graph:sample(hit.laneId, hit.s)
				expect(hit.distance).toBeLessOrEqual(reach)
				expect(direction.X * look.X + direction.Z * look.Z).toBeGreaterThan(0.95)
				expect(math.abs(lanePoint.Y - position.Y)).toBeLessThan(0.5)
			end
			local starts = w.WorldConfig.Staging.starts
			expect(kinds.Staging).toBe(starts.count)
			expect(kinds.HQ).toBeGreaterOrEqual(4)
			expect(kinds.Highway).toBeGreaterOrEqual(4)
			expect(kinds.TestTrack).toBe(1)
			expect(kinds.Substation).toBe(1)
		end)
	end)

	t.describe("connectivity", function()
		t.it("reaches every POI and spawn from the staging area and back", function()
			local w = world()
			local plan, graph = w.plan, w.graph
			-- the way out of the yard: the strip beside the road
			local Staging = w.env.require("ReplicatedStorage/Shared/World/Build/Staging")
			local out = Staging.exit(Staging.find(plan))
			local home = graph:nearest(out.Position, 60, out.LookVector).laneId
			local targets = {}
			for _, poi in plan.pois do
				local hit = graph:nearest(poi.cframe.Position, 160)
				expect(hit).toBeTruthy()
				table.insert(targets, { name = poi.name, lane = hit.laneId })
			end
			for _, spawn in plan.spawns do
				if spawn.kind == "Staging" then
					continue
				end
				local hit = graph:nearest(spawn.cframe.Position, 60, spawn.cframe.LookVector)
				table.insert(targets, { name = spawn.name, lane = hit.laneId })
			end
			local unreachable = {}
			for _, target in targets do
				local there = graph:route(home, target.lane)
				local back = graph:route(target.lane, home)
				if not there or not back then
					table.insert(unreachable, target.name)
				end
			end
			expect(unreachable).toEqual({})
			expect(#targets).toBeGreaterThan(20)
		end)

		t.it("drives each Beltway carriageway end to end with advance", function()
			local w = world()
			local plan, graph = w.plan, w.graph
			local Units = w.Units
			local loops = 0
			-- carriageway starts: lane-1 highway lanes whose predecessor chain loops back
			local starts = {}
			for _, lane in plan.lanes do
				if lane.class == "Highway" and not lane.left and #starts < 2 then
					local isNew = true
					for _, start in starts do
						-- follow next[1] from the existing start; skip lanes on that loop
						local cursor = start
						for _ = 1, 200 do
							if cursor == lane.id then
								isNew = false
								break
							end
							cursor = plan.lanes[cursor].next[1]
							if cursor == start then
								break
							end
						end
					end
					if isNew then
						table.insert(starts, lane.id)
					end
				end
			end
			expect(#starts).toBe(2)
			for _, start in starts do
				-- loop length by following the main successors
				local total, cursor, tunnels, bridges = 0, start, 0, 0
				local lastTunnel, lastBridge = false, false
				repeat
					local lane = plan.lanes[cursor]
					expect(lane.class).toBe("Highway")
					local mph = Units.toMph(lane.speedLimit)
					expect(mph).toBeBetween(64.9, 75.1)
					if lane.tunnel and not lastTunnel then
						tunnels += 1
					end
					if lane.elevated and not lastBridge then
						bridges += 1
					end
					lastTunnel, lastBridge = lane.tunnel == true, lane.elevated == true
					total += graph:length(cursor)
					cursor = lane.next[1]
				until cursor == start
				expect(total).toBeGreaterThan(40000)
				expect(tunnels).toBeGreaterOrEqual(2)
				expect(bridges).toBeGreaterOrEqual(2)
				-- advance in 500-stud steps all the way round
				local laneId, s, travelled = start, 5, 0
				while travelled < total do
					local step = math.min(500, total - travelled)
					local ended
					laneId, s, ended = graph:advance(laneId, s, step)
					expect(ended).toBe(false)
					expect(plan.lanes[laneId].class).toBe("Highway")
					travelled += step
				end
				expect(laneId).toBe(start)
				expect(s).toBeNear(5, 0.01)
				loops += 1
				print(
					string.format(
						"Beltway carriageway from lane %d: %.0f studs, %d tunnels, %d bridges",
						start,
						total,
						tunnels,
						bridges
					)
				)
			end
			expect(loops).toBe(2)
		end)

		t.it("has 6-8 interchanges whose ramps leave and join the right-hand lane", function()
			local w = world()
			local plan = w.plan
			local Units = w.Units
			local offRamps, onRamps = 0, 0
			for _, lane in plan.lanes do
				-- deceleration lane: highway lane 4 -> aux (right neighbour) -> ramp
				if lane.class == "Ramp" and lane.left and plan.lanes[lane.left].class == "Highway" then
					local left = plan.lanes[lane.left]
					expect(left.right).toBe(lane.id)
					expect(#lane.next).toBe(1)
					local nextLane = plan.lanes[lane.next[1]]
					if nextLane.class == "Ramp" and not nextLane.left then
						if lane.turn == "merge" then
							error("acceleration lane leads to a ramp")
						end
						if string.find(nextLane.roadName, "Exit") then
							offRamps += 1
							expect(Units.toMph(nextLane.speedLimit)).toBeNear(45, 0.01)
						end
					elseif lane.turn == "merge" then
						-- acceleration lane merges into the lane beside it on the next section
						expect(nextLane.class).toBe("Highway")
						expect(nextLane.right == nil).toBe(true)
						onRamps += 1
					end
				end
			end
			-- two carriageways per interchange
			expect(offRamps).toBeBetween(12, 16)
			expect(onRamps).toBeBetween(14, 18) -- interchanges plus rest areas
			local restStops, gas = 0, 0
			for _, poi in plan.pois do
				if poi.kind == "RestStop" then
					restStops += 1
				elseif poi.kind == "GasStation" then
					gas += 1
				end
			end
			expect(restStops).toBe(2)
			expect(gas).toBeGreaterOrEqual(3)
		end)
	end)

	t.describe("signals and control", function()
		t.it("signalises 8-12 downtown crossings and never shows conflicting greens", function()
			local w = world()
			local plan, graph = w.plan, w.graph
			expect(#plan.signals).toBeBetween(8, 12)
			local approaches = {}
			for _, lane in plan.lanes do
				if lane.control == "signal" then
					approaches[lane.signalId] = approaches[lane.signalId] or {}
					table.insert(approaches[lane.signalId], lane)
				end
			end
			for signalId, signal in plan.signals do
				local list = approaches[signalId]
				expect(list).toBeTruthy()
				expect(#list).toBeGreaterOrEqual(6)
				-- crossing approaches never share a group
				for _, a in list do
					local _, da = graph:sample(a.id, graph:length(a.id))
					for _, b in list do
						local _, db = graph:sample(b.id, graph:length(b.id))
						local dot = math.abs(da.X * db.X + da.Z * db.Z)
						if dot < 0.5 then
							expect(a.signalGroup ~= b.signalGroup).toBe(true)
						elseif dot > 0.9 then
							expect(a.signalGroup).toBe(b.signalGroup)
						end
					end
				end
				-- at most one group shows green or yellow at any time
				local cycle = (signal.green + signal.yellow + signal.allRed) * signal.groups
				for time = 0, cycle * 2, 0.25 do
					local open = 0
					for group = 1, signal.groups do
						if graph:signalState(signalId, group, time) ~= "red" then
							open += 1
						end
					end
					expect(open).toBeLessOrEqual(1)
				end
			end
		end)

		t.it("gives every intersection approach a movement and names cross streets", function()
			local w = world()
			local plan, graph = w.plan, w.graph
			local turns = { straight = 0, left = 0, right = 0 }
			for _, lane in plan.lanes do
				if lane.connector and lane.turn and turns[lane.turn] then
					turns[lane.turn] += 1
				end
			end
			expect(turns.straight).toBeGreaterThan(100)
			expect(turns.left).toBeGreaterThan(50)
			expect(turns.right).toBeGreaterThan(50)
			local stops = 0
			for _, lane in plan.lanes do
				if lane.control == "stop" then
					stops += 1
				end
			end
			expect(stops).toBeGreaterThan(40)
			-- dispatch: a point on Central Boulevard near Grand Avenue
			local where = graph:describe(w.Vector3.new(560, 1, 7))
			expect(where.road).toBe("Central Boulevard")
			expect(where.cross).toBe("Grand Avenue")
			expect(where.district).toBe("Downtown")
			expect(where.heading).toBe("eastbound")
			-- on the Beltway next to an interchange the cross road is named
			local north = graph:describe(w.Vector3.new(-600, 1, -4800 + 40))
			expect(north.road).toBe("Meridian Beltway")
			expect(north.cross).toBe("Meridian Avenue")
		end)
	end)

	t.describe("districts and content", function()
		t.it("has every required district, the headquarters and the proving grounds", function()
			local plan = world().plan
			local kinds = {}
			for _, district in plan.districts do
				kinds[district.kind] = true
			end
			for _, kind in { "Downtown", "Commercial", "Residential", "Industrial", "Civic", "Highway" } do
				expect(kinds[kind]).toBe(true)
			end
			local blockKinds = {}
			for _, block in plan.blocks do
				blockKinds[block.kind] = (blockKinds[block.kind] or 0) + 1
			end
			for _, kind in
				{
					"Tower",
					"Commercial",
					"House",
					"Warehouse",
					"Port",
					"Civic",
					"HQ",
					"Skidpad",
					"Slalom",
					"GasStation",
					"RestStopLot",
					"Staging",
				}
			do
				expect(blockKinds[kind] ~= nil).toBe(true)
			end
			local poiKinds = {}
			for _, poi in plan.pois do
				poiKinds[poi.kind] = true
			end
			for _, kind in
				{ "PoliceStation", "Substation", "GasStation", "RestStop", "Parking", "Landmark", "SpeedTrap" }
			do
				expect(poiKinds[kind]).toBe(true)
			end
		end)

		t.it("keeps roads inside the world bounds and buildings off the river", function()
			local w = world()
			local plan = w.plan
			local river = w.WorldConfig.River
			for _, lane in plan.lanes do
				for _, point in lane.points do
					expect(point.X > plan.min.X and point.X < plan.max.X).toBe(true)
					expect(point.Z > plan.min.Z and point.Z < plan.max.Z).toBe(true)
				end
			end
			for _, block in plan.blocks do
				local minX, maxX = block.center.X - block.size.X / 2, block.center.X + block.size.X / 2
				expect(maxX < river.x - river.halfWidth or minX > river.x + river.halfWidth).toBe(true)
			end
		end)
	end)
end
