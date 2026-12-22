--!strict
--[[
	Land — what lies under and around the expressway: land and the harbour.
	Pure; World/Build/Expressway places the tiles, the client's background
	(Dressing/Cityscape) asks where it may put buildings.

		Land.water(x, z): boolean
		Land.tiles(): { Tile }    -- the whole map in as few rectangles as the merge finds
]]

local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

export type Tile = { x0: number, x1: number, z0: number, z1: number, water: boolean }

local CELL = 256
local MAX = 8 -- cells: 2,048 studs, the longest a part can be
local BEYOND = 5000 -- studs of land and sea past the plan's bounds

local Land = {}

-- Shore lines, corner by corner { x, z }.
local WATERS: { { { number } } } = {
	{ -- the harbour inside the ring of roads, its channel under the bridge
		{ -4650, 700 },
		{ -2600, 100 },
		{ 7600, 100 },
		{ 9700, -1500 },
		{ 10700, 400 },
		{ 10200, 1700 },
		{ 8400, 2600 },
		{ 6300, 3500 },
		{ 4200, 3300 },
		{ -1700, 3600 },
		{ -3200, 4300 },
		{ -3200, 6200 },
		{ -2800, 8200 },
		{ -3600, 9600 },
		{ -5200, 9600 },
		{ -5000, 7500 },
		{ -4650, 5000 },
	},
	{ -- the open bay
		{ 40000, -2600 },
		{ 13400, -2600 },
		{ 13000, 1200 },
		{ 11600, 2700 },
		{ 9100, 3700 },
		{ 690, 9160 },
		{ -600, 10900 },
		{ -4200, 14300 },
		{ -5600, 16100 },
		{ -6300, 17100 },
		{ -8400, 17100 },
		{ -9600, 18600 },
		{ -9600, 40000 },
		{ 40000, 40000 },
	},
}

local function inside(polygon: { { number } }, x: number, z: number): boolean
	local result = false
	local previous = polygon[#polygon]
	for _, corner in polygon do
		if (corner[2] > z) ~= (previous[2] > z) then
			local cross = previous[1] + (z - previous[2]) / (corner[2] - previous[2]) * (corner[1] - previous[1])
			if x < cross then
				result = not result
			end
		end
		previous = corner
	end
	return result
end

-- True where the tile over (x, z) is water.
function Land.water(x: number, z: number): boolean
	local cx, cz = (math.floor(x / CELL) + 0.5) * CELL, (math.floor(z / CELL) + 0.5) * CELL
	for _, polygon in WATERS do
		if inside(polygon, cx, cz) then
			return true
		end
	end
	return false
end

function Land.tiles(): { Tile }
	local bounds = WorldConfig.Bounds
	local x0, x1 = math.floor((bounds.minX - BEYOND) / CELL), math.ceil((bounds.maxX + BEYOND) / CELL) - 1
	local z0, z1 = math.floor((bounds.minZ - BEYOND) / CELL), math.ceil((bounds.maxZ + BEYOND) / CELL) - 1
	local kinds: { [number]: boolean } = {}
	local width = x1 - x0 + 1
	for cz = z0, z1 do
		for cx = x0, x1 do
			kinds[(cz - z0) * width + cx - x0] = Land.water((cx + 0.5) * CELL, (cz + 0.5) * CELL)
		end
	end
	-- greedy: grow each free cell to the right, then down
	local list: { Tile } = {}
	for row = 0, z1 - z0 do
		for column = 0, width - 1 do
			local kind = kinds[row * width + column]
			if kind == nil then
				continue
			end
			local across = 1
			while across < MAX and column + across < width and kinds[row * width + column + across] == kind do
				across += 1
			end
			local down = 1
			while down < MAX and row + down <= z1 - z0 do
				local same = true
				for k = 0, across - 1 do
					if kinds[(row + down) * width + column + k] ~= kind then
						same = false
						break
					end
				end
				if not same then
					break
				end
				down += 1
			end
			for r = 0, down - 1 do
				for k = 0, across - 1 do
					kinds[(row + r) * width + column + k] = nil :: any
				end
			end
			table.insert(list, {
				x0 = (x0 + column) * CELL,
				x1 = (x0 + column + across) * CELL,
				z0 = (z0 + row) * CELL,
				z1 = (z0 + row + down) * CELL,
				water = kind,
			})
		end
	end
	return list
end

return Land
