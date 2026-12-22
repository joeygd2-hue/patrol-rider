--!strict
--[[
	CityLayout — the surface street network of Meridian City inside the
	Beltway, the six diamond interchanges (overpass, terminals, ramps) and the
	Proving Grounds circuit, expressed as StreetNetwork nodes and edges.

	Streets are straight lines on an orthogonal grid. A node is created
	wherever two lines meet; consecutive nodes along a line become two-way
	edges. Downtown crossings are signalised.
]]

local Geometry = require(script.Parent.Geometry)
local Highway = require(script.Parent.Highway)
local PlanContext = require(script.Parent.PlanContext)
local StreetNetwork = require(script.Parent.StreetNetwork)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Context = PlanContext.Context

export type Line = {
	axis: "x" | "z", -- "x": north-south line at x = at; "z": east-west line at z = at
	at: number,
	from: number,
	to: number,
	name: string,
	class: PlanTypes.RoadClass,
	lanes: number, -- per direction
	speed: number,
}

export type Layout = {
	network: StreetNetwork.Network,
	lines: { Line },
	nodeAt: (x: number, z: number) -> number?,
	edgeLanes: { StreetNetwork.EdgeLanes },
	trackEdge: number,
	interchangeNodes: { { inner: number, outer: number } },
}

local S = WorldConfig.Speeds
local ROAD_Y = WorldConfig.RoadY
local HW = WorldConfig.Highway

local function line(
	axis: "x" | "z",
	at: number,
	from: number,
	to: number,
	name: string,
	class: PlanTypes.RoadClass,
	lanes: number,
	speed: number
): Line
	return { axis = axis, at = at, from = from, to = to, name = name, class = class, lanes = lanes, speed = speed }
end

local T = HW.terminalOffset
local NZ, SZ = -HW.halfZ + T, HW.halfZ - T -- north / south interchange terminals
local EX, WX = HW.halfX - T, -HW.halfX + T

local LINES: { Line } = {
	-- east-west
	line("z", -2800, -2700, -600, "Patrol Drive", "Street", 1, S.Street),
	line("z", -2800, -600, 2800, "Northgate Avenue", "Street", 1, S.Street),
	line("z", -1400, -2700, 4200, "North Street", "Street", 1, S.Street),
	line("z", -700, -2700, -600, "Canal Street", "Street", 1, S.Street),
	line("z", 700, -2700, -600, "Mill Street", "Street", 1, S.Street),
	line("z", -700, -600, 2800, "Union Street", "Arterial", 2, S.Downtown),
	line("z", 0, WX, EX, "Central Boulevard", "Arterial", 2, S.Arterial),
	line("z", 700, -600, 2800, "Market Street", "Arterial", 2, S.Downtown),
	line("z", 1400, -2700, 4200, "Harmon Street", "Street", 1, S.Street),
	line("z", 2200, -2700, 4200, "Elm Street", "Street", 1, S.Residential),
	line("z", 3000, -2700, 4200, "Oak Street", "Street", 1, S.Residential),
	line("z", 3600, -2700, 4200, "Birch Street", "Street", 1, S.Residential),
	line("z", -3100, 2800, 3350, "Proving Grounds Road", "Street", 1, S.Street),
	line("z", -3000, -4600, -3700, "Foundry Street", "Street", 1, S.Street),
	line("z", 3000, -4600, -3700, "Dock Street", "Street", 1, S.Street),
	-- north-south
	line("x", -4600, -3000, 3000, "Harbor Way", "Street", 1, S.Street),
	line("x", -3700, -3000, 3000, "Pier Road", "Street", 1, S.Street),
	line("x", -2700, -2800, 3600, "Riverside Drive", "Street", 1, S.Street),
	line("x", -1700, 1400, 3600, "Maple Avenue", "Street", 1, S.Residential),
	line("x", -600, NZ, SZ, "Meridian Avenue", "Arterial", 2, S.Arterial),
	line("x", 500, -1400, 1400, "Grand Avenue", "Arterial", 2, S.Downtown),
	line("x", 500, 1400, 3600, "Cedar Avenue", "Street", 1, S.Residential),
	line("x", 1600, -1400, 1400, "Federal Avenue", "Arterial", 2, S.Downtown),
	line("x", 1600, 1400, 3600, "Willow Avenue", "Street", 1, S.Residential),
	line("x", 2800, NZ, SZ, "Lakeshore Avenue", "Arterial", 2, S.Arterial),
	line("x", 4200, -1400, 3600, "Commerce Way", "Street", 1, S.Street),
}

-- Signalised crossings (downtown grid).
local SIGNAL_X = { -600, 500, 1600, 2800 }
local SIGNAL_Z = { -700, 0, 700 }

local DOWNTOWN = { minX = -600, maxX = 2800, minZ = -1400, maxZ = 1400 }

