--!strict
--[[
	Equipment — swaps the simple accessory parts of a car for the modelled
	police equipment (pack `kit_equipment`, assets/blender/carkit/equipment.py).

		local placed, covered = Equipment.plan(sources, look, layout, hits, empties, kit)

	`sources` are the car's part-built accessories (light modules, push bar,
	spoiler) with the place MeshFit found for them. The plan says which mesh
	goes where and which sources it replaces; a source that is not covered
	keeps its simple part. A light piece names its source, so the caller copies
	the attributes EmergencyLightsController reads. Pure: builds nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Lightbar = require(Shared.Vehicle.Lightbar)
local Looks = require(Shared.Vehicle.Styles.Looks)
local MeshFactory = require(script.Parent.MeshFactory)
local MeshFit = require(script.Parent.MeshFit)

type Layout = Geometry.Layout
type Piece = MeshFactory.Piece

export type Source = { name: string, group: string?, at: CFrame, size: Vector3 }
export type Placed = { piece: Piece, cframe: CFrame, scale: Vector3, source: string? }

local Equipment = {}

Equipment.PACK = "kit_equipment"

local MM = 280 -- millimetres per stud
-- Design sizes in equipment.py, millimetres
local BAR_WIDTH = 1240
local CAR_WIDTH = 1985 -- the saloon the push bars and spoilers were drawn for
local PUSH_TOP = 860
local TURN = CFrame.Angles(0, math.pi, 0)

local BARS: { [string]: string } = { led = "led", pro = "led", classic = "classic", beacon = "beacon", visor = "visor" }
local PUSH: { [string]: boolean } = { bar = true, guard = true, ram = true }
local SPOILERS: { [string]: boolean } = { lip = true, ducktail = true, wing = true, roof = true }

-- Which way each auxiliary pair shines: turn from "forward", by side (-1 left).
local LAMPS: { { prefix: string, turn: (side: number) -> CFrame, stretch: number } } = {
	{
		prefix = "Grille",
		turn = function(_side: number): CFrame
			return CFrame.identity
		end,
		stretch = 1,
	},
	{
		prefix = "MirrorLight",
		turn = function(side: number): CFrame
			return CFrame.Angles(0, -side * math.pi / 2, 0)
		end,
		stretch = 0.7,
	},
	{
		prefix = "Deck",
		turn = function(_side: number): CFrame
			return TURN
		end,
		stretch = 1.8,
	},
	{
		prefix = "Advisor",
		turn = function(_side: number): CFrame
			return TURN
		end,
		stretch = 2,
	},
	{
		prefix = "Push",
		turn = function(_side: number): CFrame
			return CFrame.identity
		end,
		stretch = 1,
	},
}

-- Pieces of one item by piece name.
local function itemPieces(kit: MeshFactory.Set, item: string): { [string]: Piece }
	local found: { [string]: Piece } = {}
	local prefix = item .. "."
	for _, piece in kit.pieces do
		if string.sub(piece.name, 1, #prefix) == prefix then
			found[string.sub(piece.name, #prefix + 1)] = piece
		end
	end
	return found
end

function Equipment.plan(
	sources: { Source },
	look: Looks.Look,
	g: Layout,
	hits: MeshFit.Hits,
	empties: { [string]: Vector3 },
	kit: MeshFactory.Set
): ({ Placed }, { [string]: boolean })
	local placed: { Placed } = {}
	local covered: { [string]: boolean } = {}
	local byName: { [string]: Source } = {}
	for _, source in sources do
		byName[source.name] = source
	end

	-- Adds an item; light pieces without a source part stay as unlit glass.
	local function put(item: string, origin: CFrame, scale: Vector3, light: ((piece: string) -> string)?): boolean
		local pieces = itemPieces(kit, item)
		if next(pieces) == nil then
			return false
		end
		for name, piece in pieces do
			local source: string? = nil
			if piece.role.group == "light" then
				local wanted = if light then light(name) else name
				if byName[wanted] then
					source = wanted
					covered[wanted] = true
				end
			end
			table.insert(placed, {
				piece = piece,
				cframe = origin * CFrame.new(piece.offset * scale),
				scale = scale,
				source = source,
			})
		end
		return true
	end

	-- roof bar, beacon or visor
	local bar = BARS[look.lightbar]
	local first = byName.L1 or byName.B1
	if bar and first then
		if bar == "visor" then
			local right = byName.R1
			if right then
				local middle = (first.at.Position + right.at.Position) / 2
				put(bar, CFrame.new(middle) * first.at.Rotation, Vector3.one)
			end
		else
			local mount = Lightbar.mount(g)
			local at = MeshFit.place("Housing", nil, mount, Vector3.zero, g, hits, empties)
			local width = if bar == "beacon" then 1 else Lightbar.width(g) * MM / BAR_WIDTH
			if put(bar, at, Vector3.new(width, 1, 1)) then
				covered.Housing = true
			end
		end
	end

	-- push bar: on the ground, its back against the bumper
	local push = byName.PushBar
	local lampY: number?, lampZ: number? = nil, nil
	local wide = math.clamp(g.W * MM / CAR_WIDTH, 0.9, 1.1)
	if push and PUSH[look.pushbar] then
		local z = push.at.Position.Z + push.size.Z / 2 - 0.1
		-- as high as the front edge of the bonnet: never in the driver's view
		local tall = math.clamp(MeshFit.bonnetEdge(g, hits, z) * MM / PUSH_TOP, 0.7, 1.4)
		if put(look.pushbar, CFrame.new(0, 0, z), Vector3.new(wide, tall, 1)) then
			covered.PushBar = true
			lampY, lampZ = 540 / MM * tall, z - 40 / MM
		end
	end

	-- small light heads
	for _, entry in LAMPS do
		for _, side in { -1, 1 } do
			local name = entry.prefix .. (if side < 0 then "L" else "R")
			local source = byName[name]
			if source then
				local p = source.at.Position
				if entry.prefix == "Push" and lampY and lampZ then
					p = Vector3.new(side * 95 / MM, lampY, lampZ)
				end
				put("lamp", CFrame.new(p) * entry.turn(side), Vector3.new(entry.stretch, 1, 1), function(): string
					return name
				end)
			end
		end
	end

	-- spoiler: on the boot edge or the back of the roof
	local spoiler = byName.Spoiler
	if spoiler and SPOILERS[look.spoiler] then
		local onRoof = look.spoiler == "roof"
		local at = if onRoof then hits.roofRear else empties.SpoilerMount or hits.deck
		if at and put(look.spoiler, CFrame.new(0, at.Y, at.Z), Vector3.new(wide, 1, 1)) then
			covered.Spoiler = true
		end
	end
	return placed, covered
end

return Equipment
