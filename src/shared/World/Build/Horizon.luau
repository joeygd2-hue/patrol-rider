--!strict
--[[
	Horizon — the map edge (first-run problem 1: a hard edge and blue void
	beyond the plan bounds). A persistent model World/Horizon with:

	  * a ground skirt of grass tiles `Horizon.skirt` studs wide around the
	    plan bounds, top at Y = 0 like the Ground tiles, the river channel
	    kept open (bed part + Terrain water) to the skirt's outer edge;
	  * a near ring of broad low hills just beyond the bounds and a far ring
	    of taller ones near the skirt's outer edge (sunk balls: a round top,
	    no visible base), never on the river.

	`Horizon.layout(plan)` is pure (specs check coverage and clearance);
	`Horizon.build` places it. ModelStreamingMode = Persistent so the edge
	never streams out. Only the skirt floor collides.
]]

local Ground = require(script.Parent.Ground)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan

local H = WorldConfig.Horizon
local C = WorldConfig.Colors
local RIVER = WorldConfig.River
-- beyond the bounds the bed sits just under a thin layer of Terrain water
-- (seen only from afar; a full-depth channel cost ~435k voxels of boot time)
local WATER_BED_Y = RIVER.waterY - WorldConfig.Horizon.waterDepth
local BOOT = WorldConfig.BootBudget

export type Box = { cframe: CFrame, size: Vector3, name: string }
export type Hill = { centre: Vector3, radius: number, footprint: number, far: boolean }
export type Layout = { tiles: { Box }, river: { Box }, hills: { Hill } }

local Horizon = {}

-- Deterministic 0..1 from an index (no Rng state needed).
local function hash(index: number, salt: number): number
	local v = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- Splits [a, b] into equal pieces no longer than `tile`.
local function spans(a: number, b: number, tile: number): { { number } }
	local list: { { number } } = {}
	local count = math.max(1, math.ceil((b - a) / tile - 1e-6))
	local step = (b - a) / count
	for index = 0, count - 1 do
		table.insert(list, { a + step * index, a + step * (index + 1) })
	end
	return list
end

-- Point on the plan rectangle grown by `grow`, at perimeter share t.
local function onRing(plan: Plan, grow: number, t: number): Vector3
	local x0, x1 = plan.min.X - grow, plan.max.X + grow
	local z0, z1 = plan.min.Z - grow, plan.max.Z + grow
	local w, d = x1 - x0, z1 - z0
	local s = (t % 1) * 2 * (w + d)
	if s < w then
		return Vector3.new(x0 + s, 0, z0)
	end
	s -= w
	if s < d then
		return Vector3.new(x1, 0, z0 + s)
	end
	s -= d
	if s < w then
		return Vector3.new(x1 - s, 0, z1)
	end
	s -= w
	return Vector3.new(x0, 0, z1 - s)
end

