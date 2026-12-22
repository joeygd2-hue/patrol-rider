--!strict
--[[
	Roads — geometry for every Plan road: asphalt whose top surface runs
	exactly through the lane points, markings, median barriers, guardrails,
	sidewalks and curbs, bridge decks with parapets and piers, tunnel tubes
	with warm lighting and the hill above, intersection pads and stop bars.
	The ground, river and terrain jobs live in Ground, the client decor
	generator in RoadDecor, the pure helpers in RoadMath (re-exported here).

	Each function returns a list of jobs (closures) so WorldBuilder can run
	them in one go or spread them over frames; a road is cut into jobs of at
	most WorldConfig.BootBudget.roadJobLength studs.
]]

local Ground = require(script.Parent.Ground)
local Kit = require(script.Parent.Kit)
local RoadDecor = require(script.Parent.RoadDecor)
local RoadMath = require(script.Parent.RoadMath)
local Structures = require(script.Parent.Structures)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ...any -- may return a number: extra work units (WorldBuilder.step)

type Run = RoadMath.Run

local C = WorldConfig.Colors
local HW = WorldConfig.Highway
local MARK = WorldConfig.Markings
local F = WorldConfig.Furniture
local VEG = WorldConfig.Vegetation
local SURFACE_TAG = WorldConfig.Tags.RoadSurface
local MARKING_TAG = WorldConfig.Tags.RoadMarking

local function tagAll(parts: { BasePart }, tag: string)
	for _, part in parts do
		part:AddTag(tag)
	end
end
local LANE = WorldConfig.LaneWidth
local RIVER = WorldConfig.River
local ROAD_THICKNESS = 1.2
local DECK_THICKNESS = 3
local RIVER_BED_Y = -16

local Roads = {}

-- helpers (RoadMath) and the split-out parts, re-exported for callers
local classCells = RoadMath.classCells
local rampNear = RoadMath.rampNear
local rightOf = RoadMath.rightOf
local guardrailSpans = RoadMath.guardrailSpans
local turnSide = RoadMath.turnSide
local cityCells = RoadMath.cityCells
local nearCity = RoadMath.nearCity
local polylineLength = RoadMath.polylineLength
Roads.runs = RoadMath.runs
Roads.dashIntervals = RoadMath.dashIntervals
Roads.markerStations = RoadMath.markerStations
Roads.decor = RoadDecor.decor
Roads.vergeBlocks = Ground.vergeBlocks
Roads.voxels = Ground.voxels
Roads.sliceBlock = Ground.sliceBlock
Roads.batchBlocks = Ground.batchBlocks
Roads.riverBlocks = Ground.riverBlocks
Roads.groundJobs = Ground.groundJobs

local function nearRiver(x: number): boolean
	return math.abs(x - RIVER.x) < RIVER.halfWidth + 8
end

local function groundBelow(x: number): number
	return if nearRiver(x) then RIVER_BED_Y else 0
end

-- Dashed separator along a->b; `travelled` = distance of `a` from the start
-- of the road (keeps the dash phase continuous across runs).
local function dashedLine(
	kit: Kit,
	a: Vector3,
	b: Vector3,
	travelled: number,
	lateral: number,
	color: Color3,
	lineWidth: number
)
	local delta = b - a
	local length = delta.Magnitude
	if length < 1e-6 then
		return
	end
	local direction = delta / length
	for _, piece in Roads.dashIntervals(travelled, length, MARK.dash, MARK.gap) do
		tagAll(
			kit:slab(
				"Markings",
				a + direction * (piece[1] - travelled),
				a + direction * (piece[2] - travelled),
				lineWidth,
				0.2,
				{
					color = color,
					material = Enum.Material.SmoothPlastic,
					lateral = lateral,
					raise = 0.04,
					name = "LaneDash",
				}
			),
			MARKING_TAG
		)
	end
end

