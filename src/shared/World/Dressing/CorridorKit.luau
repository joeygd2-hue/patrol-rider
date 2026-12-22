--!strict
--[[
	CorridorKit — dressing pieces for the city along the Beltway
	(World/Build/Corridor decides where): towers with full window grids, old
	apartment blocks, offices, car parks, a taller second row, and raised
	roads on flared pillars or crossbeams.

		CorridorKit.lot(P, lot)        -- pieces of one building
		CorridorKit.deck(P, deck)      -- pieces of one raised road
		CorridorKit.generate(ctx)      -- Dressing phase (class "skyline")

	Window grids are single panels carrying a `facade` spec: Instancer tags
	them like the server's tower panels, so FacadeController draws their grid
	and the night look switches them on. A building costs 4 to 13 parts.
]]

local Clearance = require(script.Parent.Clearance)
local Corridor = require(script.Parent.Parent.Build.Corridor)
local CorridorConfig = require(script.Parent.Parent.Parent.Config.CorridorConfig)
local Dressing = require(script.Parent.Dressing)
local Pieces = require(script.Parent.Pieces)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Collector = Pieces.Collector
type Lot = Corridor.Lot

local CFG = CorridorConfig
local FLOOR = WorldConfig.Buildings.floor
local F = WorldConfig.Facades
local UP = Vector3.new(0, 1, 0)

local CorridorKit = {}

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
		for index, face in { "front", "left", "right" } do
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
	for index, face in { "front", "left", "right" } do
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
	for index, face in { "front", "left", "right" } do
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

local function back(P: Collector, lot: Lot, rng: Rng.Rng)
	local wall = rng:Pick(CFG.TowerWalls) :: Color3
	local base, w, d = lot.frame, lot.width, lot.depth
	local h = lot.floors * FLOOR + 6
	local look = rng:PickWeighted({ "facadeWhite", "facadeCool", "facadeWarm" }, { 4, 4, 3 }) :: string
	P:box("Concrete", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d)).tint = wall
	for index, face in { "front", "left", "right" } do
		windows(P, base, w, d, face, 2 * FLOOR, lot.floors - 2, "strips", look, lot.seed + index, shade(wall, 0.8))
	end
	beacon(P, base, h, if rng:Chance(0.5) then 34 else 0)
end

-- Every piece of one building.
function CorridorKit.lot(P: Collector, lot: Lot)
	local rng = Rng.new(lot.seed)
	if lot.kind == "tower" then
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
	else
		back(P, lot, rng)
	end
end

-- A plain part of a raised road, shown only without the modelled one.
local function plain(item: Pieces.Item): Pieces.Item
	item.blocks = true
	return item
end

-- A road kit piece, stretched by `scale`.
local function modelled(P: Collector, piece: string, cframe: CFrame, scale: Vector3): Pieces.Item
	return P:add({ look = "DeckConcrete", cframe = cframe, size = scale, mesh = piece })
end

-- Tangent of half the turn between two pieces of a deck, seen from above.
local function halfTurn(a: Vector3, b: Vector3, c: Vector3?): number
	if not c then
		return 0
	end
	local d0, d1 = b - a, c - b
	local turn = math.atan2(d0.X * d1.Z - d0.Z * d1.X, d0.X * d1.X + d0.Z * d1.Z)
	return math.tan(math.abs(turn) / 2)
end

-- The deck between two stations: box spans with parapets and a handrail.
local function spans(P: Collector, a: Vector3, b: Vector3, before: number, after: number)
	local K = RoadKitConfig.deck
	local direction = (b - a).Unit
	-- reach past the joints so the outer edge of a bend stays closed
	local first, last = -before * K.width / 2, (b - a).Magnitude + after * K.width / 2
	local count = math.max(1, math.round((last - first) / K.span))
	local each = (last - first) / count
	for index = 1, count do
		local p = a + direction * (first + (index - 0.5) * each)
		local item = modelled(
			P,
			"DeckSpan",
			CFrame.lookAt(p, p + direction),
			Vector3.new(1, 1, (each + RoadKitConfig.overlap) / K.span)
		)
		if index % 2 == 1 then
			item.light = "DeckUnder"
		end
	end
