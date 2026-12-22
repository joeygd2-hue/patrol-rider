--!strict
--[[
	Geometry — small pure helpers shared by the plan generator: smoothstep,
	ground-plane normals, Hermite curves, polyline length / trimming /
	offsetting and an ordered closed path of straights and arcs.
]]

local Geometry = {}

-- Smooth 0..1 ramp (cubic Hermite), clamped.
function Geometry.smoothstep(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Unit vector to the right of a travel direction, in the ground plane.
function Geometry.rightOf(direction: Vector3): Vector3
	local flat = Vector3.new(-direction.Z, 0, direction.X)
	local length = flat.Magnitude
	if length < 1e-9 then
		return Vector3.new(1, 0, 0)
	end
	return flat / length
end

-- Ground-plane unit direction (zero vector guarded).
function Geometry.flatUnit(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	local length = flat.Magnitude
	if length < 1e-9 then
		return Vector3.new(0, 0, -1)
	end
	return flat / length
end

-- Signed turn angle (radians) from direction a to direction b in the ground
-- plane; positive = turning right (clockwise seen from above, north = -Z).
function Geometry.turnAngle(a: Vector3, b: Vector3): number
	local cross = a.X * b.Z - a.Z * b.X
	local dot = a.X * b.X + a.Z * b.Z
	return math.atan2(cross, dot)
end

-- Cubic Hermite curve from p0 (tangent m0) to p1 (tangent m1), sampled into
-- `segments` chords. Y is interpolated linearly. Includes both endpoints.
function Geometry.hermite(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, segments: number): { Vector3 }
	local points: { Vector3 } = {}
	for index = 0, segments do
		local t = index / segments
		local t2, t3 = t * t, t * t * t
		local h00 = 2 * t3 - 3 * t2 + 1
		local h10 = t3 - 2 * t2 + t
		local h01 = -2 * t3 + 3 * t2
		local h11 = t3 - t2
		local x = h00 * p0.X + h10 * m0.X + h01 * p1.X + h11 * m1.X
		local z = h00 * p0.Z + h10 * m0.Z + h01 * p1.Z + h11 * m1.Z
		local y = p0.Y + (p1.Y - p0.Y) * Geometry.smoothstep(t)
		points[index + 1] = Vector3.new(x, y, z)
	end
	points[1] = p0
	points[segments + 1] = p1
	return points
end

function Geometry.length(points: { Vector3 }): number
	local total = 0
	for index = 2, #points do
		total += (points[index] - points[index - 1]).Magnitude
	end
	return total
end

-- Point and unit direction at distance `d` along a polyline (clamped).
function Geometry.pointAt(points: { Vector3 }, d: number): (Vector3, Vector3)
	local remaining = math.max(d, 0)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local segment = (b - a).Magnitude
		if remaining <= segment or index == #points then
			local t = if segment > 1e-9 then math.clamp(remaining / segment, 0, 1) else 0
			local direction = if segment > 1e-9 then (b - a) / segment else Vector3.new(0, 0, -1)
			return a + (b - a) * t, direction
		end
		remaining -= segment
	end
	return points[1], Vector3.new(0, 0, -1)
end

-- Sub-polyline between distances d0 and d1 (d0 < d1).
function Geometry.slice(points: { Vector3 }, d0: number, d1: number): { Vector3 }
	local result: { Vector3 } = {}
	local start = Geometry.pointAt(points, d0)
	table.insert(result, start)
	local travelled = 0
	for index = 2, #points do
		travelled += (points[index] - points[index - 1]).Magnitude
		if travelled > d0 + 0.5 and travelled < d1 - 0.5 then
			table.insert(result, points[index])
		end
	end
	local finish = Geometry.pointAt(points, d1)
	table.insert(result, finish)
	return result
end

function Geometry.reversed(points: { Vector3 }): { Vector3 }
	local result: { Vector3 } = {}
	for index = #points, 1, -1 do
		table.insert(result, points[index])
	end
	return result
end

-- Offsets a polyline to the right of travel by `offset` (negative = left),
-- using averaged normals at interior points (fine for gentle bends).
function Geometry.offset(points: { Vector3 }, offset: number): { Vector3 }
	local count = #points
	local result: { Vector3 } = {}
	for index = 1, count do
		local before = points[math.max(index - 1, 1)]
		local after = points[math.min(index + 1, count)]
		local direction = Geometry.flatUnit(after - before)
		result[index] = points[index] + Geometry.rightOf(direction) * offset
	end
	return result
end

-- Inserts points so that no segment is longer than `step`.
function Geometry.densify(points: { Vector3 }, step: number): { Vector3 }
	local result: { Vector3 } = { points[1] }
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local pieces = math.max(1, math.ceil((b - a).Magnitude / step))
		for piece = 1, pieces do
			table.insert(result, a + (b - a) * (piece / pieces))
		end
	end
	return result
end

--------------------------------------------------------------------------
-- Closed path of straights and arcs (the highway centre line)
--------------------------------------------------------------------------

export type PathSegment = {
	kind: "line" | "arc",
	s0: number,
	length: number,
	-- line
	ax: number,
	az: number,
	dx: number,
	dz: number,
	-- arc (angle measured in the XZ plane: position = centre + (cos, sin) * r)
	cx: number,
	cz: number,
	radius: number,
	angle0: number,
	sweep: number, -- signed radians
}

export type Path = {
	segments: { PathSegment },
	length: number,
}

-- A rounded rectangle driven clockwise seen from above (east along the north
-- side), starting at the west end of the north straight.
function Geometry.roundedRectangle(
	halfX: number,
	halfZ: number,
	radii: { ne: number, se: number, sw: number, nw: number }
): Path
	local segments: { PathSegment } = {}
	local s = 0
	local function line(ax: number, az: number, bx: number, bz: number)
		local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local segment: PathSegment = {
			kind = "line",
			s0 = s,
			length = length,
			ax = ax,
			az = az,
			dx = (bx - ax) / length,
			dz = (bz - az) / length,
			cx = 0,
			cz = 0,
			radius = 0,
			angle0 = 0,
			sweep = 0,
		}
		table.insert(segments, segment)
		s += length
	end
	local function arc(cx: number, cz: number, radius: number, angle0: number)
		local sweep = math.pi / 2
		local segment: PathSegment = {
			kind = "arc",
			s0 = s,
			length = radius * sweep,
			ax = 0,
			az = 0,
			dx = 0,
			dz = 0,
			cx = cx,
			cz = cz,
			radius = radius,
			angle0 = angle0,
			sweep = sweep,
		}
		table.insert(segments, segment)
		s += radius * sweep
	end
	line(-halfX + radii.nw, -halfZ, halfX - radii.ne, -halfZ)
	arc(halfX - radii.ne, -halfZ + radii.ne, radii.ne, -math.pi / 2)
	line(halfX, -halfZ + radii.ne, halfX, halfZ - radii.se)
	arc(halfX - radii.se, halfZ - radii.se, radii.se, 0)
	line(halfX - radii.se, halfZ, -halfX + radii.sw, halfZ)
	arc(-halfX + radii.sw, halfZ - radii.sw, radii.sw, math.pi / 2)
	line(-halfX, halfZ - radii.sw, -halfX, -halfZ + radii.nw)
	arc(-halfX + radii.nw, -halfZ + radii.nw, radii.nw, math.pi)
	return { segments = segments, length = s }
end

function Geometry.segmentAt(path: Path, s: number): PathSegment
	local wrapped = s % path.length
	for _, segment in path.segments do
		if wrapped < segment.s0 + segment.length then
			return segment
		end
	end
	return path.segments[#path.segments]
end

-- Ground-plane position (x, z) and unit tangent (tx, tz) at distance s.
function Geometry.pathAt(path: Path, s: number): (number, number, number, number)
	local segment = Geometry.segmentAt(path, s)
	local local_ = (s % path.length) - segment.s0
	if segment.kind == "line" then
		return segment.ax + segment.dx * local_, segment.az + segment.dz * local_, segment.dx, segment.dz
	end
	local angle = segment.angle0 + segment.sweep * (local_ / segment.length)
	local x = segment.cx + math.cos(angle) * segment.radius
	local z = segment.cz + math.sin(angle) * segment.radius
	local sign = if segment.sweep >= 0 then 1 else -1
	return x, z, -math.sin(angle) * sign, math.cos(angle) * sign
end

function Geometry.isCurve(path: Path, s: number): boolean
	return Geometry.segmentAt(path, s).kind == "arc"
end

return Geometry
