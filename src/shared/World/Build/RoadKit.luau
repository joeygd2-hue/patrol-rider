--!strict
--[[
	RoadKit — where the modelled road furniture stands along the expressway
	(Decor generator, client only): median barrier with its green anti-glare
	blades, the steel rail on top of the outer walls, double-arm lamp poles,
	sign gantries, and the kerbs, ribbed cladding and lamp lines of the
	tunnels.

	Pure; from the same geometry as the server's blocks (Build/Expressway), so
	every piece covers the block built there. Mesh items carry a scale in
	`size`.
]]

local Expressway = require(script.Parent.Expressway)
local Layout = require(script.Parent.Parent.Map.Layout)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local RoadMath = require(script.Parent.RoadMath)
local StreetFurniture = require(script.Parent.Parent.Props.StreetFurniture)
local StreetLights = require(script.Parent.Parent.Props.StreetLights)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Emit = (string, CFrame, Vector3, number) -> ()

local F = WorldConfig.Furniture
local T = WorldConfig.Tunnel
local X = WorldConfig.Expressway

local RoadKit = {}

-- Decor kind of a kit piece.
function RoadKit.kind(piece: string): string
	return "Kit" .. piece
end

type Line = {
	run: RoadMath.Run,
	length: number,
	direction: Vector3,
	right: Vector3,
	before: number, -- tan of half the turn at the start and the end of the run,
	after: number, -- positive for a right-hand bend
}

local function turnTan(from: Vector3?, to: Vector3): number
	if not from then
		return 0
	end
	local turn = math.atan2(from.X * to.Z - from.Z * to.X, from.X * to.X + from.Z * to.Z)
	return math.tan(math.clamp(turn, -1, 1) / 2)
end

-- The runs of a polyline with the turns at their joints.
local function linesOf(all: { Vector3 }, closed: boolean, tolerance: number?): { Line }
	local points = RoadMath.thin(all, tolerance or 0.05, 200)
	local lines: { Line } = {}
	local count = #points - 1
	for index = 1, count do
		local a, b = points[index], points[index + 1]
		local delta = b - a
		if delta.Magnitude < 0.2 then
			continue
		end
		local previous = if index > 1
			then a - points[index - 1]
			elseif closed then points[count + 1] - points[count]
			else nil
		local following = if index < count then points[index + 2] - b elseif closed then points[2] - points[1] else nil
		table.insert(lines, {
			run = { a = a, b = b },
			length = delta.Magnitude,
			direction = delta.Unit,
			right = RoadMath.rightOf(a, b),
			before = turnTan(previous, delta),
			after = if following then turnTan(delta, following) else 0,
		})
	end
	return lines
end

-- Pieces along a line, `lateral` studs to its right and `lift` up, over the
-- whole run or from `from` to `to` studs along it. In bends the row ends on
-- the angle bisector, so neighbouring rows meet. `turned` = road on the +X
-- side of the piece.
local function row(
	emit: Emit,
	piece: string,
	line: Line,
	lateral: number,
	lift: number,
	from: number?,
	to: number?,
	turned: boolean?
)
	local first = if from and from > 0.01 then from else lateral * line.before
	local last = if to and to < line.length - 0.01 then to else line.length - lateral * line.after
	local length = last - first
	if length < 1 then
		return
	end
	local count = math.max(1, math.round(length / RoadKitConfig.length))
	local each = length / count
	local scale = Vector3.new(1, 1, (each + RoadKitConfig.overlap) / RoadKitConfig.length)
	local direction = line.direction
	local shift = line.right * lateral + Vector3.new(0, lift, 0)
	local facing = if turned then -direction else direction
	for index = 1, count do
		local at = line.run.a + direction * (first + (index - 0.5) * each) + shift
		emit(RoadKit.kind(piece), CFrame.lookAt(at, at + facing), scale, 1)
	end
end

