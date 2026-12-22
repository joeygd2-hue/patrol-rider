--!strict
--[[
	Roadside — life along the Beltway (DressingConfig.roadside):

	  * construction zones: work-zone signs ahead, an arrow-board trailer with
	    sequential chevrons, cones along the shoulder (never in a lane), a
	    work pickup with hazards, a light tower and an excavator behind the
	    guardrail;
	  * broken-down cars on the shoulder with hazards and a warning triangle,
	    some with a police unit behind (roof lights blinking) and road flares;
	  * call boxes every `callBoxEvery` behind the guardrail;
	  * weigh-station signs before the rest areas.

	Shoulder pieces sit between the right lane edge (medianHalf + lanes x
	LaneWidth from the loop line) and the guardrail; the lane-clearance spec
	proves no piece reaches into a lane. Only 4-lane, ground-level sections
	are used (no aux lanes, ramps, bridges or tunnels).
]]

local Clearance = require(script.Parent.Clearance)
local Dressing = require(script.Parent.Dressing)
local Pieces = require(script.Parent.Pieces)
local RngModule = require(script.Parent.Parent.Parent.Core.Rng)
local CivilianVehicles = require(script.Parent.Parent.Parent.Config.CivilianVehicles)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Ctx = Dressing.Ctx
type Rng = RngModule.Rng
type Road = PlanTypes.Road

export type Spot = {
	road: Road,
	s: number,
	length: number,
	position: Vector3, -- centre line point (road surface height)
	direction: Vector3, -- flat travel direction
	right: Vector3,
	laneEdge: number, -- right lane edge, offset from the centre line
	half: number, -- paved half width (guardrail just inside)
}

local Roadside = {}

-- What the last generate() placed (for tests and the report).
Roadside.placed = { zones = 0, breakdowns = 0, callBoxes = 0, weighStations = 0 }

local lengths: { [Road]: number } = setmetatable({}, { __mode = "k" }) :: any

local function lengthOf(road: Road): number
	local length = lengths[road]
	if not length then
		length = Clearance.length(road.points)
		lengths[road] = length
	end
	return length
end

local CFG = DressingConfig.roadside
local END_MARGIN = 220 -- keep clear of tapers, aux lanes and gores
local VERGE_MASK = Clearance.LAND - Clearance.HIGHWAY - Clearance.DRESSING

-- True for the sections roadside dressing may use.
function Roadside.eligible(road: Road): boolean
	return road.class == "Highway"
		and not road.elevated
		and not road.tunnel
		and road.lanesPerDirection == WorldConfig.Highway.lanes
end

-- Right lane edge of a Beltway carriageway, as an offset from its centre line.
function Roadside.laneEdge(road: Road): number
	return WorldConfig.Highway.medianHalf + road.lanesPerDirection * WorldConfig.Highway.laneWidth - road.width / 2
end

