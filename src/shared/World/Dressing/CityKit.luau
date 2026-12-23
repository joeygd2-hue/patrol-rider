--!strict
--[[
	CityKit — the buildings behind the expressway (World/Dressing/Cityscape
	decides where): towers with full window grids, old apartment blocks,
	offices, car parks, a taller second row, warehouses, and the container
	port.

		CityKit.lot(P, lot)            -- pieces of one building
		CityKit.crane(P, frame)        -- a ship-to-shore crane, its boom to -Z
		CityKit.containers(P, frame, rows, seed)

	Window grids are single panels carrying a `facade` spec: Instancer tags
	them, so FacadeController draws their grid and the night look switches them
	on. A building costs 4 to 13 parts. The second row also has modelled towers
	(CityscapeConfig.kinds, `model`): four pieces each.
]]

local Pieces = require(script.Parent.Pieces)
local CityscapeConfig = require(script.Parent.Parent.Parent.Config.CityscapeConfig)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Collector = Pieces.Collector

-- One building: `frame` on the ground, its front (-Z) to the road.
export type Lot = {
	kind: string,
	frame: CFrame,
	width: number,
	depth: number,
	floors: number,
	seed: number,
}

local CFG = CityscapeConfig
local FLOOR = WorldConfig.Buildings.floor
local F = WorldConfig.Facades

-- All four: a tower behind one road is seen from the back on the next.
local SIDES = { "front", "left", "right", "back" }

local CityKit = {}

local function solid(item: Pieces.Item, color: Color3?): Pieces.Item
	item.collide = true
	item.tint = color
	return item
end

-- Window grid on one face of a box `width` x `depth` standing on `base`
-- (LookVector = front): face "front" | "left" | "right" | "back".
local function windows(
	P: Collector,
	base: CFrame,
	width: number,
	depth: number,
	face: string,
	y0: number,
	floors: number,
	style: string,
	look: string,
	seed: number,
	frame: Color3
)
	local across = if face == "front" or face == "back" then width else depth
	local out = if face == "front" or face == "back" then depth / 2 else width / 2
	local turn = if face == "front"
		then 0
		elseif face == "back" then math.pi
		elseif face == "left" then math.pi / 2
		else -math.pi / 2
	local span = across - 2 * F.finMargin
	local bay = (F.styles[style] or F.styles.office).bay
	local height = floors * FLOOR
	local cf = base * CFrame.Angles(0, turn, 0) * CFrame.new(0, y0 + height / 2, -out - F.thickness / 2 + 0.05)
	local item = P:box("FacadePanel", cf, Vector3.new(span, height, F.thickness))
	item.facade = {
		cols = math.max(1, math.floor(span / bay + 0.5)),
		rows = floors,
		seed = seed,
		style = style,
		look = look,
		frame = frame,
	}
end

local function shade(color: Color3, k: number): Color3
	return Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end

local function beacon(P: Collector, base: CFrame, y: number, mast: number)
	if mast > 0 then
		P:vcyl("SteelDark", (base * CFrame.new(0, y, 0)).Position, mast, 1.6)
	end
	local lamp = P:ball("BeaconRed", (base * CFrame.new(0, y + mast + 1, 0)).Position, 3)
	lamp.blink = "Beacon"
end

