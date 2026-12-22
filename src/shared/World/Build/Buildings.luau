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
local Towers = require(script.Parent.Towers)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan
export type Job = () -> ()
export type TowerShape = Towers.TowerShape

local Buildings = {}

local STYLES: { [string]: (Kit, Block, Rng.Rng, LowRise.Cells?) -> () } = {}
for kind, style in LowRise.styles do
	STYLES[kind] = style
end

-- The tower massing for `block` (footprint, height, setback, crown). Pure;
-- the same answer the builder uses (the Skyline replays it).
function Buildings.towerShape(block: Block, seed: number): TowerShape
	return Towers.shape(block, seed)
end

-- Spatial set (32-stud cells) of city street lane points; used to turn shop
-- signs and house windows toward the street.
local function streetCells(plan: Plan?): LowRise.Cells?
	if not plan then
		return nil
	end
	local result: LowRise.Cells = {}
	for _, lane in plan.lanes do
		if lane.class == "Arterial" or lane.class == "Street" then
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 24))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					result[math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)] = true
				end
			end
		end
	end
	return result
end

local function buildBlock(kit: Kit, block: Block, seed: number, roadCells: LowRise.Cells?)
	if block.kind == "Tower" then
		Towers.build(kit, block, seed)
		return
	end
	local style = STYLES[block.kind]
	if style then
		style(kit, block, Rng.new(seed * 31 + block.id * 7919), roadCells)
	end
end

-- Jobs that fill every ordinary block, 20 blocks per job. `plan` (optional)
-- lets shop signs and house windows face the street.
function Buildings.jobs(kit: Kit, blocks: { Block }, seed: number, plan: Plan?): { Job }
	local jobs: { Job } = {}
	local roadCells: LowRise.Cells? = nil
	local cellsReady = false
	local batch: { Block } = {}
	local function flush()
		local list = batch
		batch = {}
		table.insert(jobs, function()
			if not cellsReady then
				roadCells = streetCells(plan)
				cellsReady = true
			end
			for _, block in list do
				buildBlock(kit, block, seed, roadCells)
			end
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
