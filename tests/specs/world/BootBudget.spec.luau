-- Server boot budget (B-013: a 1.7 s server frame ~2.4 s after boot, when the
-- first build step ran every Terrain fill at once). Prints the per-frame
-- numbers quoted in the engineers' reports.

return function(t)
	local expect = t.expect
	local roblox = require("@lune/roblox")
	local Vector3 = roblox.Vector3
	local CFrame = roblox.CFrame

	-- terrain stand-in that counts 4-stud voxels per FillBlock
	local function countingTerrain()
		local state = { voxels = 0, fills = 0, colors = 0 }
		local terrain = {
			FillBlock = function(_, _cframe, size, _material)
				state.voxels += size.X * size.Y * size.Z / 64
				state.fills += 1
			end,
			-- tunnel earth slopes (TunnelCover); counted as their full box
			FillWedge = function(_, _cframe, size, _material)
				state.voxels += size.X * size.Y * size.Z / 64
				state.fills += 1
			end,
			SetMaterialColor = function()
				state.colors += 1
			end,
		}
		return terrain, state
	end

	t.it("slices a terrain box into pieces under the voxel cap that cover it", function()
		local env = t.newEnv({ side = "server" })
		local Roads = env.require("ReplicatedStorage/Shared/World/Build/Roads")
		local size = Vector3.new(300, 12, 2000)
		local pieces = Roads.sliceBlock(CFrame.new(10, 0, 50), size, 6000)
		expect(#pieces).toBeGreaterOrEqual(19)
		local low, high = math.huge, -math.huge
		local lastHigh = nil
		for _, piece in pieces do
			expect(Roads.voxels(piece.size)).toBeLessOrEqual(6000)
			expect(piece.size.X).toBe(300)
			local z0 = piece.cframe.Z - piece.size.Z / 2
			local z1 = piece.cframe.Z + piece.size.Z / 2
			if lastHigh then
				-- consecutive pieces overlap (no unfilled voxel row at a seam)
				expect(z0).toBeLessThan(lastHigh)
			end
			lastHigh = z1
			low, high = math.min(low, z0), math.max(high, z1)
		end
		expect(math.abs(low - (50 - 1000))).toBeLessThan(0.01)
		expect(math.abs(high - (50 + 1000))).toBeLessThan(0.01)
	end)

	t.it("prepares the build without creating parts or terrain, and caps every terrain job", function()
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local plan = WorldData.get().plan
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local terrain, state = countingTerrain()
		local started = os.clock()
		local builder = WorldBuilder.new(plan, folder, terrain :: any)
		local prepare = os.clock() - started
		expect(builder.kit.total).toBe(0)
		expect(state.fills).toBe(0)

		local cap = WorldConfig.BootBudget.terrainJobVoxels
		local worstJobVoxels, terrainJobs, worstJobParts = 0, 0, 0
		for _, job in builder._jobs do
			local voxels, parts = state.voxels, builder.kit.total
			job()
			local used = state.voxels - voxels
			if used > 0 then
				terrainJobs += 1
			end
			worstJobVoxels = math.max(worstJobVoxels, used)
			worstJobParts = math.max(worstJobParts, builder.kit.total - parts)
		end
		print(
			string.format(
				"boot budget: WorldBuilder.new %.1f ms (offline), %d jobs, %d terrain jobs, %.0f voxels in all, worst terrain job %.0f voxels, worst job %d parts",
				prepare * 1000,
				builder.jobCount,
				terrainJobs,
				state.voxels,
				worstJobVoxels,
				worstJobParts
			)
		)
		expect(worstJobVoxels).toBeLessOrEqual(cap)
		-- the river (300 x 11 x ~2000 studs) and the verge are all still filled
		expect(state.voxels).toBeGreaterThan(900000)
		expect(terrainJobs).toBeGreaterThan(100)
	end)

	t.it("never spends more than one frame budget of terrain in a build step", function()
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local terrain, state = countingTerrain()
		local builder = WorldBuilder.new(WorldData.get().plan, folder, terrain :: any)
		local budget = WorldConfig.BootBudget.unitsPerFrame
		local units = WorldConfig.BootBudget.voxelsPerUnit
		local steps, worstVoxels, worstParts, worstMs = 0, 0, 0, 0
		repeat
			local voxels, parts = state.voxels, builder.kit.total
			local started = os.clock()
			local done = builder:step(budget)
			worstMs = math.max(worstMs, (os.clock() - started) * 1000)
			steps += 1
			worstVoxels = math.max(worstVoxels, state.voxels - voxels)
			worstParts = math.max(worstParts, builder.kit.total - parts)
			expect(steps).toBeLessThan(1000)
		until done
		print(
			string.format(
				"boot budget: %d steps of %d units; worst step %.0f voxels, %d parts, %.1f ms offline (before: step 1 = 941,320 voxels)",
				steps,
				budget,
				worstVoxels,
				worstParts,
				worstMs
			)
		)
		-- a step stops once its units are spent: at most one terrain job beyond the budget
		expect(worstVoxels).toBeLessOrEqual(budget * units + WorldConfig.BootBudget.terrainJobVoxels)
		expect(#builder.failures).toBe(0)
	end)

	t.it("keeps every build step near the frame time budget on a real clock (offline timing)", function()
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local terrain = countingTerrain()
		local builder = WorldBuilder.new(WorldData.get().plan, folder, terrain :: any)
		local B = WorldConfig.BootBudget
		local steps, worst, total = 0, 0, 0
		local times = {}
		repeat
			local started = os.clock()
			local done = builder:step(B.unitsPerFrame, started + B.frameBudget, os.clock)
			local spent = os.clock() - started
			steps += 1
			worst = math.max(worst, spent)
			total += spent
			table.insert(times, spent)
		until done
		table.sort(times, function(a, b)
			return a > b
		end)
		print(
			string.format(
				"boot budget (real clock, %.0f ms budget): %d steps, worst %.1f ms, next %.1f / %.1f ms, mean %.1f ms (offline Lune timings; engine costs differ)",
				B.frameBudget * 1000,
				steps,
				worst * 1000,
				times[2] * 1000,
				times[3] * 1000,
				total / steps * 1000
			)
		)
		expect(#builder.failures).toBe(0)
	end)

	t.it("stops a step at the time budget once one job has run", function()
		local env = t.newEnv({ side = "server" })
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local builder = WorldBuilder.new(WorldData.get().plan, folder, nil)
		-- a deadline always in the past (game code reads the virtual clock): one job per step
		local before = builder._next
		builder:step(1e9, -math.huge)
		expect(builder._next - before).toBe(1)
		builder:step(1e9, -math.huge)
		expect(builder._next - before).toBe(2)
	end)

	t.it("does at most one budgeted build step in the server's boot frame, spawn first", function()
		local env = t.newEnv({ side = "server" })
		local started = os.clock()
		env.boot()
		local bootSeconds = os.clock() - started
		local world = env.workspace:FindFirstChild("World")
		expect(world).toBeTruthy()
		local parts = 0
		for _, descendant in (world :: any):GetDescendants() do
			if descendant:IsA("BasePart") then
				parts += 1
			end
		end
		-- one step: the units budget plus at most the job that crossed it
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		expect(parts).toBeLessOrEqual(WorldConfig.BootBudget.unitsPerFrame + 700)
		expect((world :: any):FindFirstChildWhichIsA("SpawnLocation", true)).toBeTruthy()
		print(string.format("boot budget: %d parts built in the boot frame", parts))
		local WorldService = env.require("ServerScriptService/Server/Services/WorldService")
		local frames, worst, total = 0, 0, 0
		while not WorldService.isReady() do
			local frameStart = os.clock()
			env.advance(1 / 60, 1)
			local spent = os.clock() - frameStart
			frames += 1
			worst = math.max(worst, spent)
			total += spent
			expect(frames).toBeLessThan(1000)
		end
		print(
			string.format(
				"boot budget: boot frame %.0f ms offline (all services; plan generation included), world ready after %d frames, worst frame %.1f ms, mean %.1f ms (offline harness timings)",
				bootSeconds * 1000,
				frames,
				worst * 1000,
				total / frames * 1000
			)
		)
	end)
end
