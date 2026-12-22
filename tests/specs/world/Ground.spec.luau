-- The Terrain grass band beside the Beltway. In the engine its surface lies
-- about 2.4 studs up, above every road surface at ground level (1.0), so it
-- must leave out everything paved. Studio found the start area, all twelve
-- ramps and both rest areas under the grass on 2026-12-22.

return function(t)
	local expect = t.expect
	local Vector3 = require("@lune/roblox").Vector3
	local SHARED = "ReplicatedStorage/Shared/"
	local CELL = 128
	local GRASS = 2.42 -- measured in Studio

	local cache = nil
	local function world()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local plan = env.require(SHARED .. "World/WorldData").get().plan
		local Ground = env.require(SHARED .. "World/Build/Ground")
		local blocks = Ground.vergeBlocks(plan)
		local cells = {}
		for _, block in blocks do
			local reach = Vector3.new(block.size.X, 0, block.size.Z).Magnitude / 2
			local p = block.cframe.Position
			for cx = math.floor((p.X - reach) / CELL), math.floor((p.X + reach) / CELL) do
				for cz = math.floor((p.Z - reach) / CELL), math.floor((p.Z + reach) / CELL) do
					local key = cx .. "," .. cz
					cells[key] = cells[key] or {}
					table.insert(cells[key], block)
				end
			end
		end
		cache = {
			env = env,
			plan = plan,
			blocks = blocks,
			cells = cells,
			W = env.require(SHARED .. "Config/WorldConfig"),
			Staging = env.require(SHARED .. "World/Build/Staging"),
		}
		return cache
	end

	-- Is there grass at (x, z), or within `pad` studs of it?
	local function grassAt(p, pad: number): boolean
		local near = world().cells[math.floor(p.X / CELL) .. "," .. math.floor(p.Z / CELL)]
		for _, block in near or {} do
			local o = block.cframe:PointToObjectSpace(Vector3.new(p.X, block.cframe.Position.Y, p.Z))
			if math.abs(o.X) < block.size.X / 2 + pad and math.abs(o.Z) < block.size.Z / 2 + pad then
				return true
			end
		end
		return false
	end

	t.it("lays a band beside the Beltway, never over the river", function()
		local w = world()
		local V = w.W.Vegetation
		expect(#w.blocks).toBeGreaterThan(100)
		local area = 0
		for _, block in w.blocks do
			local p = block.cframe.Position
			expect(block.size.X).toBeLessOrEqual(V.vergeWidth + 1e-6)
			expect(p.Y + block.size.Y / 2).toBeNear(0.4, 1e-6)
			expect(math.abs(p.X - w.W.River.x)).toBeGreaterThan(w.W.River.halfWidth)
			area += block.size.X * block.size.Z
		end
		print(string.format("[measure] grass band: %d blocks, %.0f square studs", #w.blocks, area))
		expect(area).toBeGreaterThan(4000000) -- 4.4 million before anything was left out
	end)

	t.it("never covers a road at ground level", function()
		local w = world()
		local checked, covered = 0, 0
		for _, road in w.plan.roads do
			if road.tunnel then
				continue
			end
			for index = 2, #road.points do
				local a, b = road.points[index - 1], road.points[index]
				local d = b - a
				if d.Magnitude < 1e-6 then
					continue
				end
				local right = Vector3.new(-d.Z, 0, d.X).Unit
				local steps = math.max(1, math.ceil(d.Magnitude / 6))
				for step = 0, steps - 1 do
					local c = a + d * (step / steps)
					if c.Y < GRASS + 1.2 then
						for _, share in { -0.5, -0.25, 0, 0.25, 0.5 } do
							checked += 1
							if grassAt(c + right * road.width * share, 1.2) then
								covered += 1
							end
						end
					end
				end
			end
		end
		print(string.format("[measure] %d points on roads, %d under grass", checked, covered))
		expect(checked).toBeGreaterThan(10000)
		expect(covered).toBe(0)
	end)

	t.it("leaves the whole start area free: pad, tapers, bays, menu car, characters", function()
		local w = world()
		local block
		for _, candidate in w.plan.blocks do
			if candidate.kind == w.Staging.KIND then
				block = candidate
			end
		end
		local CFrame = w.env.roblox.CFrame
		local frame = CFrame.new(block.center) * CFrame.Angles(0, block.rotation, 0)
		for ix = -20, 20 do
			for iz = -6, 6 do
				local p = frame * CFrame.new(ix / 40 * block.size.X, 0, iz / 12 * block.size.Z)
				expect(grassAt(p.Position, 2)).toBe(false)
			end
		end
		local poses = w.Staging.starts(block)
		table.insert(poses, w.Staging.show(w.plan))
		table.insert(poses, w.Staging.home(w.plan))
		for _, pose in poses do
			expect(grassAt(pose.Position, 4)).toBe(false)
		end
	end)

	t.it("gives every Beltway spawn a clear shoulder to pull away on", function()
		-- beltway_south stopped a car dead after 38 studs: the exit ramp ahead of
		-- it lay under the grass (Studio, 2026-12-22)
		local w = world()
		local CFrame = w.env.roblox.CFrame
		local checked = 0
		for _, spawn in w.plan.spawns do
			if spawn.kind == "Highway" then
				checked += 1
				for ahead = -12, 400, 4 do
					for _, side in { -3.8, 0, 3.8 } do
						expect(grassAt((spawn.cframe * CFrame.new(side, 0, -ahead)).Position, 1)).toBe(false)
					end
				end
			end
		end
		expect(checked).toBe(4)
	end)

	t.it("leaves every other lot free", function()
		local w = world()
		local CFrame = w.env.roblox.CFrame
		for _, block in w.plan.blocks do
			local frame = CFrame.new(block.center) * CFrame.Angles(0, block.rotation or 0, 0)
			for ix = -4, 4 do
				for iz = -4, 4 do
					local p = frame * CFrame.new(ix / 8 * block.size.X, 0, iz / 8 * block.size.Z)
					expect(grassAt(p.Position, 0)).toBe(false)
				end
			end
		end
	end)
end
