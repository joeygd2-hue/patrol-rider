-- The built road network: drives every lane over the real parts.

return function(t)
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Vector3 = env.roblox.Vector3
	local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
	local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
	local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
	local Layout = env.require("ReplicatedStorage/Shared/World/Map/Layout")
	local plan = WorldData.get().plan
	local root = env.roblox.Instance.new("Folder")
	root.Parent = env.workspace
	local builder = WorldBuilder.new(plan, root)
	builder:buildAll()

	local CELL = 64
	local cells = {}
	local solid = 0
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Name ~= "GroundTile" and part.Name ~= "Sea" then
			solid += 1
			local size, cframe = part.Size, part.CFrame
			local r, u, l = cframe.RightVector, cframe.UpVector, cframe.LookVector
			local ex = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2
			local ez = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2
			local p = cframe.Position
			local entry = {
				part = part,
				p = p,
				r = r,
				u = u,
				l = l,
				hx = size.X / 2,
				hy = size.Y / 2,
				hz = size.Z / 2,
			}
			for cx = math.floor((p.X - ex) / CELL), math.floor((p.X + ex) / CELL) do
				for cz = math.floor((p.Z - ez) / CELL), math.floor((p.Z + ez) / CELL) do
					local key = cx * 100000 + cz
					cells[key] = cells[key] or {}
					table.insert(cells[key], entry)
				end
			end
		end
	end

	-- Height of the surface under (x, z), at most `reach` over `y`; nil = nothing there.
	local function floorAt(x, y, z)
		local best, name = nil, nil
		for _, e in cells[math.floor(x / CELL) * 100000 + math.floor(z / CELL)] or {} do
			-- the vertical line through (x, z) meets the top plane here
			if e.u.Y > 0.9 then
				local dx, dz = x - e.p.X, z - e.p.Z
				local top = e.p.Y + e.hy / e.u.Y - (e.u.X * dx + e.u.Z * dz) / e.u.Y
				local dy = top - e.p.Y
				local a = e.r.X * dx + e.r.Y * dy + e.r.Z * dz
				local c = e.l.X * dx + e.l.Y * dy + e.l.Z * dz
				if math.abs(a) <= e.hx and math.abs(c) <= e.hz and top < y + 3 and (not best or top > best) then
					best, name = top, e.part.Name
				end
			end
		end
		return best, name
	end
	local function blockedAt(x, y, z)
		for _, e in cells[math.floor(x / CELL) * 100000 + math.floor(z / CELL)] or {} do
			local dx, dy, dz = x - e.p.X, y - e.p.Y, z - e.p.Z
			if
				math.abs(e.r.X * dx + e.r.Y * dy + e.r.Z * dz) < e.hx
				and math.abs(e.u.X * dx + e.u.Y * dy + e.u.Z * dz) < e.hy
				and math.abs(e.l.X * dx + e.l.Y * dy + e.l.Z * dz) < e.hz
			then
				return e.part.Name
			end
		end
		return nil
	end
	-- The first part that a level line across the lane meets: `half` studs to each side of q.
	local function crossedAt(q, right, half)
		local function meets(e)
			local dx, dy, dz = q.X - e.p.X, q.Y - e.p.Y, q.Z - e.p.Z
			local low, high = -half, half
			for axis = 1, 3 do
				local v = if axis == 1 then e.r elseif axis == 2 then e.u else e.l
				local h = if axis == 1 then e.hx elseif axis == 2 then e.hy else e.hz
				local start, slope = v.X * dx + v.Y * dy + v.Z * dz, v.X * right.X + v.Z * right.Z
				if math.abs(slope) < 1e-6 then
					if math.abs(start) >= h then
						return false
					end
				else
					local a, b = (-h - start) / slope, (h - start) / slope
					low, high = math.max(low, math.min(a, b)), math.min(high, math.max(a, b))
					if low >= high then
						return false
					end
				end
			end
			return true
		end
		local first = nil
		for _, side in { -half, half } do
			local key = math.floor((q.X + right.X * side) / CELL) * 100000 + math.floor((q.Z + right.Z * side) / CELL)
			if key ~= first then
				first = first or key
				for _, e in cells[key] or {} do
					if meets(e) then
						return e.part.Name
					end
				end
			end
		end
		return nil
	end
	local function drive(fn)
		for _, lane in plan.lanes do
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local delta = b - a
				local right = Vector3.new(-delta.Z, 0, delta.X).Unit
				local steps = math.max(1, math.ceil(delta.Magnitude / 6))
				for step = 0, steps - 1 do
					fn(lane, a + delta * (step / steps), right, delta.Unit)
				end
			end
		end
	end

	t.describe("the built network", function()
		t.it("is measured by probes that do find walls, gaps and piers", function()
			local road = Layout.roads.outer
			local half = Layout.half(road, 27500)
			local wall = Layout.at(road, 24000, -half - 0.4)
			expect(blockedAt(wall.X, wall.Y + 2, wall.Z)).toBe("OuterWall")
			local beside = Layout.at(road, 24000, -half - 6)
			expect(floorAt(beside.X, beside.Y, beside.Z)).toBe(nil)
			local middle, samples = Layout.at(road, 24000, 0), 0
			expect(blockedAt(middle.X, middle.Y + 2, middle.Z)).toBe("BarrierStem")
			-- a wall that a probe down the middle misses, 4 studs to the side
			local beyond, along = Layout.at(road, 24000, -half + 4)
			local across = Vector3.new(-along.Z, 0, along.X)
			expect(blockedAt(beyond.X, beyond.Y + 0.8, beyond.Z)).toBe(nil)
			expect(crossedAt(beyond + Vector3.new(0, 0.8, 0), across, 5)).toBe("OuterWall")
			expect(crossedAt(beyond + Vector3.new(0, 0.8, 0), across, 3)).toBe(nil)
			drive(function()
				samples += 1
			end)
			expect(samples).toBeGreaterOrEqual(60000)
		end)

		t.it("builds without an error and inside the part budget", function()
			print("parts", builder.kit.total, "jobs", builder.jobCount, "solid", solid)
			for name, count in builder.kit.counts do
				print("  ", name, count)
			end
			expect(builder.failures).toEqual({})
			expect(builder.kit.total).toBeLessOrEqual(WorldConfig.Build.partBudget)
		end)

		t.it("has a road under every lane, at the lane's height", function()
			local worst, missing = 0, {}
			local bad = 0
			drive(function(lane, p, right)
				for _, side in { -4, 0, 4 } do
					local q = p + right * side
					local top, name = floorAt(q.X, q.Y, q.Z)
					local gap = if top then math.abs(top - q.Y) else math.huge
					if top then
						worst = math.max(worst, gap)
					end
					if gap > 0.08 then
						bad += 1
						if #missing < 15 then
							table.insert(missing, `{lane.roadName} {lane.id} {q} side {side}: {top} {name}`)
						end
					end
				end
			end)
			expect(missing).toEqual({})
		end)

		t.it("keeps every lane clear of walls, piers and signs up to 15 studs", function()
			local found, seen = {}, {}
			drive(function(lane, p, right)
				for _, up in { 0.8, 2.4, 4, 9, 15 } do
					local name = crossedAt(p + Vector3.new(0, up, 0), right, 5)
					if name then
						local key = `{lane.id} {name}`
						if not seen[key] and #found < 25 then
							seen[key] = true
							table.insert(found, `{lane.roadName} {lane.id} {p} up {up}: {name}`)
						end
					end
				end
			end)
			expect(found).toEqual({})
		end)
	end)
end
