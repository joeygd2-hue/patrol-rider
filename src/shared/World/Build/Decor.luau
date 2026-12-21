--!strict
--[[
	Decor — small decoration that never collides (cat's eyes, guardrail posts,
	trees, delineators), generated deterministically from the plan on every
	client and grouped into square cells so DecorController can build only
	the cells near the camera. The server never builds any of it, which keeps
	the replicated world under its part budget.

		local set = Decor.build(plan)          -- pure; identical on every client
		set.cells[key].items                   -- { kind, cframe, size, variant }
		set.counts.CatsEye, set.total

	Each kind names a material, a colour per variant and optionally a part
	shape, a CollectionService tag and an attribute whose value per variant
	tells the client how to restyle it (EnvironmentController lights tagged
	cat's eyes at night).
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Roads = require(script.Parent.Roads)
local Vegetation = require(script.Parent.Vegetation)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan

export type Kind = {
	material: Enum.Material,
	colors: { Color3 }, -- by variant
	shape: Enum.PartType?,
	shadow: boolean?,
	tag: string?,
	attribute: string?,
	values: { string }?, -- attribute value by variant
}

export type Item = { kind: string, cframe: CFrame, size: Vector3, variant: number }

export type Cell = { key: number, cx: number, cz: number, centre: Vector3, items: { Item }, distance: number }

export type DecorSet = {
	cellSize: number,
	cells: { [number]: Cell },
	total: number,
	counts: { [string]: number },
}

export type Emit = (kind: string, cframe: CFrame, size: Vector3, variant: number) -> ()

local Decor = {}

local CATS = WorldConfig.CatsEyes

local F = WorldConfig.Furniture
local V = WorldConfig.Vegetation

local KINDS: { [string]: Kind } = {
	GuardrailPost = {
		material = Enum.Material.Metal,
		colors = { F.lipColor },
	},
	TreeTrunk = { material = Enum.Material.Wood, colors = { V.trunk } },
	Canopy = { material = Enum.Material.LeafyGrass, colors = V.leavesNear, shape = Enum.PartType.Ball, shadow = true },
	CanopyFar = { material = Enum.Material.LeafyGrass, colors = V.leavesFar, shape = Enum.PartType.Ball },
	Conifer = { material = Enum.Material.Grass, colors = V.conifer, shape = Enum.PartType.Ball, shadow = true },
	ConiferFar = { material = Enum.Material.Grass, colors = V.conifer, shape = Enum.PartType.Ball },
	Delineator = { material = Enum.Material.SmoothPlastic, colors = { Color3.fromRGB(226, 226, 220) } },
	DelineatorCap = { -- reflector: glows like an amber cat's eye at night
		material = Enum.Material.SmoothPlastic,
		colors = { CATS.amber.day },
		tag = WorldConfig.Tags.CatsEye,
		attribute = "CatsEye",
		values = { "amber" },
	},
	CatsEye = {
		material = Enum.Material.SmoothPlastic,
		colors = { CATS.white.day, CATS.amber.day },
		tag = WorldConfig.Tags.CatsEye,
		attribute = "CatsEye",
		values = { "white", "amber" },
	},
}
Decor.KINDS = KINDS

-- Cell key for cell coordinates (cx, cz); unique for |c| < 32768.
function Decor.key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

-- Registers (or replaces) a decoration kind. Call before Decor.build.
function Decor.defineKind(name: string, kind: Kind)
	KINDS[name] = kind
end

-- Generators run by Decor.build, in order: each calls emit for its items.
local generators: { (Plan, Emit) -> () } = { Roads.decor, Vegetation.decor }

-- Adds a generator (e.g. vegetation) to Decor.build. Call at require time of
-- the generator's owner, before Decor.build.
function Decor.addGenerator(generator: (Plan, Emit) -> ())
	table.insert(generators, generator)
end

-- Every decoration item of the plan, grouped into cells. Pure.
function Decor.build(plan: Plan): DecorSet
	local cellSize = WorldConfig.Decor.cellSize
	local set: DecorSet = { cellSize = cellSize, cells = {}, total = 0, counts = {} }
	local function emit(kind: string, cframe: CFrame, size: Vector3, variant: number)
		local p = cframe.Position
		local cx, cz = math.floor(p.X / cellSize), math.floor(p.Z / cellSize)
		local key = Decor.key(cx, cz)
		local cell = set.cells[key]
		if not cell then
			cell = {
				key = key,
				cx = cx,
				cz = cz,
				centre = Vector3.new((cx + 0.5) * cellSize, 0, (cz + 0.5) * cellSize),
				items = {},
				distance = 0,
			}
			set.cells[key] = cell
		end
		table.insert(cell.items, { kind = kind, cframe = cframe, size = size, variant = variant })
		set.total += 1
		set.counts[kind] = (set.counts[kind] or 0) + 1
	end
	for _, generator in generators do
		generator(plan, emit)
	end
	return set
end

return Decor