-- Point, direction and right vector at distance `s` along a polyline.
function Roadside.pointAt(points: { Vector3 }, s: number): (Vector3, Vector3, Vector3)
	local travelled = 0
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local segment = (b - a).Magnitude
		if segment > 1e-6 and (travelled + segment >= s or index == #points) then
			local t = math.clamp((s - travelled) / segment, 0, 1)
			local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local direction = if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(0, 0, -1)
			return a + (b - a) * t, direction, Vector3.new(-direction.Z, 0, direction.X)
		end
		travelled += segment
	end
	return points[#points], Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
end

-- Distance along a polyline of its point closest to (x, z).
local function distanceAlong(points: { Vector3 }, x: number, z: number): number
	local best, bestS, travelled = math.huge, 0, 0
	local p = Vector3.new(x, 0, z)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
		local ab = fb - fa
		local lengthSq = ab:Dot(ab)
		if lengthSq > 1e-9 then
			local t = math.clamp((p - fa):Dot(ab) / lengthSq, 0, 1)
			local d = (p - (fa + ab * t)).Magnitude
			if d < best then
				best, bestS = d, travelled + t * math.sqrt(lengthSq)
			end
			travelled += (b - a).Magnitude
		end
	end
	return bestS
end

local function spotOn(road: Road, s: number): Spot
	local position, direction, right = Roadside.pointAt(road.points, s)
	return {
		road = road,
		s = s,
		length = lengthOf(road),
		position = position,
		direction = direction,
		right = right,
		laneEdge = Roadside.laneEdge(road),
		half = road.width / 2,
	}
end

-- The eligible section nearest to `at` with room for `need` studs of
-- dressing (plus margins), and the spot at the middle of that room.
function Roadside.snap(plan: PlanTypes.Plan, at: Vector2, need: number): Spot?
	local best, bestRoad = math.huge, nil :: Road?
	for _, road in plan.roads do
		if Roadside.eligible(road) and lengthOf(road) >= need + 2 * END_MARGIN then
			local _, _, _, d = Clearance.project(road.points, at.X, at.Y)
			if d < best then
				best, bestRoad = d, road
			end
		end
	end
	local road = bestRoad
	if not road then
		return nil
	end
	local length = lengthOf(road)
	local s = math.clamp(distanceAlong(road.points, at.X, at.Y), END_MARGIN + need / 2, length - END_MARGIN - need / 2)
	return spotOn(road, s)
end

-- A frame on the ground plane of the road at `spot`, shifted `along` (in the
-- travel direction) and `offset` to the right, looking the way traffic goes.
function Roadside.frame(spot: Spot, along: number, offset: number): CFrame
	local position, direction, right = Roadside.pointAt(spot.road.points, math.clamp(spot.s + along, 0, spot.length))
	local base = position + right * offset
	return CFrame.lookAt(base, base + direction)
end

local function cone(P: Pieces.Collector, frame: CFrame)
	P:box("Black", frame * CFrame.new(0, 0.15, 0), Vector3.new(1.6, 0.3, 1.6))
	P:vcyl("SafetyOrange", (frame * CFrame.new(0, 0.3, 0)).Position, 2.4, 0.9)
end

-- Diamond work-zone sign on a post, facing approaching traffic.
local function diamond(P: Pieces.Collector, ground: CFrame, text: string)
	local facing = ground * CFrame.Angles(0, math.pi, 0)
	P:box("Steel", ground * CFrame.new(0, 4.5, 0), Vector3.new(0.4, 9, 0.4))
	local sign = P:box(
		"SafetyOrange",
		facing * CFrame.new(0, 9.5, -0.3) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(5.4, 5.4, 0.25)
	)
	sign.gui = { face = Enum.NormalId.Front, kind = "diamond", text = text }
end

-- Arrow-board trailer on the shoulder at `ground` (facing back at traffic).
local function arrowBoard(P: Pieces.Collector, ground: CFrame)
	local back = ground * CFrame.Angles(0, math.pi, 0)
	P:box("SafetyYellow", back * CFrame.new(0, 1.6, 1), Vector3.new(5, 2, 8))
	P:box("Rubber", back * CFrame.new(0, 0.8, 1), Vector3.new(5.6, 1.6, 2))
	P:box("SteelDark", back * CFrame.new(0, 4.5, -2.4), Vector3.new(0.5, 5.6, 0.5))
	P:box("Black", back * CFrame.new(0, 8.6, -2.6), Vector3.new(7, 3.8, 0.4))
	-- sequential chevrons pointing left (toward the lanes): >>> lit in turn
	for index = 1, 3 do
		local x = 2.2 - (index - 1) * 1.9
		for _, s in { -1, 1 } do
			local bar = P:box(
				"Amber",
				back * CFrame.new(x, 8.6 + s * 0.6, -2.85) * CFrame.Angles(0, 0, s * math.rad(-40)),
				Vector3.new(1.3, 0.35, 0.15)
			)
			bar.blink = "Chevron"
			bar.phase = (index - 1) * 0.2 -- tail lights first, tip last
		end
	end
	local beacon = P:ball("Amber", (back * CFrame.new(0, 10.9, -2.4)).Position, 0.8)
	beacon.blink = "WorkBeacon"
end

local function carSize(body: string): Vector3
	local index = CivilianVehicles.indexOf(body) or 1
	local b = CivilianVehicles.bodies[index]
	return Vector3.new(b.width, 6, b.length)
end

-- A parked car item (pivot on the surface at the footprint centre).
function Roadside.car(P: Pieces.Collector, spec: Pieces.CarSpec, cframe: CFrame): Pieces.Item
	local item = P:car(spec, cframe)
	item.size = carSize(spec.body)
	item.collide = DressingConfig.parked.collide
	return item
end

-- Offset of a vehicle of `width` hugging the shoulder (centred between the
-- lane edge and the guardrail).
local function shoulderOffset(spot: Spot, width: number): number
	local inner = spot.laneEdge + width / 2 + 0.6
	local outer = spot.half - 0.6 - width / 2
	return math.max(inner, (inner + outer) / 2)
end

local function verge(ctx: Ctx, spot: Spot, along: number, offset: number, half: number): CFrame?
	local frame = Roadside.frame(spot, along, offset)
	local ground = CFrame.new(frame.Position.X, 0, frame.Position.Z) * frame.Rotation
	if ctx.clearance:rectFree(ground, half, half, VERGE_MASK) then
		return ground
	end
	return nil
end

local function lightTower(P: Pieces.Collector, ground: CFrame)
	P:box("SafetyYellow", ground * CFrame.new(0, 1.8, 0), Vector3.new(5, 2.4, 9))
	P:vcyl("Steel", (ground * CFrame.new(0, 3, 0)).Position, 22, 0.8)
	P:box("SteelDark", ground * CFrame.new(0, 25.2, 0), Vector3.new(7, 0.6, 0.6))
	for index, x in { -2.6, -0.9, 0.9, 2.6 } do
		local head = P:box(
			"FloodLamp",
			ground * CFrame.new(x, 25.9, -0.4) * CFrame.Angles(math.rad(-25), 0, 0),
			Vector3.new(1.5, 1.2, 0.5)
		)
		if index == 2 then
			head.light = "WorkLight"
		end
	end
end

local function excavator(P: Pieces.Collector, ground: CFrame)
	for _, x in { -3.6, 3.6 } do
		P:box("Rubber", ground * CFrame.new(x, 1.3, 0), Vector3.new(2.4, 2.6, 13))
	end
	local body = ground * CFrame.Angles(0, math.rad(35), 0)
	P:box("SafetyYellow", body * CFrame.new(0, 4.4, 1.5), Vector3.new(9, 3.6, 10))
	P:box("Glass", body * CFrame.new(-2.2, 7.6, -0.8), Vector3.new(3.8, 3.4, 4))
	local shoulder = (body * CFrame.new(1.8, 5.5, -3)).Position
	local elbow = (body * CFrame.new(1.8, 13, -10)).Position
	local wrist = (body * CFrame.new(1.8, 4, -15)).Position
	P:beamBetween("SafetyYellow", shoulder, elbow, 1.5)
	P:beamBetween("SafetyYellow", elbow, wrist, 1.2)
	P:box("SteelDark", body * CFrame.new(1.8, 2.4, -15.5), Vector3.new(3.6, 2.4, 2.4))
end

-- One construction zone around `spot` (zone start = spot.s - zoneLength / 2).
function Roadside.zone(ctx: Ctx, spot: Spot, rng: Rng)
	local P = Pieces.new()
	local small = Pieces.new()
	local half = CFG.zoneLength / 2
	local surfaceY = spot.position.Y
	local function shoulderFrame(along: number, offset: number): CFrame
		local frame = Roadside.frame(spot, along, offset)
		return CFrame.new(frame.Position.X, surfaceY, frame.Position.Z) * frame.Rotation
	end
	-- signs ahead, behind the guardrail
	for index, distance in { 520, 260 } do
		local ground = verge(ctx, spot, -half - distance, spot.half + 5, 3)
		if ground then
			diamond(P, ground, if index == 1 then "ROAD WORK AHEAD" else "RIGHT SHOULDER CLOSED")
		end
	end
	arrowBoard(P, shoulderFrame(-half, shoulderOffset(spot, 5.6)))
	-- cones along the shoulder edge
	local count = math.floor(CFG.zoneLength / CFG.coneSpacing)
	for index = 0, count do
		local along = -half + 12 + index * CFG.coneSpacing
		if along <= half then
			cone(small, shoulderFrame(along, spot.laneEdge + CFG.coneInset))
		end
	end
	-- work pickup with hazards inside the coned area
	local pickup = shoulderFrame(half * 0.3, shoulderOffset(spot, carSize("pickup").X))
	Roadside.car(P, { body = "pickup", color = 1, hazards = true }, pickup)
	-- behind the guardrail: light tower, excavator, barrier stack
	local tower = verge(ctx, spot, 0, spot.half + 12, 6)
	if tower then
		lightTower(P, tower)
	end
	local dig = verge(ctx, spot, half * 0.55, spot.half + 22, 12)
	if dig then
		excavator(P, dig)
	end
	local stack = verge(ctx, spot, -half * 0.4, spot.half + 14, 8)
	if stack then
		for index = 0, 2 do
			P:box(
				"Concrete",
				stack * CFrame.new(0, 1.6, (index - 1) * 11) * CFrame.Angles(0, rng:Range(-0.1, 0.1), 0),
				Vector3.new(2.4, 3.2, 10)
			)
		end
	end
	ctx:addAll("medium", "Roadside", P.items)
	ctx:addAll("small", "Roadside", small.items)
end

-- A broken-down car (hazards, triangle), optionally with a police unit.
function Roadside.breakdown(ctx: Ctx, spot: Spot, police: boolean, rng: Rng)
	local P = Pieces.new()
	local surfaceY = spot.position.Y
	local function shoulderFrame(along: number, offset: number): CFrame
		local frame = Roadside.frame(spot, along, offset)
		return CFrame.new(frame.Position.X, surfaceY, frame.Position.Z) * frame.Rotation
	end
	local bodies = { "sedan", "hatchback", "compact", "suv" }
	local body = bodies[rng:NextInteger(1, #bodies)]
	local size = carSize(body)
	Roadside.car(
		P,
		{ body = body, color = rng:NextInteger(1, 12), hazards = true },
		shoulderFrame(0, shoulderOffset(spot, size.X))
	)
	P:wedge(
		"ReflectRed",
		shoulderFrame(-CFG.triangleBack, spot.laneEdge + 2) * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(0.2, 1.8, 1.8)
	)
	if police then
		local unitSize = carSize("sedan")
		Roadside.car(
			P,
			{ body = "sedan", color = 1, police = true },
			shoulderFrame(-size.Z / 2 - 9 - unitSize.Z / 2, shoulderOffset(spot, unitSize.X))
		)
		for index = 1, 3 do
			local flare = P:ball(
				"Flame",
				(shoulderFrame(-CFG.triangleBack - 14 * index, spot.laneEdge + 1.2) * CFrame.new(0, 0.3, 0)).Position,
				0.6
			)
			flare.blink = "Flicker"
			flare.phase = index * 0.31
			if index == 2 then
				flare.light = "Flare"
			end
		end
	end
	ctx:addAll("medium", "Roadside", P.items)
end

-- Call box behind the guardrail facing traffic.
local function callBox(P: Pieces.Collector, ground: CFrame, number: number)
	local facing = ground * CFrame.Angles(0, math.pi, 0)
	P:box("Steel", ground * CFrame.new(0, 2.5, 0), Vector3.new(0.5, 5, 0.5))
	local box = P:box("CallBox", facing * CFrame.new(0, 5.6, -0.4), Vector3.new(1.8, 2.6, 1.2))
	box.gui = { face = Enum.NormalId.Front, kind = "callbox", text = `CALL BOX {number}` }
	local beacon = P:ball("Amber", (ground * CFrame.new(0, 7.3, 0)).Position, 0.5)
	beacon.blink = "Beacon"
end

-- Weigh-station sign (two posts, green panel, lit OPEN bar).
local function weighSign(P: Pieces.Collector, ground: CFrame)
	local facing = ground * CFrame.Angles(0, math.pi, 0)
	for _, x in { -8, 8 } do
		P:box("Steel", ground * CFrame.new(x, 7, 0), Vector3.new(0.7, 14, 0.7))
	end
	local panel = P:box("SignGreen", facing * CFrame.new(0, 16, -0.5), Vector3.new(22, 9, 0.4))
	panel.gui = {
		face = Enum.NormalId.Front,
		kind = "board",
		text = "WEIGH STATION",
		sub = "TRUCKS NEXT RIGHT",
		ink = Color3.new(1, 1, 1),
		back = Color3.fromRGB(0, 105, 62),
		font = "HighwayGothic",
	}
	local open = P:box("NeonGreen", facing * CFrame.new(0, 10.4, -0.5), Vector3.new(9, 1.8, 0.4))
	open.gui = { face = Enum.NormalId.Front, kind = "text", text = "OPEN", ink = Color3.new(1, 1, 1) }
end

-- Generator phase: zones, breakdowns, call boxes, weigh-station signs.
function Roadside.generate(ctx: Ctx)
	local rng = ctx:rng("roadside")
	local plan = ctx.plan
	Roadside.placed = { zones = 0, breakdowns = 0, callBoxes = 0, weighStations = 0 }
	-- true when the stretch [from, to] (along the road from `spot`) is clear of
	-- plan POIs and of the staging area, where players pull out
	local function clearOfPoi(spot: Spot, from: number, to: number): boolean
		for along = from, to, 40 do
			local p = Roadside.frame(spot, along, spot.half).Position
			local lot = ctx.clearance:blockAt(p.X, p.Z, 40)
			if not ctx.clearance:free(p.X, p.Z, 40, Clearance.POI) or (lot and lot.kind == "Staging") then
				return false
			end
		end
		return true
	end
	local half = CFG.zoneLength / 2
	for _, at in CFG.zones do
		local spot = Roadside.snap(plan, at, CFG.zoneLength + 560)
		if spot then
			-- shift so the signs ahead (520 upstream) stay on this section
			local shifted = spotOn(spot.road, math.min(spot.s + 280, spot.length - END_MARGIN - half))
			if clearOfPoi(shifted, -half - 540, half) then
				Roadside.zone(ctx, shifted, rng)
				Roadside.placed.zones += 1
			end
		end
	end
	for _, entry in CFG.breakdowns do
		local spot = Roadside.snap(plan, entry.at, 120)
		if spot and clearOfPoi(spot, -80, 40) then
			Roadside.breakdown(ctx, spot, entry.police, rng)
			Roadside.placed.breakdowns += 1
		end
	end
	local P = Pieces.new()
	local number = 100
	for _, road in plan.roads do
		if Roadside.eligible(road) then
			local length = lengthOf(road)
			for _, station in Clearance.stations(road.points, CFG.callBoxEvery, rng:Range(80, CFG.callBoxEvery)) do
				if station.s > END_MARGIN and station.s < length - END_MARGIN then
					local spot = spotOn(road, station.s)
					local ground = verge(ctx, spot, 0, spot.half + 2.5, 1.5)
					if ground then
						number += 1
						callBox(P, ground, number)
						Roadside.placed.callBoxes += 1
					end
				end
			end
		end
	end
	ctx:addAll("small", "Roadside", P.items)
	for _, at in CFG.weighStations do
		local spot = Roadside.snap(plan, at, 200)
		if spot then
			local ground = verge(ctx, spot, 0, spot.half + 6, 9)
			if ground then
				local W = Pieces.new()
				weighSign(W, ground)
				Roadside.placed.weighStations += 1
				ctx:addAll("large", "Roadside", W.items)
			end
		end
	end
end

return Roadside