-- Kerb, ribbed cladding and cable tray on all four walls of a tunnel, the
-- green escape signs on the outer ones, and the dashes of the lamp lines
-- between the server's lamps.
local function tunnel(emit: Emit, road: Layout.Road, span: { number })
	local K = RoadKitConfig.tunnel
	local half = Layout.half(road, span[1])
	local outer, inner = half - 0.3 - K.depth, 0.8 + K.depth
	for _, line in linesOf(Layout.line(road, span[1], span[2], 0), false) do
		for _, side in { -1, 1 } do
			row(emit, "TunnelWall", line, side * outer, 0, nil, nil, side < 0)
			row(emit, "TunnelWall", line, side * inner, 0, nil, nil, side > 0)
			for _, lateral in { outer + K.depth, inner - K.depth } do
				local at = (line.run.a + line.run.b) / 2 + line.right * (side * lateral)
				local y = T.ribEvery
				while y < T.tileHeight do
					local p = at + Vector3.new(0, y, 0)
					emit(
						"TunnelRib",
						CFrame.lookAt(p, p + line.direction),
						Vector3.new(T.ribSize.X, T.ribSize.Y, line.length + 0.4),
						1
					)
					y += T.ribEvery
				end
			end
		end
	end
	local one = Vector3.one
	local length = span[2] - span[1]
	for _, way in { -1, 1 } do
		for index = 1, math.floor(length / K.signEvery) do
			local at, direction = Layout.at(road, span[1] + (index - 0.5) * K.signEvery, way * (outer + K.signOut))
			at += Vector3.new(0, K.signHeight, 0)
			local cf = CFrame.lookAt(at, at + direction * way)
			emit(RoadKit.kind("TunnelSign"), cf, one, 1)
			emit(RoadKit.kind("TunnelSignLens"), cf, one, 1)
		end
		for index = 1, math.floor(length / T.lampSpacing) do
			local s = (index - 0.5) * T.lampSpacing
			for _, lateral in { half - 1.2, 1.6 } do
				local at, direction = Layout.at(road, span[1] + s, way * lateral)
				at += Vector3.new(0, X.tunnelLamp + 0.02, 0)
				emit("TunnelDash", CFrame.lookAt(at, at + direction), Vector3.new(0.38, 0.26, T.lampLength), 1)
			end
		end
	end
end

-- Parts of a run of the road (s0 .. s1) outside its tunnels.
local function open(road: Layout.Road): { { number } }
	local list: { { number } } = {}
	local from = 0
	for _, span in Expressway.tunnels(road) do
		if span[2] > road.length then
			-- the tunnel over the point where a ring closes
			from = math.max(from, 0)
			table.insert(list, { from, span[1] })
			list[1][1] = math.max(list[1][1], span[2] - road.length)
			return list
		end
		if span[1] > from + 1 then
			table.insert(list, { from, span[1] })
		end
		from = span[2]
	end
	if road.length > from + 1 then
		table.insert(list, { from, road.length })
	end
	return list
end
RoadKit.open = open

function RoadKit.decor(plan: Plan, emit: Emit)
	for _, road in Layout.list do
		for _, span in Expressway.tunnels(road) do
			tunnel(emit, road, span)
		end
		for _, span in open(road) do
			local whole = road.closed and span[1] == 0 and span[2] == road.length
			for _, line in linesOf(Layout.line(road, span[1], span[2], 0), whole) do
				row(emit, "Barrier", line, 0, 0)
				row(emit, "GlareScreen", line, 0, RoadKitConfig.glareLift)
				-- without the kit: the foot of the barrier
				local foot = (line.run.a + line.run.b) / 2 + Vector3.new(0, F.barrierBaseHeight / 2, 0)
				emit(
					"BarrierFoot",
					CFrame.lookAt(foot, foot + line.direction),
					Vector3.new(F.barrierBaseHalf * 2, F.barrierBaseHeight, line.length + 0.3),
					1
				)
			end
		end
	end
	for _, wall in Layout.walls do
		local side = if wall.side < 0 then -1 else 1
		for _, line in linesOf(wall.points, false, 0.2) do
			row(emit, "ParapetRail", line, side * X.wallThick / 2, X.wall, nil, nil, side < 0)
			local at = (line.run.a + line.run.b) / 2 + line.right * (side * X.wallThick / 2)
			at += Vector3.new(0, X.wall + 0.75, 0)
			emit("WallRail", CFrame.lookAt(at, at + line.direction), Vector3.new(0.25, 0.3, line.length + 0.2), 1)
		end
	end
	-- sign gantries: a truss between the two feet the server built
	for _, gantry in StreetFurniture.gantries() do
		local middle = (gantry.left + gantry.right) / 2
		local G = RoadKitConfig.gantry
		local scale = Vector3.new((gantry.right - gantry.left).Magnitude / G.span, F.gantryHeight / G.height, 1)
		emit(RoadKit.kind("Gantry"), CFrame.lookAt(middle, middle + gantry.direction), scale, 1)
	end
	-- lamp poles: stretched so the modelled lenses sit on the server's lenses
	local stretch = Vector3.new(1, (F.medianPoleHeight - StreetLights.LENS_DROP) / RoadKitConfig.poleLens, 1)
	for _, pole in StreetLights.medianPoles(plan) do
		emit(RoadKit.kind("LightPole"), CFrame.lookAt(pole.foot, pole.foot + pole.direction), stretch, 1)
	end
end

return RoadKit
