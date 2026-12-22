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

-- 4-stud cells under paving that the grass band could cover: ramps and
-- rest-area lanes near the ground, the front of the motor pool yard, both `PAVED_MARGIN` studs
-- wider (a voxel beside the edge still bends the grass surface upward), and the
-- Beltway itself where it widens. `near` holds the 64-stud cells within reach
-- of any of them, so most of the loop needs no closer look.
local PAVED_CELL = 4
local PAVED_MARGIN = 6
local NEAR_CELL = 64
local GRASS_TOP = 2.5 -- where the engine puts the band's surface (Studio, 2026-12-22)
local SLAB = 2 -- a road surface this far above the grass keeps its slab clear of it

local function cellKey(x: number, z: number, size: number): number
	return (math.floor(x / size) + 32768) * 65536 + math.floor(z / size) + 32768
end

function Ground.paved(plan: Plan): ({ [number]: boolean }, { [number]: boolean })
	local cells: { [number]: boolean } = {}
	local near: { [number]: boolean } = {}
	local step = PAVED_CELL * 0.7 -- no cell is stepped over, also on the diagonal
	local function strip(a: Vector3, b: Vector3, half: number, beyond: number)
		local dx, dz = b.X - a.X, b.Z - a.Z
		local length = math.sqrt(dx * dx + dz * dz)
		if length < 1e-6 then
			return
		end
		dx, dz = dx / length, dz / length
		for u = -beyond, length + beyond, step do
			local x, z = a.X + dx * u, a.Z + dz * u
			for v = -half, half, step do
				cells[cellKey(x - dz * v, z + dx * v, PAVED_CELL)] = true
			end
			cells[cellKey(x - dz * half, z + dx * half, PAVED_CELL)] = true
			for ox = -1, 1 do
				for oz = -1, 1 do
					near[cellKey(x + ox * NEAR_CELL, z + oz * NEAR_CELL, NEAR_CELL)] = true
				end
			end
		end
	end
	for _, road in plan.roads do
		if road.class == "Ramp" and not road.tunnel then
			for index = 2, #road.points do
				local a, b = road.points[index - 1], road.points[index]
				if math.min(a.Y, b.Y) < GRASS_TOP + SLAB then
					strip(a, b, road.width / 2 + PAVED_MARGIN, PAVED_MARGIN)
				end
			end
		elseif road.class == "Highway" and not road.tunnel and not road.elevated then
			-- both ends: the neighbour may be narrower, with its grass further in
			local points = road.points
			for _, pair in { { points[1], points[2] }, { points[#points], points[#points - 1] } } do
				local a, b = pair[1], pair[2]
				local reach = math.min((b - a).Magnitude, 24)
				strip(a, a + (b - a).Unit * reach, road.width / 2 - 2, PAVED_CELL)
			end
		end
	end
	for _, block in plan.blocks do
		if block.kind == "Staging" then
			local along = Vector3.new(math.cos(block.rotation), 0, -math.sin(block.rotation))
			-- only the side by the road: the band reaches no further into the yard
			local deep = math.min(block.size.Z, VEG.vergeWidth + 40)
			local toRoad = Vector3.new(-math.sin(block.rotation), 0, -math.cos(block.rotation))
			local middle = block.center + toRoad * (block.size.Z - deep) / 2
			local half = along * block.size.X / 2
			strip(middle - half, middle + half, deep / 2 + PAVED_MARGIN, PAVED_MARGIN)
		end
	end
	return cells, near
end

-- Terrain grass blocks { cframe, size } for the verge band beside every
-- Beltway run (skipping tunnels, the river and everything paved): 4 studs deep
-- with the surface 0.4 above the ground parts so animated grass shows. A run
-- is cut into slices of columns; equal slices are joined again. Pure.
function Ground.vergeBlocks(plan: Plan): { { cframe: CFrame, size: Vector3 } }
	local blocks: { { cframe: CFrame, size: Vector3 } } = {}
	local width = VEG.vergeWidth
	local paved, near = Ground.paved(plan)
	local COLUMNS = 10
	local column = width / COLUMNS
	local OPEN = string.rep("1", COLUMNS)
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
			local along = (flatB - flatA) / length
			local slices = math.max(1, math.ceil(length / 12))
			local slice = length / slices

			-- (plain numbers: this runs for every slice near a ramp at boot)
			local ax, az, dx, dz = flatA.X, flatA.Z, along.X, along.Z
			local rx, rz = right.X, right.Z
			local function isFree(index: number, col: number): boolean
				local from = (index - 1) * slice
				local out = half + 2 + (col - 1) * column
				for u = from, from + slice, 3 do
					for v = out, out + column, 3 do
						if paved[cellKey(ax + dx * u + rx * v, az + dz * u + rz * v, PAVED_CELL)] then
							return false
						end
					end
				end
				return true
			end
			-- one block over the slices first..last and the columns from..to
			local function emit(first: number, last: number, from: number, to: number)
				local startAt = (first - 1) * slice - (if first == 1 then 2 else 0)
				local endAt = last * slice + (if last == slices then 2 else 0)
				local centre = flatA
					+ along * ((startAt + endAt) / 2)
					+ right * (half + 2 + (from - 1 + to) / 2 * column)
					+ Vector3.new(0, 0.4 - 2, 0)
				table.insert(blocks, {
					cframe = CFrame.lookAt(centre, centre + along),
					size = Vector3.new((to - from + 1) * column, 4, endAt - startAt),
				})
			end

			local pattern, first = "", 1
			local function close(last: number)
				local from: number? = nil
				for col = 1, COLUMNS + 1 do
					local free = string.sub(pattern, col, col) == "1"
					if free and not from then
						from = col
					elseif not free and from then
						emit(first, last, from, col - 1)
						from = nil
					end
				end
			end
			for index = 1, slices do
				local middle = flatA + along * ((index - 0.5) * slice) + right * (half + 2 + width / 2)
				local row = OPEN
				if near[cellKey(middle.X, middle.Z, NEAR_CELL)] then
					row = ""
					for col = 1, COLUMNS do
						row ..= if isFree(index, col) then "1" else "0"
					end
				end
				if row ~= pattern then
					if index > 1 then
						close(index - 1)
					end
					pattern, first = row, index
				end
			end
			close(slices)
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
