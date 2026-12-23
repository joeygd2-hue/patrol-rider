--!strict
--[[
	RoadPaint — everything painted on or set into the road surface (Decor
	generator, client only): edge lines, lane dashes, the short wide dashes
	beside extra lanes, cat's eyes, expansion joints, and the curve arrows and
	reflectors on the outer walls. Pure; from World/Map/Layout.

	The server builds only the bare decks: these are some 30,000 pieces, of
	which a client holds the few hundred around its camera.
]]

local Layout = require(script.Parent.Parent.Map.Layout)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadMath = require(script.Parent.RoadMath)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Road = Layout.Road
type Emit = (string, CFrame, Vector3, number) -> ()
type OffsetAt = (u: number) -> number

local MARK = WorldConfig.Markings
local F = WorldConfig.Furniture
local X = WorldConfig.Expressway

local LINE = 0.55 -- width of an edge line
local LIFT = 0.045 -- top of the paint over the road
local THICK = 0.2
local GAP = 0.6 -- from a lane's edge to the middle of the edge line

local RoadPaint = {}

local function flat(kind: string, emit: Emit, a: Vector3, b: Vector3, width: number, variant: number, extend: number)
	local delta = b - a
	local length = delta.Magnitude
	if length < 0.2 then
		return
	end
	local centre = (a + b) / 2 + Vector3.new(0, LIFT - THICK / 2, 0)
	emit(kind, CFrame.lookAt(centre, centre + delta), Vector3.new(width, THICK, length + extend), variant)
end

local function solid(emit: Emit, all: { Vector3 }, variant: number, kind: string?)
	local points = RoadMath.thin(all, 0.3, 240)
	for index = 2, #points do
		flat(kind or "PaintLine", emit, points[index - 1], points[index], LINE, variant, 0.12)
	end
end

-- Painted pieces `dash` long every `dash + gap` studs of [u0, u1].
local function dashed(
	emit: Emit,
	road: Road,
	way: number,
	u0: number,
	u1: number,
	offset: OffsetAt,
	dash: number,
	gap: number,
	width: number
)
	local u = math.ceil(u0 / (dash + gap)) * (dash + gap)
	while u + dash <= u1 do
		local a = Layout.pose(road, way, u, offset(u))
		local b = Layout.pose(road, way, u + dash, offset(u + dash))
		flat("PaintDash", emit, a, b, width, 1, 0)
		u += dash + gap
	end
end

local function eyes(emit: Emit, road: Road, way: number, u0: number, u1: number, offset: number, variant: number)
	local every = MARK.catsEyeEvery
	local size = MARK.catsEyeSize
	local u = math.ceil(u0 / every) * every + MARK.dash + MARK.gap / 2
	while u < u1 do
		local at, direction = Layout.pose(road, way, u, offset)
		at += Vector3.new(0, size.Y / 2, 0)
		emit("CatsEye", CFrame.lookAt(at, at + direction), size, variant)
		u += every
	end
end

-- One direction of a road.
local function carriageway(emit: Emit, road: Road, way: number)
	local L, lane = road.length, road.laneWidth
	local function constant(offset: number): OffsetAt
		return function(_u: number): number
			return offset
		end
	end
	solid(emit, Layout.lane(road, way, 0, L, constant(road.median - GAP)), 2)
	eyes(emit, road, way, 0, L, road.median - GAP, 2)
	-- the stretches between the narrow ends
	local parts = if road.zone > 0
		then { { 0, road.zone }, { road.zone, L - road.zone }, { L - road.zone, L } }
		else { { 0, L } }
	for _, part in parts do
		local lanes = Layout.lanesAt(road, Layout.station(road, way, (part[1] + part[2]) / 2))
		for k = 1, lanes - 1 do
			local offset = road.median + k * lane
			dashed(emit, road, way, part[1], part[2], constant(offset), MARK.dash, MARK.gap, 0.45)
			eyes(emit, road, way, part[1], part[2], offset, 1)
		end
		-- the right edge line, open where an extra lane runs beside it
		local edge = road.median + lanes * lane + GAP
		local open: { { number } } = {}
		for _, aux in road.aux do
			if aux.way == way and aux.u0 < part[2] - 1 and aux.u1 > part[1] + 1 then
				table.insert(open, { aux.u0, aux.u1 })
			end
		end
		table.sort(open, function(a: { number }, b: { number }): boolean
			return a[1] < b[1]
		end)
		local from = part[1]
		for _, span in open do
			if span[1] - from > 1 then
				solid(emit, Layout.lane(road, way, from, span[1], constant(edge)), 1)
			end
			from = math.max(from, span[2])
		end
		if part[2] - from > 1 then
			solid(emit, Layout.lane(road, way, from, part[2], constant(edge)), 1)
		end
	end
	-- extra lanes: their own edge line, short wide dashes towards the road
	for _, aux in road.aux do
		if aux.way ~= way then
			continue
		end
		local outside = lane / 2 + GAP
		solid(
			emit,
			Layout.lane(road, way, aux.u0, aux.u1, function(u: number): number
				return Layout.auxOffset(road, aux, u) + outside
			end, 20),
			1
		)
		local u0 = if aux.kind == "off" then aux.u0 + aux.taper else aux.u0
		local u1 = if aux.kind == "off" then aux.u1 else aux.u1 - aux.taper
		local between = constant(road.median + aux.lane * lane)
		if aux.drop then
			dashed(emit, road, way, u0, u1, between, MARK.dash, MARK.gap, 0.45)
		else
			dashed(emit, road, way, u0, u1, between, 8, 8, 0.9)
		end
	end