local CityLayout = {}

CityLayout.lines = LINES
CityLayout.track = { node = Vector3.new(3350, ROAD_Y, -3100), westX = 3750, eastX = 5150, z = -3100, radius = 400 }

local function key(x: number, z: number): string
	return string.format("%d,%d", math.floor(x + 0.5), math.floor(z + 0.5))
end

local function within(value: number, a: number, b: number): boolean
	return value >= math.min(a, b) - 0.5 and value <= math.max(a, b) + 0.5
end

-- Bridge hump for Central Boulevard over the river.
local function riverProfile(x0: number, x1: number): ((d: number) -> number)?
	local river = WorldConfig.River
	if not (within(river.x, x0, x1)) then
		return nil
	end
	local height = 12
	local plateauHalf = river.halfWidth + 60
	local ramp = 250
	return function(d: number): number
		local x = x0 + d * (if x1 > x0 then 1 else -1)
		local distance = math.abs(x - river.x)
		if distance <= plateauHalf then
			return ROAD_Y + height
		end
		return ROAD_Y + height * (1 - Geometry.smoothstep((distance - plateauHalf) / ramp))
	end
end

local function plateau(total: number, height: number, plateauHalf: number, ramp: number): (d: number) -> number
	return function(d: number): number
		local distance = math.abs(d - total / 2)
		if distance <= plateauHalf then
			return ROAD_Y + height
		end
		return ROAD_Y + height * (1 - Geometry.smoothstep((distance - plateauHalf) / ramp))
	end
end