local function tower(P: Collector, lot: Lot, rng: Rng.Rng, stepped: boolean)
	local wall = rng:Pick(CFG.TowerWalls) :: Color3
	local style = rng:PickWeighted({ "strips", "curtain", "ribbon", "office" }, { 5, 2, 2, 2 }) :: string
	local look = rng:PickWeighted({ "facadeWhite", "facadeCool", "facadeWarm" }, { 5, 3, 3 }) :: string
	local base, w, d = lot.frame, lot.width, lot.depth
	-- glass lobby under the windows
	solid(P:box("Concrete", base * CFrame.new(0, FLOOR, 0), Vector3.new(w + 6, 2 * FLOOR, d + 6)), shade(wall, 1.25))
	P:box("WarmWindow", base * CFrame.new(0, 9, -d / 2 - 3.1), Vector3.new(w * 0.7, 9, 0.4))
	local lower = if stepped then math.floor(lot.floors * 0.58) else lot.floors
	local y = 2 * FLOOR
	local function shaft(sw: number, sd: number, floors: number, salt: number)
		local h = floors * FLOOR + 4
		solid(P:box("Concrete", base * CFrame.new(0, y + h / 2, 0), Vector3.new(sw, h, sd)), wall)
		for index, face in SIDES do
			windows(P, base, sw, sd, face, y, floors, style, look, lot.seed + salt + index, shade(wall, 0.8))
		end
		y += h
	end
	shaft(w, d, lower, 0)
	if stepped then
		shaft(w * 0.68, d * 0.72, lot.floors - lower, 10)
	elseif rng:Chance(0.5) then
		-- proud corner fins
		for _, side in { -1, 1 } do
			P:box("Concrete", base * CFrame.new(side * (w / 2 - 0.8), y / 2, -d / 2 - 0.9), Vector3.new(2.4, y, 2.6)).tint =
				shade(wall, 1.5)
		end
	end
	-- roof plant with a lit edge
	local rw, rd = (if stepped then w * 0.68 else w) * 0.6, (if stepped then d * 0.72 else d) * 0.6
	P:box("Concrete", base * CFrame.new(0, y + 5, 0), Vector3.new(rw, 10, rd)).tint = shade(wall, 0.8)
	if rng:Chance(0.35) then
		P:box(
			rng:Pick({ "WhiteLamp", "NeonCyan", "NeonRed", "NeonBlue" }) :: string,
			base * CFrame.new(0, y - 1.2, -(if stepped then d * 0.72 else d) / 2 - 0.5),
			Vector3.new(if stepped then w * 0.68 else w, 1.4, 0.6)
		)
	end
	if y > WorldConfig.Buildings.beaconHeight then
		beacon(P, base, y + 10, if rng:Chance(0.4) then 26 else 0)
	end
end

-- Pre-war concrete apartment block: punched windows, cornice, stair bays,
-- roof houses (recording 2, 104 s).
local function flats(P: Collector, lot: Lot, rng: Rng.Rng)
	local wall = rng:Pick(CFG.FlatsWalls) :: Color3
	local base, w, d = lot.frame, lot.width, lot.depth
	local h = lot.floors * FLOOR + 6
	solid(P:box("Concrete", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d)), wall)
	for index, face in SIDES do
		windows(P, base, w, d, face, 4, lot.floors, "flats", "flatsWarm", lot.seed + index, wall)
	end
	P:box("Concrete", base * CFrame.new(0, h + 0.8, 0), Vector3.new(w + 4, 2.6, d + 4)).tint = shade(wall, 1.12)
	P:box("Concrete", base * CFrame.new(0, FLOOR + 4, -d / 2 - 0.5), Vector3.new(w + 1, 1.4, 1.6)).tint =
		shade(wall, 1.12)
	local bays = math.max(1, math.floor(w / 80))
	for index = 1, bays do
		local x = (index - 0.5) / bays * w - w / 2
		P:box("Concrete", base * CFrame.new(x, (h + 8) / 2, -d / 2 - 1.6), Vector3.new(11, h + 8, 5)).tint =
			shade(wall, 0.86)
		P:box("WarmWindow", base * CFrame.new(x, h / 2 + 3, -d / 2 - 4.2), Vector3.new(2.6, h - 12, 0.3))
	end
	local x = rng:Range(-0.3, 0.3) * w
	P:box("Concrete", base * CFrame.new(x, h + 7, 6), Vector3.new(w * 0.24, 12, d * 0.45)).tint = shade(wall, 0.92)
	if rng:Chance(0.5) then
		P:vcyl("Wood", (base * CFrame.new(-x, h + 8, 4)).Position, 13, 11)
	end
end

