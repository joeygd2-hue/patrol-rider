--!strict
--[[
	Decks — is there a road here? Every deck and ramp of the network as spots
	along its middle, in cells. Pure; built on first use, then kept.

		Decks.near(x, z, clear)      -- a paved edge within `clear` studs of (x, z)
		Decks.near(x, z, clear, y)   -- ... of a deck at least 9 studs lower than `y`
		Decks.over(x, z, clear, y, height)   -- ... of one 9 to `height` studs above `y`
		Decks.beside(x, z, clear, y)         -- ... of one less than 9 studs above or below `y`
]]

local Layout = require(script.Parent.Layout)

type Spot = { x: number, y: number, z: number, half: number }

local CELL = 64
local STEP = 12
local WIDEST = 56

local Decks = {}

local cells: { [number]: { Spot } }? = nil

local function key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + cz + 32768
end

local function build(): { [number]: { Spot } }
	local made: { [number]: { Spot } } = {}
	local function add(points: { Vector3 }, half: number, lateral: number)
		local right = Layout.miters(points, false)
		for index = 2, #points do
			local a = points[index - 1] + right[index - 1] * lateral
			local b = points[index] + right[index] * lateral
			local steps = math.max(1, math.ceil((b - a).Magnitude / STEP))
			for step = 0, steps do
				local p = a:Lerp(b, step / steps)
				local cell = key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
				local list = made[cell] or {}
				made[cell] = list
				table.insert(list, { x = p.X, y = p.Y, z = p.Z, half = half })
			end
		end
	end
	for _, road in Layout.list do
		add(Layout.line(road, 0, road.length, 0), Layout.half(road, road.length / 2), 0)
	end
	for _, strip in Layout.strips do
		add(strip.points, (strip.left + strip.right) / 2, (strip.right - strip.left) / 2)
	end
	local lot = Layout.lot
	local along = lot.forward * (lot.length / 2)
	add({ lot.centre - along, lot.centre + along }, lot.depth / 2, 0)
	return made
end

local function any(x: number, z: number, clear: number, widest: number, fits: (Spot) -> boolean): boolean
	local all = cells or build()
	cells = all
	local reach = math.ceil((clear + widest) / CELL)
	local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
	for ox = -reach, reach do
		for oz = -reach, reach do
			local list = all[key(cx + ox, cz + oz)]
			if list then
				for _, spot in list do
					local limit = spot.half + clear
					local dx, dz = spot.x - x, spot.z - z
					if dx * dx + dz * dz < limit * limit and fits(spot) then
						return true
					end
				end
			end
		end
	end
	return false
end

function Decks.near(x: number, z: number, clear: number, below: number?): boolean
	return any(x, z, clear, if below then WIDEST else 170, function(spot: Spot): boolean
		return not below or spot.y < below - 9
	end)
end

function Decks.over(x: number, z: number, clear: number, y: number, height: number): boolean
	return any(x, z, clear, WIDEST, function(spot: Spot): boolean
		return spot.y > y + 9 and spot.y < y + height
	end)
end

function Decks.beside(x: number, z: number, clear: number, y: number): boolean
	return any(x, z, clear, WIDEST, function(spot: Spot): boolean
		return math.abs(spot.y - y) < 9
	end)
end

return Decks