end

local function ramps(emit: Emit, plan: Plan)
	for _, ramp in Layout.ramps do
		if ramp.name == "lot" then
			continue -- the lot's own paint: World/Build/Staging
		end
		local side = plan.lanes[1].width / 2 + GAP
		local right = Layout.miters(ramp.points, false)
		for index, sign in { -1, 1 } do
			local points: { Vector3 } = {}
			for k, point in ramp.points do
				points[k] = point + right[k] * (sign * side)
			end
			solid(emit, points, if index == 1 then 2 else 1, "PaintRamp")
		end
	end
end

-- Dark strips across the deck where two spans meet.
local function joints(emit: Emit)
	for _, road in Layout.list do
		local count = math.floor(road.length / X.pierSpacing)
		for index = 1, count do
			local s = index * road.length / count
			local at, direction = Layout.at(road, s, 0)
			if at.Y < X.elevatedFrom or Layout.inTunnel(road, s) then
				continue
			end
			at += Vector3.new(0, 0.03 - THICK / 2, 0)
			local size = Vector3.new(Layout.half(road, s) * 2 - 1, THICK, 0.45)
			emit("RoadJoint", CFrame.lookAt(at, at + direction), size, 1)
		end
	end
end

-- Arrow boards on the outer wall of a bend tighter than this radius (studs).
local BEND = 900
local REACH = 60

local function bends(emit: Emit)
	for _, road in Layout.list do
		for _, way in { 1, -1 } do
			local u = REACH
			while u < road.length - REACH do
				local s = Layout.station(road, way, u)
				local _, before = Layout.pose(road, way, u - REACH, 0)
				local at, along = Layout.pose(road, way, u, 0)
				local _, after = Layout.pose(road, way, u + REACH, 0)
				local turn = math.atan2(before.X * after.Z - before.Z * after.X, before:Dot(after))
				local tunnel = Layout.inTunnel(road, s)
				if math.abs(turn) > 2 * REACH / BEND and not tunnel then
					-- the outside of the bend: the wall on the right in a left-hand
					-- bend, the median in a right-hand one
					local left = turn < 0
					local clear = true
					for _, aux in road.aux do
						if aux.way == way and left and u > aux.u0 - 10 and u < aux.u1 + 10 then
							clear = false
						end
					end
					if clear then
						local lateral = if left then Layout.half(road, s) + 0.4 else 0
						at = (Layout.pose(road, way, u, lateral))
							+ Vector3.new(0, (if left then X.wall else F.barrierHeight) + 1.9, 0)
						local facing = CFrame.lookAt(at, at - along)
						emit("ArrowBoard", facing, Vector3.new(3.4, 3.4, 0.25), 1)
						emit("ArrowBack", facing * CFrame.new(0, 0, 0.18), Vector3.new(3.5, 3.5, 0.12), 1)
						local point = if left then 1 else -1 -- seen from the front
						for _, bar in { -1, 1 } do
							emit(
								"ArrowBar",
								facing
									* CFrame.new(point * -0.1, bar * 0.62, -0.17)
									* CFrame.Angles(0, 0, math.rad(45) * bar * point),
								Vector3.new(2.1, 0.62, 0.1),
								1
							)
						end
					end
				end
				u += REACH
			end
		end
	end
end

local function reflectors(emit: Emit)
	for _, wall in Layout.walls do
		local travelled = 0
		local side = if wall.side < 0 then -1 else 1
		local right = Layout.miters(wall.points, false)
		for index = 2, #wall.points do
			local a, b = wall.points[index - 1], wall.points[index]
			local length = (b - a).Magnitude
			if length < 0.1 then
				continue
			end
			local s = math.ceil(travelled / 88) * 88
			while s < travelled + length do
				local at = a + (b - a) * ((s - travelled) / length) + right[index] * (side * 0.45)
				at += Vector3.new(0, X.wall + 0.25, 0)
				emit("Reflector", CFrame.lookAt(at, at + (b - a)), Vector3.new(0.5, 0.5, 0.3), 1)
				s += 88
			end
			travelled += length
		end
	end
end

function RoadPaint.decor(plan: Plan, emit: Emit)
	for _, road in Layout.list do
		carriageway(emit, road, 1)
		carriageway(emit, road, -1)
	end
	ramps(emit, plan)
	joints(emit)
	bends(emit)
	reflectors(emit)
end

return RoadPaint
