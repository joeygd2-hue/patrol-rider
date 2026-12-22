--!strict
--[[
	StreetNetwork — turns a node/edge description of surface roads into
	lanes. Edges are centre-line polylines between nodes (or a free end that
	the caller links itself, used for highway ramps). Every node gets connector
	lanes for each permitted movement (straight / left / right), stop-line
	control (signal, stop, yield) on the approaching lanes, a fixed-time
	signal when requested and an Intersection entry for naming.

	Right-hand traffic: forward lanes sit to the right of the centre line;
	lane 1 is the leftmost (next to the centre line).
]]

local Geometry = require(script.Parent.Geometry)
local PlanContext = require(script.Parent.PlanContext)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Context = PlanContext.Context
type RoadClass = PlanTypes.RoadClass

export type EdgeSpec = {
	from: number?, -- node id, nil for a free end
	to: number?,
	points: { Vector3 }, -- untrimmed centre line from `from` to `to`
	forward: number, -- lanes from -> to
	backward: number, -- lanes to -> from
	class: RoadClass,
	name: string,
	speed: number,
	median: number?, -- gap between the directions (two-way roads)
	profile: ((d: number) -> number)?, -- absolute surface Y by distance from `from`
	elevated: boolean?,
	district: string?,
}

export type NodeSpec = {
	position: Vector3,
	signal: boolean?,
}

export type EdgeLanes = { forward: { number }, backward: { number }, roadId: number }

export type Network = {
	addNode: (self: Network, position: Vector3, signal: boolean?) -> number,
	addEdge: (self: Network, spec: EdgeSpec) -> number,
	build: (self: Network) -> { edges: { EdgeLanes }, radius: { number } },
	nodes: { NodeSpec },
	edges: { EdgeSpec },
}

type Leg = {
	edge: number,
	atStart: boolean,
	direction: Vector3, -- pointing away from the node
	incoming: { number }, -- lanes ending at the node, left to right
	outgoing: { number }, -- lanes leaving the node, left to right
}

local LANE = WorldConfig.LaneWidth
local SHOULDER = 2

local StreetNetwork = {}
StreetNetwork.__index = StreetNetwork

local RANK: { [string]: number } = { Highway = 4, Arterial = 3, Street = 2, Ramp = 1 }

function StreetNetwork.new(ctx: Context): Network
	local self = setmetatable({ ctx = ctx, nodes = {}, edges = {} }, StreetNetwork)
	return (self :: any) :: Network
end

-- Adds a node; returns its id. Does not yield.
function StreetNetwork.addNode(self: any, position: Vector3, signal: boolean?): number
	local node: NodeSpec = { position = position, signal = signal }
	table.insert(self.nodes, node)
	return #self.nodes
end

-- Adds an edge; returns its id. Does not yield.
function StreetNetwork.addEdge(self: any, spec: EdgeSpec): number
	table.insert(self.edges, spec)
	return #self.edges
end

local function edgeHalfWidth(spec: EdgeSpec): number
	return ((spec.forward + spec.backward) * LANE + (spec.median or 0)) / 2 + SHOULDER
end

-- Lateral offset of lane `index` (1 = leftmost) of a direction with `count`
-- lanes, right of travel.
local function laneOffset(spec: EdgeSpec, index: number, count: number): number
	if spec.forward == 0 or spec.backward == 0 then
		return (index - (count + 1) / 2) * LANE
	end
	return (spec.median or 0) / 2 + (index - 0.5) * LANE
end

