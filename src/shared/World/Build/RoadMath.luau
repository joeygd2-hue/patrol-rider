--!strict
--[[
	RoadMath — pure helpers for lines along a road, shared by the server's
	builder (Expressway) and the client's paint and furniture (RoadPaint,
	RoadKit): straight runs of a polyline, joints, thinning. No instances.
]]

export type Run = { a: Vector3, b: Vector3 }

local RoadMath = {}

-- Merges consecutive polyline points into straight runs while the skipped
-- points stay within `tolerance` studs horizontally and 0.04 vertically.
function RoadMath.runs(points: { Vector3 }, tolerance: number): { Run }
	local result: { Run } = {}
	local count = #points
	local start = 1
	while start < count do
		local finish = start + 1
		while finish < count do
			local candidate = finish + 1
			local a, b = points[start], points[candidate]
			local delta = b - a
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local length = flat.Magnitude
			local ok = delta.Magnitude <= 1900 and length > 1e-6
			if ok then
				local direction = flat / length
				for index = start + 1, candidate - 1 do
					local p = points[index]
					local offset = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
					local along = offset:Dot(direction)
					local lateral = (offset - direction * along).Magnitude
					local expectedY = a.Y + delta.Y * math.clamp(along / length, 0, 1)
					if lateral > tolerance or math.abs(p.Y - expectedY) > 0.04 then
						ok = false
						break
					end
				end
			end
			if not ok then
				break
			end
			finish = candidate
		end
		table.insert(result, { a = points[start], b = points[finish] })
		start = finish
	end
	return result
end

--[[
	How far each run of a road reaches past its two joints, so the outer edges
	of a horizontal turn close without a gap: half the width × tan(turn / 2),
	plus JOINT_MARGIN, never more than `limit`. The overlap must stay this
	small: past the joint a slab keeps its own slope, so every extra stud on a
	bridge ramp or crest is a lip in the road (3 studs gave 0.05-stud steps
	that threw fast cars into the air, docs/reports/vehicle-dynamics.md).
	`before` and `after`: directions of the neighbouring roads at the ends of
	this one, nil = open end (reaches `limit`, it overlaps a pad or a merge).
]]
RoadMath.JOINT_MARGIN = 0.15
function RoadMath.jointReach(runs: { Run }, half: number, limit: number, before: Vector3?, after: Vector3?): { number }
	local function reach(from: Vector3?, to: Vector3?): number
		if from == nil or to == nil then
			return limit
		end
		local turn = math.abs(math.atan2(from.X * to.Z - from.Z * to.X, from.X * to.X + from.Z * to.Z))
		return math.min(limit, half * math.tan(math.min(turn, 2) / 2) + RoadMath.JOINT_MARGIN)
	end
	local result: { number } = {}
	for index, run in runs do
		local direction = run.b - run.a
		local previous = if index > 1 then runs[index - 1].b - runs[index - 1].a else before
		local following = if index < #runs then runs[index + 1].b - runs[index + 1].a else after
		result[index] = math.max(reach(previous, direction), reach(direction, following))
	end
	return result
end

function RoadMath.rightOf(a: Vector3, b: Vector3): Vector3
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if flat.Magnitude < 1e-6 then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(-flat.Z, 0, flat.X).Unit
end

-- The polyline without the points its shape does not need, no piece longer
-- than `longest`: for parts that are shown by the distance to their middle.
function RoadMath.thin(points: { Vector3 }, tolerance: number, longest: number): { Vector3 }
	local out: { Vector3 } = { points[1] }
	for _, run in RoadMath.runs(points, tolerance) do
		local pieces = math.max(1, math.ceil((run.b - run.a).Magnitude / longest))
		for piece = 1, pieces do
			table.insert(out, run.a:Lerp(run.b, piece / pieces))
		end
	end
	return out
end

return RoadMath
