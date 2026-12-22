--!strict
--[[
	Vegetation — client-side tree clumps along the Meridian Beltway (graphics
	note 15), emitted into World/Build/Decor (never built on the server):

	  * clumps every WorldConfig.Vegetation.clumpSpacing studs on the right
	    (outer) side of each carriageway: mostly dense clumps 30–150 studs
	    beyond the road edge, the rest sparse silhouettes 150–600 out;
	  * broadleaf trees = trunk + 3 canopy balls (+ two-tone lobes near the
	    road), conifers = trunk + 2 (+ a lighter tip near the road);
	  * leaves darker and bluer with distance; canopies near the road cast
	    shadows, far ones do not;
	  * once the tree meshes are built (pack `kit_trees`) the same trees are
	    modelled ones: a crown at every distance plus leaves near the camera,
	    three broadleaf and two conifer shapes, stretched to the tree's height
	    and turned, and a bush beside some trees of the near clumps;
	  * nothing on roads (+ a clear zone), city blocks, the river or tunnel
	    hills; trees keep `minGap` apart, `grove.most` to a square. Deterministic for the plan seed.

		Vegetation.decor(plan, emit)   -- Decor generator
		Vegetation.blocked(plan)       -- the exclusion grid (tests)
]]

local Corridor = require(script.Parent.Corridor)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKit = require(script.Parent.RoadKit)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Emit = (string, CFrame, Vector3, number) -> ()

local V = WorldConfig.Vegetation
local RIVER = WorldConfig.River
local TREES = RoadKitConfig.trees
local CELL = 16

local Vegetation = {}

local function key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

-- 16-stud cells where no tree may stand: every road plus a clear zone
-- (V.clearZone; 90 beyond tunnel roads for the hill), every block plus 6,
-- the river.
function Vegetation.blocked(plan: Plan): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	local function mark(p: Vector3, radius: number)
		for cx = math.floor((p.X - radius) / CELL), math.floor((p.X + radius) / CELL) do
			for cz = math.floor((p.Z - radius) / CELL), math.floor((p.Z + radius) / CELL) do
				cells[key(cx, cz)] = true
			end
		end
	end
	for _, road in plan.roads do
		local radius = road.width / 2 + (if road.tunnel then 90 else V.clearZone)
		for index = 2, #road.points do
			local a, b = road.points[index - 1], road.points[index]
			local steps = math.max(1, math.ceil((b - a).Magnitude / CELL))
			for step = 0, steps do
				mark(a + (b - a) * (step / steps), radius)
			end
		end
	end
	for _, block in plan.blocks do
		local half = block.size / 2 + Vector3.new(6, 0, 6)
		for cx = math.floor((block.center.X - half.X) / CELL), math.floor((block.center.X + half.X) / CELL) do
			for cz = math.floor((block.center.Z - half.Z) / CELL), math.floor((block.center.Z + half.Z) / CELL) do
				cells[key(cx, cz)] = true
			end
		end
	end
	for cx = math.floor((RIVER.x - RIVER.halfWidth - 10) / CELL), math.floor((RIVER.x + RIVER.halfWidth + 10) / CELL) do
		for cz = math.floor(plan.min.Z / CELL), math.floor(plan.max.Z / CELL) do
			cells[key(cx, cz)] = true
		end
	end
	return cells
end