-- Builds every lane, road, connector, signal and intersection. Does not yield.
function StreetNetwork.build(self: any): { edges: { EdgeLanes }, radius: { number } }
	local ctx: Context = self.ctx
	local nodes: { NodeSpec } = self.nodes
	local edges: { EdgeSpec } = self.edges
	local lanes = ctx.plan.lanes

	-- Node radius from the widest leg.
	local radius: { number } = {}
	local degree: { number } = {}
	for index = 1, #nodes do
		radius[index] = 0
		degree[index] = 0
	end
	for _, spec in edges do
		for _, nodeId in { spec.from, spec.to } do
			if nodeId then
				radius[nodeId] = math.max(radius[nodeId], edgeHalfWidth(spec) + 10)
				degree[nodeId] += 1
			end
		end
	end

	-- Edge lanes and roads.
	local result: { EdgeLanes } = {}
	local legsOf: { { Leg } } = {}
	for index = 1, #nodes do
		legsOf[index] = {}
	end
	for edgeId, spec in edges do
		local total = Geometry.length(spec.points)
		local d0 = if spec.from then radius[spec.from] else 0
		local d1 = total - (if spec.to then radius[spec.to] else 0)
		assert(d1 - d0 > 4, `edge {edgeId} ({spec.name}) is shorter than its intersections`)
		local centre = Geometry.slice(spec.points, d0, d1)
		local profile = spec.profile
		if profile then
			centre = Geometry.densify(centre, 25)
			local travelled = d0
			for index, point in centre do
				if index > 1 then
					travelled += (Vector3.new(point.X, 0, point.Z) - Vector3.new(
						centre[index - 1].X,
						0,
						centre[index - 1].Z
					)).Magnitude
				end
				centre[index] = Vector3.new(point.X, profile(travelled), point.Z)
			end
		end
		local backwardCentre = Geometry.reversed(centre)

		local function makeLanes(count: number, line: { Vector3 }): { number }
			local ids: { number } = {}
			for laneIndex = 1, count do
				local lane = ctx:addLane({
					class = spec.class,
					points = Geometry.offset(line, laneOffset(spec, laneIndex, count)),
					speedLimit = spec.speed,
					roadName = spec.name,
					district = spec.district,
					elevated = spec.elevated,
				})
				table.insert(ids, lane.id)
				if laneIndex > 1 then
					ctx:neighbours(ids[laneIndex - 1], lane.id)
				end
			end
			return ids
		end
		local forward = makeLanes(spec.forward, centre)
		local backward = makeLanes(spec.backward, backwardCentre)
		local laneIds = table.clone(forward)
		for _, id in backward do
			table.insert(laneIds, id)
		end
		local road = ctx:addRoad({
			id = 0,
			name = spec.name,
			class = spec.class,
			points = centre,
			width = edgeHalfWidth(spec) * 2,
			lanesPerDirection = math.max(spec.forward, spec.backward),
			oneWay = spec.backward == 0,
			speedLimit = spec.speed,
			district = spec.district or ctx:districtAt(centre[(#centre + 1) // 2]),
			laneIds = laneIds,
			elevated = spec.elevated,
		})
		result[edgeId] = { forward = forward, backward = backward, roadId = road.id }

		if spec.from then
			local direction = Geometry.flatUnit(centre[2] - centre[1])
			table.insert(legsOf[spec.from], {
				edge = edgeId,
				atStart = true,
				direction = direction,
				incoming = backward,
				outgoing = forward,
			})
		end
		if spec.to then
			local count = #centre
			local direction = Geometry.flatUnit(centre[count - 1] - centre[count])
			table.insert(legsOf[spec.to], {
				edge = edgeId,
				atStart = false,
				direction = direction,
				incoming = forward,
				outgoing = backward,
			})
		end
	end

	-- Nodes: connectors, control, signals, intersections.
	local timing = WorldConfig.Signal
	for nodeId, node in nodes do
		local legs = legsOf[nodeId]
		assert(#legs >= 2, `node {nodeId} at {node.position} is a dead end`)
		local district = ctx:districtAt(node.position)

		local signalId: number? = nil
		if node.signal then
			local cycle = (timing.green + timing.yellow + timing.allRed) * 2
			local offset = ((node.position.X + 8000) / 45) % cycle
			signalId = ctx:addSignal(node.position, offset, timing).id
		end

		local maxRank, allStreet = 0, true
		for _, leg in legs do
			local class = edges[leg.edge].class
			maxRank = math.max(maxRank, RANK[class])
			if class ~= "Street" then
				allStreet = false
			end
		end

		for inIndex, legIn in legs do
			local incoming = legIn.incoming
			local n = #incoming
			if n == 0 then
				continue
			end
			local specIn = edges[legIn.edge]
			local travel = -legIn.direction

			type Target = { leg: Leg, angle: number }
			local straight: Target? = nil
			local lefts: { Target } = {}
			local rights: { Target } = {}
			for outIndex, legOut in legs do
				if outIndex == inIndex or #legOut.outgoing == 0 then
					continue
				end
				local angle = Geometry.turnAngle(travel, legOut.direction)
				if math.abs(angle) > math.rad(150) then
					continue
				end
				local target: Target = { leg = legOut, angle = angle }
				if
					math.abs(angle) < math.rad(35) and (straight == nil or math.abs(angle) < math.abs(straight.angle))
				then
					if straight then
						table.insert(if straight.angle > 0 then rights else lefts, straight)
					end
					straight = target
				elseif angle > 0 then
					table.insert(rights, target)
				else
					table.insert(lefts, target)
				end
			end

			local function connect(fromId: number, legOut: Leg, outLane: number, turn: "straight" | "left" | "right")
				local fromLane = lanes[fromId]
				local toLane = lanes[outLane]
				local a = fromLane.points[#fromLane.points]
				local b = toLane.points[1]
				local chord = (b - a).Magnitude
				local angle = Geometry.turnAngle(travel, legOut.direction)
				local k = chord * (1 + 0.17 * math.abs(math.sin(angle)))
				local segments = math.clamp(math.ceil(chord / 8), 2, 10)
				local specOut = edges[legOut.edge]
				local connector = ctx:addLane({
					class = specOut.class,
					points = Geometry.hermite(a, travel * k, b, legOut.direction * k, segments),
					speedLimit = if turn == "straight"
						then math.min(specIn.speed, specOut.speed)
						else math.min(WorldConfig.Speeds.TurnConnector, specOut.speed),
					roadName = if turn == "straight" then specIn.name else specOut.name,
					district = district,
					connector = true,
					turn = turn,
				})
				ctx:link(fromId, connector.id)
				ctx:link(connector.id, outLane)
			end

			local assigned: { [number]: boolean } = {}
			local s = straight
			if s then
				local m = #s.leg.outgoing
				for laneIndex = 1, n do
					connect(incoming[laneIndex], s.leg, s.leg.outgoing[math.min(laneIndex, m)], "straight")
					assigned[laneIndex] = true
				end
			end
			for _, target in lefts do
				connect(incoming[1], target.leg, target.leg.outgoing[1], "left")
				assigned[1] = true
			end
			for _, target in rights do
				local outgoing = target.leg.outgoing
				connect(incoming[n], target.leg, outgoing[#outgoing], "right")
				assigned[n] = true
			end
			for laneIndex = 1, n do
				if not assigned[laneIndex] then
					local side = if laneIndex <= n / 2 then lefts else rights
					if #side == 0 then
						side = if #lefts > 0 then lefts else rights
					end
					for _, target in side do
						local outgoing = target.leg.outgoing
						local outLane = if side == lefts then outgoing[1] else outgoing[#outgoing]
						connect(incoming[laneIndex], target.leg, outLane, if side == lefts then "left" else "right")
					end
				end
			end

			-- Stop-line control for the approach.
			for _, laneId in incoming do
				local lane = lanes[laneId]
				assert(#lane.next > 0, `lane {laneId} ({lane.roadName}) has no movement at node {nodeId}`)
				if signalId then
					lane.control = "signal"
					lane.signalId = signalId
					lane.signalGroup = if math.abs(travel.Z) >= math.abs(travel.X) then 1 else 2
				elseif #legs <= 2 then
					lane.control = nil
				elseif allStreet then
					lane.control = "stop"
				elseif RANK[specIn.class] == maxRank then
					lane.control = nil
				elseif specIn.class == "Ramp" then
					lane.control = "yield"
				else
					lane.control = "stop"
				end
			end
		end

		local names: { string } = {}
		for _, leg in legs do
			local name = edges[leg.edge].name
			if not table.find(names, name) then
				table.insert(names, name)
			end
		end
		if #legs >= 3 or #names >= 2 then
			ctx:addIntersection(node.position, radius[nodeId], names, signalId)
		end
	end

	return { edges = result, radius = radius }
end

return StreetNetwork
