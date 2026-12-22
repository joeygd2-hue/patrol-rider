--!strict
--[[
	Corridor — where the buildings and raised roads along the Beltway stand
	(CorridorConfig). Pure data, computed once per plan; CorridorKit turns it
	into dressing pieces and Vegetation keeps trees out of it.

		local layout = Corridor.layout(plan)
		layout.lots                          -- { kind, frame, width, depth, floors, seed, row }
		layout.decks                         -- { name, stations, bents }
		layout.ends                          -- { frame, half }: T junctions closed by a block
		Corridor.covers(plan, x, z, pad)     -- inside a lot grown by `pad`?

	A lot's frame stands on the ground at the footprint centre, LookVector
	toward the road. Lots keep clear of every road, block, tunnel hill, the
	river, the headquarters and each other, and of the raised roads' decks.
]]

local CorridorConfig = require(script.Parent.Parent.Parent.Config.CorridorConfig)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local Geometry = require(script.Parent.Parent.Plan.Geometry)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan

export type Lot = {
	kind: string,
	frame: CFrame,
	width: number,
	depth: number,
	floors: number,
	seed: number,
	row: number, -- 1 = beside the road, 2 = behind
}
export type Station = { position: Vector3, s: number, o: number } -- deck top centre
export type Bent = {
	position: Vector3,
	direction: Vector3,
	columns: { Vector3 }, -- ground positions
	median: boolean, -- the last column stands on the median barrier
}
export type Deck = { name: string, stations: { Station }, bents: { Bent } }
-- The far side of a junction where an exit road ends: ground point on the
-- edge of the asphalt, LookVector back toward the road.
export type RoadEnd = { frame: CFrame, half: number }
export type Layout = { lots: { Lot }, decks: { Deck }, ends: { RoadEnd } }

local CFG = CorridorConfig
local PAD = DressingConfig.clearance
local HW = WorldConfig.Highway
local RIVER = WorldConfig.River
local BUCKET = 256

local Corridor = {}

type Box = { cframe: CFrame, hx: number, hz: number, x0: number, x1: number, z0: number, z1: number }

local function boxOf(cframe: CFrame, hx: number, hz: number): Box
	local r, l = cframe.RightVector, cframe.LookVector
	local ex = math.abs(r.X) * hx + math.abs(l.X) * hz
	local ez = math.abs(r.Z) * hx + math.abs(l.Z) * hz
	local p = cframe.Position
	return { cframe = cframe, hx = hx, hz = hz, x0 = p.X - ex, x1 = p.X + ex, z0 = p.Z - ez, z1 = p.Z + ez }
end

-- Separating-axis test of two upright boxes seen from above.
local function boxesTouch(a: Box, b: Box): boolean
	if a.x1 < b.x0 or b.x1 < a.x0 or a.z1 < b.z0 or b.z1 < a.z0 then
		return false
	end
	local d = b.cframe.Position - a.cframe.Position
	for _, axis in { a.cframe.RightVector, a.cframe.LookVector, b.cframe.RightVector, b.cframe.LookVector } do
		local ra = math.abs(axis:Dot(a.cframe.RightVector)) * a.hx + math.abs(axis:Dot(a.cframe.LookVector)) * a.hz
		local rb = math.abs(axis:Dot(b.cframe.RightVector)) * b.hx + math.abs(axis:Dot(b.cframe.LookVector)) * b.hz
		if math.abs(axis:Dot(d)) > ra + rb then
			return false
		end
	end
	return true
end

-- A bucketed set of boxes.
local function newSet(): { add: (Box) -> (), touches: (Box) -> boolean }
	local buckets: { [number]: { Box } } = {}
	local function each(box: Box, visit: (number) -> boolean): boolean
		for bx = math.floor(box.x0 / BUCKET), math.floor(box.x1 / BUCKET) do
			for bz = math.floor(box.z0 / BUCKET), math.floor(box.z1 / BUCKET) do
				if visit((bx + 1000) * 4000 + bz + 1000) then
					return true
				end
			end
		end
		return false
	end
	return {
		add = function(box: Box)
			each(box, function(key: number): boolean
				local list = buckets[key]
				if not list then
					list = {}
					buckets[key] = list
				end
				table.insert(list, box)
				return false
			end)
		end,
		touches = function(box: Box): boolean
			return each(box, function(key: number): boolean
				for _, other in buckets[key] or {} do
					if boxesTouch(box, other) then
						return true
					end
				end
				return false
			end)
		end,
	}
