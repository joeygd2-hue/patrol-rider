--!strict
--[[
	Roads — geometry for every Plan road: asphalt whose top surface runs
	exactly through the lane points, markings, median barriers, guardrails,
	sidewalks and curbs, bridge decks with parapets and piers, tunnel tubes
	with warm lighting and the hill above, intersection pads and stop bars,
	plus the ground and the river.

	Each function returns a list of jobs (closures) so WorldBuilder can run
	them in one go or spread them over frames.
]]

local Kit = require(script.Parent.Kit)
local Structures = require(script.Parent.Structures)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ...any -- may return a number: extra work units (WorldBuilder.step)

type Run = { a: Vector3, b: Vector3 }

local C = WorldConfig.Colors
local HW = WorldConfig.Highway
local MARK = WorldConfig.Markings
local F = WorldConfig.Furniture
local VEG = WorldConfig.Vegetation
local BOOT = WorldConfig.BootBudget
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

-- Merges consecutive polyline points into straight runs while the skipped
-- points stay within `tolerance` studs horizontally and 0.04 vertically.
function Roads.runs(points: { Vector3 }, tolerance: number): { Run }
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

local function nearRiver(x: number): boolean
	return math.abs(x - RIVER.x) < RIVER.halfWidth + 8
end

local function groundBelow(x: number): number
	return if nearRiver(x) then RIVER_BED_Y else 0
end

-- Spatial set of points of lanes of one class (ramps: keep guardrails off
-- them; highway: keep overpass piers off it).
local function classCells(plan: Plan, class: string): { [number]: boolean }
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
	return cells
end

local function rampNear(cells: { [number]: boolean }, p: Vector3, reach: number): boolean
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

local function rightOf(a: Vector3, b: Vector3): Vector3
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if flat.Magnitude < 1e-6 then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(-flat.Z, 0, flat.X).Unit
end

-- Dash intervals { from, to } (distances along a line) of a dash/gap pattern
-- whose phase is fixed at distance 0, clipped to [start, start + length].
-- Pieces shorter than `minimum` are dropped. Pure.
function Roads.dashIntervals(start: number, length: number, dash: number, gap: number, minimum: number?): { { number } }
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
function Roads.markerStations(start: number, length: number, every: number, phase: number): { number }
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

-- Guardrail spans { s0, s1 } along a->b at the right edge (`half` from the
-- centre line), kept clear where ramps diverge or join. Pure.
local function guardrailSpans(a: Vector3, b: Vector3, half: number, cells: { [number]: boolean }): { { number } }
	local spans: { { number } } = {}
	local length = (b - a).Magnitude
	local direction = (b - a) / math.max(length, 1e-6)
	local right = rightOf(a, b)
	local spanStart: number? = nil
	local t = 0
	while true do
		local p = a + direction * t + right * half
		local clear = not rampNear(cells, p, 48)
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
local function turnSide(d0: Vector3, d1: Vector3): number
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

-- 256-stud cells holding a city block (towers, shops, houses, civic halls):
-- Beltway runs next to one get a noise wall behind the guardrail.
local function cityCells(plan: Plan): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for _, block in plan.blocks do
		if block.kind == "Tower" or block.kind == "Commercial" or block.kind == "House" or block.kind == "Civic" then
			result[math.floor(block.center.X / 256) * 100000 + math.floor(block.center.Z / 256)] = true
		end
	end
	return result
end

local function nearCity(city: { [number]: boolean }, p: Vector3): boolean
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

-- A road's straight runs, the distance travelled at the start of each run,
-- and (tunnels) its lamp stations; computed once per road, on first use by
-- one of its build jobs (keeps WorldBuilder.new, i.e. the boot frame, light).
type RoadRuns = { runs: { Run }, starts: { number }, length: number, stations: { Structures.Station } }

