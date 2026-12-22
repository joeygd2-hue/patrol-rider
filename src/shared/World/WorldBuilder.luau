--!strict
--[[
	WorldBuilder — turns a Plan into anchored geometry under a root Instance
	(Workspace.World on the server).

		local builder = WorldBuilder.new(plan, worldFolder)
		builder:buildAll()                    -- tests: everything at once
		while not builder:step(300, os.clock() + 0.03) do   -- server boot: ~300 work
			RunService.Heartbeat:Wait()                     -- units or 30 ms per frame
		end
		builder.kit.counts                    -- parts per category

	A job may return a number: extra work units it did besides creating parts.

	Geometry is grouped into spatial chunk Models per category
	(World/<Category>/<cx>_<cz>), plus the persistent World/Ground (land and
	sea) and World/HarborBridge. Road surfaces lie exactly at lane-point
	height. The start lot with the character SpawnLocation is built first so
	joining players have somewhere to stand.
]]

local Expressway = require(script.Parent.Build.Expressway)
local Kit = require(script.Parent.Build.Kit)
local PlanTypes = require(script.Parent.PlanTypes)
local Staging = require(script.Parent.Build.Staging)
local StreetFurniture = require(script.Parent.Props.StreetFurniture)

type Plan = PlanTypes.Plan
type Job = () -> ...any -- may return a number: extra work units (see step)

export type Builder = {
	plan: Plan,
	kit: Kit.Kit,
	jobCount: number,
	done: (self: Builder) -> boolean,
	progress: (self: Builder) -> number,
	step: (self: Builder, partBudget: number, deadline: number?, clock: (() -> number)?) -> boolean,
	buildAll: (self: Builder) -> (),
	-- jobs that threw, in order: the build skips them and carries on
	failures: { { index: number, message: string } },
}

local WorldBuilder = {}
WorldBuilder.__index = WorldBuilder

-- Prepares (but does not run) every build job. Does not yield.
function WorldBuilder.new(plan: Plan, root: Instance): Builder
	local kit = Kit.new(root)
	local jobs: { Job } = {}
	-- job lists of the build modules: `() -> ()` or `() -> number?` (cost) closures
	local function append(list: { any })
		for _, job in list do
			table.insert(jobs, job :: Job)
		end
	end
	local lot = Staging.find(plan)
	if lot then
		table.insert(jobs, function()
			Staging.build(kit, lot)
		end)
	end
	append(Expressway.jobs(kit))
	append(StreetFurniture.jobs(kit, plan))
	local self =
		setmetatable({ plan = plan, kit = kit, jobCount = #jobs, failures = {}, _jobs = jobs, _next = 1 }, WorldBuilder)
	return (self :: any) :: Builder
end

function WorldBuilder.done(self: any): boolean
	return self._next > #self._jobs
end

-- Fraction of jobs completed, 0..1.
function WorldBuilder.progress(self: any): number
	return math.min((self._next - 1) / math.max(#self._jobs, 1), 1)
end

-- Runs jobs until about `partBudget` work units were spent (one per part
-- created plus the units a job returns) or, after at least one job,
-- `clock()` (default os.clock) reaches `deadline` (seconds; optional); true
-- when finished.
-- Does not yield (the caller yields between steps). A job that throws is
-- recorded in `failures` and skipped, so one broken piece of decoration cannot
-- stop the world from becoming ready (the engine refused a Terrain write on
-- 2026-12-22 and the whole build stopped).
function WorldBuilder.step(self: any, partBudget: number, deadline: number?, clock: (() -> number)?): boolean
	local now = clock or os.clock -- tests may pass another clock
	local jobs: { Job } = self._jobs
	local startTotal = self.kit.total
	local extra = 0
	local ran = 0
	while self._next <= #jobs and (self.kit.total - startTotal) + extra < partBudget do
		if ran > 0 and deadline and now() >= deadline then
			break
		end
		local index = self._next
		self._next += 1
		ran += 1
		local ok, result = pcall(jobs[index])
		if not ok then
			table.insert(self.failures, { index = index, message = tostring(result) })
		elseif type(result) == "number" then
			extra += result
		end
	end
	return self._next > #jobs
end

-- Builds everything immediately. Does not yield.
function WorldBuilder.buildAll(self: any)
	self:step(math.huge)
end

return WorldBuilder