local function office(P: Collector, lot: Lot, rng: Rng.Rng, back: boolean)
	local wall = rng:Pick(CFG.TowerWalls) :: Color3
	local base, w, d = lot.frame, lot.width, lot.depth
	local h = lot.floors * FLOOR + 4
	local style = if rng:Chance(0.6) then "ribbon" else "strips"
	local look = rng:Pick({ "facadeWhite", "facadeCool", "facadeWarm" }) :: string
	solid(P:box("Concrete", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d)), wall)
	for index, face in SIDES do
		windows(P, base, w, d, face, 2, lot.floors, style, look, lot.seed + index, shade(wall, 0.8))
	end
	P:box("Concrete", base * CFrame.new(w * 0.12, h + 4, 0), Vector3.new(w * 0.4, 8, d * 0.5)).tint = shade(wall, 0.8)
	if not back and rng:Chance(0.6) then
		-- lit sign bar on the parapet
		local glow = rng:Pick({ "NeonRed", "NeonBlue", "NeonGold", "NeonTeal", "WhiteLamp" }) :: string
		P:box(glow, base * CFrame.new(-w * 0.22, h + 3.4, -d / 2 + 0.6), Vector3.new(w * 0.34, 5, 0.6))
	end
end

local function carpark(P: Collector, lot: Lot)
	local base, w, d = lot.frame, lot.width, lot.depth
	local step = 11
	for level = 1, lot.floors do
		-- a deck with its parapet, and the lit ceiling glowing in the gap below it
		solid(P:box("Concrete", base * CFrame.new(0, level * step, 0), Vector3.new(w, 4.4, d)))
		P:box("SodiumDim", base * CFrame.new(0, level * step - 4.4, 2), Vector3.new(w - 4, 3.6, d - 10))
	end
	for _, side in { -1, 1 } do
		solid(
			P:box(
				"ConcreteDark",
				base * CFrame.new(side * (w / 2 - 8), (lot.floors * step + 14) / 2, 0),
				Vector3.new(15, lot.floors * step + 14, d + 1.2)
			)
		)
	end
	P:box("NeonBlue", base * CFrame.new(w / 2 - 8, lot.floors * step + 6, -d / 2 - 1), Vector3.new(8, 8, 0.5))
end

-- A plain block with lit strips. Returns the height of its roof.
local function block(P: Collector, lot: Lot, rng: Rng.Rng): number
	local wall = rng:Pick(CFG.TowerWalls) :: Color3
	local base, w, d = lot.frame, lot.width, lot.depth
	local h = lot.floors * FLOOR + 6
	local look = rng:PickWeighted({ "facadeWhite", "facadeCool", "facadeWarm" }, { 4, 4, 3 }) :: string
	P:box("Concrete", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d)).tint = wall
	for index, face in SIDES do
		windows(P, base, w, d, face, 2 * FLOOR, lot.floors - 2, "strips", look, lot.seed + index, shade(wall, 0.8))
	end
	return h
end

local function back(P: Collector, lot: Lot, rng: Rng.Rng)
	local h = block(P, lot, rng)
	beacon(P, lot.frame, h, if rng:Chance(0.5) then 34 else 0)
end

-- Warehouse: a long low hall with a lit band under the roof and dock doors.
local function shed(P: Collector, lot: Lot, rng: Rng.Rng)
	local wall = rng:Pick(CFG.ShedWalls) :: Color3
	local base, w, d = lot.frame, lot.width, lot.depth
	local h = lot.floors * 14
	solid(P:box("Concrete", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d)), wall)
	P:box("Concrete", base * CFrame.new(0, h + 1, 0), Vector3.new(w + 3, 2, d + 3)).tint = shade(wall, 0.7)
	P:box("SodiumDim", base * CFrame.new(0, h - 5, -d / 2 - 0.2), Vector3.new(w - 12, 2.4, 0.4))
	for index = 1, math.floor(w / 40) do
		local x = (index - 0.5) * 40 - math.floor(w / 40) * 20
		P:box("ConcreteDark", base * CFrame.new(x, 8, -d / 2 - 0.2), Vector3.new(18, 16, 0.5))
	end
end