local function roadRuns(road: Road, cache: { [Road]: RoadRuns }): RoadRuns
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
	local result: RoadRuns = {
		runs = runs,
		starts = starts,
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
		local extend = half * 0.06 + 1
		tagAll(
			kit:slab(
				"Roads",
				a,
				b,
				width,
				thickness,
				{ color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }
			),
			SURFACE_TAG
		)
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
		local edge = HW.medianHalf + HW.lanes * LANE + 0.6
		line(HW.medianHalf - 0.6, C.Yellow, 0.6)
		line(edge, C.Marking, 0.6)
		for k = 1, lanes - 1 do
			local lateral = HW.medianHalf + k * LANE - half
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
		local extend = if road.oneWay then half * 0.12 + 0.5 else 0
		tagAll(
			kit:slab(
				"Roads",
				a,
				b,
				width,
				thickness,
				{ color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }
			),
			SURFACE_TAG
		)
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

-- Client-side decoration along the Beltway (built near the camera by
-- DecorController, never on the server): cat's eyes in the separator gaps
-- (variant 1 white) and along the median edge line (variant 2 amber), and
-- guardrail posts every Furniture.postSpacing along the server-built rails.
-- `emit(kind, cframe, size, variant)`. Pure; same runs as the builder.
-- The carriageway of a median-separated pair that emits the shared median's
-- glare screens: exactly one of two opposite directions points along this
-- fixed axis (a skewed axis, so no straight of the loop is perpendicular).
local GLARE_AXIS = Vector3.new(1, 0, 0.37).Unit

function Roads.decor(plan: Plan, emit: (string, CFrame, Vector3, number) -> ())
	local rampCells = classCells(plan, "Ramp")
	local city = cityCells(plan)
	local SIDE = WorldConfig.Roadside
	local post = F.postSize
	local size = MARK.catsEyeSize
	local function markers(
		a: Vector3,
		b: Vector3,
		travelled: number,
		lateral: number,
		every: number,
		phase: number,
		variant: number
	)
		local delta = b - a
		local length = delta.Magnitude
		if length < 1e-6 then
			return
		end
		local direction = delta / length
		local shift = rightOf(a, b) * lateral
		for _, s in Roads.markerStations(travelled, length, every, phase) do
			local centre = a + direction * (s - travelled) + shift + Vector3.new(0, size.Y / 2, 0)
			emit("CatsEye", CFrame.lookAt(centre, centre + delta), size, variant)
		end
	end
	local period = MARK.dash + MARK.gap
	for _, road in plan.roads do
		if road.class ~= "Highway" then
			continue
		end
		local half = road.width / 2
		local travelled = 0
		for _, run in Roads.runs(road.points, 0.6) do
			local a, b = run.a, run.b
			for k = 1, road.lanesPerDirection - 1 do
				markers(
					a,
					b,
					travelled,
					HW.medianHalf + k * LANE - half,
					MARK.catsEyeEvery,
					MARK.dash + MARK.gap / 2,
					1
				)
			end
			markers(a, b, travelled, HW.medianHalf - 0.6 - half, MARK.catsEyeMedianEvery, period / 2, 2)
			if not road.tunnel and road.lanesPerDirection == HW.lanes then
				local length = (b - a).Magnitude
				local direction = (b - a) / math.max(length, 1e-6)
				local shift = rightOf(a, b) * (half + 0.1)
				for _, span in guardrailSpans(a, b, half, rampCells) do
					local s = span[1] + 0.5
					while s <= span[2] - 0.5 do
						local centre = a + direction * s + shift + Vector3.new(0, post.Y / 2, 0)
						emit("GuardrailPost", CFrame.lookAt(centre, centre + direction), post, 1)
						s += F.postSpacing
					end
				end
				-- anti-glare panels on the median wall (one carriageway of the pair)
				if direction:Dot(GLARE_AXIS) > 0 then
					local g = SIDE.glareSize
					local centreLine = rightOf(a, b) * -half
					local yaw = CFrame.Angles(0, math.rad(SIDE.glareYaw), 0)
					for _, s in Roads.markerStations(travelled, length, SIDE.glareEvery, SIDE.glareEvery / 2) do
						local at = a
							+ direction * (s - travelled)
							+ centreLine
							+ Vector3.new(0, F.barrierHeight + g.Y / 2, 0)
						emit("GlareScreen", CFrame.lookAt(at, at + direction) * yaw, g, 1)
					end
				end
				-- posts on the road face of urban noise walls (wall at half + 6)
				local urban = nearCity(city, (a + b) / 2 + rightOf(a, b) * (half + 200))
				if urban then
					local wallFace = rightOf(a, b) * (half + 6 - 0.4 - SIDE.noiseWallPostSize.X / 2)
					local postSize =
						Vector3.new(SIDE.noiseWallPostSize.X, VEG.noiseWallHeight + 0.6, SIDE.noiseWallPostSize.Z)
					for _, span in guardrailSpans(a, b, half, rampCells) do
						local s = span[1] + SIDE.noiseWallPostEvery / 2
						while s <= span[2] - 1 do
							local at = a + direction * s + wallFace + Vector3.new(0, postSize.Y / 2, 0)
							emit("NoiseWallPost", CFrame.lookAt(at, at + direction), postSize, 1)
							s += SIDE.noiseWallPostEvery
						end
					end
				end
				-- delineator posts behind the rail, reflector cap above it
				local behind = rightOf(a, b) * (half + 1.2)
				for _, s in Roads.markerStations(travelled, length, VEG.delineatorEvery, VEG.delineatorEvery / 2) do
					local foot = a + direction * (s - travelled) + behind
					local postAt = foot + Vector3.new(0, 1.7, 0)
					emit("Delineator", CFrame.lookAt(postAt, postAt + direction), Vector3.new(0.3, 3.4, 0.3), 1)
					local capAt = foot + Vector3.new(0, 3.1, 0)
					emit("DelineatorCap", CFrame.lookAt(capAt, capAt + direction), Vector3.new(0.34, 0.6, 0.34), 1)
				end
			end
			travelled += (b - a).Magnitude
		end
	end
end

local function polylineLength(points: { Vector3 }): number
	local length = 0
	for index = 2, #points do
		length += (points[index] - points[index - 1]).Magnitude
	end
	return length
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
	local frame = WorldConfig.Build.partsPerStep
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
	local chunk = WorldConfig.BootBudget.roadJobLength
	for _, road in plan.roads do
		local highway = road.class == "Highway"
		-- extra 1-stud margin: rounding never leaves a run outside every chunk
		local pieces = math.max(1, math.ceil((polylineLength(road.points) + 1) / chunk))
		for piece = 0, pieces - 1 do
			local from = if piece == 0 then -math.huge else piece * chunk
			local to = if piece == pieces - 1 then math.huge else (piece + 1) * chunk
			table.insert(jobs, function()
				local data = roadRuns(road, cache)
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
				chevrons(kit, roadRuns(road, cache).runs, road.width / 2, cellsFor().ramp)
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

-- Terrain grass blocks { cframe, size } for the verge band beside every
-- Beltway run (skipping tunnels and the river): 4 studs deep with the
-- surface 0.4 above the ground parts so animated grass shows. Pure.
function Roads.vergeBlocks(plan: Plan): { { cframe: CFrame, size: Vector3 } }
	local blocks: { { cframe: CFrame, size: Vector3 } } = {}
	local width = VEG.vergeWidth
	for _, road in plan.roads do
		if road.class ~= "Highway" or road.tunnel or road.elevated then
			continue
		end
		local half = road.width / 2
		for _, run in Roads.runs(road.points, 0.6) do
			local a, b = run.a, run.b
			local flatA, flatB = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
			local length = (flatB - flatA).Magnitude
			if length < 4 or nearRiver(flatA.X) or nearRiver(flatB.X) then
				continue
			end
			local right = rightOf(a, b)
			local centre = (flatA + flatB) / 2 + right * (half + 2 + width / 2) + Vector3.new(0, 0.4 - 2, 0)
			table.insert(blocks, {
				cframe = CFrame.lookAt(centre, centre + (flatB - flatA)),
				size = Vector3.new(width, 4, length + 4),
			})
		end
	end
	return blocks
end

export type TerrainBlock = { cframe: CFrame, size: Vector3 }

-- Approximate 4-stud voxel count of a box (its volume / 64).
function Roads.voxels(size: Vector3): number
	return size.X * size.Y * size.Z / 64
end

-- Cuts a box along its local Z axis into pieces of at most `maxVoxels`
-- voxels each. Inner cuts overlap by one voxel (4 studs) so no half-filled
-- voxel row is left at a seam (FillBlock overwrites occupancy). Pure.
function Roads.sliceBlock(cframe: CFrame, size: Vector3, maxVoxels: number): { TerrainBlock }
	local overlap = 4
	local perStud = math.max(size.X * size.Y / 64, 1e-6)
	local maxLength = math.max(maxVoxels / perStud - overlap, overlap)
	local count = math.max(1, math.ceil(size.Z / maxLength))
	local piece = size.Z / count
	local result: { TerrainBlock } = {}
	for index = 0, count - 1 do
		local z0 = -size.Z / 2 + piece * index - (if index > 0 then overlap / 2 else 0)
		local z1 = -size.Z / 2 + piece * (index + 1) + (if index < count - 1 then overlap / 2 else 0)
		table.insert(result, {
			cframe = cframe * CFrame.new(0, 0, (z0 + z1) / 2),
			size = Vector3.new(size.X, size.Y, z1 - z0),
		})
	end
	return result
end

-- Groups terrain blocks into lists of at most `maxVoxels` voxels in total
-- (a single larger block must have been sliced first). Pure.
function Roads.batchBlocks(blocks: { TerrainBlock }, maxVoxels: number): { { TerrainBlock } }
	local batches: { { TerrainBlock } } = {}
	local current: { TerrainBlock } = {}
	local used = 0
	for _, block in blocks do
		local cost = Roads.voxels(block.size)
		if #current > 0 and used + cost > maxVoxels then
			table.insert(batches, current)
			current, used = {}, 0
		end
		table.insert(current, block)
		used += cost
	end
	if #current > 0 then
		table.insert(batches, current)
	end
	return batches
end

-- Terrain water blocks of the river, sliced for the boot budget. Pure.
function Roads.riverBlocks(plan: Plan): { TerrainBlock }
	local riverMin, riverMax = RIVER.x - RIVER.halfWidth, RIVER.x + RIVER.halfWidth
	local depth = RIVER.waterY - RIVER_BED_Y
	local length = plan.max.Z - plan.min.Z
	local centre = CFrame.new(RIVER.x, (RIVER_BED_Y + RIVER.waterY) / 2, (plan.min.Z + plan.max.Z) / 2)
	return Roads.sliceBlock(centre, Vector3.new(riverMax - riverMin, depth, length), BOOT.terrainJobVoxels)
end

-- Jobs that fill `blocks` with `material`, at most BootBudget.terrainJobVoxels
-- voxels per job; each returns its cost in build work units so the builder
-- spreads them over frames (B-013).
local function terrainJobs(terrain: Terrain, blocks: { TerrainBlock }, material: Enum.Material): { Job }
	local jobs: { Job } = {}
	local sliced: { TerrainBlock } = {}
	for _, block in blocks do
		for _, piece in Roads.sliceBlock(block.cframe, block.size, BOOT.terrainJobVoxels) do
			table.insert(sliced, piece)
		end
	end
	for _, batch in Roads.batchBlocks(sliced, BOOT.terrainJobVoxels) do
		table.insert(jobs, function(): number
			local voxels = 0
			for _, block in batch do
				terrain:FillBlock(block.cframe, block.size, material)
				voxels += Roads.voxels(block.size)
			end
			return voxels / BOOT.voxelsPerUnit
		end)
	end
	return jobs
end

-- Jobs for ground tiles (top at Y = 0), the river bed and its water, and
-- the Terrain grass verge along the Beltway (terrain in budgeted pieces).
function Roads.groundJobs(kit: Kit, plan: Plan, terrain: Terrain?): { Job }
	local jobs: { Job } = {}
	if terrain then
		local grass = terrain
		table.insert(jobs, function()
			-- Terrain.Decoration and GrassLength need the PluginOrOpenCloud capability: a game
			-- script that writes them throws (found in the engine, 2026-12-22). Both are set in
			-- default.project.json (Workspace > Terrain); WorldConfig.Vegetation.grassLength
			-- documents the value. tools/lint/restricted_writes.py guards against new writes.
			grass:SetMaterialColor(Enum.Material.Grass, VEG.grassColor)
		end)
		for _, job in terrainJobs(grass, Roads.vergeBlocks(plan), Enum.Material.Grass) do
			table.insert(jobs, job)
		end
	end
	local tile = 2000
	local riverMin, riverMax = RIVER.x - RIVER.halfWidth, RIVER.x + RIVER.halfWidth
	local spans = {
		{ plan.min.X, riverMin },
		{ riverMax, plan.max.X },
	}
	for _, span in spans do
		local x = span[1]
		while x < span[2] - 1 do
			local x1 = math.min(x + tile, span[2])
			local z = plan.min.Z
			while z < plan.max.Z - 1 do
				local z1 = math.min(z + tile, plan.max.Z)
				local cx, cz, sx, sz = (x + x1) / 2, (z + z1) / 2, x1 - x, z1 - z
				table.insert(jobs, function()
					kit:part("Ground", {
						size = Vector3.new(sx, 16, sz),
						cframe = CFrame.new(cx, -8, cz),
						color = C.Grass,
						material = Enum.Material.Grass,
						collide = true,
						name = "Ground",
					}):AddTag(WorldConfig.Tags.Ground)
				end)
				z = z1
			end
			x = x1
		end
	end
	table.insert(jobs, function()
		local z = plan.min.Z
		while z < plan.max.Z - 1 do
			local z1 = math.min(z + tile, plan.max.Z)
			kit:part("Ground", {
				size = Vector3.new(riverMax - riverMin, 4, z1 - z),
				cframe = CFrame.new(RIVER.x, RIVER_BED_Y - 2, (z + z1) / 2),
				color = C.Dirt,
				material = Enum.Material.Mud,
				collide = true,
				name = "RiverBed",
			})
			z = z1
		end
	end)
	if terrain then
		for _, job in terrainJobs(terrain, Roads.riverBlocks(plan), Enum.Material.Water) do
			table.insert(jobs, job)
		end
	end
	return jobs
end

return Roads