end

-- Pillar from the ground at `foot` up to `top`, `width` x `depth` studs.
local function pillar(
	P: Collector,
	foot: Vector3,
	direction: Vector3,
	top: number,
	width: number,
	depth: number,
	base: boolean
)
	local K = RoadKitConfig.deck
	local frame = CFrame.lookAt(foot, foot + direction)
	local scale = Vector3.new(width / K.shaft.X, top / K.shaft.Y, depth / K.shaft.Z)
	solid(modelled(P, "DeckPierShaft", frame * CFrame.new(0, top, 0), scale))
	if base then
		modelled(P, "DeckPierBase", frame, Vector3.new(scale.X, 1, scale.Z))
	end
end

-- Every piece of one raised road.
function CorridorKit.deck(P: Collector, deck: Corridor.Deck)
	local D = CFG.Deck
	local K = RoadKitConfig.deck
	local stations = deck.stations
	for index = 2, #stations do
		local a, b = stations[index - 1].position, stations[index].position
		local length = (b - a).Magnitude
		local frame = CFrame.lookAt((a + b) / 2, b)
		-- slab with parapets, then the narrower box girder under it
		plain(
			solid(
				P:box(
					"DeckConcrete",
					frame * CFrame.new(0, 3 - D.thick / 2, 0),
					Vector3.new(D.width, D.thick, length + 3)
				)
			)
		)
		local girder = plain(
			solid(
				P:box(
					"DeckConcrete",
					frame * CFrame.new(0, 3 - D.thick - D.girder / 2, 0),
					Vector3.new(D.girderWidth, D.girder, length + 2)
				)
			)
		)
		girder.light = "DeckUnder"
		local before = if index > 2 then halfTurn(stations[index - 2].position, a, b) else 0
		local after = if stations[index + 1] then halfTurn(a, b, stations[index + 1].position) else 0
		spans(P, a, b, before, after)
	end
	for _, bent in deck.bents do
		local under = bent.position.Y + 3 - D.thick - D.girder
		local soffit = bent.position.Y - K.soffit
		local columns = bent.columns
		if #columns == 1 then
			-- column flaring out to the girder, capped toward the deck centre
			local foot = columns[1]
			local frame = CFrame.lookAt(foot, foot + bent.direction)
			local lean = frame:PointToObjectSpace(Vector3.new(bent.position.X, 0, bent.position.Z)).X
			local neck = under - 11
			local simple = math.abs(lean) <= K.lean -- else the blocks stay
			local function add(item: Pieces.Item)
				solid(item)
				if simple then
					plain(item)
				end
			end
			add(P:box("DeckConcrete", frame * CFrame.new(0, neck / 2, 0), Vector3.new(D.column.X, neck, D.column.Z)))
			add(
				P:box(
					"DeckConcrete",
					frame * CFrame.new(lean / 2, neck + 5.5, 0),
					Vector3.new(D.column.X, 11, D.column.Z)
				)
			)
			for _, side in { -1, 1 } do
				-- wedge: vertical face on the column, slope outward and down
				local x = lean / 2 + side * (D.column.X / 2 + 4)
				local turned = CFrame.lookAt(Vector3.zero, Vector3.new(side, 0, 0))
				local cf = frame * CFrame.new(x, neck + 5.5, 0) * turned * CFrame.Angles(0, 0, math.pi)
				local wedge = P:wedge("DeckConcrete", cf, Vector3.new(D.column.Z, 11, 8))
				if simple then
					plain(wedge)
				end
			end
			if simple then
				-- the shaft runs up to the girder; the head reaches from its far
				-- side to the far edge of the girder
				pillar(P, foot, bent.direction, soffit, D.column.X, D.column.Z, true)
				local reach = K.cap.X / 2
				local near = math.max(reach - math.abs(lean), D.column.X / 2)
				local width = math.abs(lean) + reach + near
				local middle = (math.abs(lean) + reach - near) / 2 * (if lean < 0 then -1 else 1)
				modelled(P, "DeckPierCap", frame * CFrame.new(middle, soffit, 0), Vector3.new(width / K.cap.X, 1, 1.02))
			end
		else
			for index, foot in columns do
				local frame = CFrame.lookAt(foot, foot + bent.direction)
				plain(
					solid(
						P:box("DeckConcrete", frame * CFrame.new(0, (under - 6) / 2, 0), Vector3.new(6, under - 6, 8))
					)
				)
				pillar(P, foot, bent.direction, under - 5.5, 6, 8, not (bent.median and index == #columns))
			end
			-- crossbeam up to the modelled girder's soffit (a little higher than the plain one)
			local high = soffit - (under - 6)
			local a = Vector3.new(columns[1].X, under - 6 + high / 2, columns[1].Z)
			local b = Vector3.new(columns[2].X, under - 6 + high / 2, columns[2].Z)
			local beam = CFrame.lookAt((a + b) / 2, b, UP)
			solid(P:box("DeckConcrete", beam, Vector3.new(9, high, (b - a).Magnitude + 9)))
		end
	end
	-- lamps on the deck
	local travelled = D.lampEvery / 2
	local walked = 0
	for index = 2, #stations do
		local a, b = stations[index - 1].position, stations[index].position
		local length = (b - a).Magnitude
		while travelled <= walked + length do
			local p = a + (b - a) * ((travelled - walked) / length)
			P:vcyl("SteelDark", p, D.lampHeight, 0.9)
			P:box(
				"SodiumLamp",
				CFrame.lookAt(p, p + (b - a)) * CFrame.new(0, D.lampHeight, 0),
				Vector3.new(9, 0.7, 1.6)
			)
			travelled += D.lampEvery
		end
		walked += length
	end
end

-- Barrier and arrow board across the far side of a T junction.
function CorridorKit.roadEnd(P: Collector, stop: Corridor.RoadEnd)
	local E = CFG.RoadEnds
	local y = WorldConfig.RoadY
	solid(
		P:box(
			"DeckConcrete",
			stop.frame * CFrame.new(0, y + E.wall.Y / 2, 2),
			Vector3.new(stop.half * 2, E.wall.Y, E.wall.X)
		)
	)
	for _, side in { -1, 1 } do
		P:vcyl("SteelDark", (stop.frame * CFrame.new(side * E.board.X * 0.35, y, 3.4)).Position, 9, 0.5)
	end
	local board = P:box("SafetyYellow", stop.frame * CFrame.new(0, y + 9, 3), E.board)
	board.gui = { face = Enum.NormalId.Front, kind = "text", text = "<<   >>", ink = Color3.fromRGB(16, 16, 16) }
end

-- Dressing phase: everything along the Beltway that landmarks leave room for.
function CorridorKit.generate(ctx: Dressing.Ctx)
	local layout = Corridor.layout(ctx.plan)
	local clearance = ctx.clearance
	for _, deck in layout.decks do
		local P = Pieces.new()
		CorridorKit.deck(P, deck)
		ctx:addAll("skyline", "RaisedRoads", P.items)
		for index = 2, #deck.stations do
			local a, b = deck.stations[index - 1].position, deck.stations[index].position
			local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
			clearance:claimRect(CFrame.lookAt((fa + fb) / 2, fb), CFG.Deck.width / 2, (fb - fa).Magnitude / 2)
		end
	end
	for _, stop in layout.ends do
		local P = Pieces.new()
		CorridorKit.roadEnd(P, stop)
		ctx:addTogether("skyline", "RoadEnds", stop.frame.Position, P.items)
	end
	for _, lot in layout.lots do
		if clearance:rectFree(lot.frame, lot.width / 2, lot.depth / 2, Clearance.DRESSING) then
			local P = Pieces.new()
			CorridorKit.lot(P, lot)
			-- the whole building streams as one: every piece joins the cell of its lot
			ctx:addTogether("skyline", "Corridor", lot.frame.Position, P.items)
			clearance:claimRect(lot.frame, lot.width / 2 + 4, lot.depth / 2 + 4)
		end
	end
end

return CorridorKit