-- A block of low houses, two rows back to back, a few windows lit.
local function houses(P: Collector, lot: Lot, rng: Rng.Rng)
	local base, w, d = lot.frame, lot.width, lot.depth
	local count = math.floor(w / 58)
	for _, row in { -1, 1 } do
		for index = 1, count do
			if rng:Chance(0.15) then
				continue
			end
			local h = rng:NextInteger(lot.floors - 1, lot.floors + 1) * 10 + rng:Range(0, 4)
			local width, deep = rng:Range(34, 50), d / 2 - rng:Range(8, 16)
			local at = base * CFrame.new(((index - 0.5) / count - 0.5) * w, h / 2, row * d / 4)
			solid(P:box("Concrete", at, Vector3.new(width, h, deep)), rng:Pick(CFG.FlatsWalls) :: Color3)
			if row < 0 and rng:Chance(0.5) then
				local y = h / 2 - rng:Range(6, 9)
				P:box("WarmWindow", at * CFrame.new(0, y, -deep / 2 - 0.1), Vector3.new(width * 0.6, 3, 0.3))
			end
		end
	end
end

-- A school's ball ground: the infield, a hut, floodlight masts.
local function field(P: Collector, lot: Lot)
	local base, w, d = lot.frame, lot.width, lot.depth
	local turned = CFrame.Angles(0, math.pi / 4, 0)
	P:box("Concrete", base * CFrame.new(-w * 0.2, 0.7, d * 0.14) * turned, Vector3.new(62, 0.5, 62)).tint = CFG.Infield
	solid(P:box("Concrete", base * CFrame.new(w * 0.36, 6, d * 0.4), Vector3.new(44, 12, 16)))
	for _, x in { -0.44, 0.1 } do
		P:vcyl("SteelDark", (base * CFrame.new(x * w, 0, -d * 0.46)).Position, 46, 1.4)
		P:box("WhiteLamp", base * CFrame.new(x * w, 46, -d * 0.46), Vector3.new(9, 4, 1))
	end
end

-- An open car park: rows of bays and a hut.
local function parking(P: Collector, lot: Lot, rng: Rng.Rng)
	local base, w, d = lot.frame, lot.width, lot.depth
	for _, z in { -0.3, 0, 0.3 } do
		P:box("Paint", base * CFrame.new(0, 0.62, z * d), Vector3.new(w - 20, 0.1, 0.8))
		-- a line of parked vans and trucks, as one block each
		local x = -w / 2 + 20
		while x < w / 2 - 30 do
			if rng:Chance(0.45) then
				P:box("Concrete", base * CFrame.new(x, 5.4, z * d + 12), Vector3.new(8.6, 10, 22)).tint =
					rng:Pick(CFG.Containers) :: Color3
			end
			x += 27
		end
	end
end

-- Storage tanks in a row.
local function tanks(P: Collector, lot: Lot, rng: Rng.Rng)
	local base, w = lot.frame, lot.width
	local count = math.floor(w / 68)
	local across = rng:Range(50, 60)
	local high = lot.floors * 11
	for index = 1, count do
		local at = base * CFrame.new(((index - 0.5) / count - 0.5) * w, 0, 0)
		P:vcyl("SteelWhite", at.Position, high, across)
		P:vcyl("ConcreteDark", (at * CFrame.new(0, high, 0)).Position, 1.6, across * 0.94)
	end
end

