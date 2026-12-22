--!strict
--[[
	Buildings — fills ordinary Plan blocks, styled by kind (special sites are
	built by Sites):

	  * Tower       -> Towers (podium, facade panels with window grids, belts,
	                   fins, setback, flat / slanted / stepped crown, beacon);
	  * Commercial, House, Warehouse, Port, Civic -> LowRise.

	Night lighting goes through EnvironmentController's existing hooks only:
	`Tags.Window` (deterministic lit subset), `Tags.CatsEye` + attribute
	CatsEye = a WorldConfig.NightLooks look (Neon at night, painted by day),
	`Tags.Beacon`. Variety is deterministic per block (Core/Rng).
]]

local Kit = require(script.Parent.Kit)
local LowRise = require(script.Parent.LowRise)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local Frontage = require(script.Parent.Frontage)
local Towers = require(script.Parent.Towers)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan
export type Job = () -> number? -- may return extra work units (WorldBuilder.step)
export type TowerShape = Towers.TowerShape

local Buildings = {}
local BOOT = WorldConfig.BootBudget
local CELL_JOBS = 8 -- lane ranges of the street set (one build job each)

local STYLES: { [string]: (Kit, Block, Rng.Rng, LowRise.Cells?, boolean?) -> () } = {}
for kind, style in LowRise.styles do
	STYLES[kind] = style
end

-- The tower massing for `block` (footprint, height, setback, crown). Pure;
-- the same answer the builder uses (the Skyline replays it).
function Buildings.towerShape(block: Block, seed: number): TowerShape
	return Towers.shape(block, seed)
end

-- Spatial set (32-stud cells) of city street lane points; used to turn shop
-- signs and house windows toward the street. Adds the lanes
-- plan.lanes[first..last] to `cells` (so the set can be built over several
-- jobs).
local function addStreetCells(cells: LowRise.Cells, plan: Plan, first: number, last: number)
	for laneIndex = first, last do
		local lane = plan.lanes[laneIndex]
		if lane.class == "Arterial" or lane.class == "Street" then
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 24))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					cells[math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)] = true
				end
			end
		end
	end
end

local function buildBlock(kit: Kit, block: Block, seed: number, roadCells: LowRise.Cells?, detailed: boolean)
	if block.kind == "Tower" then
		Towers.build(kit, block, seed)
		return
	end
	local style = STYLES[block.kind]
	if style then
		style(kit, block, Rng.new(seed * 31 + block.id * 7919), roadCells, detailed)
	end
end

-- Jobs that fill every ordinary block, 20 blocks per job. `plan` (optional)
-- lets shop signs and house windows face the street.
function Buildings.jobs(kit: Kit, blocks: { Block }, seed: number, plan: Plan?): { Job }
	local jobs: { Job } = {}
	-- the street set first, in jobs of its own (B-013: 60 ms in one step when
	-- the first building job built it), each costed at a third of a frame
	-- (the first also picks the blocks with a detailed street front)
	local roadCells: LowRise.Cells? = nil
	local frontage: { [number]: boolean } = {}
	if plan then
		local cells: LowRise.Cells = {}
		roadCells = cells
		local lanes = #plan.lanes
		for k = 0, CELL_JOBS - 1 do
			local first, last = math.floor(k * lanes / CELL_JOBS) + 1, math.floor((k + 1) * lanes / CELL_JOBS)
			table.insert(jobs, function(): number?
				if k == 0 then
					frontage = Frontage.select(plan)
				end
				addStreetCells(cells, plan, first, last)
				return BOOT.unitsPerFrame / 3
			end)
		end
	end
	local batch: { Block } = {}
	local function flush()
		local list = batch
		batch = {}
		table.insert(jobs, function(): number?
			for _, block in list do
				buildBlock(kit, block, seed, roadCells, frontage[block.id] == true)
			end
			return nil
		end)
	end
	for _, block in blocks do
		if block.kind == "Tower" or STYLES[block.kind] then
			table.insert(batch, block)
			if #batch >= 20 then
				flush()
			end
		end
	end
	if #batch > 0 then
		flush()
	end
	return jobs
end

Buildings.kinds = { "Tower", "Commercial", "House", "Warehouse", "Port", "Civic" }

return Buildings
