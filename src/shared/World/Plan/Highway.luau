--!strict
--[[
	Highway — lanes of the Meridian Beltway: a divided loop with four lanes per
	carriageway. The clockwise carriageway ("cw") is the inner one (its right
	side faces the city); the counter-clockwise one ("ccw") is the outer.

	Each carriageway has its own distance `u` (cw: u = s, ccw: u = L - s where
	s is the clockwise distance along the loop centre line). Lanes are split
	into sections at every event (aux lanes, bridges, tunnels) so that
	left/right neighbours, flags and speed limits are constant per section.

	Deceleration lanes leave lane 4 (the right lane) with a taper; acceleration
	lanes taper back into it. Ramps themselves are built by StreetNetwork from
	the returned stubs.
]]

local Geometry = require(script.Parent.Geometry)
local PlanContext = require(script.Parent.PlanContext)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Context = PlanContext.Context
type Path = Geometry.Path

export type Carriageway = "cw" | "ccw"

export type Stub = {
	laneId: number,
	point: Vector3,
	direction: Vector3,
}

export type InterchangeInfo = {
	exit: number,
	name: string,
	s: number,
	crossPoint: Vector3, -- loop centre line at the crossing (road height)
	tangent: Vector3, -- clockwise travel direction
	inward: Vector3, -- toward the city
	cwOff: Stub,
	cwOn: Stub,
	ccwOff: Stub,
	ccwOn: Stub,
}

export type RestAreaInfo = {
	name: string,
	carriageway: Carriageway,
	laneId: number,
	u0: number, -- start of the parking stretch (carriageway distance)
	u1: number,
}

export type Result = {
	path: Path,
	length: number,
	elevation: (s: number) -> number,
	interchanges: { InterchangeInfo },
	restAreas: { RestAreaInfo },
	sectionLanes: { [Carriageway]: { { number } } }, -- per section: lane ids 1..4
	positionAt: (carriageway: Carriageway, u: number, offset: number) -> (Vector3, Vector3),
}

type Interval = { a: number, b: number }
type AuxSpec = { a: number, b: number, kind: "off" | "on", key: string }

local Highway = {}

local cfg = WorldConfig.Highway
local LANE = cfg.laneWidth
local ROAD_Y = WorldConfig.RoadY

