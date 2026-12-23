--!strict
--[[
	Layout — geometry of the expressway network from MapData (pure: no
	Instances). Every builder and the lane plan ask here where something lies.

		local road = Layout.roads.outer
		Layout.at(road, s, offset)          -- point and travel direction `s` studs along
		                                       the centre line, `offset` studs to its right
		Layout.line(road, s0, s1, offset)   -- the same as a polyline between two stations
		Layout.pose(road, way, u, offset)   -- as seen by the traffic: way 1 runs with the
		                                       centre line, -1 against it; u is its distance
		Layout.half(road, s)                -- centre line to the paved edge

	Stations are studs along the centre line. Offsets follow mitred joints, so
	lines at different offsets keep the same corners and never cross.
]]

local MapData = require(script.Parent.MapData)

export type Way = number -- 1 | -1

export type Aux = {
	id: string,
	way: Way,
	u0: number,
	u1: number,
	kind: string, -- "off" (begins beside `lane`) | "on" (ends in it)
	lane: number, -- the main lane it leaves or joins
	taper: number,
	drop: boolean, -- a main lane that begins / ends here, no ramp
}

export type Road = {
	name: string,
	title: string,
	closed: boolean,
	lanes: number,
	laneWidth: number,
	median: number, -- centre line to the first lane
	shoulder: number,
	mph: number,
	zone: number, -- studs at both ends with one lane less
	length: number,
	points: { Vector3 },
	miters: { Vector3 }, -- to the right, longer in corners
	stations: { number }, -- one more than points on a closed road
	speeds: { { number } },
	tunnels: { { number } },
	aux: { Aux },
}

export type Ramp = {
	name: string,
	title: string,
	mph: number,
	from: { [string]: any },
	to: { [string]: any },
	points: { Vector3 },
}

export type Strip = { kind: string, name: string, left: number, right: number, points: { Vector3 } }
export type Wall = { kind: string, side: number, points: { Vector3 } }

local RAMP_SIDE = 12.143 -- lane centre to the right edge of a ramp (3.4 m)

local function vectors(flat: { number }): { Vector3 }
	local list: { Vector3 } = {}
	for index = 1, #flat, 3 do
		table.insert(list, Vector3.new(flat[index], flat[index + 1], flat[index + 2]))
	end
	return list
end

local function level(a: Vector3, b: Vector3): Vector3
	local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	return if delta.Magnitude > 1e-6 then delta.Unit else Vector3.new(0, 0, -1)
end

-- Mitred right-hand vectors of a polyline: `offset` times this, added to a
-- point, lies on the parallel line.
local function miters(points: { Vector3 }, closed: boolean): { Vector3 }
	local count = #points
	local list: { Vector3 } = {}
	for index, point in points do
		local before = if index > 1 then points[index - 1] elseif closed then points[count] else nil
		local after = if index < count then points[index + 1] elseif closed then points[1] else nil
		local d0 = if before then level(before, point) else level(point, after :: Vector3)
		local d1 = if after then level(point, after) else d0
		local n0, n1 = Vector3.new(-d0.Z, 0, d0.X), Vector3.new(-d1.Z, 0, d1.X)
		local middle = (n0 + n1).Unit
		list[index] = middle / math.max(middle:Dot(n0), 0.5)
	end
	return list
end

local Layout = {
	roads = {} :: { [string]: Road },
	list = {} :: { Road },
	ramps = {} :: { Ramp },
	strips = {} :: { Strip },
	walls = {} :: { Wall },
	junctions = MapData.junctions :: { { road: string, s: number, branch: string, at: string } },
	RAMP_LEFT = 10, -- lane centre to the left edge of a ramp (2.8 m)
	RAMP_RIGHT = RAMP_SIDE,
}

Layout.miters = miters

