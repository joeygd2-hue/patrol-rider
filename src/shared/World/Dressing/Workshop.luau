--!strict
--[[
	Workshop — the inside of the outfitting bay at headquarters (owner
	recording 2, 60–90 s: steel columns, a ceiling grid of thin white lights,
	two-post lifts, benches along dark clad walls), as a police motor pool:

	  * roof trusses, purlins and the light grid, ducts, hanging work lamps;
	  * six H-columns with yellow guards, clad walls with the patrol stripe;
	  * lift arms and power units, benches, tool boards, drawers, a diagnostic
	    screen, a duty office with its light on;
	  * a wall rack of light bars (one under test, flashing), tyre rack, parts
	    shelves, engine on a stand, cones, drums, floor markings, door guides.

	Client-only and never colliding except the columns. The shell (floor,
	walls, roof, lamps, ring) is the server's: World/Build/Hub; both read
	WorldConfig.Hub.bay. Frame here: origin on the floor in the middle of the
	ring, +Z to the back wall (the car's nose), door at -Z.
]]

local Dressing = require(script.Parent.Dressing)
local Pieces = require(script.Parent.Pieces)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Ctx = Dressing.Ctx
type Collector = Pieces.Collector

local Workshop = {}

local ROOM = WorldConfig.Hub.bay
local HALF = ROOM.width / 2 - 2 -- inner face of the side walls
local BACK = ROOM.back - 2 - ROOM.ringZ -- inner face of the back wall
local DOOR = ROOM.front + 2 - ROOM.ringZ -- inner face of the door wall
local LENGTH, MIDDLE = BACK - DOOR, (BACK + DOOR) / 2
local GRID = ROOM.gridHeight - ROOM.floor
local PI = math.pi

Workshop.KIT = "Workshop"

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function roof(P: Collector, F: CFrame)
	for index = 0, 6 do
		local z = math.min(DOOR + 8 + index * 20, BACK - 1)
		P:box("SteelDark", F * at(0, GRID + 1.7, z), Vector3.new(HALF * 2, 1.4, 0.7))
	end
	for _, x in { -60, -37.5, -12.5, 12.5, 37.5, 60 } do
		P:box("SteelDark", F * at(x, GRID + 0.75, MIDDLE), Vector3.new(0.6, 0.6, LENGTH))
	end
	-- the thin lines between the server's lamps
	for _, x in { -37.5, -12.5, 12.5, 37.5 } do
		P:box("BayNeon", F * at(x, GRID, MIDDLE), Vector3.new(0.25, 0.25, LENGTH - 8))
	end
	for _, z in { -25, 5, 35, 62 } do
		P:box("BayNeon", F * at(0, GRID - 0.2, z), Vector3.new(HALF * 2 - 8, 0.25, 0.25))
	end
	for _, side in { -1, 1 } do
		P:cyl("Steel", F * at(side * 55, GRID + 5, MIDDLE) * CFrame.Angles(0, PI / 2, 0), LENGTH, 3)
	end
	-- lamps on wires over the lifts and the benches
	for _, spot in { at(ROOM.liftX, 0, 0), at(-ROOM.liftX, 0, 0), at(20, 0, 58), at(-20, 0, 58) } do
		local lamp = F * spot * at(0, GRID - 3.4, 0)
		P:box("SteelWhite", lamp * at(0, 0.3, 0), Vector3.new(10, 0.3, 1.3))
		P:box("BayNeon", lamp, Vector3.new(9.6, 0.3, 0.8))
		for _, x in { -4, 4 } do
			P:box("SteelWhite", lamp * at(x, 1.9, 0), Vector3.new(0.12, 3, 0.12))
		end
	end
end

local function columns(P: Collector, F: CFrame)
	for _, side in { -1, 1 } do
		for _, z in { -36, 26, 54 } do
			local foot = F * at(side * 32, 0, z)
			local web = P:box("SteelDark", foot * at(0, GRID / 2 + 0.5, 0), Vector3.new(0.35, GRID + 1, 1.6))
			web.collide = true
			for _, x in { -0.75, 0.75 } do
				P:box("SteelDark", foot * at(x, GRID / 2 + 0.5, 0), Vector3.new(0.3, GRID + 1, 1.8))
			end
			P:box("Steel", foot * at(0, 0.1, 0), Vector3.new(3, 0.2, 3))
			P:box("SafetyYellow", foot * at(0, 2.3, 0), Vector3.new(2, 2.2, 2))
			P:box("Black", foot * at(0, 2.3, 0), Vector3.new(2.04, 0.6, 2.04))
		end
	end
end

local function walls(P: Collector, F: CFrame)
	-- back, then both sides: { frame of the wall face, its length }
	local faces = {
		{ frame = F * at(0, 0, BACK), length = HALF * 2 },
		{ frame = F * at(HALF, 0, MIDDLE) * CFrame.Angles(0, PI / 2, 0), length = LENGTH },
		{ frame = F * at(-HALF, 0, MIDDLE) * CFrame.Angles(0, -PI / 2, 0), length = LENGTH },
	}
	for _, face in faces do
		P:box("MhpNavy", face.frame * at(0, 4.6, -0.15), Vector3.new(face.length, 9.2, 0.3))
		P:box("Paint", face.frame * at(0, 9.7, -0.2), Vector3.new(face.length, 0.8, 0.4))
		P:box("BayBlue", face.frame * at(0, 10.4, -0.2), Vector3.new(face.length, 0.2, 0.3))
		local ribs = math.floor(face.length / 7)
		for index = 0, ribs do
			local x = (index / ribs - 0.5) * (face.length - 1)
			P:box("CladdingRib", face.frame * at(x, 19, -0.15), Vector3.new(0.9, 16.6, 0.3))
		end
	end
	local function words(frame: CFrame, text: string, width: number)
		local panel = P:box("Invisible", frame, Vector3.new(width, 6.4, 0.1))
		panel.gui = {
			face = Enum.NormalId.Front,
			kind = "text",
			text = text,
			ink = Color3.fromRGB(150, 158, 176),
			font = "Michroma",
		}
	end
	words(faces[2].frame * at(MIDDLE - 38, 14.6, -0.4), "HIGHWAY PATROL", 56) -- clear of the lift
	words(faces[3].frame * at(6, 14.6, -0.4), "MOTOR POOL", 48)
	for _, side in { -1, 1 } do -- the piers beside the door
		local pier = F * at(side * (HALF + 32) / 2, 0, DOOR)
		P:box("MhpNavy", pier * at(0, 4.6, 0.15), Vector3.new(HALF - 32, 9.2, 0.3))
		P:box("Paint", pier * at(0, 9.7, 0.2), Vector3.new(HALF - 32, 0.8, 0.4))
		P:box("BayBlue", pier * at(0, 10.4, 0.2), Vector3.new(HALF - 32, 0.2, 0.3))
	end
	-- light columns either side of the title
	for _, x in { -38, 38 } do
		P:box("BayNeon", F * at(x, 16, BACK - 0.5), Vector3.new(0.5, 10, 0.3))
	end
end

-- Arms and guards of a lift; `raised` holds a car (client/Bay/BayScene puts
-- one there while the bay is open).
local function lift(P: Collector, F: CFrame, side: number, raised: boolean)
	local base = F * at(side * ROOM.liftX, 0, 0)
	local post, height = ROOM.liftHalf, if raised then ROOM.liftRaise + 0.6 else 1.1
	for _, z in { -post, post } do
		local inward = -math.sign(z)
		P:box("SteelDark", base * at(0, 0.12, z), Vector3.new(4, 0.24, 4))
		P:box("SafetyYellow", base * at(0, 1.4, z), Vector3.new(1.7, 1, 1.7))
		P:box("AviationRed", base * at(0, height + 0.9, z + inward * 0.9), Vector3.new(2.2, 2.4, 0.7))
		for _, x in { -1, 1 } do
			local from = (base * at(x * 0.8, height, z + inward)).Position
			local to = (base * at(x * 4.4, height, z + inward * 4.4)).Position
			P:beamBetween("AviationRed", from, to, 0.45)
			P:vcyl("Rubber", to - Vector3.new(0, 0.1, 0), 0.5, 1)
		end
	end
	P:box("Steel", base * at(0, 6.2, post + 1.2), Vector3.new(1.4, 2.2, 0.9))
	P:cyl("SteelDark", base * at(0, 8, post + 1.2) * CFrame.Angles(0, 0, PI / 2), 1.6, 0.8)
	-- safety outline on the floor
	for _, x in { -11, 11 } do
		P:box("SafetyYellow", base * at(x, 0.03, 0), Vector3.new(0.4, 0.06, post * 2 + 6))
	end
	for _, z in { -post - 3, post + 3 } do
		P:box("SafetyYellow", base * at(0, 0.03, z), Vector3.new(22.4, 0.06, 0.4))
	end
end

-- Drawer fronts and handles on the server's three red cabinets.
local function cabinets(P: Collector, F: CFrame)
	for index = -1, 1 do
		local face = F * at(index * 30, 0, BACK - 3.55)
		P:box("Steel", face * at(0, 6.15, 1.5), Vector3.new(14.4, 0.3, 3.4))
		for row = 0, 3 do
			local y = 1.3 + row * 1.35
			P:box("Black", face * at(0, y + 0.62, 0), Vector3.new(13.6, 0.08, 0.1))
			for _, x in { -3.5, 3.5 } do
				P:box("Chrome", face * at(x, y + 0.3, -0.08), Vector3.new(4.6, 0.18, 0.2))
			end
		end
		P:box("Black", face * at(0, 3.3, 0), Vector3.new(0.1, 5.2, 0.1))
	end
end

local function bench(P: Collector, F: CFrame, x: number, seed: number)
	local base = F * at(x, 0, BACK - 2.2)
	P:box("Wood", base * at(0, 3.7, 0), Vector3.new(15, 0.4, 3.8))
	P:box("SteelDark", base * at(0, 1.2, 0.3), Vector3.new(14.4, 0.2, 2.8))
	for _, dx in { -7, 7 } do
		P:box("SteelDark", base * at(dx, 1.8, 0), Vector3.new(0.4, 3.6, 3.2))
	end
	-- tool board: a row of spanners by length, a row of pliers and drivers
	P:box("Panel", base * at(0, 8.4, 1.6), Vector3.new(14, 4.6, 0.3))
	for index = 0, 7 do
		local length = 2.4 - index * 0.2
		P:box("Chrome", base * at(-6 + index * 1.05, 10.2 - length / 2, 1.38), Vector3.new(0.3, length, 0.12))
	end
	for index = 0, 4 do
		local look = if (index + seed) % 2 == 0 then "ToolRed" else "SafetyYellow"
		P:box(look, base * at(3 + index * 0.9, 9.6, 1.36), Vector3.new(0.34, 1, 0.2))
		P:box("Steel", base * at(3 + index * 0.9, 8.6, 1.36), Vector3.new(0.14, 1.1, 0.14))
	end
	for index, look in { "SignGreen", "MhpNavy", "SafetyOrange" } do
		P:box(look, base * at(-5.6 + index * 1.7, 4.4, 1), Vector3.new(1.4, 1, 1.4))
	end
end

-- Screen on an arm with a made-up diagnostic page.
local function screen(P: Collector, frame: CFrame, title: string, line: string)
	P:box("Black", frame, Vector3.new(4.6, 2.8, 0.24))
	local face = P:box("Panel", frame * at(0, 0, -0.14), Vector3.new(4.3, 2.5, 0.06))
	face.gui = {
		face = Enum.NormalId.Front,
		kind = "board",
		text = title,
		sub = line,
		ink = Color3.fromRGB(150, 226, 255),
		back = Color3.fromRGB(10, 26, 48),
		font = "Michroma",
	}
	P:box("SteelDark", frame * at(0, -1.9, 0.1), Vector3.new(0.3, 1.2, 0.3))
end

-- Light bars on wall brackets; the middle one is on the test bench.
local function lightBars(P: Collector, F: CFrame)
	local face = F * at(HALF - 0.3, 0, 27) * CFrame.Angles(0, PI / 2, 0)
	P:box("Panel", face * at(0, 6, -0.1), Vector3.new(15, 7.6, 0.3))
	for row = 0, 2 do
		local bar = face * at(0, 3.6 + row * 2.3, -1.2)
		P:box("Black", bar, Vector3.new(12, 0.24, 1.3))
		P:box("Black", bar * at(0, 0.36, 0), Vector3.new(1.4, 0.5, 1.2))
		for index = 0, 5 do
			local x = (index - 2.5) * 1.8 + (if index > 2 then 0.6 else -0.6)
			local lens = P:box(
				if index > 2 then "BayLensBlue" else "BayLensRed",
				bar * at(x, 0.36, 0),
				Vector3.new(1.7, 0.5, 1.2)
			)
			if row == 1 then
				lens.blink = "Police"
				lens.phase = if index > 2 then 0.5 else 0
			end
		end
		for _, x in { -4.6, 4.6 } do
			P:box("Steel", bar * at(x, -0.3, 0.5), Vector3.new(0.3, 0.4, 1.4))
		end
	end
end

local function tyre(P: Collector, frame: CFrame)
	P:cyl("Rubber", frame, 1.1, 3.1)
	P:cyl("Steel", frame, 1.14, 1.9)
	P:cyl("Black", frame, 1.18, 0.6)
end

local function tyreRack(P: Collector, F: CFrame)
	local base = F * at(-HALF + 2.4, 0, -28)
	for _, z in { -9, 9 } do
		for _, x in { -1.2, 1.2 } do
			P:box("SteelWhite", base * at(x, 4.5, z), Vector3.new(0.25, 9, 0.25))
		end
	end
	for row = 0, 1 do
		for _, x in { -0.8, 0.8 } do
			P:box("SteelWhite", base * at(x, 1 + row * 4.2, 0), Vector3.new(0.25, 0.25, 18))
		end
		for index = 0, 4 do
			tyre(P, base * at(0, 2.4 + row * 4.2, (index - 2) * 3.4) * CFrame.Angles(0, PI / 2, 0))
		end
	end
	-- a set waiting beside the lift
	for index = 0, 3 do
		tyre(P, F * at(-34, 0.6 + index * 1.12, -20) * CFrame.Angles(0, 0, PI / 2))
	end
end

local function shelves(P: Collector, F: CFrame)
	local base = F * at(HALF - 2.4, 0, -30)
	for _, z in { -10, 10 } do
		for _, x in { -1.6, 1.6 } do
			P:box("SteelDark", base * at(x, 5, z), Vector3.new(0.3, 10, 0.3))
		end
	end
	local looks = { "ContainerWhite", "ContainerGrey", "MhpNavy", "SafetyOrange", "ContainerBlue" }
	for row = 0, 3 do
		P:box("Steel", base * at(0, 0.6 + row * 2.8, 0), Vector3.new(3.4, 0.2, 20))
		if row < 3 then
			for index = 0, 3 do
				local tall = 1.3 + ((index * 3 + row * 5) % 4) * 0.3
				P:box(
					looks[(index + row * 2) % #looks + 1],
					base * at(0, 0.7 + row * 2.8 + tall / 2, (index - 1.5) * 4.7),
					Vector3.new(2.6, tall, 3.4)
				)
			end
		end
	end
end

local function office(P: Collector, F: CFrame)
	local corner = F * at(HALF - 10, 0, BACK - 12) -- 20 wide, 24 deep
	P:box("SteelWhite", corner * at(0, 10.2, 0), Vector3.new(20, 0.6, 24))
	for _, side in
		{
			{ frame = corner * at(0, 0, -12), length = 20 },
			{ frame = corner * at(-10, 0, 0) * CFrame.Angles(0, PI / 2, 0), length = 24 },
		}
	do
		P:box("CladdingRib", side.frame * at(0, 1.7, 0), Vector3.new(side.length, 3.4, 0.4))
		P:box("OfficeGlass", side.frame * at(0, 6, 0), Vector3.new(side.length, 5.2, 0.2))
		P:box("CladdingRib", side.frame * at(0, 9.2, 0), Vector3.new(side.length, 1.4, 0.4))
		for index = 0, 3 do
			local x = (index / 3 - 0.5) * (side.length - 0.4)
			P:box("SteelDark", side.frame * at(x, 5, 0), Vector3.new(0.4, 10, 0.5))
		end
	end
	P:box("BayWarm", corner * at(0, 9.7, 0), Vector3.new(12, 0.2, 2))
	P:box("OfficeWall", corner * at(0, 5, 11.4), Vector3.new(19, 9, 0.2))
	P:box("OfficeWall", corner * at(9.7, 5, 0), Vector3.new(0.2, 9, 23))
	P:box("SteelDark", corner * at(3, 6.4, 11.2), Vector3.new(6, 3.4, 0.2))
	P:box("Wood", corner * at(0, 3, 4), Vector3.new(12, 0.3, 4))
	screen(P, corner * at(-2, 5, 5), "DISPATCH", "ALL UNITS")
	local sign = P:box("MhpNavy", corner * at(0, 9.2, -12.3), Vector3.new(12, 1.2, 0.2))
	sign.gui = { face = Enum.NormalId.Front, kind = "text", text = "DUTY OFFICE", font = "Michroma" }
end

local function engineStand(P: Collector, F: CFrame)
	local base = F * at(22, 0, 44) * CFrame.Angles(0, 0.5, 0)
	for _, x in { -1.3, 1.3 } do
		P:box("ToolRed", base * at(x, 0.4, 0), Vector3.new(0.4, 0.4, 5))
	end
	P:box("ToolRed", base * at(0, 1.9, 2.2), Vector3.new(0.5, 3.4, 0.5))
	P:box("Steel", base * at(0, 3.4, 0), Vector3.new(1.8, 1.8, 3))
	for _, side in { -1, 1 } do
		P:box("ToolRed", base * at(side * 1.05, 4.5, 0) * CFrame.Angles(0, 0, -side * 0.6), Vector3.new(1, 0.6, 2.9))
	end
	P:box("Chrome", base * at(0, 5, 0), Vector3.new(0.8, 0.6, 2.4))
	P:cyl("SteelDark", base * at(0, 2.9, -1.7) * CFrame.Angles(0, PI / 2, 0), 0.3, 1.4)
end

local function cone(P: Collector, F: CFrame, x: number, z: number)
	local foot = (F * at(x, 0, z)).Position
	P:box("SafetyOrange", CFrame.new(foot + Vector3.new(0, 0.08, 0)), Vector3.new(1.5, 0.16, 1.5))
	P:vcyl("SafetyOrange", foot, 1.1, 0.9)
	P:vcyl("SignWhite", foot + Vector3.new(0, 1.1, 0), 0.5, 0.68)
	P:vcyl("SafetyOrange", foot + Vector3.new(0, 1.6, 0), 0.8, 0.46)
end

local function odds(P: Collector, F: CFrame)
	for index = 0, 3 do
		cone(P, F, -26 - index * 1.9, 46 + (index % 2) * 1.2)
	end
	for index = 0, 2 do
		P:vcyl(
			if index == 1 then "ToolRed" else "HullNavy",
			(F * at(-56 + index * 2.9, 0, 62 - (index % 2) * 1.4)).Position,
			4,
			2.6
		)
	end
	-- air tank, trolley jack, fire extinguishers
	P:cyl("ToolRed", F * at(-57, 2.4, 34) * CFrame.Angles(0, PI / 2, 0), 7, 2.6)
	P:box("SteelDark", F * at(-57, 4.3, 34), Vector3.new(1.8, 1.4, 2.4))
	P:box("ToolRed", F * at(38, 0.5, 22), Vector3.new(1.8, 0.6, 4.4))
	P:beamBetween("Chrome", (F * at(38, 0.7, 24)).Position, (F * at(38, 3.6, 26.4)).Position, 0.2)
	for _, x in { -31, 31 } do
		P:vcyl("AviationRed", (F * at(x, 3.4, 52.4)).Position, 1.6, 0.6)
	end
end

local function floor(P: Collector, F: CFrame)
	-- slab joints and the drain behind the ring
	for _, z in { -40, 24, 44 } do
		P:box("FloorJoint", F * at(0, 0.02, z), Vector3.new(HALF * 2, 0.05, 0.14))
	end
	for _, x in { -21, 21 } do
		P:box("FloorJoint", F * at(x, 0.02, MIDDLE), Vector3.new(0.14, 0.05, LENGTH))
	end
	P:box("SteelDark", F * at(0, 0.03, -26), Vector3.new(38, 0.06, 1.2))
	-- hazard band at the door, bollards, door guides and the rolled-up door
	for index = 0, 9 do
		P:box(
			if index % 2 == 0 then "SafetyYellow" else "Black",
			F * at(-27 + index * 6, 0.03, DOOR - 0.6),
			Vector3.new(6, 0.06, 1.4)
		)
	end
	for _, side in { -1, 1 } do
		P:box("AviationRed", F * at(side * 30.4, 8, DOOR + 0.3), Vector3.new(1.2, 16, 0.8))
		local foot = (F * at(side * 32.6, 0, DOOR + 4)).Position
		P:vcyl("SafetyYellow", foot, 3.6, 1)
		P:vcyl("SignWhite", foot + Vector3.new(0, 2.6, 0), 0.5, 1.06)
	end
	P:cyl("Steel", F * at(0, 17.4, DOOR + 2), 60, 3)
	P:box("SteelWhite", F * at(0, 15.4, DOOR + 0.5), Vector3.new(59, 1.6, 0.3))
end

-- The room as items, `frame` = the middle of the ring on the floor: what gives
-- it its shape, and the fittings (left out on graphicsLow by their radius).
function Workshop.items(frame: CFrame): ({ Pieces.Item }, { Pieces.Item })
	local shape = Pieces.new()
	roof(shape, frame)
	columns(shape, frame)
	walls(shape, frame)
	lift(shape, frame, -1, false)
	lift(shape, frame, 1, true)
	office(shape, frame)
	floor(shape, frame)
	local P = Pieces.new()
	cabinets(P, frame)
	bench(P, frame, 15, 0)
	bench(P, frame, -15, 1)
	bench(P, frame, -48, 0)
	screen(P, frame * at(-19, 5.9, BACK - 2.4), "ECU 01", "SCAN COMPLETE")
	lightBars(P, frame)
	tyreRack(P, frame)
	shelves(P, frame)
	engineStand(P, frame)
	odds(P, frame)
	return shape.items, P.items
end

-- Middle of the ring on the bay floor, nose direction +Z; nil without a hub.
function Workshop.frame(plan: any): CFrame?
	for _, block in plan.blocks do
		if block.kind == "HQ" then
			return CFrame.new(block.center.X, WorldConfig.RoadY, block.center.Z)
				* CFrame.Angles(0, block.rotation, 0)
				* CFrame.new(ROOM.x, ROOM.floor, ROOM.ringZ)
		end
	end
	return nil
end

-- Generator phase. Each half streams as one piece.
function Workshop.generate(ctx: Ctx)
	local frame = Workshop.frame(ctx.plan)
	if frame then
		local shape, fittings = Workshop.items(frame)
		ctx:addTogether("medium", Workshop.KIT, frame.Position, shape)
		ctx:addTogether("small", Workshop.KIT, frame.Position, fittings)
	end
end

return Workshop
