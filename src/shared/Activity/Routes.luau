--!strict
--[[
	Routes — Time Attack checkpoint routes generated from the road graph, so
	every gate sits on a lane centre line of a real road. Pure and
	deterministic: the server, every client and the tests build identical
	routes from the same plan.

	A route starts at its variant's spawn (on the road, facing travel) and
	walks the lane graph with a chooser for the variant's `walk`:

		beltway   stay on the Meridian Beltway carriageway for `length` studs
		tunnel    the Beltway, extended until a tunnel has been passed
		targets   shortest lane routes through the variant's `targets` in turn
		          (off the Beltway down a ramp into the city; through Downtown)

	Gates are spaced evenly along the walked distance; the last is the finish.

		Routes.build(graph, plan, variant, start: CFrame) -> Route?
		Routes.forVariant(graph, plan, variant, spawns) -> Route?   (memoised per variant id)
]]

local Activities = require(script.Parent.Parent.Config.Activities)

export type Route = {
	gates: { Vector3 }, -- gate centres on lane centre lines, in order; the last is the finish
	distances: { number }, -- road distance from the start to each gate (studs)
	length: number, -- road distance start -> finish
	lanes: { number }, -- every lane the walk entered, in order
	tunnel: boolean, -- the route passes through a tunnel
	par: number, -- seconds for an S at the variant's par speed
}

local Routes = {}

local BELTWAY = "Meridian Beltway"
local MAX_STEPS = 400

local cache: { [string]: Route } = {}

-- Beltway walks: at every split stay on the Beltway carriageway.
local function beltwayChooser(graph: any): (from: any, options: { number }) -> number
	return function(_from: any, options: { number }): number
		for _, option in options do
			local lane = graph:lane(option)
			if lane.roadName == BELTWAY and lane.class == "Highway" then
				return option
			end
		end
		return options[1]
	end
end

-- Lane path through `targets` in turn (shortest routes on the lane graph,
-- lane changes included). Returns the path and the stop position on its
-- last lane.
local function targetPath(graph: any, startLane: number, targets: { Vector3 }): ({ number }, number?)
	local path = { startLane }
	local current = startLane
	local stopAt: number? = nil
	local from = graph:sample(startLane, 0)
	for _, target in targets do
		-- the lane near the target that heads the way we are travelling
		local heading = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
		local hit = graph:nearest(target, 400, if heading.Magnitude > 1 then heading.Unit else nil)
		from = target
		if hit and hit.laneId ~= current then
			local leg = graph:route(current, hit.laneId)
			if leg then
				for index = 2, #leg do
					table.insert(path, leg[index])
				end
				current = hit.laneId
				stopAt = hit.s
			end
		end
	end
	return path, stopAt
end

-- Builds a route for `variant` from the start pose. nil when the variant has
-- no route or the start is not on a road.
function Routes.build(graph: any, plan: any, variant: Activities.VariantDef, start: CFrame): Route?
	local spec = variant.route
	if not spec then
		return nil
	end
	local hit = graph:nearest(start.Position, 80, start.LookVector)
	if not hit then
		return nil
	end
	local walked = 0
	local laneId, s = hit.laneId, hit.s
	local lanes: { number } = { laneId }
	local tunnel = graph:lane(laneId).tunnel == true
	local samples: { { position: Vector3, distance: number } } =
		{ { position = graph:sample(laneId, s), distance = 0 } }
	local step = 20
	local function sample()
		table.insert(samples, { position = graph:sample(laneId, s), distance = walked })
	end
	if spec.walk == "targets" then
		local targets = spec.targets or {}
		local path, stopAt = targetPath(graph, laneId, targets)
		for index, id in path do
			if index > 1 then
				local previous = graph:lane(path[index - 1])
				if previous.left == id or previous.right == id then
					s = graph:mapToNeighbour(path[index - 1], s, id) -- change lanes here
				else
					s = 0
				end
				laneId = id
				table.insert(lanes, id)
				tunnel = tunnel or graph:lane(id).tunnel == true
			end
			local finish = if index == #path and stopAt then math.max(s, stopAt :: number) else graph:length(id)
			while s < finish - 1e-6 and walked < spec.length * 2 do
				local move = math.min(step, finish - s)
				s += move
				walked += move
				sample()
			end
		end
	else
		local choose = beltwayChooser(graph)
		local tunnelExitAt: number? = nil
		local function done(): boolean
			if spec.walk == "tunnel" then
				if tunnelExitAt then
					return walked >= math.max(spec.length, (tunnelExitAt :: number) + 800)
				end
				return walked >= spec.length * 1.6
			end
			return walked >= spec.length
		end
		for _ = 1, MAX_STEPS * 20 do
			if done() then
				break
			end
			local room = graph:length(laneId) - s
			if step <= room then
				s += step
				walked += step
			else
				walked += room
				local lane = graph:lane(laneId)
				if #lane.next == 0 then
					break
				end
				local pick = if #lane.next > 1 then choose(lane, lane.next) else lane.next[1]
				laneId, s = pick, 0
				table.insert(lanes, laneId)
				if graph:lane(laneId).tunnel then
					tunnel = true
				elseif tunnel and tunnelExitAt == nil then
					tunnelExitAt = walked
				end
			end
			sample()
		end
	end
	if walked <= 0 then
		return nil
	end
	-- gates evenly spaced along the walk
	local gates: { Vector3 } = {}
	local distances: { number } = {}
	local count = math.max(1, spec.gates)
	local cursor = 1
	for index = 1, count do
		local want = walked * index / count
		while cursor < #samples and samples[cursor].distance < want do
			cursor += 1
		end
		table.insert(gates, samples[cursor].position)
		table.insert(distances, samples[cursor].distance)
	end
	return {
		gates = gates,
		distances = distances,
		length = walked,
		lanes = lanes,
		tunnel = tunnel,
		par = walked / spec.parSpeed,
	}
end

-- The route of a variant from its spawn, memoised per variant id. `spawns`
-- is the plan's spawn list.
function Routes.forVariant(graph: any, plan: any, variant: Activities.VariantDef): Route?
	local cached = cache[variant.id]
	if cached then
		return cached
	end
	local start: CFrame? = nil
	for _, spawn in plan.spawns do
		if spawn.id == variant.spawn then
			start = spawn.cframe
		end
	end
	if not start then
		return nil
	end
	local route = Routes.build(graph, plan, variant, start :: CFrame)
	if route then
		cache[variant.id] = route
	end
	return route
end

return Routes
