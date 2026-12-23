--!strict
--[[
	NoiseWalls — where noise barriers stand on the outer walls: stretches of
	the built-up sides of the city loop and the bay road, with open views left
	between them. Pure; built on first use.

		for _, wall in NoiseWalls.list() do
			wall.road, wall.way           -- on the right of the traffic of `way`
			wall.from, wall.to            -- stations along the road's centre line
		end

	A stretch needs the road's own outer wall (no exit or entry beside it), land
	outside, no tunnel, no sign gantry and no other road over it, and keeps
	away from the start lot, which should be seen from the road.
]]

local Decks = require(script.Parent.Decks)
local Land = require(script.Parent.Land)
local Layout = require(script.Parent.Layout)
local Signs = require(script.Parent.Signs)

export type NoiseWall = { road: Layout.Road, way: number, from: number, to: number }

local ROADS = { "inner", "outer" }
local STEP = 12.5
local CELL = 32
local SHORTEST = 300 -- studs
-- Lengths of the walls and of the open views between them, in turn.
local WALLS = { 700, 450, 950, 600 }
local VIEWS = { 1300, 900, 1700, 1100, 2100 }
local NEAR_LOT = 1200
local BESIDE_LANE = 60 -- studs kept free before and after an exit or entry lane
local GANTRY = 45 -- studs kept free on both sides of a sign's post

local NoiseWalls = {}

local found: { NoiseWall }? = nil

local function key(x: number, z: number): number
	return (math.floor(x / CELL) + 32768) * 65536 + math.floor(z / CELL) + 32768
end

-- Is there an outer wall at a point?
local function wallMap(): (at: Vector3) -> boolean
	local cells: { [number]: { Vector3 } } = {}
	for _, wall in Layout.walls do
		for index = 2, #wall.points do
			local a, b = wall.points[index - 1], wall.points[index]
			local count = math.max(1, math.ceil((b - a).Magnitude / 6))
			for i = 0, count do
				local p = a:Lerp(b, i / count)
				local at = key(p.X, p.Z)
				cells[at] = cells[at] or {}
				table.insert(cells[at], p)
			end
		end
	end
	return function(at: Vector3): boolean
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, p in cells[key(at.X + dx * CELL, at.Z + dz * CELL)] or {} do
					if (p - at).Magnitude < 3.6 then
						return true
					end
				end
			end
		end
		return false
	end
end

local function build(): { NoiseWall }
	local list: { NoiseWall } = {}
	local hasWall = wallMap()
	local lot = Layout.lot.centre
	local wallTurn, viewTurn = 0, 0
	for _, name in ROADS do
		local road = Layout.roads[name]
		for _, way in { 1, -1 } do
			local function free(s: number): boolean
				if Layout.inTunnel(road, s - 80) or Layout.inTunnel(road, s) or Layout.inTunnel(road, s + 80) then
					return false
				end
				local u = Layout.station(road, way, s) -- (its own inverse)
				for _, aux in road.aux do
					if aux.way == way and u > aux.u0 - BESIDE_LANE and u < aux.u1 + BESIDE_LANE then
						return false
					end
				end
				local half = Layout.half(road, s)
				local at, direction = Layout.at(road, s, way * half)
				local outward = Vector3.new(-direction.Z, 0, direction.X).Unit * way
				local beyond = at + outward * 45
				return hasWall(at)
					and not Land.water(beyond.X, beyond.Z)
					and (at - lot).Magnitude > NEAR_LOT
					and not Decks.over(at.X, at.Z, 8, at.Y, 26)
					and not Decks.beside(beyond.X, beyond.Z, 8, at.Y)
			end
			local blocked: { { number } } = {}
			for _, sign in Signs.list() do
				if sign.road == road and sign.way == way then
					table.insert(blocked, { sign.s - GANTRY, sign.s + GANTRY })
				end
			end
			local function signAt(s: number): boolean
				for _, span in blocked do
					if s > span[1] and s < span[2] then
						return true
					end
				end
				return false
			end
			-- walk the road: a wall as long as its turn says, then a view
			local start: number? = nil
			local resume = 400
			local function finish(stop: number)
				local from = start :: number
				if stop - from >= SHORTEST then
					table.insert(list, { road = road, way = way, from = from, to = stop })
					resume = stop + VIEWS[viewTurn % #VIEWS + 1]
					wallTurn += 1
					viewTurn += 1
				end
				start = nil
			end
			for s = STEP, road.length - 400, STEP do
				local good = s >= resume and free(s) and not signAt(s)
				if start and (not good or s - start >= WALLS[wallTurn % #WALLS + 1]) then
					finish(s - STEP)
				elseif good and not start then
					start = s
				end
			end
		end
	end
	return list
end

function NoiseWalls.list(): { NoiseWall }
	local list = found or build()
	found = list
	return list
end

return NoiseWalls
