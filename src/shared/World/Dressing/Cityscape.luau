--!strict
--[[
	Cityscape — places everything that stands beside the expressway
	(Config/CityscapeConfig): rows of buildings along both sides of the roads,
	the landmarks and the container port. Client only, one Dressing phase each.

	A lot is dropped when it would touch a paved edge, water or another lot, so
	the inside of tight bends and the interchanges stay open by themselves.

		Cityscape.lots(seed): { Lot }     -- pure
]]

local CityKit = require(script.Parent.CityKit)
local Decks = require(script.Parent.Parent.Map.Decks)
local Dressing = require(script.Parent.Dressing)
local Land = require(script.Parent.Parent.Map.Land)
local Layout = require(script.Parent.Parent.Map.Layout)
local MapPlan = require(script.Parent.Parent.Map.MapPlan)
local Pieces = require(script.Parent.Pieces)
local Recipes = require(script.Parent.LandmarkRecipesB)
local CityscapeConfig = require(script.Parent.Parent.Parent.Config.CityscapeConfig)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)

type Lot = CityKit.Lot

local CFG = CityscapeConfig
local CELL = 256
local ROWS = 0 -- the most rows any place has
for _, rows in CFG.rows do
	ROWS = math.max(ROWS, #rows)
end

local Cityscape = {}

type Taken = { x: number, z: number, radius: number }

local function newGround(): { free: (CFrame, number, number) -> boolean, take: (CFrame, number, number) -> () }
	local cells: { [number]: { Taken } } = {}
	local function key(cx: number, cz: number): number
		return (cx + 32768) * 65536 + cz + 32768
	end
	local function free(frame: CFrame, width: number, depth: number): boolean
		local p = frame.Position
		local radius = math.sqrt(width * width + depth * depth) / 2
		local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
		for ox = -2, 2 do
			for oz = -2, 2 do
				for _, other in cells[key(cx + ox, cz + oz)] or {} do
					if (other.x - p.X) ^ 2 + (other.z - p.Z) ^ 2 < (other.radius + radius * 0.85) ^ 2 then
						return false
					end
				end
			end
		end
		-- the rectangle with its yard, sampled every 40 studs at most
		width += CFG.plot.margin * 2
		depth += CFG.plot.margin * 2
		local nx, nz = math.ceil(width / 40), math.ceil(depth / 40)
		for ix = 0, nx do
			for iz = 0, nz do
				local q = frame * Vector3.new((ix / nx - 0.5) * width, 0, (iz / nz - 0.5) * depth)
				if Land.water(q.X, q.Z) or Decks.near(q.X, q.Z, CFG.clear) then
					return false
				end
			end
		end
		return true
	end
	local function take(frame: CFrame, width: number, depth: number)
		local p = frame.Position
		local k = key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
		cells[k] = cells[k] or {}
		table.insert(cells[k], { x = p.X, z = p.Z, radius = math.sqrt(width * width + depth * depth) / 2 * 0.85 })
	end
	return { free = free, take = take }
end

local function pick(rng: Rng.Rng, weights: { [string]: number }): string
	local names: { string } = {}
	for name in weights do
		table.insert(names, name)
	end
	table.sort(names) -- the same on every client
	local list: { number } = {}
	for index, name in names do
		list[index] = weights[name]
	end
	return rng:PickWeighted(names, list) :: string
end

function Cityscape.lots(seed: number): { Lot }
	local lots: { Lot } = {}
	local ground = newGround()
	-- set pieces first
	for _, mark in CFG.landmarks do
		local half = Recipes[mark.recipe].half * mark.scale
		ground.take(CFrame.new(mark.x, 0, mark.z), half.X * 2, half.Y * 2)
	end
	local yard = CFG.port.yard
	for z = yard.from, yard.to, yard.every do
		ground.take(CFrame.new(yard.x, 0, z), 380, 260)
	end
	-- One row: `line(s)` gives the edge it is measured from, at road height,
	-- and the level direction away from it; `rowAt(s)` what stands there.
	local function fill(
		rng: Rng.Rng,
		length: number,
		rowAt: (number) -> CityscapeConfig.Row?,
		line: (number) -> (Vector3, Vector3)
	)
		local s = rng:Range(0, 120)
		while s < length do
			local row = rowAt(s)
			if not row then
				s += 200
				continue
			end
			local name = pick(rng, row.kinds)
			local kind = CFG.kinds[if name == "none" then "office" else name]
			local width = rng:Range(kind.width[1], kind.width[2])
			local depth = rng:Range(kind.depth[1], kind.depth[2])
			local floors = rng:NextInteger(kind.floors[1], kind.floors[2])
			local setback = rng:Range(row.setback[1], row.setback[2])
			local gap = rng:Range(row.gap[1], row.gap[2])
			local lotSeed = rng:NextInteger(1, 1e6)
			local middle = s + width / 2
			s += width + gap
			if name == "none" or middle > length then
				continue
			end
			local edge, out = line(middle)
			local centre = Vector3.new(edge.X, 0, edge.Z) + out * (setback + depth / 2)
			local frame = CFrame.lookAt(centre, centre - out)
			if ground.free(frame, width, depth) then
				ground.take(frame, width, depth)
				table.insert(lots, {
					kind = name,
					frame = frame,
					width = width,
					depth = depth,
					floors = floors,
					seed = lotSeed,
				})
			end
		end
	end
	-- behind the start lot: what every player sees first, over the dealership
	local lot = Layout.lot
	local wide = lot.length + CFG.backdrop.beyond * 2
	for rowIndex, row in CFG.backdrop.rows do
		fill(Rng.new(seed * 31 + rowIndex), wide, function()
			return row
		end, function(s: number): (Vector3, Vector3)
			return lot.centre + lot.right * (lot.depth / 2) + lot.forward * (s - wide / 2), lot.right
		end)
	end
	for roadIndex, road in Layout.list do
		for _, side in { 1, -1 } do
			for rowIndex = 1, ROWS do
				fill(
					Rng.new(seed * 31 + roadIndex * 100 + rowIndex * 10 + side),
					road.length,
					function(s: number): CityscapeConfig.Row?
						local rows = CFG.rows[MapPlan.place(road.name, s)]
						return if rows then rows[rowIndex] else nil
					end,
					function(s: number): (Vector3, Vector3)
						local at, along = Layout.at(road, s, 0)
						local out = Vector3.new(-along.Z, 0, along.X) * side
						return at + out * Layout.half(road, s), out
					end
				)
			end
		end
	end
	return lots
end

function Cityscape.buildings(ctx: Dressing.Ctx)
	for _, lot in Cityscape.lots(ctx.plan.seed) do
		local P = Pieces.new()
		CityKit.lot(P, lot)
		-- a building streams as one: every piece joins the cell of its lot
		ctx:addTogether("skyline", "Cityscape", lot.frame.Position, P.items)
	end
end

function Cityscape.port(ctx: Dressing.Ctx)
	local port = CFG.port
	for _, z in port.cranes do
		local P = Pieces.new()
		local at = Vector3.new(port.quay, 0, z)
		CityKit.crane(P, CFrame.lookAt(at, at + Vector3.new(1, 0, 0)))
		ctx:addTogether("skyline", "Port", at, P.items)
	end
	local yard = port.yard
	for index = 0, math.floor((yard.to - yard.from) / yard.every) do
		local P = Pieces.new()
		local at = Vector3.new(yard.x, 0, yard.from + index * yard.every)
		CityKit.containers(P, CFrame.new(at - Vector3.new(0, 0, yard.rows * 15)), yard.rows, 7 + index)
		ctx:addTogether("large", "Port", at, P.items)
	end
end

function Cityscape.landmarks(ctx: Dressing.Ctx)
	for _, mark in CFG.landmarks do
		local recipe = Recipes[mark.recipe]
		local frame = CFrame.new(mark.x, if mark.recipe == "ship" then -1 else 0, mark.z)
			* CFrame.Angles(0, math.rad(mark.yaw), 0)
		local P = Pieces.new()
		local anims = recipe.build(P, frame, mark.scale)
		local radius, far, near = 0, 0, 0
		for _, item in P.items do
			local delta = item.cframe.Position - frame.Position
			radius = math.max(radius, Vector3.new(delta.X, 0, delta.Z).Magnitude + item.size.Magnitude / 2)
			if item.near then
				near += 1
			else
				far += 1
			end
		end
		ctx:addLandmark({
			id = mark.id,
			name = mark.name,
			recipe = mark.recipe,
			centre = frame.Position,
			radius = radius,
			items = P.items,
			anims = anims,
			farCount = far,
			nearCount = near,
		})
	end
end

return Cityscape
