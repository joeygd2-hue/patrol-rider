--!strict
--[[
	WorldData — the plan of the road network and its lane graph, generated once per
	peer from GameConfig.WorldSeed. Because MapPlan is pure and
	deterministic, the server and every client hold identical data without
	any replication.
]]

local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local MapPlan = require(script.Parent.Map.MapPlan)
local PlanTypes = require(script.Parent.PlanTypes)
local RoadGraph = require(script.Parent.RoadGraph)

export type World = { plan: PlanTypes.Plan, graph: RoadGraph.RoadGraph }

local WorldData = {}

local cached: World? = nil

-- The plan and lane graph for this place. Deterministic, memoised; identical
-- on the server and on every client. Does not yield (first call ~0.1 s).
function WorldData.get(): World
	if cached then
		return cached
	end
	local plan = MapPlan.generate(GameConfig.WorldSeed)
	local world: World = { plan = plan, graph = RoadGraph.new(plan) }
	cached = world
	return world
end

return WorldData
