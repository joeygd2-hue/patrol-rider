--!strict
--[[
	RoadKit — where the modelled road furniture stands along the Beltway
	(Decor generator, client only): median barrier with its green anti-glare
	blades, W-beam guard rail with posts, rail on the bridge parapets, noise
	walls with a glass top, double-arm lamp poles, sign gantries, and the kerbs
	and ribbed cladding of the tunnels. (Raised roads: Dressing/CorridorKit.)

	Pure; uses the same runs as the road builder, so every piece covers the
	block the server built there. Mesh items carry a scale in `size`.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local RoadMath = require(script.Parent.RoadMath)
local StreetFurniture = require(script.Parent.Parent.Props.StreetFurniture)
local StreetLights = require(script.Parent.Parent.Props.StreetLights)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Emit = (string, CFrame, Vector3, number) -> ()

local F = WorldConfig.Furniture
local HW = WorldConfig.Highway

local JOINT_GAP = 10 -- studs between the ends of two roads that belong together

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

-- Directions in which the Beltway arrives at the start of `road` and goes on
-- from its end. Where the lane count changes, the centre lines of the two
-- roads are half a lane apart, so the neighbour is the nearest road that
-- points the same way.
local function neighbours(road: PlanTypes.Road, highways: { PlanTypes.Road }): (Vector3?, Vector3?)
	local points = road.points
	local start, finish = points[1], points[#points]
	local first, last = points[2] - start, finish - points[#points - 1]
	local arrive: Vector3?, leave: Vector3? = nil, nil
	local arriveGap, leaveGap = JOINT_GAP, JOINT_GAP
	for _, other in highways do
		if other ~= road then
			local theirs = other.points
			local ending, starting = theirs[#theirs] - theirs[#theirs - 1], theirs[2] - theirs[1]
			local before, after = (theirs[#theirs] - start).Magnitude, (theirs[1] - finish).Magnitude
			if before < arriveGap and ending:Dot(first) > 0 then
				arrive, arriveGap = ending, before
			end
			if after < leaveGap and starting:Dot(last) > 0 then
				leave, leaveGap = starting, after
			end
		end
	end
	return arrive, leave
end

-- The runs of a road with the turns at their joints (`neighbours`).
local function linesOf(road: PlanTypes.Road, arrive: Vector3?, leave: Vector3?): { Line }
	local runs = RoadMath.runs(road.points, 0.6)
	local lines: { Line } = {}
	for index, run in runs do
		local delta = run.b - run.a
		local previous = if index > 1 then runs[index - 1].b - runs[index - 1].a else arrive
		local following = if index < #runs then runs[index + 1].b - runs[index + 1].a else leave
		table.insert(lines, {
			run = run,
			length = delta.Magnitude,
			direction = delta / math.max(delta.Magnitude, 1e-6),
			right = RoadMath.rightOf(run.a, run.b),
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

-- Kerb, ribbed cladding and cable tray on both walls of a tube, and the
-- green escape signs on the outer one.
local function tunnel(emit: Emit, line: Line, half: number, travelled: number)
	local K = RoadKitConfig.tunnel
	local inner = -half + HW.medianHalf - WorldConfig.Tunnel.innerWall
	row(emit, "TunnelWall", line, half - 0.2 - K.depth, 0)
	row(emit, "TunnelWall", line, inner + K.depth, 0, nil, nil, true)
	local one = Vector3.new(1, 1, 1)
	local s = (math.floor(travelled / K.signEvery) + 0.5) * K.signEvery
	while s < travelled + line.length do
		if s >= travelled then
			local at = line.run.a
				+ line.direction * (s - travelled)
				+ line.right * (half - 0.2 - K.depth + K.signOut)
				+ Vector3.new(0, K.signHeight, 0)
			local cf = CFrame.lookAt(at, at + line.direction)
			emit(RoadKit.kind("TunnelSign"), cf, one, 1)
			emit(RoadKit.kind("TunnelSignLens"), cf, one, 1)
		end
		s += K.signEvery
	end
end

function RoadKit.decor(plan: Plan, emit: Emit)
	local rampCells = RoadMath.classCells(plan, "Ramp")
	local city = RoadMath.cityCells(plan)
	local highways: { PlanTypes.Road } = {}
	for _, road in plan.roads do
		if road.class == "Highway" then
			table.insert(highways, road)
		end
	end
	for _, road in highways do
		local half = road.width / 2
		local arrive, leave = neighbours(road, highways)
		local lines = linesOf(road, arrive, leave)
		if road.tunnel then
			local travelled = 0
			for _, line in lines do
				tunnel(emit, line, half, travelled)
				travelled += line.length
			end
			continue
		end
		local median = RoadMath.ownsMedian(road)
		local edged = road.lanesPerDirection == HW.lanes
		for _, line in lines do
			local a, b = line.run.a, line.run.b
			if median then
				row(emit, "Barrier", line, -half, 0)
				row(emit, "GlareScreen", line, -half, RoadKitConfig.glareLift)
			end
			if not edged then
				continue
			end
			local urban = RoadMath.nearCity(city, (a + b) / 2 + line.right * (half + 200))
			for _, span in RoadMath.guardrailSpans(a, b, half, rampCells) do
				local s0, s1 = span[1], span[2]
				if road.elevated then
					local P = RoadKitConfig.parapet
					row(emit, "ParapetRail", line, half - P.inset, P.lift, s0, s1)
				else
					row(emit, "GuardRail", line, half + RoadKitConfig.railOut, 0, s0, s1)
				end
				if urban then
					row(emit, "NoiseWall", line, half + F.noiseWallOut, 0, s0, s1)
					row(emit, "NoiseGlass", line, half + F.noiseWallOut, 0, s0, s1)
				end
			end
		end
	end
	-- sign gantries: a truss between the two feet the server built
	for _, gantry in StreetFurniture.gantries(plan) do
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
