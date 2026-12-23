--!strict
--[[
	RoadKit — where the modelled road furniture stands along the expressway
	(Decor generator, client only): median barrier with its green anti-glare
	blades, the deck's edge with its wall and steel rail, noise walls, piers, lamp poles on
	the median and on the ramps' walls, sign gantries, crash barrels where a
	road splits, the tiles, kerbs, ceiling and lamp lines of the tunnels, and
	the towers of the bridge.

	Pure; from the same geometry as the server's blocks (Build/Expressway), so
	every piece covers the block built there. Mesh items carry a scale in
	`size`.
]]

local Expressway = require(script.Parent.Expressway)
local Land = require(script.Parent.Parent.Map.Land)
local Layout = require(script.Parent.Parent.Map.Layout)
local NoiseWalls = require(script.Parent.Parent.Map.NoiseWalls)
local Noses = require(script.Parent.Parent.Map.Noses)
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
	turned: boolean?,
	wide: number? -- scale across
)
	local first = if from and from > 0.01 then from else lateral * line.before
	local last = if to and to < line.length - 0.01 then to else line.length - lateral * line.after
	local length = last - first
	if length < 1 then
		return
	end
	local count = math.max(1, math.round(length / RoadKitConfig.length))
	local each = length / count
	local scale = Vector3.new(wide or 1, 1, (each + RoadKitConfig.overlap) / RoadKitConfig.length)
	local direction = line.direction
	local shift = line.right * lateral + Vector3.new(0, lift, 0)
	local facing = if turned then -direction else direction
	for index = 1, count do
		local at = line.run.a + direction * (first + (index - 0.5) * each) + shift
		emit(RoadKit.kind(piece), CFrame.lookAt(at, at + facing), scale, 1)
	end
end

-- Kerb, tiles and lamp line on all four walls of a tunnel, the ceiling of
-- both tubes and the green escape signs on the outer walls.
local function tunnel(emit: Emit, road: Layout.Road, span: { number })
	local K = RoadKitConfig.tunnel
	local half = Layout.half(road, span[1])
	local outer, inner = half - 0.3 - K.gap - K.depth, 0.8 + K.gap + K.depth
	local tube = (half - 0.3 + 0.8) / 2 -- middle of one
	for _, line in linesOf(Layout.line(road, span[1], span[2], 0), false) do
		for _, side in { -1, 1 } do
			for _, piece in { "TunnelTile", "TunnelTileLens" } do
				row(emit, piece, line, side * outer, 0, nil, nil, side < 0)
				row(emit, piece, line, side * inner, 0, nil, nil, side > 0)
			end
			row(emit, "TunnelCeiling", line, side * tube, 0, nil, nil, false, (half - 1.1) / RoadKitConfig.ceiling)
			-- without the kit: a blue band
			for _, lateral in { half - 0.3, 0.8 } do
				local p = (line.run.a + line.run.b) / 2
					+ line.right * (side * lateral)
					+ Vector3.new(0, T.bandHeight, 0)
				local size = Vector3.new(T.ribSize.X, T.ribSize.Y, line.length + 0.4)
				emit("TunnelRib", CFrame.lookAt(p, p + line.direction), size, 1)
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
			for _, lateral in { half - 1.06, 1.56 } do
				local at, direction = Layout.at(road, span[1] + s, way * lateral)
				at += Vector3.new(0, X.tunnelLamp, 0)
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

-- Is a point of an outer wall inside a tunnel? (Its wall stands behind the tiles.)
local function tunnelWalls(): (at: Vector3) -> boolean
	local CELL = 64
	local cells: { [number]: { Vector3 } } = {}
	local function key(cx: number, cz: number): number
		return cx * 100000 + cz
	end
	for _, road in Layout.list do
		for _, span in Expressway.tunnels(road) do
			for s = span[1] + 6, span[2] - 6, 12 do
				for _, way in { -1, 1 } do
					local p = Layout.at(road, s, way * Layout.half(road, s))
					local at = key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
					cells[at] = cells[at] or {}
					table.insert(cells[at], p)
				end
			end
		end
	end
	return function(at: Vector3): boolean
		local cx, cz = math.floor(at.X / CELL), math.floor(at.Z / CELL)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, p in cells[key(cx + dx, cz + dz)] or {} do
					if (p - at).Magnitude < 9 then
						return true
					end
				end
			end
		end
		return false
	end
end

