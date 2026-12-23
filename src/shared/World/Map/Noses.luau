--!strict
--[[
	Noses — where a road splits: the points at the exits and inside the
	interchanges where two walls begin side by side and drivers have to choose
	(crash barrels and an arrow board stand there). Pure; built on first use.

		for _, nose in Noses.list() do
			nose.at          -- tip of the wedge, at road height
			nose.direction   -- of the traffic that comes up to it, level
		end
]]

local Layout = require(script.Parent.Layout)

export type Nose = { at: Vector3, direction: Vector3 }

local APART = 7 -- studs between the ends of two walls that make a point
local WEDGE = { tip = 1, back = 5.6, length = 12 } -- widths of the modelled wedge and its length

local Noses = {}

local found: { Nose }? = nil

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z).Unit
end

-- Travel direction of the ramp nearest to a point: one runs past every nose.
local function traffic(at: Vector3): Vector3
	local best, direction = math.huge, Vector3.zAxis
	for _, ramp in Layout.ramps do
		for index = 2, #ramp.points do
			local a, b = ramp.points[index - 1], ramp.points[index]
			local span = b - a
			local share = math.clamp((at - a):Dot(span) / span:Dot(span), 0, 1)
			local distance = (a + span * share - at).Magnitude
			if distance < best then
				best, direction = distance, level(span)
			end
		end
	end
	return direction
end

function Noses.list(): { Nose }
	local known = found
	if known then
		return known
	end
	local ends: { { at: Vector3, direction: Vector3 } } = {}
	for _, wall in Layout.walls do
		if wall.kind == "lot" then
			continue
		end
		local points = wall.points
		local count = #points
		table.insert(ends, { at = points[1], direction = level(points[2] - points[1]) })
		table.insert(ends, { at = points[count], direction = level(points[count - 1] - points[count]) })
	end
	local list: { Nose } = {}
	for index, a in ends do
		for other = index + 1, #ends do
			local b = ends[other]
			local apart = (a.at - b.at).Magnitude
			if apart > APART or a.direction:Dot(b.direction) < 0.9 then
				continue
			end
			local direction = (a.direction + b.direction).Unit
			local middle = (a.at + b.at) / 2
			if traffic(middle):Dot(direction) < 0.5 then
				continue -- two roads come together here: nobody drives at it
			end
			-- forward until the wedge is as wide as the gap between the walls
			local share = (apart - WEDGE.tip) / (WEDGE.back - WEDGE.tip)
			local forward = math.clamp(share, 0.3, 1) * WEDGE.length
			table.insert(list, { at = middle - direction * forward, direction = direction })
		end
	end
	found = list
	return list
end

return Noses