function Highway.build(ctx: Context): Result
	local path = Geometry.roundedRectangle(cfg.halfX, cfg.halfZ, cfg.cornerRadius)
	local L = path.length

	-- Clockwise distance of each interchange cross road.
	local sideSegment: { [string]: number } = { north = 1, east = 3, south = 5, west = 7 }
	local interchangeS: { number } = {}
	for index, def in cfg.interchanges do
		local segment = path.segments[sideSegment[def.side]]
		local along = if def.side == "north" or def.side == "south"
			then (def.at - segment.ax) / segment.dx
			else (def.at - segment.az) / segment.dz
		interchangeS[index] = segment.s0 + along
	end

	-- Elevation profile -------------------------------------------------
	type Feature = { a: number, b: number, f: (s: number) -> number }
	local features: { Feature } = {}
	for _, bridge in cfg.bridges do
		local c, p, r, h = bridge.s, bridge.plateau, bridge.ramp, bridge.height
		table.insert(features, {
			a = c - p - r,
			b = c + p + r,
			f = function(s: number): number
				local d = math.abs(s - c)
				if d <= p then
					return h
				end
				return h * (1 - Geometry.smoothstep((d - p) / r))
			end,
		})
	end
	for _, crest in cfg.crests do
		local c, hw, h = crest.s, crest.halfWidth, crest.height
		table.insert(features, {
			a = c - hw,
			b = c + hw,
			f = function(s: number): number
				return h * 0.5 * (1 + math.cos(math.pi * (s - c) / hw))
			end,
		})
	end
	local function elevation(s: number): number
		local wrapped = s % L
		for _, feature in features do
			if wrapped >= feature.a and wrapped <= feature.b then
				return feature.f(wrapped)
			end
		end
		return 0
	end

	local elevatedIntervals: { Interval } = {}
	for _, bridge in cfg.bridges do
		local reach = bridge.plateau + bridge.ramp * 0.7
		table.insert(elevatedIntervals, { a = bridge.s - reach, b = bridge.s + reach })
	end
	local tunnelIntervals: { Interval } = {}
	for _, tunnel in cfg.tunnels do
		table.insert(tunnelIntervals, { a = tunnel.s0, b = tunnel.s1 })
	end

	local function toS(carriageway: Carriageway, u: number): number
		return if carriageway == "cw" then u else L - u
	end

	local function positionAt(carriageway: Carriageway, u: number, offset: number): (Vector3, Vector3)
		local s = toS(carriageway, u)
		local x, z, tx, tz = Geometry.pathAt(path, s)
		if carriageway == "ccw" then
			tx, tz = -tx, -tz
		end
		local direction = Vector3.new(tx, 0, tz)
		local right = Vector3.new(-tz, 0, tx)
		local position = Vector3.new(x, ROAD_Y + elevation(s), z) + right * offset
		return position, direction
	end

	local function inIntervals(intervals: { Interval }, carriageway: Carriageway, u: number): boolean
		local s = toS(carriageway, u)
		for _, interval in intervals do
			if s >= interval.a and s <= interval.b then
				return true
			end
		end
		return false
	end

	-- Knots (in carriageway distance) where sampling must place a point.
	local function knotsFor(carriageway: Carriageway): { number }
		local knots: { number } = {}
		local function add(s: number)
			table.insert(knots, if carriageway == "cw" then s else L - s)
		end
		for _, segment in path.segments do
			add(segment.s0)
		end
		for _, feature in features do
			add(feature.a)
			add(feature.b)
		end
		table.sort(knots)
		return knots
	end

	local function stepAt(carriageway: Carriageway, u: number): number
		local s = toS(carriageway, u)
		if Geometry.isCurve(path, s) then
			return cfg.curveStep
		end
		for _, feature in features do
			if s >= feature.a - 1 and s <= feature.b + 1 then
				return cfg.elevationStep
			end
		end
		return cfg.straightStep
	end

	-- Sample u values from a to b honouring knots and local step.
	local function sampleU(
		carriageway: Carriageway,
		knots: { number },
		a: number,
		b: number,
		maxStep: number?
	): { number }
		local values: { number } = { a }
		local u = a
		while u < b - 1e-6 do
			local step = stepAt(carriageway, u + 0.5)
			if maxStep then
				step = math.min(step, maxStep)
			end
			local target = math.min(u + step, b)
			for _, knot in knots do
				if knot > u + 1 and knot < target - 1 then
					target = knot
					break
				end
			end
			if b - target < 4 then
				target = b
			end
			table.insert(values, target)
			u = target
		end
		return values
	end

	local function lanePoints(
		carriageway: Carriageway,
		knots: { number },
		a: number,
		b: number,
		offset: (u: number) -> number,
		maxStep: number?
	): { Vector3 }
		local points: { Vector3 } = {}
		for _, u in sampleU(carriageway, knots, a, b, maxStep) do
			local position = positionAt(carriageway, u, offset(u))
			table.insert(points, position)
		end
		return points
	end

	local function laneOffset(index: number): number
		return cfg.medianHalf + (index - 0.5) * LANE
	end

	local interchanges: { InterchangeInfo } = {}
	local restAreas: { RestAreaInfo } = {}
	local sectionLanes: { [Carriageway]: { { number } } } = { cw = {}, ccw = {} }
	local stubs: { [string]: Stub } = {}

	for _, carriageway in { "cw", "ccw" } :: { Carriageway } do
		local knots = knotsFor(carriageway)
		local auxes: { AuxSpec } = {}
		local function addAux(a: number, b: number, kind: "off" | "on", key: string)
			local aux: AuxSpec = { a = a, b = b, kind = kind, key = key }
			table.insert(auxes, aux)
		end
		for index in cfg.interchanges do
			local ux = toS(carriageway, interchangeS[index])
			addAux(ux - cfg.offAux[1], ux - cfg.offAux[2], "off", `{carriageway}Off{index}`)
			addAux(ux + cfg.onAux[1], ux + cfg.onAux[2], "on", `{carriageway}On{index}`)
		end
		type RestSpec = { name: string, u0: number }
		local rests: { RestSpec } = {}
		for _, rest in cfg.restStops do
			if rest.carriageway == carriageway then
				local u0 = rest.u
				addAux(u0, u0 + 300, "off", `rest:{rest.name}:off`)
				addAux(u0 + cfg.restLength - 300, u0 + cfg.restLength, "on", `rest:{rest.name}:on`)
				table.insert(rests, { name = rest.name, u0 = u0 })
			end
		end

		-- Section boundaries.
		local bounds: { number } = { 0, L }
		for _, aux in auxes do
			table.insert(bounds, aux.a)
			table.insert(bounds, aux.b)
		end
		for _, intervals in { elevatedIntervals, tunnelIntervals } do
			for _, interval in intervals do
				table.insert(bounds, if carriageway == "cw" then interval.a else L - interval.b)
				table.insert(bounds, if carriageway == "cw" then interval.b else L - interval.a)
			end
		end
		table.sort(bounds)
		local unique: { number } = {}
		for _, value in bounds do
			if #unique == 0 or value - unique[#unique] > 1 then
				table.insert(unique, value)
			end
		end
		for _, aux in auxes do
			for _, value in unique do
				assert(not (value > aux.a + 1 and value < aux.b - 1), `highway event splits aux lane {aux.key}`)
			end
		end

		local sections = sectionLanes[carriageway]
		local auxLaneOf: { [number]: AuxSpec } = {} -- section index -> aux
		local auxIdOf: { [number]: number } = {}
		for index = 1, #unique - 1 do
			local a, b = unique[index], unique[index + 1]
			local mid = (a + b) / 2
			local tunnel = inIntervals(tunnelIntervals, carriageway, mid)
			local elevated = inIntervals(elevatedIntervals, carriageway, mid)
			local speed = if tunnel
				then WorldConfig.Speeds.HighwayTunnel
				elseif Geometry.isCurve(path, toS(carriageway, mid)) then WorldConfig.Speeds.HighwayCurve
				else WorldConfig.Speeds.HighwayStraight
			local ids: { number } = {}
			for laneIndex = 1, cfg.lanes do
				local d = laneOffset(laneIndex)
				local lane = ctx:addLane({
					class = "Highway",
					points = lanePoints(carriageway, knots, a, b, function(_u: number): number
						return d
					end),
					speedLimit = speed,
					roadName = cfg.name,
					width = LANE,
					elevated = if elevated then true else nil,
					tunnel = if tunnel then true else nil,
				})
				table.insert(ids, lane.id)
				if laneIndex > 1 then
					ctx:neighbours(ids[laneIndex - 1], lane.id)
				end
			end
			sections[index] = ids

			local auxHere: AuxSpec? = nil
			for _, aux in auxes do
				if math.abs(aux.a - a) < 1 and math.abs(aux.b - b) < 1 then
					auxHere = aux
				end
			end
			local lanesPerDirection = cfg.lanes
			if auxHere then
				local aux = auxHere
				local inner, outer = laneOffset(cfg.lanes), laneOffset(cfg.lanes + 1)
				local offset: (u: number) -> number
				if aux.kind == "off" then
					offset = function(u: number): number
						return inner + (outer - inner) * Geometry.smoothstep((u - a) / cfg.auxTaper)
					end
				else
					offset = function(u: number): number
						return outer
							- (outer - inner) * Geometry.smoothstep((u - (b - cfg.mergeTaper)) / cfg.mergeTaper)
					end
				end
				local auxLane = ctx:addLane({
					class = "Ramp",
					points = lanePoints(carriageway, knots, a, b, offset, 25),
					speedLimit = WorldConfig.Speeds.Aux,
					roadName = cfg.name,
					width = LANE,
					turn = if aux.kind == "on" then "merge" else nil,
				})
				ctx:neighbours(ids[cfg.lanes], auxLane.id)
				auxLaneOf[index] = aux
				auxIdOf[index] = auxLane.id
				table.insert(ids, auxLane.id)
				lanesPerDirection += 1
				local points = auxLane.points
				local stubPoint = if aux.kind == "off" then points[#points] else points[1]
				local _, stubDirection = positionAt(carriageway, if aux.kind == "off" then b else a, 0)
				stubs[aux.key] = { laneId = auxLane.id, point = stubPoint, direction = stubDirection }
			end

			-- Carriageway road: left edge on the loop centre line.
			local width = cfg.medianHalf + lanesPerDirection * LANE + cfg.shoulder
			local roadLaneIds = table.clone(ids)
			local road = ctx:addRoad({
				id = 0,
				name = cfg.name,
				class = "Highway",
				points = lanePoints(carriageway, knots, a, b, function(_u: number): number
					return width / 2
				end),
				width = width,
				lanesPerDirection = lanesPerDirection,
				oneWay = true,
				speedLimit = speed,
				district = ctx:districtAt((positionAt(carriageway, mid, 0))),
				laneIds = roadLaneIds,
				elevated = if elevated then true else nil,
				tunnel = if tunnel then true else nil,
			})
			assert(road.id > 0)
		end

		-- Successors along the carriageway (wrapping at the start point).
		local count = #sections
		for index = 1, count do
			local nextIndex = index % count + 1
			for laneIndex = 1, cfg.lanes do
				ctx:link(sections[index][laneIndex], sections[nextIndex][laneIndex])
			end
			local aux = auxLaneOf[nextIndex]
			if aux and aux.kind == "off" then
				ctx:link(sections[index][cfg.lanes], auxIdOf[nextIndex])
			end
			local here = auxLaneOf[index]
			if here and here.kind == "on" then
				ctx:link(auxIdOf[index], sections[nextIndex][cfg.lanes])
			end
		end

		-- Rest areas: one slow lane swinging out to `restOffset` and back.
		for _, rest in rests do
			local a = rest.u0 + 300
			local b = rest.u0 + cfg.restLength - 300
			local outer, far = laneOffset(cfg.lanes + 1), cfg.restOffset
			local lane = ctx:addLane({
				class = "Ramp",
				points = lanePoints(carriageway, knots, a, b, function(u: number): number
					local rise = Geometry.smoothstep((u - a) / 400)
					local fall = Geometry.smoothstep((b - u) / 400)
					return outer + (far - outer) * math.min(rise, fall)
				end, 30),
				speedLimit = WorldConfig.Speeds.RestArea,
				roadName = rest.name,
			})
			local off = stubs[`rest:{rest.name}:off`]
			local on = stubs[`rest:{rest.name}:on`]
			ctx:link(off.laneId, lane.id)
			ctx:link(lane.id, on.laneId)
			ctx:addRoad({
				id = 0,
				name = rest.name,
				class = "Ramp",
				points = lane.points,
				width = WorldConfig.LaneWidth + 8,
				lanesPerDirection = 1,
				oneWay = true,
				speedLimit = lane.speedLimit,
				district = lane.district,
				laneIds = { lane.id },
			})
			table.insert(
				restAreas,
				{ name = rest.name, carriageway = carriageway, laneId = lane.id, u0 = a + 400, u1 = b - 400 }
			)
		end
	end

	for index, def in cfg.interchanges do
		local sx = interchangeS[index]
		local x, z, tx, tz = Geometry.pathAt(path, sx)
		table.insert(interchanges, {
			exit = def.exit,
			name = def.name,
			s = sx,
			crossPoint = Vector3.new(x, ROAD_Y + elevation(sx), z),
			tangent = Vector3.new(tx, 0, tz),
			inward = Vector3.new(-tz, 0, tx),
			cwOff = stubs[`cwOff{index}`],
			cwOn = stubs[`cwOn{index}`],
			ccwOff = stubs[`ccwOff{index}`],
			ccwOn = stubs[`ccwOn{index}`],
		})
	end

	return {
		path = path,
		length = L,
		elevation = elevation,
		interchanges = interchanges,
		restAreas = restAreas,
		sectionLanes = sectionLanes,
		positionAt = positionAt,
	}
end

return Highway
