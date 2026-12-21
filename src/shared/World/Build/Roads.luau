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
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ()

type Run = { a: Vector3, b: Vector3 }

local C = WorldConfig.Colors
local HW = WorldConfig.Highway
local MARK = WorldConfig.Markings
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
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 16))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					cells[math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)] = true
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
local function dashedLine(kit: Kit, a: Vector3, b: Vector3, travelled: number, lateral: number, color: Color3, lineWidth: number)
	local delta = b - a
	local length = delta.Magnitude
	if length < 1e-6 then
		return
	end
	local direction = delta / length
	for _, piece in Roads.dashIntervals(travelled, length, MARK.dash, MARK.gap) do
		tagAll(
			kit:slab("Markings", a + direction * (piece[1] - travelled), a + direction * (piece[2] - travelled), lineWidth, 0.2, {
				color = color,
				material = Enum.Material.SmoothPlastic,
				lateral = lateral,
				raise = 0.04,
				name = "LaneDash",
			}),
			MARKING_TAG
		)
	end
end

local function highwayRoad(kit: Kit, road: Road, cells: { [number]: boolean })
	local width = road.width
	local half = width / 2
	local tunnel = road.tunnel == true
	local elevated = road.elevated == true
	local thickness = if elevated then DECK_THICKNESS else ROAD_THICKNESS
	local lanes = road.lanesPerDirection
	local travelled = 0
	for _, run in Roads.runs(road.points, 0.6) do
		local a, b = run.a, run.b
		local extend = half * 0.06 + 1
		tagAll(kit:slab("Roads", a, b, width, thickness, { color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }), SURFACE_TAG)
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
		travelled += (b - a).Magnitude
		-- concrete median barrier on the loop centre line (each side builds half)
		kit:slab("Barriers", a, b, 0.9, 4.2, {
			color = C.Concrete,
			material = Enum.Material.Concrete,
			collide = true,
			lateral = -half + 0.45,
			raise = 3.2,
			extend = extend,
		})
		local right = rightOf(a, b)
		if tunnel then
			kit:slab("Tunnels", a, b, 1.5, 24, {
				color = C.Concrete,
				material = Enum.Material.Concrete,
				collide = true,
				lateral = half + 0.75,
				raise = 22,
				extend = extend,
			})
			kit:slab("Tunnels", a, b, width + 3, 1.5, {
				color = C.Concrete,
				material = Enum.Material.Concrete,
				collide = true,
				lateral = 1.5,
				raise = 23.5,
				extend = extend,
			})
			kit:slab("Tunnels", a, b, width + 80, 26, {
				color = C.Rock,
				material = Enum.Material.Rock,
				collide = true,
				lateral = 40,
				raise = 49.5,
				extend = extend,
				shadow = true,
			})
			-- warm lamps every 60 studs, a light every 120
			local length = (b - a).Magnitude
			local direction = (b - a) / math.max(length, 1e-6)
			local t = 30
			local index = 0
			while t < length do
				local p = a + direction * t + right * (HW.medianHalf + 2.5 * LANE - half) + Vector3.new(0, 22.3, 0)
				local lamp = kit:part("TunnelLights", {
					size = Vector3.new(1.4, 0.4, 8),
					cframe = CFrame.lookAt(p, p + direction),
					color = C.TunnelLight,
					material = Enum.Material.Neon,
					name = "TunnelLamp",
				})
				if index % 2 == 0 then
					local light = Instance.new("PointLight")
					light.Range = 42
					light.Brightness = 1.6
					light.Color = C.TunnelLight
					light.Shadows = false
					light.Parent = lamp
				end
				index += 1
				t += 60
			end
		elseif lanes == HW.lanes then
			-- guardrail on the right edge, kept clear where ramps diverge or join
			local length = (b - a).Magnitude
			local direction = (b - a) / math.max(length, 1e-6)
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
						kit:slab("Guardrails", a + direction * s0, a + direction * s1, 0.5, 3.2, {
							color = C.Metal,
							material = Enum.Material.Metal,
							collide = true,
							lateral = half - 0.25,
							raise = 2.6,
						})
					end
					spanStart = nil
				end
				if finished then
					break
				end
				t = math.min(t + 40, length)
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
		end
	end
end

local function piers(kit: Kit, points: { Vector3 }, spacing: number, size: number, name: string, avoid: { [number]: boolean }?)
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
			end
			nextPier += spacing
		end
		travelled += segment
	end
end

local function cityRoad(kit: Kit, road: Road, highwayCells: { [number]: boolean })
	local width = road.width
	local half = width / 2
	local elevated = road.elevated == true
	local thickness = if elevated then DECK_THICKNESS else ROAD_THICKNESS
	local twoWay = not road.oneWay
	for _, run in Roads.runs(road.points, 0.6) do
		local a, b = run.a, run.b
		local extend = if road.oneWay then half * 0.12 + 0.5 else 0
		tagAll(kit:slab("Roads", a, b, width, thickness, { color = C.Asphalt, material = Enum.Material.Asphalt, collide = true, extend = extend }), SURFACE_TAG)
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
	if elevated then
		piers(kit, road.points, WorldConfig.Build.pierSpacing, 5, "Pier", highwayCells)
	end
end

-- Client-side decoration along the Beltway (built near the camera by
-- DecorController, never on the server): cat's eyes in the separator gaps
-- (variant 1 white) and along the median edge line (variant 2 amber).
-- `emit(kind, cframe, size, variant)`. Pure; same runs as the builder.
function Roads.decor(plan: Plan, emit: (string, CFrame, Vector3, number) -> ())
	local size = MARK.catsEyeSize
	local function markers(a: Vector3, b: Vector3, travelled: number, lateral: number, every: number, phase: number, variant: number)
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
				markers(a, b, travelled, HW.medianHalf + k * LANE - half, MARK.catsEyeEvery, MARK.dash + MARK.gap / 2, 1)
			end
			markers(a, b, travelled, HW.medianHalf - 0.6 - half, MARK.catsEyeMedianEvery, period / 2, 2)
			travelled += (b - a).Magnitude
		end
	end
end

-- Jobs that build every road, intersection pad and stop bar.
function Roads.jobs(kit: Kit, plan: Plan): { Job }
	local jobs: { Job } = {}
	local cells = classCells(plan, "Ramp")
	local highwayCells = classCells(plan, "Highway")
	for _, road in plan.roads do
		table.insert(jobs, function()
			if road.class == "Highway" then
				highwayRoad(kit, road, cells)
				if road.elevated then
					piers(kit, road.points, WorldConfig.Build.pierSpacing, 8, "BridgePier")
				end
			else
				cityRoad(kit, road, highwayCells)
			end
		end)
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

-- Jobs for ground tiles (top at Y = 0), the river bed and its water.
function Roads.groundJobs(kit: Kit, plan: Plan, terrain: Terrain?): { Job }
	local jobs: { Job } = {}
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
					})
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
			local water = terrain
			if water then
				water:FillBlock(
					CFrame.new(RIVER.x, (RIVER_BED_Y + RIVER.waterY) / 2, (z + z1) / 2),
					Vector3.new(riverMax - riverMin, RIVER.waterY - RIVER_BED_Y, z1 - z),
					Enum.Material.Water
				)
			end
			z = z1
		end
	end)
	return jobs
end

return Roads
