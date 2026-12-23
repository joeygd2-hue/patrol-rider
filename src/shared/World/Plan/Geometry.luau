--!strict
--[[
	Geometry — small pure helpers for roads: smoothstep, ground-plane normals,
	and length, trimming and offsetting of polylines.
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

return Geometry