-- The skirt tiles, river pieces and hills for `plan`. Pure.
function Horizon.layout(plan: Plan): Layout
	local layout: Layout = { tiles = {}, river = {}, hills = {} }
	local skirt, tile = H.skirt, H.tile
	local x0, x1 = plan.min.X, plan.max.X
	local z0, z1 = plan.min.Z, plan.max.Z
	local riverMin, riverMax = RIVER.x - RIVER.halfWidth, RIVER.x + RIVER.halfWidth
	local function addTiles(ax: number, bx: number, az: number, bz: number)
		for _, sx in spans(ax, bx, tile) do
			for _, sz in spans(az, bz, tile) do
				table.insert(layout.tiles, {
					cframe = CFrame.new((sx[1] + sx[2]) / 2, -8, (sz[1] + sz[2]) / 2),
					size = Vector3.new(sx[2] - sx[1], 16, sz[2] - sz[1]),
					name = "HorizonGround",
				})
			end
		end
	end
	-- north and south strips span the full outer width, split at the river
	for _, strip in { { z0 - skirt, z0 }, { z1, z1 + skirt } } do
		addTiles(x0 - skirt, riverMin, strip[1], strip[2])
		addTiles(riverMax, x1 + skirt, strip[1], strip[2])
		for _, sz in spans(strip[1], strip[2], tile) do
			table.insert(layout.river, {
				cframe = CFrame.new(RIVER.x, WATER_BED_Y - 2, (sz[1] + sz[2]) / 2),
				size = Vector3.new(riverMax - riverMin, 4, sz[2] - sz[1]),
				name = "HorizonRiverBed",
			})
		end
	end
	-- west and east strips between them
	addTiles(x0 - skirt, x0, z0, z1)
	addTiles(x1, x1 + skirt, z0, z1)

	local function addHill(index: number, far: boolean)
		local count = if far then H.farHills else H.hills
		local salt = if far then 7 else 3
		local t = (index - 0.5 + (hash(index, salt) - 0.5) * 0.6) / count
		local distance: number, radius: number, rise: number
		if far then
			distance = H.farDistance + (hash(index, salt + 1) - 0.5) * 400
			radius = H.farRadius * (0.8 + 0.2 * hash(index, salt + 2))
			rise = H.farRise * (0.8 + 0.4 * hash(index, salt + 3))
		else
			distance = H.hillDistance[1] + (H.hillDistance[2] - H.hillDistance[1]) * hash(index, salt + 1)
			radius = H.hillRadius[1] + (H.hillRadius[2] - H.hillRadius[1]) * hash(index, salt + 2)
			rise = H.hillRise * (0.75 + 0.5 * hash(index, salt + 3))
		end
		radius = math.min(radius, WorldConfig.Build.maxPartLength / 2)
		local sink = radius * (1 - rise)
		local footprint = math.sqrt(radius * radius - sink * sink)
		-- the hill's foot stays at least 100 studs outside the bounds
		distance = math.max(distance, footprint + 100)
		local p = onRing(plan, distance, t)
		-- never on the river channel (north and south strips)
		local clear = footprint + RIVER.halfWidth + 60
		if math.abs(p.X - RIVER.x) < clear and (p.Z < z0 or p.Z > z1) then
			p = Vector3.new(RIVER.x + (if p.X >= RIVER.x then clear else -clear), 0, p.Z)
		end
		table.insert(layout.hills, {
			centre = Vector3.new(p.X, -sink, p.Z),
			radius = radius,
			footprint = footprint,
			far = far,
		})
	end
	for index = 1, H.hills do
		addHill(index, false)
	end
	for index = 1, H.farHills do
		addHill(index, true)
	end
	return layout
end

-- Builds the persistent Horizon model under kit.root; returns it.
-- Places the skirt, river beds and hills (the water is Horizon.waterJobs).
-- Does not yield.
function Horizon.build(kit: Kit, plan: Plan): Model
	local model = Instance.new("Model")
	model.Name = "Horizon"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local layout = Horizon.layout(plan)
	for _, box in layout.tiles do
		kit:part("Horizon", {
			size = box.size,
			cframe = box.cframe,
			color = C.Grass,
			material = Enum.Material.Grass,
			collide = true,
			shadow = false,
			name = box.name,
			parent = model,
		})
	end
	for _, box in layout.river do
		kit:part("Horizon", {
			size = box.size,
			cframe = box.cframe,
			color = C.Dirt,
			material = Enum.Material.Mud,
			collide = true,
			shadow = false,
			name = box.name,
			parent = model,
		})
	end
	for _, hill in layout.hills do
		kit:part("Horizon", {
			size = Vector3.new(hill.radius * 2, hill.radius * 2, hill.radius * 2),
			cframe = CFrame.new(hill.centre),
			color = if hill.far then H.farColor else H.color,
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
			shadow = false,
			name = if hill.far then "HorizonFarHill" else "HorizonHill",
			parent = model,
		})
	end
	model.Parent = kit.root
	return model
end

-- Jobs that fill the river channel beyond the bounds with Terrain water, at
-- most BootBudget.terrainJobVoxels voxels each; each returns its cost in
-- work units (B-013). Does not yield.
function Horizon.waterJobs(plan: Plan, terrain: Terrain?): { () -> number }
	local jobs: { () -> number } = {}
	local ground = terrain
	if not ground then
		return jobs
	end
	local blocks: { Ground.TerrainBlock } = {}
	for _, box in Horizon.layout(plan).river do
		local centre = CFrame.new(RIVER.x, (WATER_BED_Y + RIVER.waterY) / 2, box.cframe.Z)
		local size = Vector3.new(box.size.X, RIVER.waterY - WATER_BED_Y, box.size.Z)
		for _, piece in Ground.sliceBlock(centre, size, BOOT.terrainJobVoxels) do
			table.insert(blocks, piece)
		end
	end
	for _, batch in Ground.batchBlocks(blocks, BOOT.terrainJobVoxels) do
		table.insert(jobs, function(): number
			local voxels = 0
			for _, block in batch do
				ground:FillBlock(block.cframe, block.size, Enum.Material.Water)
				voxels += Ground.voxels(block.size)
			end
			return voxels / BOOT.voxelsPerUnit
		end)
	end
	return jobs
end

return Horizon
