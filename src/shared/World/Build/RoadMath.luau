--!strict
--[[
	RoadMath — pure helpers shared by the road builders (Roads), the ground
	and terrain jobs (Ground) and the client decor generator (RoadDecor):
	straight runs of a polyline, dash and marker stations, guardrail spans,
	spatial lookups of ramp / highway lanes and city blocks. No instances.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
export type Run = { a: Vector3, b: Vector3 }

local F = WorldConfig.Furniture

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

-- True for the carriageway that builds the shared median (barrier, screens):
-- the inner ring, which runs clockwise round the origin without a gap. One
-- owner keeps the two halves of the median on the same line in bends. Pure.
function RoadMath.ownsMedian(road: PlanTypes.Road): boolean
	local a, b = road.points[1], road.points[2]
	return road.class == "Highway" and a.X * (b.Z - a.Z) - a.Z * (b.X - a.X) > 0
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

-- Directions in which roads of one class arrive at and leave their end points:
-- arrive[key], leave[key] with key = RoadMath.pointKey(position).
function RoadMath.endDirections(plan: Plan, class: string): ({ [string]: Vector3 }, { [string]: Vector3 })
	local arrive: { [string]: Vector3 } = {}
	local leave: { [string]: Vector3 } = {}
	for _, road in plan.roads do
		local points = road.points
		if road.class == class and #points >= 2 then
			leave[RoadMath.pointKey(points[1])] = points[2] - points[1]
			arrive[RoadMath.pointKey(points[#points])] = points[#points] - points[#points - 1]
		end
	end
	return arrive, leave
end

-- Key of a world position to a tenth of a stud.
function RoadMath.pointKey(p: Vector3): string
	return string.format("%d:%d:%d", math.round(p.X * 10), math.round(p.Y * 10), math.round(p.Z * 10))
end

-- Spatial set of points of lanes of one class (ramps: keep guardrails off
-- them; highway: keep overpass piers off it).
function RoadMath.classCells(plan: Plan, class: string): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	for _, lane in plan.lanes do
		if lane.class == class then
			-- scalar maths: ~5,000 highway lane points sampled every 16 studs
			-- (Vector3 arithmetic here made this one boot job ~55 ms offline)
			local points = lane.points
			for index = 2, #points do
				local a, b = points[index - 1], points[index]
				local ax, az = a.X, a.Z
				local dx, dz = b.X - ax, b.Z - az
				local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / 16))
				for step = 0, steps do
					local f = step / steps
					cells[math.floor((ax + dx * f) / 32) * 100000 + math.floor((az + dz * f) / 32)] = true
				end
			end
		end
	end
	if class == "Ramp" then
		-- the staging area opens onto the shoulder like a ramp: no rail there
		for _, block in plan.blocks do
			if block.kind == "Staging" then
				local frame = CFrame.new(block.center) * CFrame.Angles(0, block.rotation, 0)
				local reach = block.size.X / 2 - 40 -- rails stay clear of cells by up to 48 studs
				for along = -reach, reach, 16 do
					local p = frame * Vector3.new(along, 0, -block.size.Z / 2)
					cells[math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)] = true
				end
			end
		end
	end
	return cells
end

function RoadMath.rampNear(cells: { [number]: boolean }, p: Vector3, reach: number): boolean
	local r = math.ceil(reach / 32)
	local cx, cz = math.floor(p.X / 32), math.floor(p.Z / 32)
	for dx = -r, r do
		for dz = -r, r do
			if cells[(cx + dx) * 100000 + (cz + dz)] then
				return true
			end
		end
	end
	return false
end

function RoadMath.rightOf(a: Vector3, b: Vector3): Vector3
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if flat.Magnitude < 1e-6 then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(-flat.Z, 0, flat.X).Unit
end

-- Dash intervals { from, to } (distances along a line) of a dash/gap pattern
-- whose phase is fixed at distance 0, clipped to [start, start + length].
-- Pieces shorter than `minimum` are dropped. Pure.
function RoadMath.dashIntervals(
	start: number,
	length: number,
	dash: number,
	gap: number,
	minimum: number?
): { { number } }
	local result: { { number } } = {}
	local period = dash + gap
	local finish = start + length
	local shortest = minimum or 0.5
	for k = math.floor(start / period), math.floor(finish / period) do
		local d0 = math.max(k * period, start)
		local d1 = math.min(k * period + dash, finish)
		if d1 - d0 >= shortest then
			table.insert(result, { d0, d1 })
		end
	end
	return result
end

-- Distances in [start, start + length) of markers every `every` studs at
-- phase `phase` (fixed at distance 0). Pure.
function RoadMath.markerStations(start: number, length: number, every: number, phase: number): { number }
	local result: { number } = {}
	local k = math.ceil((start - phase) / every)
	local s = phase + k * every
	while s < start + length do
		table.insert(result, s)
		k += 1
		s = phase + k * every
	end
	return result
end

-- Guardrail spans { s0, s1 } along a->b at the right edge (`half` from the
-- centre line), kept clear where ramps diverge or join. Pure.
function RoadMath.guardrailSpans(a: Vector3, b: Vector3, half: number, cells: { [number]: boolean }): { { number } }
	local spans: { { number } } = {}
	local length = (b - a).Magnitude
	local direction = (b - a) / math.max(length, 1e-6)
	local right = RoadMath.rightOf(a, b)
	local spanStart: number? = nil
	local t = 0
	while true do
		local p = a + direction * t + right * half
		local clear = not RoadMath.rampNear(cells, p, 48)
		if clear and spanStart == nil then
			spanStart = t
		end
		local finished = t >= length
		if (not clear or finished) and spanStart ~= nil then
			local s0, s1 = spanStart :: number, if clear then t else math.max(t - 40, spanStart :: number)
			if s1 - s0 > 20 then
				table.insert(spans, { s0, s1 })
			end
			spanStart = nil
		end
		if finished then
			break
		end
		t = math.min(t + 40, length)
	end
	return spans
end

-- +1 when the road turns left between run directions d0 -> d1, -1 right, 0 straight.
function RoadMath.turnSide(d0: Vector3, d1: Vector3): number
	local flat0 = Vector3.new(d0.X, 0, d0.Z)
	local flat1 = Vector3.new(d1.X, 0, d1.Z)
	if flat0.Magnitude < 1e-6 or flat1.Magnitude < 1e-6 then
		return 0
	end
	local a, b = flat0.Unit, flat1.Unit
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	if angle < F.chevronTurn then
		return 0
	end
	return if a:Cross(b).Y > 0 then 1 else -1
end

-- 256-stud cells holding a city block (towers, shops, houses, civic halls):
-- Beltway runs next to one get a noise wall behind the guardrail.
function RoadMath.cityCells(plan: Plan): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for _, block in plan.blocks do
		if block.kind == "Tower" or block.kind == "Commercial" or block.kind == "House" or block.kind == "Civic" then
			result[math.floor(block.center.X / 256) * 100000 + math.floor(block.center.Z / 256)] = true
		end
	end
	return result
end

function RoadMath.nearCity(city: { [number]: boolean }, p: Vector3): boolean
	local cx, cz = math.floor(p.X / 256), math.floor(p.Z / 256)
	for dx = -1, 1 do
		for dz = -1, 1 do
			if city[(cx + dx) * 100000 + (cz + dz)] then
				return true
			end
		end
	end
	return false
end

function RoadMath.polylineLength(points: { Vector3 }): number
	local length = 0
	for index = 2, #points do
		length += (points[index] - points[index - 1]).Magnitude
	end
	return length
end

-- True when `at` lies in one of the { from, to } spans.
function RoadMath.inSpans(spans: { any }, at: number): boolean
	for _, span in spans do
		if at >= span[1] and at <= span[2] then
			return true
		end
	end
	return false
end

return RoadMath