-- Builds the street network description (nodes and edges, not yet lanes).
function CityLayout.describe(ctx: Context, highway: Highway.Result): Layout
	local network = StreetNetwork.new(ctx)
	local nodeIds: { [string]: number } = {}
	local function nodeAt(x: number, z: number): number?
		return nodeIds[key(x, z)]
	end
	local function ensureNode(x: number, z: number): number
		local k = key(x, z)
		local id = nodeIds[k]
		if id then
			return id
		end
		local signal = table.find(SIGNAL_X, x) ~= nil and table.find(SIGNAL_Z, z) ~= nil
		id = network:addNode(Vector3.new(x, ROAD_Y, z), signal)
		nodeIds[k] = id
		return id
	end

	-- Nodes along every line: crossings with other lines plus its endpoints.
	type Stop = { t: number, node: number }
	local stopsOf: { { Stop } } = {}
	for lineIndex, a in LINES do
		local stops: { Stop } = {}
		local function addStop(t: number)
			for _, stop in stops do
				if math.abs(stop.t - t) < 0.5 then
					return
				end
			end
			local x = if a.axis == "x" then a.at else t
			local z = if a.axis == "x" then t else a.at
			table.insert(stops, { t = t, node = ensureNode(x, z) })
		end
		addStop(a.from)
		for otherIndex, b in LINES do
			if otherIndex ~= lineIndex and b.axis ~= a.axis then
				if within(b.at, a.from, a.to) and within(a.at, b.from, b.to) then
					addStop(b.at)
				end
			end
		end
		addStop(a.to)
		table.sort(stops, function(p: Stop, q: Stop): boolean
			return p.t < q.t
		end)
		stopsOf[lineIndex] = stops
	end

	for lineIndex, a in LINES do
		local stops = stopsOf[lineIndex]
		for index = 1, #stops - 1 do
			local t0, t1 = stops[index].t, stops[index + 1].t
			local p0 = if a.axis == "x" then Vector3.new(a.at, ROAD_Y, t0) else Vector3.new(t0, ROAD_Y, a.at)
			local p1 = if a.axis == "x" then Vector3.new(a.at, ROAD_Y, t1) else Vector3.new(t1, ROAD_Y, a.at)
			local mid = (p0 + p1) / 2
			local downtown = mid.X >= DOWNTOWN.minX
				and mid.X <= DOWNTOWN.maxX
				and mid.Z >= DOWNTOWN.minZ
				and mid.Z <= DOWNTOWN.maxZ
			local speed = if downtown and a.class == "Arterial" then S.Downtown else a.speed
			local profile = if a.axis == "z" then riverProfile(t0, t1) else nil
			network:addEdge({
				from = stops[index].node,
				to = stops[index + 1].node,
				points = { p0, p1 },
				forward = a.lanes,
				backward = a.lanes,
				class = a.class,
				name = a.name,
				speed = speed,
				profile = profile,
				elevated = if profile then true else nil,
			})
		end
	end

	-- Interchanges: overpass between the inner and outer terminal, four ramps.
	local interchangeNodes: { { inner: number, outer: number } } = {}
	local rampEdges: { { number } } = {}
	for _, info in highway.interchanges do
		local innerPos = info.crossPoint + info.inward * T
		local inner = nodeAt(innerPos.X, innerPos.Z)
		assert(inner, `interchange {info.exit}: no street ends at its inner terminal`)
		local outerPos = info.crossPoint - info.inward * T
		local outer = network:addNode(Vector3.new(outerPos.X, ROAD_Y, outerPos.Z), false)
		table.insert(interchangeNodes, { inner = inner, outer = outer })
		local avenueLanes = 2
		network:addEdge({
			from = inner,
			to = outer,
			points = { Vector3.new(innerPos.X, ROAD_Y, innerPos.Z), Vector3.new(outerPos.X, ROAD_Y, outerPos.Z) },
			forward = avenueLanes,
			backward = avenueLanes,
			class = "Arterial",
			name = info.name,
			speed = S.Arterial,
			profile = plateau(2 * T, HW.overpassHeight, 130, 330),
			elevated = true,
		})

		local function rampTo(stub: Highway.Stub, nodePos: Vector3, name: string)
			local direction = stub.direction
			local approach = Vector3.new(nodePos.X, ROAD_Y, nodePos.Z) - direction * 120
			local chord = (approach - stub.point).Magnitude
			local points =
				Geometry.hermite(stub.point, direction * chord, approach, direction * chord, math.ceil(chord / 25))
			table.insert(points, Vector3.new(nodePos.X, ROAD_Y, nodePos.Z))
			return points
		end
		local function rampFrom(nodePos: Vector3, stub: Highway.Stub)
			local direction = stub.direction
			local start = Vector3.new(nodePos.X, ROAD_Y, nodePos.Z)
			local departure = start + direction * 120
			local chord = (stub.point - departure).Magnitude
			local curve =
				Geometry.hermite(departure, direction * chord, stub.point, direction * chord, math.ceil(chord / 25))
			table.insert(curve, 1, start)
			return curve
		end
		local exitName = `Exit {info.exit} Ramp`
		local entranceName = `Entrance {info.exit} Ramp`
		local function ramp(from: number?, to: number?, points: { Vector3 }, name: string): number
			return network:addEdge({
				from = from,
				to = to,
				points = points,
				forward = 1,
				backward = 0,
				class = "Ramp",
				name = name,
				speed = S.Ramp,
			})
		end
		table.insert(rampEdges, {
			ramp(nil, inner, rampTo(info.cwOff, innerPos, exitName), exitName),
			ramp(inner, nil, rampFrom(innerPos, info.cwOn), entranceName),
			ramp(nil, outer, rampTo(info.ccwOff, outerPos, exitName), exitName),
			ramp(outer, nil, rampFrom(outerPos, info.ccwOn), entranceName),
		})
	end

	-- Proving Grounds circuit: a one-way, two-lane oval driven clockwise from
	-- its west point, where the access road joins.
	local track = CityLayout.track
	local trackNode = nodeAt(track.node.X, track.node.Z)
	assert(trackNode, "proving grounds road must end at the circuit")
	local oval: { Vector3 } = {}
	local function arc(cx: number, angle0: number, angle1: number)
		local steps = math.ceil(math.abs(angle1 - angle0) * track.radius / 25)
		for step = 0, steps do
			local angle = angle0 + (angle1 - angle0) * step / steps
			local point =
				Vector3.new(cx + math.cos(angle) * track.radius, ROAD_Y, track.z + math.sin(angle) * track.radius)
			if #oval == 0 or (point - oval[#oval]).Magnitude > 1 then
				table.insert(oval, point)
			end
		end
	end
	arc(track.westX, math.pi, 1.5 * math.pi)
	arc(track.eastX, -0.5 * math.pi, 0.5 * math.pi)
	arc(track.westX, 0.5 * math.pi, math.pi)
	oval = Geometry.densify(oval, 200)
	local trackEdge = network:addEdge({
		from = trackNode,
		to = trackNode,
		points = oval,
		forward = 2,
		backward = 0,
		class = "Arterial",
		name = "Proving Grounds Circuit",
		speed = S.TestTrack,
	})

	local built = network:build()

	-- Link ramps to the highway aux lanes.
	local edgeLanes = built.edges
	for index, info in highway.interchanges do
		local ids = rampEdges[index]
		ctx:link(info.cwOff.laneId, edgeLanes[ids[1]].forward[1])
		ctx:link(edgeLanes[ids[2]].forward[1], info.cwOn.laneId)
		ctx:link(info.ccwOff.laneId, edgeLanes[ids[3]].forward[1])
		ctx:link(edgeLanes[ids[4]].forward[1], info.ccwOn.laneId)
	end

	return {
		network = network,
		lines = LINES,
		nodeAt = nodeAt,
		edgeLanes = edgeLanes,
		trackEdge = trackEdge,
		interchangeNodes = interchangeNodes,
	}
end

return CityLayout