end

local function segmentBox(a: Vector3, b: Vector3, half: number, extra: number): Box
	local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	return boxOf(CFrame.lookAt((fa + fb) / 2, fb), half, (fb - fa).Magnitude / 2 + extra)
end

-- Everything the plan already uses.
local function occupied(plan: Plan): { add: (Box) -> (), touches: (Box) -> boolean }
	local set = newSet()
	for _, road in plan.roads do
		local pad = if road.tunnel
			then PAD.tunnelPad
			elseif road.elevated then PAD.elevatedPad
			elseif road.class == "Highway" then PAD.highwayPad
			else PAD.cityPad
		for index = 2, #road.points do
			local a, b = road.points[index - 1], road.points[index]
			if (Vector3.new(b.X - a.X, 0, b.Z - a.Z)).Magnitude > 0.1 then
				set.add(segmentBox(a, b, road.width / 2 + pad, if road.tunnel then PAD.tunnelPad else 4))
			end
		end
	end
	for _, crossing in plan.intersections do
		local p, r = crossing.position, crossing.radius + PAD.cityPad
		set.add(boxOf(CFrame.new(p.X, 0, p.Z), r, r))
	end
	for _, block in plan.blocks do
		local pad = if block.kind == "HQ" then PAD.hqMargin else PAD.blockPad
		local base = CFrame.new(block.center.X, 0, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
		set.add(boxOf(base, block.size.X / 2 + pad, block.size.Z / 2 + pad))
	end
	set.add(boxOf(CFrame.new(RIVER.x, 0, 0), RIVER.halfWidth + PAD.riverPad + 14, 20000))
	return set
end

local function smooth(points: { CorridorConfig.DeckPoint }, s: number): (number, number)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		if s <= b.s then
			local t = Geometry.smoothstep(math.clamp((s - a.s) / (b.s - a.s), 0, 1))
			return a.o + (b.o - a.o) * t, a.h + (b.h - a.h) * t
		end
	end
	local last = points[#points]
	return last.o, last.h
end

local function build(plan: Plan): Layout
	local path = Geometry.roundedRectangle(HW.halfX, HW.halfZ, HW.cornerRadius)
	local taken = occupied(plan)
	-- point at (s, o) on the ground; o > 0 = toward the city (right of clockwise travel)
	local function at(s: number, o: number): (Vector3, Vector3)
		local x, z, tx, tz = Geometry.pathAt(path, s)
		return Vector3.new(x - tz * o, 0, z + tx * o), Vector3.new(tx, 0, tz)
	end
	local D = CFG.Deck
	local decks: { Deck } = {}
	for _, def in CFG.decks do
		local points = def.points
		local first, last = points[1].s, points[#points].s
		local function top(s: number): Vector3
			local o, h = smooth(points, s)
			return at(s, o) + Vector3.new(0, h, 0)
		end
		local stations: { Station } = {}
		local s = first
		while true do
			table.insert(stations, { position = top(s), s = s, o = (smooth(points, s)) })
			if s >= last then
				break
			end
			-- short pieces wherever the deck bends sideways or climbs
			local o0 = smooth(points, s)
			local o1 = smooth(points, math.min(s + D.segment, last))
			s = math.min(s + (if math.abs(o1 - o0) > 0.5 then D.bendSegment else D.segment), last)
		end
		local bents: { Bent } = {}
		s = first + D.bentEvery / 2
		while s < last do
			local o = (smooth(points, s))
			local ahead = top(math.min(s + 5, last)) - top(math.max(s - 5, first))
			local direction = Vector3.new(ahead.X, 0, ahead.Z).Unit
			-- one column under the deck, or a crossbeam between two when the deck is over the road
			local wanted: { number } = {}
			local side = if o >= 0 then 1 else -1
			if math.abs(o) >= D.columnAt - D.reach then
				table.insert(wanted, if math.abs(o) < D.columnAt then side * D.columnAt else o)
			else
				table.insert(wanted, side * D.columnAt)
				table.insert(wanted, if math.abs(o) < D.width / 2 + 12 then -side * D.columnAt else 0)
			end
			local columns: { Vector3 } = {}
			local free = true
			for _, offset in wanted do
				local p, tangent = at(s, offset)
				local box = boxOf(CFrame.lookAt(p, p + tangent), D.column.X / 2, D.column.Z / 2)
				if offset ~= 0 and taken.touches(box) then
					free = false
				end
				table.insert(columns, p)
			end
			if free then
				table.insert(bents, {
					position = top(s),
					direction = direction,
					columns = columns,
					median = wanted[#wanted] == 0,
				})
			end
			s += D.bentEvery
		end
		table.insert(decks, { name = def.name, stations = stations, bents = bents })
	end
	for _, deck in decks do
		for index = 2, #deck.stations do
			taken.add(segmentBox(deck.stations[index - 1].position, deck.stations[index].position, D.width / 2 + 6, 2))
		end
	end

	local lots: { Lot } = {}
	local rng = Rng.new(plan.seed * 13 + 771)
	local bounds = PAD.edgePad
	local function choose(weights: { [string]: number }): string
		local names: { string } = {}
		for name in weights do
			table.insert(names, name)
		end
		table.sort(names)
		local list: { number } = {}
		for _, name in names do
			table.insert(list, weights[name])
		end
		return rng:PickWeighted(names, list)
	end
	-- A lot of `name` unless something stands there or the map ends.
	local function tryLot(
		name: string,
		frame: CFrame,
		size: Vector3,
		floors: number,
		seed: number,
		index: number
	): boolean
		local box = boxOf(frame, size.X / 2 + 5, size.Z / 2 + 5)
		if
			box.x0 <= plan.min.X + bounds
			or box.x1 >= plan.max.X - bounds
			or box.z0 <= plan.min.Z + bounds
			or box.z1 >= plan.max.Z - bounds
			or taken.touches(box)
		then
			return false
		end
		taken.add(box)
		table.insert(lots, {
			kind = name,
			frame = frame,
			width = size.X,
			depth = size.Z,
			floors = floors,
			seed = seed,
			row = index,
		})
		return true
	end

	-- The six exit roads end at a T junction outside the loop. Without this the
	-- avenue stopped at an open field (Studio, 2026-12-22): a street of
	-- buildings now closes the view.
	local ends: { RoadEnd } = {}
	local E = CFG.RoadEnds
	local segmentOf = { north = 1, east = 3, south = 5, west = 7 }
	for _, def in HW.interchanges do
		local segment = path.segments[segmentOf[def.side]]
		local tangent = Vector3.new(segment.dx, 0, segment.dz)
		local outward = Vector3.new(tangent.Z, 0, -tangent.X)
		local along = if def.side == "north" or def.side == "south"
			then (def.at - segment.ax) / segment.dx
			else (def.at - segment.az) / segment.dz
		local centre = Vector3.new(segment.ax, 0, segment.az) + tangent * along + outward * HW.terminalOffset
		local radius = 40
		for _, crossing in plan.intersections do
			local p = crossing.position
			if (Vector3.new(p.X, 0, p.Z) - centre).Magnitude < 20 then
				radius = crossing.radius
			end
		end
		local edge = centre + outward * radius
		table.insert(ends, { frame = CFrame.lookAt(edge, edge - outward), half = radius })
		for index, name in E.kinds do
			local kind = CFG.kinds[name]
			local width = math.floor((kind.width[1] + kind.width[2]) / 2)
			local depth = math.floor((kind.depth[1] + kind.depth[2]) / 2)
			local lateral = (index - (#E.kinds + 1) / 2) * E.spacing
			local p = edge + outward * (E.setback + depth / 2) + tangent * lateral
			tryLot(
				name,
				CFrame.lookAt(p, p - outward),
				Vector3.new(width, 0, depth),
				rng:NextInteger(kind.floors[1], kind.floors[2]),
				rng:NextInteger(1, 2 ^ 30),
				1
			)
		end
	end

	local function row(zone: CorridorConfig.Zone, side: number, index: number)
		local weights = if index == 1 then zone.front else zone.back
		local s = zone.from + rng:Range(0, 60)
		while s < zone.to do
			local name = choose(weights)
			local kind = CFG.kinds[if name == "none" then "flats" else name]
			local width = math.floor(rng:Range(kind.width[1], kind.width[2]))
			local depth = math.floor(rng:Range(kind.depth[1], kind.depth[2]))
			local floors = rng:NextInteger(kind.floors[1], kind.floors[2])
			local seed = rng:NextInteger(1, 2 ^ 30)
			local start = if index == 1 then CFG.edge + rng:Range(CFG.setback[1], CFG.setback[2]) else CFG.backDepthFrom
			local gap = if index == 1
				then rng:Range(CFG.gap[1], CFG.gap[2])
				else rng:Range(CFG.backSpacing[1], CFG.backSpacing[2])
			if s + width > zone.to then
				break
			end
			-- raised road or ramp in the way: try further back before giving the lot up
			local placed = false
			if name ~= "none" then
				for _, extra in { 0, 26, 56, 96 } do
					local p, tangent = at(s + width / 2, side * (start + extra + depth / 2))
					local toRoad = Vector3.new(tangent.Z, 0, -tangent.X) * side
					local frame = CFrame.lookAt(p, p + toRoad)
					if tryLot(name, frame, Vector3.new(width, 0, depth), floors, seed, index) then
						placed = true
						break
					end
				end
			end
			s += if placed or name == "none" then width + gap else 40
		end
	end
	-- buildings of their own round the motor pool yard
	for _, block in plan.blocks do
		if block.kind ~= "Staging" then
			continue
		end
		local own = Rng.new(plan.seed * 17 + 5) -- the rest of the corridor stays as it is
		local base = CFrame.new(block.center.X, 0, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
		for _, entry in YardConfig.backdrop do
			local name, along, deep = entry[1] :: string, entry[2] :: number, entry[3] :: number
			local kind = CFG.kinds[name]
			local width = math.floor((kind.width[1] + kind.width[2]) / 2)
			local depth = math.floor((kind.depth[1] + kind.depth[2]) / 2)
			tryLot(
				name,
				base * CFrame.new(along, 0, deep - block.size.Z / 2 + depth / 2),
				Vector3.new(math.min(width, 84), 0, depth),
				own:NextInteger(kind.floors[1], kind.floors[2]),
				own:NextInteger(1, 2 ^ 30),
				1
			)
		end
	end
	for index = 1, 2 do
		for _, zone in CFG.zones do
			for _, side in { 1, -1 } do
				row(zone, side, index)
			end
		end
	end
	return { lots = lots, decks = decks, ends = ends }
end

local cache: { [Plan]: Layout } = setmetatable({}, { __mode = "k" }) :: any
local grids: { [Plan]: (number, number, number) -> boolean } = setmetatable({}, { __mode = "k" }) :: any

-- The corridor of `plan` (cached per plan). Pure; does not yield.
function Corridor.layout(plan: Plan): Layout
	local layout = cache[plan]
	if not layout then
		layout = build(plan)
		cache[plan] = layout
	end
	return layout
end

-- True when (x, z) lies inside a lot grown by `pad`, or under a raised road.
function Corridor.covers(plan: Plan, x: number, z: number, pad: number): boolean
	local test = grids[plan]
	if not test then
		local layout = Corridor.layout(plan)
		local set = newSet()
		for _, lot in layout.lots do
			set.add(boxOf(lot.frame, lot.width / 2, lot.depth / 2))
		end
		for _, deck in layout.decks do
			for index = 2, #deck.stations do
				local a, b = deck.stations[index - 1].position, deck.stations[index].position
				set.add(segmentBox(a, b, CFG.Deck.width / 2, 2))
			end
		end
		test = function(px: number, pz: number, r: number): boolean
			return set.touches(boxOf(CFrame.new(px, 0, pz), r, r))
		end
		grids[plan] = test
	end
	return test(x, z, pad)
end

return Corridor
