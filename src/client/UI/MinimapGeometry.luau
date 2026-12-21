--!strict
--[[
	MinimapGeometry — pure preparation of the minimap's road drawing from the
	city plan: polylines simplified (Douglas-Peucker), cut into straight
	segments in map pixels at a fixed base scale, and bucketed into square
	cells so the controller can show only the cells near the car.

		local map = MinimapGeometry.build(plan, { scale = 0.1, cell = 2000 })
		map.cells[key] = { cx, cz, segments = { { x, y, length, angle, width, class } } }

	Map pixels: x = world X * scale (east right), y = world Z * scale (south
	down), so north is up at rotation 0. Nothing here touches Instances.
]]

local MinimapGeometry = {}

export type Segment = {
	x: number, -- centre, map pixels
	y: number,
	length: number, -- map pixels
	angle: number, -- degrees, GUI rotation of a horizontal bar
	width: number, -- map pixels
	class: string,
}

export type Cell = { cx: number, cz: number, key: string, segments: { Segment } }

export type Map = {
	scale: number,
	cellSize: number,
	cells: { [string]: Cell },
	cellList: { Cell },
	segmentCount: number,
	pointsIn: number,
	pointsOut: number,
}

MinimapGeometry.CLASS_ORDER = { Street = 1, Ramp = 2, Arterial = 3, Highway = 4 }

local function perpendicularDistance(point: Vector3, a: Vector3, b: Vector3): number
	local abx, abz = b.X - a.X, b.Z - a.Z
	local length2 = abx * abx + abz * abz
	if length2 < 1e-9 then
		local dx, dz = point.X - a.X, point.Z - a.Z
		return math.sqrt(dx * dx + dz * dz)
	end
	local t = math.clamp(((point.X - a.X) * abx + (point.Z - a.Z) * abz) / length2, 0, 1)
	local px, pz = a.X + abx * t, a.Z + abz * t
	local dx, dz = point.X - px, point.Z - pz
	return math.sqrt(dx * dx + dz * dz)
end

-- Douglas-Peucker on the XZ plane; keeps the end points. Iterative (no deep
-- recursion on long polylines).
function MinimapGeometry.simplify(points: { Vector3 }, tolerance: number): { Vector3 }
	local count = #points
	if count <= 2 then
		return table.clone(points)
	end
	local keep: { boolean } = {}
	keep[1], keep[count] = true, true
	local stack: { number } = { 1, count }
	while #stack > 0 do
		local last = table.remove(stack) :: number
		local first = table.remove(stack) :: number
		local worst, worstIndex = 0, 0
		for index = first + 1, last - 1 do
			local distance = perpendicularDistance(points[index], points[first], points[last])
			if distance > worst then
				worst, worstIndex = distance, index
			end
		end
		if worst > tolerance and worstIndex > 0 then
			keep[worstIndex] = true
			table.insert(stack, first)
			table.insert(stack, worstIndex)
			table.insert(stack, worstIndex)
			table.insert(stack, last)
		end
	end
	local out: { Vector3 } = {}
	for index = 1, count do
		if keep[index] then
			table.insert(out, points[index])
		end
	end
	return out
end

local function cellKey(cx: number, cz: number): string
	return cx .. ":" .. cz
end

MinimapGeometry.cellKey = cellKey

-- Builds the bucketed segment set. options: scale (px/stud, default 0.1),
-- cell (studs, default 2000), tolerance (studs, default 5), minWidth (px).
function MinimapGeometry.build(plan: any, options: { [string]: number }?): Map
	local opts: { [string]: number } = options or {}
	local scale = opts.scale or 0.1
	local cellSize = opts.cell or 2000
	local tolerance = opts.tolerance or 5
	local minWidth = opts.minWidth or 2
	local cells: { [string]: Cell } = {}
	local cellList: { Cell } = {}
	local count, pointsIn, pointsOut = 0, 0, 0
	for _, road in plan.roads do
		local points: { Vector3 } = road.points
		pointsIn += #points
		local simple = MinimapGeometry.simplify(points, tolerance)
		pointsOut += #simple
		local width = math.max(minWidth, road.width * scale * 0.7)
		for index = 2, #simple do
			local a, b = simple[index - 1], simple[index]
			local dx, dz = b.X - a.X, b.Z - a.Z
			local length = math.sqrt(dx * dx + dz * dz)
			if length > 0.5 then
				local mx, mz = (a.X + b.X) * 0.5, (a.Z + b.Z) * 0.5
				local cx, cz = math.floor(mx / cellSize), math.floor(mz / cellSize)
				local key = cellKey(cx, cz)
				local cell = cells[key]
				if not cell then
					cell = { cx = cx, cz = cz, key = key, segments = {} }
					cells[key] = cell
					table.insert(cellList, cell)
				end
				table.insert(cell.segments, {
					x = mx * scale,
					y = mz * scale,
					-- overlap the joints slightly so bends have no gaps
					length = length * scale + width * 0.6,
					angle = math.deg(math.atan2(dz, dx)),
					width = width,
					class = road.class,
				})
				count += 1
			end
		end
	end
	for _, cell in cellList do
		-- draw streets first, highways on top
		table.sort(cell.segments, function(a: Segment, b: Segment): boolean
			return (MinimapGeometry.CLASS_ORDER[a.class] or 0) < (MinimapGeometry.CLASS_ORDER[b.class] or 0)
		end)
	end
	table.sort(cellList, function(a: Cell, b: Cell): boolean
		return a.key < b.key
	end)
	return {
		scale = scale,
		cellSize = cellSize,
		cells = cells,
		cellList = cellList,
		segmentCount = count,
		pointsIn = pointsIn,
		pointsOut = pointsOut,
	}
end

-- Keys of the cells whose square lies within `radius` studs of (x, z).
function MinimapGeometry.cellsNear(map: Map, x: number, z: number, radius: number): { string }
	local size = map.cellSize
	local out: { string } = {}
	for cx = math.floor((x - radius) / size), math.floor((x + radius) / size) do
		for cz = math.floor((z - radius) / size), math.floor((z + radius) / size) do
			if map.cells[cellKey(cx, cz)] then
				table.insert(out, cellKey(cx, cz))
			end
		end
	end
	return out
end

-- Minimap zoom for a speed (studs/s): close in town, wide at highway speed.
function MinimapGeometry.zoomFor(speed: number): number
	local t = math.clamp(math.abs(speed) / 180, 0, 1)
	return 1.7 + (0.7 - 1.7) * t
end

return MinimapGeometry