-- Black chevron panels with a yellow arrow on the outside of curves, facing
-- oncoming drivers: on the guardrail for left-hand curves, on the median
-- barrier for right-hand ones.
local function chevrons(kit: Kit, runs: { Run }, half: number, cells: { [number]: boolean })
	local travelled, nextAt = 0, F.chevronSpacing / 2
	for index, run in runs do
		local a, b = run.a, run.b
		local length = (b - a).Magnitude
		local previous = runs[index - 1]
		local following = runs[index + 1]
		local d0 = if previous then previous.b - previous.a else b - a
		local d1 = if following then following.b - following.a else b - a
		local side = turnSide(d0, d1)
		while nextAt <= travelled + length do
			if side ~= 0 and length > 1e-6 then
				local direction = (b - a) / length
				local right = rightOf(a, b)
				local base = a + direction * (nextAt - travelled)
				local lateral = if side > 0 then half + 0.2 else -half + 0.6
				if side > 0 and rampNear(cells, base + right * half, 48) then
					nextAt += F.chevronSpacing
					continue -- no guardrail to stand on where a ramp leaves
				end
				local lift = if side > 0 then F.railTop else F.barrierHeight
				local centre = base + right * lateral + Vector3.new(0, lift + F.chevronPanel.Y / 2, 0)
				local panel = kit:part("Signs", {
					size = F.chevronPanel,
					cframe = CFrame.lookAt(centre, centre - direction),
					color = Color3.fromRGB(16, 16, 18),
					material = Enum.Material.SmoothPlastic,
					name = "Chevron",
				})
				kit:text(panel, Enum.NormalId.Front, if side > 0 then "‹" else "›", Color3.fromRGB(255, 200, 40))
			end
			nextAt += F.chevronSpacing
		end
		travelled += length
	end
end

-- A road's straight runs, the distance travelled at the start of each run,
-- and (tunnels) its lamp stations; computed once per road, on first use by
-- one of its build jobs (keeps WorldBuilder.new, i.e. the boot frame, light).
type RoadRuns = {
	runs: { Run },
	starts: { number },
	reach: { number }, -- studs each run extends past its joints (RoadMath.jointReach)
	length: number,
	stations: { Structures.Station },
}
type Ends = { arrive: { [string]: Vector3 }, leave: { [string]: Vector3 } }

