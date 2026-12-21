--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local FixturePlans = require(script.Parent.FixturePlans)
local PlanTypes = require(script.Parent.PlanTypes)
local RoadGraph = require(script.Parent.RoadGraph)

export type World = { plan: PlanTypes.Plan, graph: RoadGraph.RoadGraph }

local WorldData = {}

local cached: World? = nil

-- The plan and lane graph for this place. Deterministic, memoised; identical
-- on the server and on every client. Does not yield.
function WorldData.get(): World
	if cached then
		return cached
	end
	local plan = FixturePlans.ring({ width = 2400, height = 1600, cornerRadius = 120, y = 0.5 })
	local world: World = { plan = plan, graph = RoadGraph.new(plan) }
	cached = world
	return world
end

return WorldData
