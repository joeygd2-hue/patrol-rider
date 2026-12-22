--!strict
--[[
	Clearance — where dressing may stand. A coarse exclusion grid
	(DressingConfig.clearance.cell studs) with one bit per reason, built from
	the plan only (pure, deterministic), plus an exact block lookup.

		local c = Clearance.new(plan)
		c:free(x, z, radius, Clearance.LAND)       -- nothing in mask within radius
		c:blockAt(x, z, pad)                       -- a block rect contains the point
		Clearance.stations(points, spacing, phase) -- positions along a polyline

	Bits: HIGHWAY (Beltway carriageways + pad), CITY (every other road + pad,
	sidewalks included), BLOCK, RIVER, TUNNEL (hill zones), ELEVATED (piers),
	HQ (S's headquarters hub + margin), EDGE (outside the plan bounds - pad),
	PROVING (the reserved Proving Grounds rect).
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Block = PlanTypes.Block

export type Station = { position: Vector3, direction: Vector3, right: Vector3, s: number }

export type Clearance = {
	plan: Plan,
	cell: number,
	bits: { [number]: number },
	hqRect: { minX: number, maxX: number, minZ: number, maxZ: number },
	free: (self: Clearance, x: number, z: number, radius: number, mask: number) -> boolean,
	maskAt: (self: Clearance, x: number, z: number) -> number,
	blockAt: (self: Clearance, x: number, z: number, pad: number) -> Block?,
	blocksNear: (self: Clearance, x: number, z: number, radius: number) -> { Block },
	rectFree: (self: Clearance, cframe: CFrame, halfX: number, halfZ: number, mask: number) -> boolean,
	claim: (self: Clearance, x: number, z: number, radius: number) -> (),
	claimRect: (self: Clearance, cframe: CFrame, halfX: number, halfZ: number) -> (),
	_blockBuckets: { [number]: { Block } },
}

local Clearance = {}
Clearance.__index = Clearance

Clearance.HIGHWAY = 1
Clearance.CITY = 2
Clearance.BLOCK = 4
Clearance.RIVER = 8
Clearance.TUNNEL = 16
Clearance.ELEVATED = 32
Clearance.HQ = 64
Clearance.EDGE = 128
Clearance.PROVING = 256
Clearance.DRESSING = 512 -- claimed by an earlier dressing generator
Clearance.POI = 1024 -- around plan landmarks and speed traps (other streams build there)
Clearance.TREE = 2048 -- client decor trees (DecorController's set), when given
-- Everything a land item must avoid.
Clearance.LAND = 1 + 2 + 4 + 8 + 16 + 32 + 64 + 128 + 256 + 512 + 1024 + 2048
-- A landmark in the river avoids everything but the river.
Clearance.WATER = Clearance.LAND - Clearance.RIVER

local CFG = DressingConfig.clearance
local RIVER = WorldConfig.River
local BUCKET = 256
local PROVING_RECT = { minX = 3300, maxX = 5600, minZ = -3560, maxZ = -2640 } -- CityPlan reserved rect

local function key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

local function bucketKey(bx: number, bz: number): number
	return (bx + 1000) * 4000 + (bz + 1000)
end

-- Builds the grid for `plan`. Pure; does not yield (~1 M table writes).
function Clearance.new(plan: Plan, trees: { Vector3 }?): Clearance
	local cell = CFG.cell
	local bits: { [number]: number } = {}
	local function markBox(minX: number, maxX: number, minZ: number, maxZ: number, bit: number)
		for cx = math.floor(minX / cell), math.floor(maxX / cell) do
			for cz = math.floor(minZ / cell), math.floor(maxZ / cell) do
				local k = key(cx, cz)
				bits[k] = bit32.bor(bits[k] or 0, bit)
			end
		end
	end
	-- Every cell whose centre lies within radius + half a cell diagonal of a
	-- segment (conservative: a cell touched by the band is always marked).
	local slack = cell * 0.7072
	local function markLine(points: { Vector3 }, radius: number, bit: number)
		local reach = radius + slack
		for index = 2, #points do
			local a, b = points[index - 1], points[index]
			local ax, az, dx, dz = a.X, a.Z, b.X - a.X, b.Z - a.Z
			local lengthSq = dx * dx + dz * dz
			for cx = math.floor((math.min(a.X, b.X) - radius) / cell), math.floor((math.max(a.X, b.X) + radius) / cell) do
				local px = (cx + 0.5) * cell
				for cz = math.floor((math.min(a.Z, b.Z) - radius) / cell), math.floor((math.max(a.Z, b.Z) + radius) / cell) do
					local pz = (cz + 0.5) * cell
					local u = if lengthSq > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / lengthSq, 0, 1) else 0
					local ex, ez = px - (ax + dx * u), pz - (az + dz * u)
					if ex * ex + ez * ez <= reach * reach then
						local k = key(cx, cz)
						bits[k] = bit32.bor(bits[k] or 0, bit)
					end
				end
			end
		end
	end

	for _, road in plan.roads do
		local half = road.width / 2
		if road.class == "Highway" then
			markLine(road.points, half + CFG.highwayPad, Clearance.HIGHWAY)
		else
			markLine(road.points, half + CFG.cityPad, Clearance.CITY)
		end
		if road.tunnel then
			markLine(road.points, half + CFG.tunnelPad, Clearance.TUNNEL)
		end
		if road.elevated then
			markLine(road.points, half + CFG.elevatedPad, Clearance.ELEVATED)
		end
	end
	for _, intersection in plan.intersections do
		local p, r = intersection.position, intersection.radius + CFG.cityPad
		markBox(p.X - r, p.X + r, p.Z - r, p.Z + r, Clearance.CITY)
	end

	local buckets: { [number]: { Block } } = {}
	local hqRect = { minX = 0, maxX = 0, minZ = 0, maxZ = 0 }
	for _, block in plan.blocks do
		local radius = math.max(block.size.X, block.size.Z) / 2
		local hx = if block.rotation == 0 then block.size.X / 2 else radius
		local hz = if block.rotation == 0 then block.size.Z / 2 else radius
		local c = block.center
		if block.rotation == 0 then
			markBox(
				c.X - hx - CFG.blockPad,
				c.X + hx + CFG.blockPad,
				c.Z - hz - CFG.blockPad,
				c.Z + hz + CFG.blockPad,
				Clearance.BLOCK
			)
		else
			-- every cell whose centre is within the rotated rect grown by pad + half a cell diagonal
			local toLocal = CFrame.Angles(0, block.rotation, 0)
			local gx = block.size.X / 2 + CFG.blockPad + slack
			local gz = block.size.Z / 2 + CFG.blockPad + slack
			for cx = math.floor((c.X - hx - CFG.blockPad) / cell), math.floor((c.X + hx + CFG.blockPad) / cell) do
				for cz = math.floor((c.Z - hz - CFG.blockPad) / cell), math.floor((c.Z + hz + CFG.blockPad) / cell) do
					local p =
						toLocal:PointToObjectSpace(Vector3.new((cx + 0.5) * cell - c.X, 0, (cz + 0.5) * cell - c.Z))
					if math.abs(p.X) <= gx and math.abs(p.Z) <= gz then
						local k = key(cx, cz)
						bits[k] = bit32.bor(bits[k] or 0, Clearance.BLOCK)
					end
				end
			end
		end
		for bx = math.floor((c.X - hx) / BUCKET), math.floor((c.X + hx) / BUCKET) do
			for bz = math.floor((c.Z - hz) / BUCKET), math.floor((c.Z + hz) / BUCKET) do
				local k = bucketKey(bx, bz)
				local list = buckets[k]
				if not list then
					list = {}
					buckets[k] = list
				end
				table.insert(list, block)
			end
		end
		if block.kind == "HQ" then
			local m = CFG.hqMargin
			hqRect = { minX = c.X - hx - m, maxX = c.X + hx + m, minZ = c.Z - hz - m, maxZ = c.Z + hz + m }
			markBox(hqRect.minX, hqRect.maxX, hqRect.minZ, hqRect.maxZ, Clearance.HQ)
		end
	end

	for _, p in trees or {} do
		markBox(p.X - CFG.treePad, p.X + CFG.treePad, p.Z - CFG.treePad, p.Z + CFG.treePad, Clearance.TREE)
	end

	for _, poi in plan.pois do
		local r = (CFG.poiPad :: any)[poi.kind]
		if r then
			local p = poi.cframe.Position
			markBox(p.X - r, p.X + r, p.Z - r, p.Z + r, Clearance.POI)
		end
	end

	local rx0, rx1 = RIVER.x - RIVER.halfWidth - CFG.riverPad, RIVER.x + RIVER.halfWidth + CFG.riverPad
	markBox(rx0, rx1, plan.min.Z, plan.max.Z, Clearance.RIVER)
	markBox(PROVING_RECT.minX, PROVING_RECT.maxX, PROVING_RECT.minZ, PROVING_RECT.maxZ, Clearance.PROVING)

	local self = setmetatable({
		plan = plan,
		cell = cell,
		bits = bits,
		hqRect = hqRect,
		_blockBuckets = buckets,
	}, Clearance)
	return (self :: any) :: Clearance
end

local EDGE_PAD = CFG.edgePad

-- The OR of every reason bit in the grid cell containing (x, z) (plus EDGE).
function Clearance.maskAt(self: any, x: number, z: number): number
	local plan = self.plan
	local mask = self.bits[key(math.floor(x / self.cell), math.floor(z / self.cell))] or 0
	if
		x < plan.min.X + EDGE_PAD
		or x > plan.max.X - EDGE_PAD
		or z < plan.min.Z + EDGE_PAD
		or z > plan.max.Z - EDGE_PAD
	then
		mask = bit32.bor(mask, Clearance.EDGE)
	end
	return mask
end

-- True when no cell overlapping the square of half-size `radius` around
-- (x, z) carries a bit of `mask`. Conservative (whole cells).
function Clearance.free(self: any, x: number, z: number, radius: number, mask: number): boolean
	local plan = self.plan
	if bit32.band(mask, Clearance.EDGE) ~= 0 then
		if
			x - radius < plan.min.X + EDGE_PAD
			or x + radius > plan.max.X - EDGE_PAD
			or z - radius < plan.min.Z + EDGE_PAD
			or z + radius > plan.max.Z - EDGE_PAD
		then
			return false
		end
	end
	local cell, bits = self.cell, self.bits
	for cx = math.floor((x - radius) / cell), math.floor((x + radius) / cell) do
		for cz = math.floor((z - radius) / cell), math.floor((z + radius) / cell) do
			local b = bits[key(cx, cz)]
			if b and bit32.band(b, mask) ~= 0 then
				return false
			end
		end
	end
	return true
end

-- Marks the square around (x, z) as taken by dressing (bit DRESSING).
function Clearance.claim(self: any, x: number, z: number, radius: number)
	local cell, bits = self.cell, self.bits
	for cx = math.floor((x - radius) / cell), math.floor((x + radius) / cell) do
		for cz = math.floor((z - radius) / cell), math.floor((z + radius) / cell) do
			local k = key(cx, cz)
			bits[k] = bit32.bor(bits[k] or 0, Clearance.DRESSING)
		end
	end
end

-- Claims the rectangle (half sizes in the frame's X/Z) for dressing.
function Clearance.claimRect(self: any, cframe: CFrame, halfX: number, halfZ: number)
	local step = self.cell * 0.5
	local nx, nz = math.max(1, math.ceil(halfX * 2 / step)), math.max(1, math.ceil(halfZ * 2 / step))
	for ix = 0, nx do
		for iz = 0, nz do
			local p =
				cframe:PointToWorldSpace(Vector3.new(-halfX + 2 * halfX * ix / nx, 0, -halfZ + 2 * halfZ * iz / nz))
			self:claim(p.X, p.Z, step)
		end
	end
end

-- True when the rectangle (half sizes in the frame's X/Z) is free: samples
-- its area on a grid of half-cell spacing.
function Clearance.rectFree(self: any, cframe: CFrame, halfX: number, halfZ: number, mask: number): boolean
	local step = self.cell * 0.5
	local nx, nz = math.max(1, math.ceil(halfX * 2 / step)), math.max(1, math.ceil(halfZ * 2 / step))
	for ix = 0, nx do
		for iz = 0, nz do
			local p =
				cframe:PointToWorldSpace(Vector3.new(-halfX + 2 * halfX * ix / nx, 0, -halfZ + 2 * halfZ * iz / nz))
			if bit32.band(self:maskAt(p.X, p.Z), mask) ~= 0 then
				return false
			end
		end
	end
	return true
end

-- Blocks whose bucket overlaps the square around (x, z).
function Clearance.blocksNear(self: any, x: number, z: number, radius: number): { Block }
	local out: { Block } = {}
	local seen: { [number]: boolean } = {}
	for bx = math.floor((x - radius) / BUCKET), math.floor((x + radius) / BUCKET) do
		for bz = math.floor((z - radius) / BUCKET), math.floor((z + radius) / BUCKET) do
			for _, block in self._blockBuckets[bucketKey(bx, bz)] or {} do
				if not seen[block.id] then
					seen[block.id] = true
					table.insert(out, block)
				end
			end
		end
	end
	return out
end

-- The block whose rectangle grown by `pad` contains (x, z), if any (exact;
-- rotated blocks use the frame Sites builds them in: Angles(0, rotation, 0)).
function Clearance.blockAt(self: any, x: number, z: number, pad: number): Block?
	for _, block in self:blocksNear(x, z, pad) do
		local c = block.center
		local dx, dz = x - c.X, z - c.Z
		if block.rotation ~= 0 then
			local local_ = (CFrame.Angles(0, block.rotation, 0)):PointToObjectSpace(Vector3.new(dx, 0, dz))
			dx, dz = local_.X, local_.Z
		end
		if math.abs(dx) <= block.size.X / 2 + pad and math.abs(dz) <= block.size.Z / 2 + pad then
			return block
		end
	end
	return nil
end

-- Stations every `spacing` studs along a polyline (first at `phase`), with
-- the flat travel direction and right vector. Pure.
function Clearance.stations(points: { Vector3 }, spacing: number, phase: number): { Station }
	local out: { Station } = {}
	local travelled, nextAt = 0, phase
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local segment = (b - a).Magnitude
		if segment > 1e-6 then
			local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local direction = if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(0, 0, -1)
			local right = Vector3.new(-direction.Z, 0, direction.X)
			while nextAt <= travelled + segment do
				local position = a + (b - a) * ((nextAt - travelled) / segment)
				table.insert(out, { position = position, direction = direction, right = right, s = nextAt })
				nextAt += spacing
			end
			travelled += segment
		end
	end
	return out
end

-- Length of a polyline.
function Clearance.length(points: { Vector3 }): number
	local total = 0
	for index = 2, #points do
		total += (points[index] - points[index - 1]).Magnitude
	end
	return total
end

-- Closest point on a polyline to (x, z): position, flat direction, right, distance.
function Clearance.project(points: { Vector3 }, x: number, z: number): (Vector3, Vector3, Vector3, number)
	local best, bestPoint, bestDir = math.huge, points[1], Vector3.new(0, 0, -1)
	local p = Vector3.new(x, 0, z)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
		local ab = fb - fa
		local lengthSq = ab:Dot(ab)
		if lengthSq > 1e-9 then
			local t = math.clamp((p - fa):Dot(ab) / lengthSq, 0, 1)
			local q = fa + ab * t
			local d = (p - q).Magnitude
			if d < best then
				best = d
				bestPoint = a + (b - a) * t
				bestDir = ab.Unit
			end
		end
	end
	return bestPoint, bestDir, Vector3.new(-bestDir.Z, 0, bestDir.X), best
end

return Clearance
