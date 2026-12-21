--!strict
--[[
	TrafficPopulation — pure helpers for TrafficService's population manager:
	where to spawn (out of sight, in a ring around a player, biased along
	the heading), who is too far and should go, density zones, plates and a
	uniform grid for radius queries. No Instances.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)

local SERVICE = TrafficConfig.Service

local TrafficPopulation = {}

export type Viewer = { position: Vector3, heading: Vector3 } -- heading: unit, flat (may be zero)
export type Zone = { id: number, center: Vector3, radius: number, factor: number }

-- Density multiplier at a position (product of the zones containing it).
function TrafficPopulation.densityAt(zones: { Zone }, position: Vector3): number
	local factor = 1
	for _, zone in zones do
		local dx, dz = position.X - zone.center.X, position.Z - zone.center.Z
		if dx * dx + dz * dz <= zone.radius * zone.radius then
			factor *= zone.factor
		end
	end
	return factor
end

-- Horizontal distance from `position` to the nearest viewer.
function TrafficPopulation.nearestViewer(viewers: { Viewer }, position: Vector3): number
	local best = math.huge
	for _, viewer in viewers do
		local dx, dz = viewer.position.X - position.X, viewer.position.Z - position.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < best then
			best = d
		end
	end
	return best
end

-- A spawn candidate (laneId, s, position) near `viewer`, or nil. `rng` is a
-- Core/Rng; `accept(laneId, s, position)` performs the occupancy checks.
function TrafficPopulation.candidate(
	graph: any,
	spawnable: { boolean },
	viewer: Viewer,
	rng: any,
	minDistance: number,
	maxDistance: number,
	aheadBias: number
): (number?, number, Vector3)
	local heading = viewer.heading
	local angle
	if heading.Magnitude > 0.5 and rng:NextNumber() < aheadBias then
		angle = math.atan2(heading.Z, heading.X) + rng:Range(-0.9, 0.9)
	else
		angle = rng:Range(-math.pi, math.pi)
	end
	local distance = rng:Range(minDistance, maxDistance)
	local probe = viewer.position + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	local hit = graph:nearest(probe, 220)
	if not hit or not spawnable[hit.laneId] then
		return nil, 0, probe
	end
	local length = graph:length(hit.laneId)
	local s = math.clamp(hit.s, 12, math.max(12, length - 12))
	local position = graph:sample(hit.laneId, s)
	return hit.laneId, s, position
end

local LETTERS = "ABCDEFGHJKLMNPRSTUVWXYZ"

-- A fictional Meridian plate like "7KM241" (deterministic from the roll source).
function TrafficPopulation.plate(rng: any): string
	local a = rng:NextInteger(1, #LETTERS)
	local b = rng:NextInteger(1, #LETTERS)
	return string.format(
		"%d%s%s%03d",
		rng:NextInteger(1, 9),
		string.sub(LETTERS, a, a),
		string.sub(LETTERS, b, b),
		rng:NextInteger(0, 999)
	)
end

--------------------------------------------------------------------------
-- Uniform grid of ids for radius queries (rebuilt every step)
--------------------------------------------------------------------------

export type Grid = {
	cells: { [number]: { number } },
	used: { number },
	cell: number,
}

function TrafficPopulation.newGrid(cell: number?): Grid
	return { cells = {}, used = {}, cell = cell or SERVICE.GridCell }
end

local function key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

function TrafficPopulation.clearGrid(grid: Grid)
	for _, k in grid.used do
		table.clear(grid.cells[k])
	end
	table.clear(grid.used)
end

function TrafficPopulation.insert(grid: Grid, id: number, x: number, z: number)
	local k = key(math.floor(x / grid.cell), math.floor(z / grid.cell))
	local bucket = grid.cells[k]
	if not bucket then
		bucket = {}
		grid.cells[k] = bucket
	end
	if #bucket == 0 then
		table.insert(grid.used, k)
	end
	table.insert(bucket, id)
end

-- Calls `visit(id)` for every id in the cells overlapping the circle.
function TrafficPopulation.query(grid: Grid, x: number, z: number, radius: number, visit: (id: number) -> ())
	local c = grid.cell
	for cx = math.floor((x - radius) / c), math.floor((x + radius) / c) do
		for cz = math.floor((z - radius) / c), math.floor((z + radius) / c) do
			local bucket = grid.cells[key(cx, cz)]
			if bucket then
				for _, id in bucket do
					visit(id)
				end
			end
		end
	end
end

return TrafficPopulation
