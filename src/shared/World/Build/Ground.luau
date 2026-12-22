--!strict
--[[
	Ground — ground tiles (top at Y = 0, grass tagged GroundTile), the river
	bed and its Terrain water, and the Terrain grass verge along the Beltway.
	Terrain fills are cut into jobs of at most BootBudget.terrainJobVoxels
	voxels, each returning its cost in build work units (B-013).
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadMath = require(script.Parent.RoadMath)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Job = () -> ...any

local C = WorldConfig.Colors
local VEG = WorldConfig.Vegetation
local BOOT = WorldConfig.BootBudget
local RIVER = WorldConfig.River
local RIVER_BED_Y = -16

local Ground = {}

local function nearRiver(x: number): boolean
	return math.abs(x - RIVER.x) < RIVER.halfWidth + 8
end

-- Terrain grass blocks { cframe, size } for the verge band beside every
-- Beltway run (skipping tunnels and the river): 4 studs deep with the
-- surface 0.4 above the ground parts so animated grass shows. Pure.
function Ground.vergeBlocks(plan: Plan): { { cframe: CFrame, size: Vector3 } }
	local blocks: { { cframe: CFrame, size: Vector3 } } = {}
	local width = VEG.vergeWidth
	for _, road in plan.roads do
		if road.class ~= "Highway" or road.tunnel or road.elevated then
			continue
		end
		local half = road.width / 2
		for _, run in RoadMath.runs(road.points, 0.6) do
			local a, b = run.a, run.b
			local flatA, flatB = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
			local length = (flatB - flatA).Magnitude
			if length < 4 or nearRiver(flatA.X) or nearRiver(flatB.X) then
				continue
			end
			local right = RoadMath.rightOf(a, b)
			local centre = (flatA + flatB) / 2 + right * (half + 2 + width / 2) + Vector3.new(0, 0.4 - 2, 0)
			table.insert(blocks, {
				cframe = CFrame.lookAt(centre, centre + (flatB - flatA)),
				size = Vector3.new(width, 4, length + 4),
			})
		end
	end
	return blocks
end

export type TerrainBlock = { cframe: CFrame, size: Vector3 }

-- Approximate 4-stud voxel count of a box (its volume / 64).
function Ground.voxels(size: Vector3): number
	return size.X * size.Y * size.Z / 64
end

-- Cuts a box along its local Z axis into pieces of at most `maxVoxels`
-- voxels each. Inner cuts overlap by one voxel (4 studs) so no half-filled
-- voxel row is left at a seam (FillBlock overwrites occupancy). Pure.
function Ground.sliceBlock(cframe: CFrame, size: Vector3, maxVoxels: number): { TerrainBlock }
	local overlap = 4
	local perStud = math.max(size.X * size.Y / 64, 1e-6)
	local maxLength = math.max(maxVoxels / perStud - overlap, overlap)
	local count = math.max(1, math.ceil(size.Z / maxLength))
	local piece = size.Z / count
	local result: { TerrainBlock } = {}
	for index = 0, count - 1 do
		local z0 = -size.Z / 2 + piece * index - (if index > 0 then overlap / 2 else 0)
		local z1 = -size.Z / 2 + piece * (index + 1) + (if index < count - 1 then overlap / 2 else 0)
		table.insert(result, {
			cframe = cframe * CFrame.new(0, 0, (z0 + z1) / 2),
			size = Vector3.new(size.X, size.Y, z1 - z0),
		})
	end
	return result
end

-- Groups terrain blocks into lists of at most `maxVoxels` voxels in total
-- (a single larger block must have been sliced first). Pure.
function Ground.batchBlocks(blocks: { TerrainBlock }, maxVoxels: number): { { TerrainBlock } }
	local batches: { { TerrainBlock } } = {}
	local current: { TerrainBlock } = {}
	local used = 0
	for _, block in blocks do
		local cost = Ground.voxels(block.size)
		if #current > 0 and used + cost > maxVoxels then
			table.insert(batches, current)
			current, used = {}, 0
		end
		table.insert(current, block)
		used += cost
	end
	if #current > 0 then
		table.insert(batches, current)
	end
	return batches
end

-- Terrain water blocks of the river, sliced for the boot budget. Pure.
function Ground.riverBlocks(plan: Plan): { TerrainBlock }
	local riverMin, riverMax = RIVER.x - RIVER.halfWidth, RIVER.x + RIVER.halfWidth
	local depth = RIVER.waterY - RIVER_BED_Y
	local length = plan.max.Z - plan.min.Z
	local centre = CFrame.new(RIVER.x, (RIVER_BED_Y + RIVER.waterY) / 2, (plan.min.Z + plan.max.Z) / 2)
	return Ground.sliceBlock(centre, Vector3.new(riverMax - riverMin, depth, length), BOOT.terrainJobVoxels)
end

-- Jobs that fill `blocks` with `material`, at most BootBudget.terrainJobVoxels
-- voxels per job; each returns its cost in build work units so the builder
-- spreads them over frames (B-013).
local function terrainJobs(terrain: Terrain, blocks: { TerrainBlock }, material: Enum.Material): { Job }
	local jobs: { Job } = {}
	local sliced: { TerrainBlock } = {}
	for _, block in blocks do
		for _, piece in Ground.sliceBlock(block.cframe, block.size, BOOT.terrainJobVoxels) do
			table.insert(sliced, piece)
		end
	end
	for _, batch in Ground.batchBlocks(sliced, BOOT.terrainJobVoxels) do
		table.insert(jobs, function(): number
			local voxels = 0
			for _, block in batch do
				terrain:FillBlock(block.cframe, block.size, material)
				voxels += Ground.voxels(block.size)
			end
			return voxels / BOOT.voxelsPerUnit
		end)
	end
	return jobs
end

-- Jobs for ground tiles (top at Y = 0), the river bed and its water, and
-- the Terrain grass verge along the Beltway (terrain in budgeted pieces).
function Ground.groundJobs(kit: Kit, plan: Plan, terrain: Terrain?): { Job }
	local jobs: { Job } = {}
	if terrain then
		local grass = terrain
		table.insert(jobs, function()
			-- Terrain.Decoration and GrassLength need the PluginOrOpenCloud capability: a game
			-- script that writes them throws (found in the engine, 2026-12-22). Both are set in
			-- default.project.json (Workspace > Terrain); WorldConfig.Vegetation.grassLength
			-- documents the value. tools/lint/restricted_writes.py guards against new writes.
			grass:SetMaterialColor(Enum.Material.Grass, VEG.grassColor)
		end)
		for _, job in terrainJobs(grass, Ground.vergeBlocks(plan), Enum.Material.Grass) do
			table.insert(jobs, job)
		end
	end
	local tile = 2000
	local riverMin, riverMax = RIVER.x - RIVER.halfWidth, RIVER.x + RIVER.halfWidth
	local spans = {
		{ plan.min.X, riverMin },
		{ riverMax, plan.max.X },
	}
	for _, span in spans do
		local x = span[1]
		while x < span[2] - 1 do
			local x1 = math.min(x + tile, span[2])
			local z = plan.min.Z
			while z < plan.max.Z - 1 do
				local z1 = math.min(z + tile, plan.max.Z)
				local cx, cz, sx, sz = (x + x1) / 2, (z + z1) / 2, x1 - x, z1 - z
				table.insert(jobs, function()
					kit:part("Ground", {
						size = Vector3.new(sx, 16, sz),
						cframe = CFrame.new(cx, -8, cz),
						color = C.Grass,
						material = Enum.Material.Grass,
						collide = true,
						name = "Ground",
					}):AddTag(WorldConfig.Tags.Ground)
				end)
				z = z1
			end
			x = x1
		end
	end
	table.insert(jobs, function()
		local z = plan.min.Z
		while z < plan.max.Z - 1 do
			local z1 = math.min(z + tile, plan.max.Z)
			kit:part("Ground", {
				size = Vector3.new(riverMax - riverMin, 4, z1 - z),
				cframe = CFrame.new(RIVER.x, RIVER_BED_Y - 2, (z + z1) / 2),
				color = C.Dirt,
				material = Enum.Material.Mud,
				collide = true,
				name = "RiverBed",
			})
			z = z1
		end
	end)
	if terrain then
		for _, job in terrainJobs(terrain, Ground.riverBlocks(plan), Enum.Material.Water) do
			table.insert(jobs, job)
		end
	end
	return jobs
end

return Ground