for _, source in MapData.roads :: { any } do
	local points = vectors(source.points)
	local stations: { number } = {}
	local travelled = 0
	for index, point in points do
		if index > 1 then
			local previous = points[index - 1]
			travelled += Vector3.new(point.X - previous.X, 0, point.Z - previous.Z).Magnitude
		end
		stations[index] = travelled
	end
	if source.closed then
		local first, last = points[1], points[#points]
		travelled += Vector3.new(first.X - last.X, 0, first.Z - last.Z).Magnitude
		stations[#points + 1] = travelled
	end
	-- stations in the data were measured on the full line: chords are a hair shorter
	local scale = source.length / travelled
	for index in stations do
		stations[index] *= scale
	end
	local aux: { Aux } = {}
	for _, entry in source.aux do
		table.insert(aux, {
			id = entry.id,
			way = entry.way,
			u0 = entry.u0,
			u1 = entry.u1,
			kind = entry.kind,
			lane = entry.lane,
			taper = entry.taper,
			drop = entry.drop == true,
		})
	end
	local road: Road = {
		name = source.name,
		title = source.title,
		closed = source.closed,
		lanes = source.lanes,
		laneWidth = source.laneWidth,
		median = source.median,
		shoulder = source.shoulder,
		mph = source.mph,
		zone = source.zone,
		length = source.length,
		points = points,
		miters = miters(points, source.closed),
		stations = stations,
		speeds = source.speeds,
		tunnels = source.tunnels,
		aux = aux,
	}
	Layout.roads[road.name] = road
	table.insert(Layout.list, road)
end
for _, source in MapData.ramps :: { any } do
	table.insert(Layout.ramps, {
		name = source.name,
		title = source.title,
		mph = source.mph,
		from = source.from,
		to = source.to,
		points = vectors(source.points),
	})
end
for _, source in MapData.strips :: { any } do
	table.insert(Layout.strips, {
		kind = source.kind,
		name = source.name,
		left = source.left,
		right = source.right,
		points = vectors(source.points),
	})
end
for _, source in MapData.walls :: { any } do
	table.insert(Layout.walls, { kind = source.kind, side = source.side, points = vectors(source.points) })
end

local lot = MapData.lot :: any
-- The start lot: centre at road height, `length` along the road, `depth` away
-- from it, `lane` = the way through, measured from the edge next to the road.
Layout.lot = {
	centre = vectors(lot.centre)[1],
	forward = Vector3.new(lot.forward[1], 0, lot.forward[2]),
	right = Vector3.new(lot.right[1], 0, lot.right[2]),
	length = lot.length :: number,
	depth = lot.depth :: number,
	lane = lot.lane :: number,
}

-- Index of the point at or before station `s` and the share of the way to the next.
local function locate(road: Road, s: number): (number, number)
	local stations = road.stations
	local low, high = 1, #stations
	while high - low > 1 do
		local middle = (low + high) // 2
		if stations[middle] <= s then
			low = middle
		else
			high = middle
		end
	end
	return low, math.clamp((s - stations[low]) / math.max(stations[high] - stations[low], 1e-6), 0, 1)
end

local function wrap(road: Road, s: number): number
	return if road.closed then s % road.length else math.clamp(s, 0, road.length)
end

local function corner(road: Road, index: number, offset: number): Vector3
	local at = (index - 1) % #road.points + 1
	return road.points[at] + road.miters[at] * offset
end

function Layout.at(road: Road, s: number, offset: number): (Vector3, Vector3)
	local index, share = locate(road, wrap(road, s))
	local a, b = corner(road, index, offset), corner(road, index + 1, offset)
	return a:Lerp(b, share), level(a, b)
end

function Layout.station(road: Road, way: Way, u: number): number
	return wrap(road, if way > 0 then u else road.length - u)
end

function Layout.pose(road: Road, way: Way, u: number, offset: number): (Vector3, Vector3)
	local position, direction = Layout.at(road, if way > 0 then u else road.length - u, offset * way)
	return position, direction * way
end

-- The parallel line at `offset` between stations s0 < s1 (at most once round).
function Layout.line(road: Road, s0: number, s1: number, offset: number): { Vector3 }
	local list: { Vector3 } = { (Layout.at(road, s0, offset)) }
	local count = #road.points
	local index = (locate(road, wrap(road, s0)))
	local turn = s0 - wrap(road, s0)
	while true do
		index += 1
		if index > count then
			if not road.closed then
				break
			end
			index = 1
			turn += road.length
		end
		local s = road.stations[index] + turn
		if s >= s1 - 0.5 then
			break
		elseif s > s0 + 0.5 then
			table.insert(list, corner(road, index, offset))
		end
	end
	table.insert(list, (Layout.at(road, s1, offset)))
	return list
end

-- A line as the traffic sees it, its offset a function of the distance u.
function Layout.lane(
	road: Road,
	way: Way,
	u0: number,
	u1: number,
	offset: (u: number) -> number,
	step: number?
): { Vector3 }
	local marks: { number } = { u0, u1 }
	if step then
		local pieces = math.max(1, math.ceil((u1 - u0) / step))
		for index = 1, pieces - 1 do
			table.insert(marks, u0 + (u1 - u0) * index / pieces)
		end
	end
	for _, station in road.stations do
		for turn = -1, 1 do
			local s = station + turn * (if road.closed then road.length else 1e9)
			local u = if way > 0 then s else road.length - s
			if u > u0 + 1 and u < u1 - 1 then
				table.insert(marks, u)
			end
		end
	end
	table.sort(marks)
	local list: { Vector3 } = {}
	local last = -math.huge
	for index, u in marks do
		if u - last > 1 or index == #marks then
			table.insert(list, (Layout.pose(road, way, u, offset(u))))
			last = u
		end
	end
	return list
end

-- Offset of the middle of lane `index`, counted from the median.
function Layout.offset(road: Road, index: number): number
	return road.median + (index - 0.5) * road.laneWidth
end

local function ease(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Offset of the middle of an extra lane at distance u.
function Layout.auxOffset(road: Road, aux: Aux, u: number): number
	local inner, outer = Layout.offset(road, aux.lane), Layout.offset(road, aux.lane + 1)
	if aux.kind == "off" then
		return inner + (outer - inner) * ease((u - aux.u0) / aux.taper)
	end
	return outer - (outer - inner) * ease((u - (aux.u1 - aux.taper)) / aux.taper)
end

-- Lanes of each direction at station `s` (one less near the ends of a road with a zone).
function Layout.lanesAt(road: Road, s: number): number
	local narrow = road.zone > 0 and (s < road.zone or s > road.length - road.zone)
	return if narrow then road.lanes - 1 else road.lanes
end

-- Centre line to the paved edge of the road itself (extra lanes come on top).
function Layout.half(road: Road, s: number): number
	local lanes = Layout.lanesAt(road, s)
	if lanes < road.lanes then
		return Layout.offset(road, lanes) + RAMP_SIDE
	end
	return road.median + lanes * road.laneWidth + road.shoulder
end

function Layout.inTunnel(road: Road, s: number): boolean
	for _, tunnel in road.tunnels do
		if s >= tunnel[1] and s <= tunnel[2] then
			return true
		end
	end
	return false
end

return Layout