local function piers(emit: Emit)
	local P = RoadKitConfig.pier
	for _, pier in Expressway.piers() do
		local look = Expressway.pierLook(pier)
		local flat = Vector3.new(pier.direction.X, 0, pier.direction.Z)
		local top = CFrame.lookAt(pier.foot, pier.foot + flat) * CFrame.new(0, 0.5 - X.girder, 0)
		local deep = look.deep / 9
		emit(RoadKit.kind("PierSingle"), top, Vector3.new(look.width / P.head, look.height / P.height, deep), 1)
		local wet = Land.water(pier.foot.X, pier.foot.Z)
		local shaftTop = top.Position.Y - look.height
		local bottom = if wet then X.seaY - 1 else 0
		if shaftTop > bottom + 1 then
			local scale = Vector3.new(look.shaft / 9, (shaftTop - bottom) / P.shaft, deep)
			emit(RoadKit.kind("PierSingleShaft"), top * CFrame.new(0, -look.height, 0), scale, 1)
			if not wet and shaftTop > P.base + 1 then
				local foot = top * CFrame.new(0, -top.Position.Y, 0)
				emit(RoadKit.kind("PierSingleBase"), foot, Vector3.new(look.shaft / 9, 1, deep), 1)
			end
		end
	end
end

function RoadKit.decor(plan: Plan, emit: Emit)
	for _, road in Layout.list do
		for _, span in Expressway.tunnels(road) do
			tunnel(emit, road, span)
			-- the mouths: the opening faces the traffic coming in
			local mouth = RoadKit.kind(`TunnelPortal{math.round(Layout.half(road, span[1]) * 2)}`)
			for index, s in span do
				local at, along = Layout.at(road, s, 0)
				local inward = if index == 1 then along else -along
				emit(mouth, CFrame.lookAt(at, at + inward) * CFrame.new(0, 0, RoadKitConfig.portal.out), Vector3.one, 1)
			end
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
	local EDGE = RoadKitConfig.edge
	local covered = tunnelWalls()
	for _, wall in Layout.walls do
		local side = if wall.side < 0 then -1 else 1
		for _, line in linesOf(wall.points, false, 0.12) do
			if covered((line.run.a + line.run.b) / 2) then
				continue
			end
			row(emit, "DeckEdge", line, -side * EDGE.inward, -EDGE.drop, nil, nil, side < 0, EDGE.wide)
			local at = (line.run.a + line.run.b) / 2 + line.right * (side * X.wallThick / 2)
			at += Vector3.new(0, X.wall + 0.75, 0)
			emit("WallRail", CFrame.lookAt(at, at + line.direction), Vector3.new(0.25, 0.3, line.length + 0.2), 1)
		end
	end
	piers(emit)
	local N = RoadKitConfig.noise
	for _, wall in NoiseWalls.list() do
		local lateral = wall.way * (Layout.half(wall.road, wall.from) + N.out)
		for _, line in linesOf(Layout.line(wall.road, wall.from, wall.to, 0), false, 0.12) do
			row(emit, "NoiseWall18", line, lateral, N.foot, nil, nil, wall.way < 0)
			row(emit, "NoiseWall18Glass", line, lateral, N.foot, nil, nil, wall.way < 0)
		end
	end
	-- sign gantries: a truss between the two feet the server built
	for _, gantry in StreetFurniture.gantries() do
		local middle = (gantry.left + gantry.right) / 2
		local span = (gantry.right - gantry.left).Magnitude
		local SB = RoadKitConfig.signBridge
		local piece = if gantry.wide then "SignBridge" else "SignBridgeSingle"
		local scale = Vector3.new(span / (if gantry.wide then SB.span else SB.single), 1, 1)
		emit(RoadKit.kind(piece), CFrame.lookAt(middle, middle + gantry.direction), scale, 1)
	end
	for _, nose in Noses.list() do
		local cf = CFrame.lookAt(nose.at, nose.at + nose.direction)
		emit(RoadKit.kind("RampNose"), cf, Vector3.one, 1)
		emit("NoseBlock", cf * CFrame.new(0, 1.7, 3.6), Vector3.new(5.6, 3.4, 5.8), 1)
	end
	for _, tower in Expressway.towers() do
		emit(RoadKit.kind("BridgeTower"), tower.at, tower.stretch, 1)
	end
	-- lamp poles: stretched so the modelled lenses sit on the server's lenses
	local stretch = Vector3.new(1, (F.medianPoleHeight - StreetLights.LENS_DROP) / RoadKitConfig.poleLens, 1)
	for _, pole in StreetLights.medianPoles(plan) do
		emit(RoadKit.kind("LightPole"), CFrame.lookAt(pole.foot, pole.foot + pole.direction), stretch, 1)
	end
	for _, lamp in StreetLights.rampLamps(plan) do
		-- the road is on the piece's -X side
		local along = Vector3.new(-lamp.inward.Z, 0, lamp.inward.X)
		local cf = CFrame.lookAt(lamp.base, lamp.base + along)
		emit(RoadKit.kind("WallLamp"), cf, Vector3.new(1, lamp.height / F.rampLamp, 1), 1)
	end
end

return RoadKit