local function roadRuns(road: Road, cache: { [Road]: RoadRuns }, ends: Ends): RoadRuns
	local cached = cache[road]
	if cached then
		return cached
	end
	local runs = Roads.runs(road.points, 0.6)
	local starts: { number } = {}
	local length = 0
	for index, run in runs do
		starts[index] = length
		length += (run.b - run.a).Magnitude
	end
	local half = road.width / 2
	local reach: { number }
	if road.class == "Highway" then
		local before = ends.arrive[RoadMath.pointKey(road.points[1])]
		local after = ends.leave[RoadMath.pointKey(road.points[#road.points])]
		reach = RoadMath.jointReach(runs, half, half * 0.06 + 1, before, after)
	else
		reach = RoadMath.jointReach(runs, half, if road.oneWay then half * 0.12 + 0.5 else 0)
	end
	local result: RoadRuns = {
		runs = runs,
		starts = starts,
		reach = reach,
		length = length,
		stations = if road.tunnel then Structures.tunnelStations(length) else {},
	}
	cache[road] = result
	return result
end

-- Runs `index` of `data` whose start lies in [from, to) studs along the road.
local function runsBetween(data: RoadRuns, from: number, to: number): { number }
	local result: { number } = {}
	for index, start in data.starts do
		if start >= from and start < to then
			table.insert(result, index)
		end
	end
	return result
end

local function highwayRoad(
	kit: Kit,
	road: Road,
	data: RoadRuns,
	indices: { number },
	cells: { [number]: boolean },
	city: { [number]: boolean }?
)
	local width = road.width
	local half = width / 2
	local tunnel = road.tunnel == true
	local elevated = road.elevated == true
	local thickness = if elevated then DECK_THICKNESS else ROAD_THICKNESS
	local lanes = road.lanesPerDirection
	local stations = data.stations
	for _, runIndex in indices do
		local run = data.runs[runIndex]
		local travelled = data.starts[runIndex]
		local a, b = run.a, run.b
		local extend = data.reach[runIndex]
		local surface = kit:slab(
			"Roads",
			a,
			b,
			width,
			thickness,
			{ color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }
		)
		tagAll(surface, SURFACE_TAG)
		if elevated then
			Structures.reverbZone(surface, "underpass") -- audio under the deck
		end
		-- markings (relative to the road centre line): solid edge lines,
		-- dashed separators, cat's eyes in the gaps, darker shoulder
		local function line(offsetFromLoop: number, color: Color3, lineWidth: number)
			tagAll(
				kit:slab("Markings", a, b, lineWidth, 0.2, {
					color = color,
					material = Enum.Material.SmoothPlastic,
					lateral = offsetFromLoop - half,
					raise = 0.04,
					extend = extend,
				}),
				MARKING_TAG
			)
		end
		local edge = HW.medianHalf + HW.lanes * HW.laneWidth + 0.6
		line(HW.medianHalf - 0.6, C.Yellow, 0.6)
		line(edge, C.Marking, 0.6)
		for k = 1, lanes - 1 do
			local lateral = HW.medianHalf + k * HW.laneWidth - half
			dashedLine(kit, a, b, travelled, lateral, C.Marking, 0.45)
		end
		local shoulderWidth = half * 2 - edge - 0.3
		if MARK.shoulderSlab and shoulderWidth > 1 then
			tagAll(
				kit:slab("Markings", a, b, shoulderWidth, 0.2, {
					color = C.Shoulder,
					material = Enum.Material.Asphalt,
					lateral = edge + 0.3 + shoulderWidth / 2 - half,
					raise = 0.02,
					extend = extend,
					name = "Shoulder",
				}),
				SURFACE_TAG
			)
		end
		-- concrete median barrier on the loop centre line, F-shape approximated
		-- by a sloped (grime-darkened) base and a stem; each side builds half
		kit:slab("Barriers", a, b, F.barrierBaseHalf, F.barrierBaseHeight + 1, {
			color = F.barrierBase,
			material = Enum.Material.Concrete,
			collide = true,
			lateral = -half + F.barrierBaseHalf / 2,
			raise = F.barrierBaseHeight,
			extend = extend,
			name = "BarrierBase",
		})
		kit:slab("Barriers", a, b, F.barrierStemHalf, F.barrierHeight - F.barrierBaseHeight + 0.2, {
			color = C.Concrete,
			material = Enum.Material.Concrete,
			collide = true,
			lateral = -half + F.barrierStemHalf / 2,
			raise = F.barrierHeight,
			extend = extend,
			shadow = true,
			name = "BarrierStem",
		})
		if tunnel then
			Structures.tunnelRun(kit, a, b, half, extend, travelled, stations)
		elseif lanes == HW.lanes then
			-- W-beam guardrail on the right edge (posts are client decor)
			local length = (b - a).Magnitude
			local direction = (b - a) / math.max(length, 1e-6)
			local wallIndex = 0
			local urban = city ~= nil and nearCity(city, (a + b) / 2 + rightOf(a, b) * (half + 200))
			for _, span in guardrailSpans(a, b, half, cells) do
				local p0, p1 = a + direction * span[1], a + direction * span[2]
				if urban then
					-- noise wall behind the rail facing the city (alternating panel colours)
					wallIndex += 1
					local colors = VEG.noiseWallColors
					kit:slab("Guardrails", p0, p1, 0.8, VEG.noiseWallHeight + 1, {
						color = colors[(wallIndex + math.floor(a.X / 97)) % #colors + 1],
						material = Enum.Material.Concrete,
						collide = true,
						lateral = half + 6,
						raise = VEG.noiseWallHeight,
						shadow = true,
						name = "NoiseWall",
					})
				end
				kit:slab("Guardrails", p0, p1, 0.3, F.railHeight, {
					color = F.railColor,
					material = Enum.Material.Metal,
					collide = true,
					lateral = half - 0.25,
					raise = F.railTop,
					name = "GuardRail",
				})
				kit:slab("Guardrails", p0, p1, 0.35, 0.2, {
					color = F.lipColor,
					material = Enum.Material.Metal,
					lateral = half - 0.25,
					raise = F.railTop - 0.55,
					name = "RailLip",
				})
			end
		end
		if elevated then
			kit:slab("Bridges", a, b, 0.8, 4, {
				color = C.Concrete,
				material = Enum.Material.Concrete,
				collide = true,
				lateral = half - 0.4,
				raise = 3,
				extend = extend,
			})
			Structures.fascia(kit, a, b, half, extend)
		end
	end
end

local function piers(
	kit: Kit,
	points: { Vector3 },
	spacing: number,
	size: number,
	name: string,
	avoid: { [number]: boolean }?,
	caps: boolean?
)
	local travelled, nextPier = 0, spacing / 2
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local segment = (b - a).Magnitude
		while nextPier <= travelled + segment do
			local p = a + (b - a) * ((nextPier - travelled) / math.max(segment, 1e-6))
			local base = groundBelow(p.X)
			local top = p.Y - DECK_THICKNESS
			if top - base > 3 and not (avoid and rampNear(avoid, p, 72)) then
				local height = top - base
				kit:part("Bridges", {
					size = Vector3.new(size, height, size),
					cframe = CFrame.new(p.X, base + height / 2, p.Z),
					color = C.Concrete,
					material = Enum.Material.Concrete,
					collide = true,
					shadow = true,
					name = name,
				})
				if caps and height > 8 then
					Structures.pierCap(kit, p, top, b - a)
				end
			end
			nextPier += spacing
		end
		travelled += segment
	end
end

local function cityRoad(kit: Kit, road: Road, data: RoadRuns, indices: { number })
	local width = road.width
	local half = width / 2
	local elevated = road.elevated == true
	local thickness = if elevated then DECK_THICKNESS else ROAD_THICKNESS
	local twoWay = not road.oneWay
	for _, runIndex in indices do
		local run = data.runs[runIndex]
		local a, b = run.a, run.b
		local extend = data.reach[runIndex]
		local surface = kit:slab(
			"Roads",
			a,
			b,
			width,
			thickness,
			{ color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }
		)
		tagAll(surface, SURFACE_TAG)
		if elevated then
			Structures.reverbZone(surface, "underpass") -- audio under the deck
		end
		local function line(lateral: number, color: Color3, lineWidth: number)
			tagAll(
				kit:slab("Markings", a, b, lineWidth, 0.2, {
					color = color,
					material = Enum.Material.SmoothPlastic,
					lateral = lateral,
					raise = 0.04,
					extend = extend,
				}),
				MARKING_TAG
			)
		end
		if twoWay then
			line(0, C.Yellow, 0.9)
			for k = 1, road.lanesPerDirection - 1 do
				line(k * LANE, C.Marking, 0.45)
				line(-k * LANE, C.Marking, 0.45)
			end
		elseif road.class == "Ramp" then
			line(-half + 2.4, C.Yellow, 0.5)
			line(half - 2.4, C.Marking, 0.5)
		else
			for k = 1, road.lanesPerDirection - 1 do
				line(-half + 2 + k * LANE, C.Marking, 0.45)
			end
		end
		if elevated then
			for _, side in { -1, 1 } do
				kit:slab("Bridges", a, b, 0.8, 4, {
					color = C.Concrete,
					material = Enum.Material.Concrete,
					collide = true,
					lateral = side * (half - 0.4),
					raise = 3,
				})
			end
		elseif twoWay and road.class ~= "Ramp" then
			for _, side in { -1, 1 } do
				kit:slab("Sidewalks", a, b, 10, 1.9, {
					color = C.Sidewalk,
					material = Enum.Material.Concrete,
					collide = true,
					lateral = side * (half + 5),
					raise = 0.7,
				})
			end
		end
	end
end

-- Jobs that build every road, intersection pad and stop bar. Each road is
-- cut into jobs of at most WorldConfig.BootBudget.roadJobLength studs (B-013:
-- one Beltway carriageway job made 667 parts, ~80 ms in the engine); the
-- road's runs are computed by its first job, not here.
function Roads.jobs(kit: Kit, plan: Plan): { Job }
	local jobs: { Job } = {}
	-- spatial lookups: built by three jobs of their own (each ~10-40 ms of Lua,
	-- so each claims a whole frame's budget), not in the boot frame
	type Lookups = { ramp: { [number]: boolean }?, highway: { [number]: boolean }?, city: { [number]: boolean }? }
	local lookups: Lookups = {}
	local frame = WorldConfig.BootBudget.unitsPerFrame
	table.insert(jobs, function(): number
		lookups.ramp = classCells(plan, "Ramp")
		return frame
	end)
	table.insert(jobs, function(): number
		lookups.highway = classCells(plan, "Highway")
		return frame
	end)
	table.insert(jobs, function(): number
		lookups.city = cityCells(plan)
		return frame
	end)
	local function cellsFor(): { ramp: { [number]: boolean }, highway: { [number]: boolean }, city: { [number]: boolean } }
		-- (a direct caller of a single job may run before the lookup jobs: fill in)
		lookups.ramp = lookups.ramp or classCells(plan, "Ramp")
		lookups.highway = lookups.highway or classCells(plan, "Highway")
		lookups.city = lookups.city or cityCells(plan)
		return lookups :: any
	end
	local cache: { [Road]: RoadRuns } = {}
	local arrive, leave = RoadMath.endDirections(plan, "Highway")
	local ends: Ends = { arrive = arrive, leave = leave }
	local chunk = WorldConfig.BootBudget.roadJobLength
	for _, road in plan.roads do
		local highway = road.class == "Highway"
		-- extra 1-stud margin: rounding never leaves a run outside every chunk
		local pieces = math.max(1, math.ceil((polylineLength(road.points) + 1) / chunk))
		for piece = 0, pieces - 1 do
			local from = if piece == 0 then -math.huge else piece * chunk
			local to = if piece == pieces - 1 then math.huge else (piece + 1) * chunk
			table.insert(jobs, function()
				local data = roadRuns(road, cache, ends)
				local indices = runsBetween(data, from, to)
				if highway then
					local found = cellsFor()
					highwayRoad(kit, road, data, indices, found.ramp, found.city)
				else
					cityRoad(kit, road, data, indices)
				end
			end)
		end
		-- per-road extras: chevrons (continuous spacing along the road), piers
		if highway and not road.tunnel and road.lanesPerDirection == HW.lanes then
			table.insert(jobs, function()
				chevrons(kit, roadRuns(road, cache, ends).runs, road.width / 2, cellsFor().ramp)
			end)
		end
		if road.elevated then
			table.insert(jobs, function()
				if highway then
					piers(kit, road.points, WorldConfig.Build.pierSpacing, 8, "BridgePier", nil, true)
				else
					piers(kit, road.points, WorldConfig.Build.pierSpacing, 5, "Pier", cellsFor().highway)
				end
			end)
		end
	end
	for _, job in Structures.landmarkJobs(kit, plan) do
		table.insert(jobs, job)
	end
	table.insert(jobs, function()
		for _, intersection in plan.intersections do
			if intersection.radius > 0 then
				local p = intersection.position
				local size = intersection.radius * 2
				kit:part("Roads", {
					size = Vector3.new(size, ROAD_THICKNESS, size),
					cframe = CFrame.new(p.X, p.Y - ROAD_THICKNESS / 2, p.Z),
					color = C.Asphalt,
					material = Enum.Material.Asphalt,
					collide = true,
					name = "Intersection",
				}):AddTag(SURFACE_TAG)
			end
		end
	end)
	table.insert(jobs, function()
		for _, lane in plan.lanes do
			if lane.control and not lane.connector then
				local count = #lane.points
				local finish, before = lane.points[count], lane.points[count - 1]
				local direction = (finish - before).Unit
				local p = finish - direction * 1.5 + Vector3.new(0, 0.06, 0)
				kit:part("Markings", {
					size = Vector3.new(lane.width - 1, 0.2, 1.6),
					cframe = CFrame.lookAt(p, p + direction),
					color = C.Marking,
					material = Enum.Material.SmoothPlastic,
					name = "StopLine",
				}):AddTag(MARKING_TAG)
			end
		end
	end)
	return jobs
end

return Roads