function CityKit.crane(P: Collector, frame: CFrame)
	local deck, top = 118, 190
	for _, x in { -32, 32 } do
		for _, z in { -34, 34 } do
			P:box("CraneRed", frame * CFrame.new(x, deck / 2, z), Vector3.new(5, deck, 5))
		end
		P:box("CraneRed", frame * CFrame.new(x, 48, 0), Vector3.new(4, 5, 68))
		P:box("CraneRed", frame * CFrame.new(x, (deck + top) / 2, -34), Vector3.new(4, top - deck, 4))
	end
	for _, z in { -34, 34 } do
		P:box("CraneRed", frame * CFrame.new(0, deck, z), Vector3.new(68, 7, 5))
	end
	P:box("CraneRed", frame * CFrame.new(0, top, -34), Vector3.new(68, 4, 4))
	for _, x in { -7, 7 } do
		P:box("CraneRed", frame * CFrame.new(x, deck + 6, -62), Vector3.new(3.4, 7, 290))
		P:beamBetween(
			"SteelDark",
			(frame * CFrame.new(x, top, -34)).Position,
			(frame * CFrame.new(x, deck + 9, -196)).Position,
			1.4
		)
		P:beamBetween(
			"SteelDark",
			(frame * CFrame.new(x, top, -34)).Position,
			(frame * CFrame.new(x, deck + 9, 76)).Position,
			1.4
		)
	end
	P:box("ConcreteDark", frame * CFrame.new(0, deck + 16, 56), Vector3.new(24, 16, 34))
	local lamp = P:ball("BeaconRed", (frame * CFrame.new(0, top + 4, -34)).Position, 3)
	lamp.blink = "Beacon"
end

-- Stacks of containers, `rows` deep, the rows along X.
function CityKit.containers(P: Collector, frame: CFrame, rows: number, seed: number)
	local rng = Rng.new(seed)
	for row = 1, rows do
		for column = -3, 3 do
			local high = rng:NextInteger(0, 4)
			for level = 1, high do
				-- 40 ft: 43.5 x 8.7 x 9.2 studs, two side by side as one box
				P:box(
					"Concrete",
					frame * CFrame.new(column * 50, (level - 0.5) * 9.2, (row - 0.5) * 30),
					Vector3.new(43.5, 9, 17.6)
				).tint =
					rng:Pick(CFG.Containers) :: Color3
			end
		end
	end
end

-- A modelled tower; without the meshes the plain building of the same size
-- stands there. The red light belongs to both.
local GROUPS = { "TowerLit", "TowerDim", "TowerDark" }
local function modelled(P: Collector, lot: Lot, rng: Rng.Rng, model: string, mast: Vector3?)
	local first = #P.items + 1
	local roof = block(P, lot, rng)
	for index = first, #P.items do
		P.items[index].blocks = true
	end
	if mast then
		beacon(P, lot.frame * CFrame.new(mast.X, 0, mast.Z), roof, mast.Y - roof)
	end
	local function piece(name: string, look: string): Pieces.Item
		return P:add({ look = look, cframe = lot.frame, size = Vector3.one, mesh = name })
	end
	piece(model .. "Mid", "Concrete").tint = rng:Pick(CFG.ModelWalls) :: Color3
	local turn = rng:NextInteger(0, 2) -- another third of the windows burns
	for index, group in { "A", "B", "C" } do
		piece(model .. "MidLens" .. group, GROUPS[(index + turn) % 3 + 1])
	end
end

-- Every piece of one building.
function CityKit.lot(P: Collector, lot: Lot)
	local rng = Rng.new(lot.seed)
	local spec = CFG.kinds[lot.kind]
	local plot = CFG.plot
	local ground = plot.on[lot.kind] or plot.other
	P:box(
		ground.look,
		lot.frame,
		Vector3.new(lot.width + plot.margin * 2, plot.height * 2, lot.depth + plot.margin * 2)
	).tint =
		ground.tint
	if spec.model then
		modelled(P, lot, rng, spec.model, spec.mast)
	elseif lot.kind == "tower" then
		tower(P, lot, rng, false)
	elseif lot.kind == "step" then
		tower(P, lot, rng, true)
	elseif lot.kind == "flats" then
		flats(P, lot, rng)
	elseif lot.kind == "office" then
		office(P, lot, rng, false)
	elseif lot.kind == "carpark" then
		carpark(P, lot)
	elseif lot.kind == "backLow" then
		office(P, lot, rng, true)
	elseif lot.kind == "shed" then
		shed(P, lot, rng)
	elseif lot.kind == "houses" then
		houses(P, lot, rng)
	elseif lot.kind == "field" then
		field(P, lot)
	elseif lot.kind == "parking" then
		parking(P, lot, rng)
	elseif lot.kind == "tanks" then
		tanks(P, lot, rng)
	else
		back(P, lot, rng)
	end
end

return CityKit