-- One modelled tree of height `h`: the crown, and its leaves near the road.
-- `rng` is the modelled trees' own, so the plain version never shifts.
local function modelled(emit: Emit, rng: Rng.Rng, at: Vector3, far: boolean, names: { string }, h: number)
	local name = names[rng:NextInteger(1, #names)]
	local up = h / TREES.height[name]
	local wide = up * rng:Range(0.9, 1.15)
	local tints = #(RoadKitConfig.looks[name].tints :: { Color3 })
	local tint = if far then rng:NextInteger(TREES.near + 1, tints) else rng:NextInteger(1, TREES.near)
	local frame = CFrame.new(at) * CFrame.Angles(0, rng:Range(0, math.pi * 2), 0)
	local scale = Vector3.new(wide, up, wide)
	emit(RoadKit.kind(name), frame, scale, tint)
	if far then
		return
	end
	emit(RoadKit.kind(name .. "Leaf"), frame, scale, tint)
	if rng:Chance(TREES.bushChance) then
		local angle = rng:Range(0, math.pi * 2)
		local size = rng:Range(0.8, 1.35)
		local beside = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:Range(2.5, 4.5)
		local bush = CFrame.new(beside) * CFrame.Angles(0, angle * 3, 0)
		emit(RoadKit.kind("Bush"), bush, Vector3.one * size, tint)
		emit(RoadKit.kind("BushLeaf"), bush, Vector3.one * size, tint)
	end
end

-- Broadleaf: trunk + 3 canopy balls (far layer); near the road also
-- V.lobes smaller lobes (near layer) around the crown: the upper ones in a
-- lit crown colour, the lower ones in a shaded underside colour, so the
-- silhouette is lumpy and two-toned instead of one hard dark ball.
local function broadleaf(emit: Emit, rng: Rng.Rng, at: Vector3, far: boolean): number
	local h = rng:Range(V.height[1], V.height[2])
	local trunkH = h * 0.35
	emit("TreeTrunk", CFrame.new(at + Vector3.new(0, trunkH / 2, 0)), Vector3.new(1.4, trunkH, 1.4), 1)
	local kind = if far then "CanopyFar" else "Canopy"
	local variant = rng:NextInteger(1, 3)
	local crown = 0
	local widest = 0
	for index = 1, 3 do
		local r = h * rng:Range(0.22, 0.3)
		local offset = Vector3.new(rng:Range(-2.5, 2.5), trunkH + r * (0.55 + 0.3 * index), rng:Range(-2.5, 2.5))
		emit(kind, CFrame.new(at + offset), Vector3.new(r * 2, r * 2, r * 2), variant)
		crown = math.max(crown, offset.Y)
		widest = math.max(widest, r)
	end
	if far then
		return h
	end
	local start = rng:Range(0, math.pi * 2)
	for index = 1, V.lobes do
		local angle = start + (index - 1) * (math.pi * 2 / V.lobes) + rng:Range(-0.4, 0.4)
		local upper = index % 2 == 1
		local r = widest * rng:Range(0.45, 0.62)
		local reach = widest * rng:Range(0.75, 0.95)
		local y = if upper then crown + widest * rng:Range(0.1, 0.35) else crown - widest * rng:Range(0.55, 0.8)
		local offset = Vector3.new(math.cos(angle) * reach, y, math.sin(angle) * reach)
		emit(
			"CanopyLobe",
			CFrame.new(at + offset),
			Vector3.new(r * 2, r * 2, r * 2),
			variant + (if upper then 0 else 3)
		)
	end
	return h
end

local function conifer(emit: Emit, rng: Rng.Rng, at: Vector3, far: boolean): number
	local h = rng:Range(V.height[1], V.height[2]) * 1.1
	local trunkH = h * 0.25
	emit("TreeTrunk", CFrame.new(at + Vector3.new(0, trunkH / 2, 0)), Vector3.new(1.1, trunkH, 1.1), 1)
	local kind = if far then "ConiferFar" else "Conifer"
	local variant = rng:NextInteger(1, 2)
	local lower = h * 0.26
	emit(
		kind,
		CFrame.new(at + Vector3.new(0, trunkH + lower * 0.9, 0)),
		Vector3.new(lower * 2, lower * 2, lower * 2),
		variant
	)
	local upper = lower * 0.62
	emit(
		kind,
		CFrame.new(at + Vector3.new(0, trunkH + lower * 1.7 + upper * 0.6, 0)),
		Vector3.new(upper * 2, upper * 2, upper * 2),
		variant
	)
	if not far then
		-- a lighter tip (near layer): reads as a spire, not two stacked balls
		local tip = upper * 0.55
		emit(
			"ConiferTip",
			CFrame.new(at + Vector3.new(0, trunkH + lower * 1.7 + upper * 1.35 + tip * 0.5, 0)),
			Vector3.new(tip * 2, tip * 2, tip * 2),
			variant
		)
	end
	return h
end

-- Decor generator: emits every tree part of the Beltway's clumps. Pure.
function Vegetation.decor(plan: Plan, emit: Emit)
	local rng = Rng.new(plan.seed * 17 + 4242)
	local shapes = Rng.new(plan.seed * 17 + 4243)
	local blocked = Vegetation.blocked(plan)
	local trees: { [number]: { Vector3 } } = {} -- 16-stud cells -> tree positions (spacing check)
	local groves: { [number]: number } = {} -- V.grove squares -> trees in them
	local function grove(p: Vector3): number
		return key(math.floor(p.X / V.grove.size), math.floor(p.Z / V.grove.size))
	end
	local function free(p: Vector3): boolean
		if p.X < plan.min.X + 20 or p.X > plan.max.X - 20 or p.Z < plan.min.Z + 20 or p.Z > plan.max.Z - 20 then
			return false
		end
		if (groves[grove(p)] or 0) >= V.grove.most then
			return false
		end
		local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
		if blocked[key(cx, cz)] or Corridor.covers(plan, p.X, p.Z, V.corridorGap) then
			return false
		end
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, other in trees[key(cx + dx, cz + dz)] or {} do
					if (other - p).Magnitude < V.minGap then
						return false
					end
				end
			end
		end
		return true
	end
	for _, road in plan.roads do
		if road.class ~= "Highway" or road.tunnel then
			continue
		end
		local half = road.width / 2
		local travelled, nextAt = 0, rng:Range(V.clumpSpacing[1], V.clumpSpacing[2]) / 2
		for index = 2, #road.points do
			local a, b = road.points[index - 1], road.points[index]
			local segment = (b - a).Magnitude
			if segment < 1e-6 then
				continue
			end
			local direction = (b - a) / segment
			local right = Vector3.new(-direction.Z, 0, direction.X).Unit
			while nextAt <= travelled + segment do
				local base = a + direction * (nextAt - travelled)
				local dense = rng:Chance(V.denseChance)
				local band = if dense then V.denseBand else V.sparseBand
				local count = if dense
					then rng:NextInteger(V.dense[1], V.dense[2])
					else rng:NextInteger(V.sparse[1], V.sparse[2])
				local offset = rng:Range(band[1], band[2])
				local centre = Vector3.new(base.X, 0, base.Z) + right * (half + offset)
				local far = offset > V.denseBand[2]
				for _ = 1, count do
					local angle = rng:Range(0, math.pi * 2)
					local radius = V.clumpRadius * math.sqrt(rng:NextNumber())
					local at = centre + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
					if free(at) then
						local cell = key(math.floor(at.X / CELL), math.floor(at.Z / CELL))
						trees[cell] = trees[cell] or {}
						table.insert(trees[cell], at)
						groves[grove(at)] = (groves[grove(at)] or 0) + 1
						if rng:Chance(V.coniferChance) then
							local h = conifer(emit, rng, at, far)
							modelled(emit, shapes, at, far, TREES.conifer, h)
						else
							local h = broadleaf(emit, rng, at, far)
							modelled(emit, shapes, at, far, TREES.broadleaf, h)
						end
					end
				end
				nextAt += rng:Range(V.clumpSpacing[1], V.clumpSpacing[2])
			end
			travelled += segment
		end
	end
end

return Vegetation
