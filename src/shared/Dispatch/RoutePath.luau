--!strict
--[[
	RoutePath — the road polyline from the officer to an incident, for the
	minimap / GPS line. Pure: works on any RoadGraph (WorldData.get().graph
	on the client).

		local points = RoutePath.build(graph, carPosition, carForward, incidentPosition)
		-- { Vector3 } along lane centre lines, or nil when no road route exists
]]

local RoadGraph = require(script.Parent.Parent.World.RoadGraph)

local RoutePath = {}

RoutePath.snapRange = 400 -- studs from a road at which either end still snaps to it
RoutePath.maxPoints = 240 -- longer polylines are thinned evenly

-- Points of `lane` whose distance along it lies inside [fromS, toS].
local function lanePoints(points: { Vector3 }, fromS: number, toS: number, out: { Vector3 })
	local travelled = 0
	for index, point in points do
		if index > 1 then
			travelled += (point - points[index - 1]).Magnitude
		end
		if travelled >= fromS and travelled <= toS then
			table.insert(out, point)
		end
	end
end

-- Thins a polyline to at most `limit` points, keeping both ends.
local function thin(points: { Vector3 }, limit: number): { Vector3 }
	if #points <= limit then
		return points
	end
	local result: { Vector3 } = {}
	local stride = (#points - 1) / (limit - 1)
	for index = 0, limit - 1 do
		table.insert(result, points[math.floor(1 + index * stride + 0.5)])
	end
	return result
end

-- Polyline from `from` (heading `forward`) to `to` along the road network,
-- or nil when either end is off-road or the target is unreachable.
function RoutePath.build(graph: RoadGraph.RoadGraph, from: Vector3, forward: Vector3?, to: Vector3): { Vector3 }?
	local start = graph:nearest(from, RoutePath.snapRange, forward)
	local finish = graph:nearest(to, RoutePath.snapRange)
	if not start or not finish then
		return nil
	end
	local lanes = graph:route(start.laneId, finish.laneId)
	if not lanes then
		return nil
	end
	local points: { Vector3 } = { from }
	for index, laneId in lanes do
		local lane = graph:lane(laneId)
		local fromS = if index == 1 then start.s else 0
		local toS = if index == #lanes then finish.s else math.huge
		if index == 1 and index == #lanes and toS < fromS then
			toS = fromS -- same lane, target just behind: go straight to it
		end
		lanePoints(lane.points, fromS, toS, points)
	end
	table.insert(points, to)
	return thin(points, RoutePath.maxPoints)
end

-- Length in studs of a polyline.
function RoutePath.length(points: { Vector3 }): number
	local total = 0
	for index = 2, #points do
		total += (points[index] - points[index - 1]).Magnitude
	end
	return total
end

return RoutePath
