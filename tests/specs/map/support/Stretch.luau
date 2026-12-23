-- Finds stretches of the real map by what they are, so specs never name lane
-- numbers: they change whenever the map is regenerated.
--
--   local Stretch = t.load("specs/map/support/Stretch")
--   local lanes = Stretch.find(graph, { lanes = 3, length = 3000 })   -- ids, left to right
--   local lanes = Stretch.find(graph, { exit = true })               -- its right lane leads to an exit

local Stretch = {}

function Stretch.find(graph, wanted)
	local count = wanted.lanes or 3
	for _, road in graph.plan.roads do
		if road.class ~= "Highway" or road.lanesPerDirection ~= count or #road.laneIds ~= count then
			continue
		end
		if wanted.road and road.name ~= wanted.road then
			continue
		end
		local lanes = road.laneIds
		if graph:length(lanes[1]) < (wanted.length or 3000) then
			continue
		end
		local splits = #graph:lane(lanes[count]).next > 1
		if wanted.exit ~= nil and splits ~= wanted.exit then
			continue
		end
		if wanted.tunnel ~= nil and (road.tunnel == true) ~= wanted.tunnel then
			continue
		end
		return table.clone(lanes)
	end
	error("no such stretch on the map")
end

return Stretch
