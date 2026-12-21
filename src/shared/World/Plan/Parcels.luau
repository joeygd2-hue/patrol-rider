--!strict
--[[
	Parcels — fills the land along surface streets with building blocks whose
	kind follows the district (towers downtown, boxes on the commercial strip,
	houses in residential streets, warehouses and port lots in Harborside,
	civic buildings in the Civic Center). Blocks never overlap roads, the
	river, reserved sites or each other. Deterministic for a given Rng.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan

export type Rect = { minX: number, maxX: number, minZ: number, maxZ: number }

type Style = {
	length: { number },
	depth: { number },
	height: { number },
	gap: { number },
	setback: number,
}

local STYLES: { [string]: Style } = {
	Tower = { length = { 120, 190 }, depth = { 110, 170 }, height = { 140, 380 }, gap = { 18, 34 }, setback = 14 },
	Commercial = { length = { 100, 180 }, depth = { 80, 130 }, height = { 18, 42 }, gap = { 20, 50 }, setback = 30 },
	House = { length = { 54, 70 }, depth = { 50, 66 }, height = { 14, 20 }, gap = { 24, 44 }, setback = 22 },
	Warehouse = { length = { 160, 260 }, depth = { 120, 190 }, height = { 26, 40 }, gap = { 30, 60 }, setback = 30 },
	Port = { length = { 140, 200 }, depth = { 100, 150 }, height = { 30, 30 }, gap = { 30, 50 }, setback = 24 },
	Civic = { length = { 140, 230 }, depth = { 100, 150 }, height = { 30, 60 }, gap = { 30, 60 }, setback = 30 },
}

local KIND_FOR_DISTRICT: { [string]: string } = {
	Downtown = "Tower",
	Commercial = "Commercial",
	Residential = "House",
	Industrial = "Warehouse",
	Civic = "Civic",
}

local Parcels = {}

local function overlaps(a: Rect, b: Rect): boolean
	return a.minX < b.maxX and a.maxX > b.minX and a.minZ < b.maxZ and a.maxZ > b.minZ
end

-- Appends generated blocks to plan.blocks. `reserved` rects stay empty.
function Parcels.fill(plan: Plan, rng: Rng.Rng, reserved: { Rect })
	local river = WorldConfig.River
	local accepted: { Rect } = table.clone(reserved)
	local buckets: { [number]: { number } } = {}
	local BUCKET = 400

	local function bucketKeys(rect: Rect): { number }
		local keys: { number } = {}
		for bx = math.floor(rect.minX / BUCKET), math.floor(rect.maxX / BUCKET) do
			for bz = math.floor(rect.minZ / BUCKET), math.floor(rect.maxZ / BUCKET) do
				table.insert(keys, (bx + 100) * 1000 + (bz + 100))
			end
		end
		return keys
	end
	local function remember(index: number)
		for _, k in bucketKeys(accepted[index]) do
			local bucket = buckets[k]
			if not bucket then
				bucket = {}
				buckets[k] = bucket
			end
			table.insert(bucket, index)
		end
	end
	for index = 1, #accepted do
		remember(index)
	end

	local function districtKind(position: Vector3): (string?, string?)
		for _, district in plan.districts do
			if
				position.X >= district.min.X
				and position.X <= district.max.X
				and position.Z >= district.min.Z
				and position.Z <= district.max.Z
			then
				return district.kind, district.name
			end
		end
		return nil, nil
	end

	-- Straight surface streets and intersections as rects (bucketed with the
	-- accepted blocks); highway, ramps and the circuit rasterised.
	for _, road in plan.roads do
		if (road.class == "Arterial" or road.class == "Street") and not road.oneWay then
			local a, b = road.points[1], road.points[#road.points]
			local pad = road.width / 2 + 6
			table.insert(accepted, {
				minX = math.min(a.X, b.X) - pad,
				maxX = math.max(a.X, b.X) + pad,
				minZ = math.min(a.Z, b.Z) - pad,
				maxZ = math.max(a.Z, b.Z) + pad,
			})
			remember(#accepted)
		end
	end
	for _, intersection in plan.intersections do
		local pad = intersection.radius + 6
		local p = intersection.position
		table.insert(accepted, { minX = p.X - pad, maxX = p.X + pad, minZ = p.Z - pad, maxZ = p.Z + pad })
		remember(#accepted)
	end
	local CELL = 32
	local forbidden: { [number]: boolean } = {}
	local function cellKey(cx: number, cz: number): number
		return (cx + 1000) * 4000 + (cz + 1000)
	end
	for _, road in plan.roads do
		if road.class == "Highway" or road.class == "Ramp" or road.oneWay then
			local reach = road.width / 2 + (if road.class == "Highway" then 40 else 24)
			local points = road.points
			for index = 2, #points do
				local a, b = points[index - 1], points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 16))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					for cx = math.floor((p.X - reach) / CELL), math.floor((p.X + reach) / CELL) do
						for cz = math.floor((p.Z - reach) / CELL), math.floor((p.Z + reach) / CELL) do
							forbidden[cellKey(cx, cz)] = true
						end
					end
				end
			end
		end
	end
	local function clearOfRoads(rect: Rect): boolean
		for cx = math.floor(rect.minX / CELL), math.floor(rect.maxX / CELL) do
			for cz = math.floor(rect.minZ / CELL), math.floor(rect.maxZ / CELL) do
				if forbidden[cellKey(cx, cz)] then
					return false
				end
			end
		end
		return true
	end

	local function free(rect: Rect): boolean
		if rect.maxX > river.x - river.halfWidth - 40 and rect.minX < river.x + river.halfWidth + 40 then
			return false
		end
		for _, k in bucketKeys(rect) do
			local bucket = buckets[k]
			if bucket then
				for _, index in bucket do
					if overlaps(rect, accepted[index]) then
						return false
					end
				end
			end
		end
		return clearOfRoads(rect)
	end

	for _, road in plan.roads do
		if road.class ~= "Arterial" and road.class ~= "Street" then
			continue
		end
		if road.elevated or road.oneWay or #road.points ~= 2 then
			continue
		end
		local a, b = road.points[1], road.points[2]
		local along = b - a
		local length = along.Magnitude
		if length < 160 then
			continue
		end
		local direction = along / length
		local right = Vector3.new(-direction.Z, 0, direction.X)
		for _, side in { 1, -1 } do
			local normal = right * side
			local t = 20
			while t < length - 40 do
				local probe = a + direction * t + normal * (road.width / 2 + 40)
				local districtKindName, districtName = districtKind(probe)
				local kind = if districtKindName then KIND_FOR_DISTRICT[districtKindName] else nil
				if not kind or not districtName then
					t += 60
					continue
				end
				if kind == "Warehouse" and math.abs(probe.X - river.x) < 420 then
					kind = "Port"
				end
				local style = STYLES[kind]
				local lotLength = rng:Range(style.length[1], style.length[2])
				local depth = rng:Range(style.depth[1], style.depth[2])
				if t + lotLength > length - 20 then
					break
				end
				local nearEdge = road.width / 2 + style.setback
				local centre = a + direction * (t + lotLength / 2) + normal * (nearEdge + depth / 2)
				local halfAlongX = math.abs(direction.X) * lotLength / 2 + math.abs(direction.Z) * depth / 2
				local halfAlongZ = math.abs(direction.Z) * lotLength / 2 + math.abs(direction.X) * depth / 2
				local rect: Rect = {
					minX = centre.X - halfAlongX,
					maxX = centre.X + halfAlongX,
					minZ = centre.Z - halfAlongZ,
					maxZ = centre.Z + halfAlongZ,
				}
				if free(rect) then
					local height = rng:Range(style.height[1], style.height[2])
					if kind == "Tower" then
						-- taller toward the downtown core
						local core = Vector3.new(1100, 0, 0)
						local distance = (Vector3.new(centre.X, 0, centre.Z) - core).Magnitude
						height *= math.clamp(1.4 - distance / 2200, 0.5, 1.3)
					end
					table.insert(accepted, rect)
					remember(#accepted)
					local block: PlanTypes.Block = {
						id = #plan.blocks + 1,
						district = districtName,
						kind = kind,
						center = Vector3.new(centre.X, 0, centre.Z),
						size = Vector3.new(rect.maxX - rect.minX, math.floor(height), rect.maxZ - rect.minZ),
						rotation = 0,
					}
					table.insert(plan.blocks, block)
				end
				t += lotLength + rng:Range(style.gap[1], style.gap[2])
			end
		end
	end
end

-- Axis-aligned rect of a block (rotation 0 or a multiple of pi/2).
function Parcels.rectOf(center: Vector3, size: Vector3): Rect
	return {
		minX = center.X - size.X / 2,
		maxX = center.X + size.X / 2,
		minZ = center.Z - size.Z / 2,
		maxZ = center.Z + size.Z / 2,
	}
end

return Parcels
