--!strict
--[[
	Decor — small decoration that never collides (cat's eyes, guardrail posts,
	trees, delineators, median glare screens, noise-wall posts), generated
	deterministically from the plan on every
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

	Two versions of the roadside: plain blocks (`blocks = true` kinds) and the
	modelled road kit (kinds with a `mesh`, Build/RoadKit). Every item is
	generated once; `Decor.choose(set, kit)` picks which version the cells
	list. `build` starts with the blocks.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKit = require(script.Parent.RoadKit)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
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
	near: boolean?, -- near layer: built only within Decor.nearRadius of the camera
	mesh: string?, -- a clone of this road kit piece; the item's `size` is its scale
	blocks: boolean?, -- stands in for a kit piece: only without the road kit
}

export type Item = { kind: string, cframe: CFrame, size: Vector3, variant: number }

-- `items` holds the far-layer items first, then the near-layer ones
-- (`farCount` = number of far items); `want` is scratch for DecorController.
export type Cell = {
	key: number,
	cx: number,
	cz: number,
	centre: Vector3,
	all: { Item }, -- both versions, in emission order
	items: { Item },
	farCount: number,
	distance: number,
	want: number,
}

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
local SIDE = WorldConfig.Roadside

-- lobe colours by variant: 1-3 lit crowns, 4-6 shaded undersides
local LOBE_COLORS: { Color3 } = table.clone(V.leavesTop)
for _, color in V.leavesUnder do
	table.insert(LOBE_COLORS, color)
end
-- conifer tips by variant 1-2
local CONIFER_TOP: { Color3 } = V.coniferTop

local KINDS: { [string]: Kind } = {
	GuardrailPost = {
		material = Enum.Material.Metal,
		colors = { F.lipColor },
		near = true,
		blocks = true,
	},
	-- plain trees: trunks and balls (the modelled ones: pack `kit_trees`)
	TreeTrunk = { material = Enum.Material.Wood, colors = { V.trunk }, blocks = true },
	Canopy = {
		material = Enum.Material.LeafyGrass,
		colors = V.leavesNear,
		shape = Enum.PartType.Ball,
		shadow = true,
		blocks = true,
	},
	-- smaller balls around a near canopy: lit crowns and shaded undersides
	CanopyLobe = {
		material = Enum.Material.LeafyGrass,
		colors = LOBE_COLORS,
		shape = Enum.PartType.Ball,
		near = true,
		blocks = true,
	},
	CanopyFar = {
		material = Enum.Material.LeafyGrass,
		colors = V.leavesFar,
		shape = Enum.PartType.Ball,
		blocks = true,
	},
	Conifer = {
		material = Enum.Material.Grass,
		colors = V.conifer,
		shape = Enum.PartType.Ball,
		shadow = true,
		blocks = true,
	},
	ConiferTip = {
		material = Enum.Material.Grass,
		colors = CONIFER_TOP,
		shape = Enum.PartType.Ball,
		near = true,
		blocks = true,
	},
	ConiferFar = { material = Enum.Material.Grass, colors = V.conifer, shape = Enum.PartType.Ball, blocks = true },
	Delineator = { material = Enum.Material.SmoothPlastic, colors = { Color3.fromRGB(226, 226, 220) }, near = true },
	DelineatorCap = { -- reflector: glows like an amber cat's eye at night
		material = Enum.Material.SmoothPlastic,
		colors = { CATS.amber.day },
		tag = WorldConfig.Tags.CatsEye,
		attribute = "CatsEye",
		values = { "amber" },
		near = true,
	},
	CatsEye = {
		material = Enum.Material.SmoothPlastic,
		colors = { CATS.white.day, CATS.amber.day },
		tag = WorldConfig.Tags.CatsEye,
		attribute = "CatsEye",
		values = { "white", "amber" },
		near = true,
	},
	-- anti-glare panels on the median wall (roadside rhythm)
	GlareScreen = { material = Enum.Material.SmoothPlastic, colors = { SIDE.glareColor }, near = true, blocks = true },
	TunnelRib = { material = Enum.Material.Metal, colors = { WorldConfig.Tunnel.ribColor }, near = true, blocks = true },
	-- steel posts on the road face of the noise walls
	NoiseWallPost = { material = Enum.Material.Metal, colors = { SIDE.noiseWallPostColor }, near = true, blocks = true },
}
for piece, look in RoadKitConfig.looks do
	KINDS[RoadKit.kind(piece)] = {
		material = look.material,
		colors = look.tints or { look.color },
		near = look.near,
		shadow = look.shadow,
		mesh = piece,
	}
end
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
local generators: { (Plan, Emit) -> () } = { Roads.decor, Vegetation.decor, RoadKit.decor }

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
				all = {},
				items = {},
				farCount = 0,
				distance = 0,
				want = 0,
			}
			set.cells[key] = cell
		end
		table.insert(cell.all, { kind = kind, cframe = cframe, size = size, variant = variant })
	end
	for _, generator in generators do
		generator(plan, emit)
	end
	Decor.choose(set, false)
	return set
end

-- Lists the items of one version of the roadside in every cell, far-layer
-- items first (stable: emission order kept within each layer), and counts
-- them. Does not yield.
function Decor.choose(set: DecorSet, kit: boolean)
	set.total = 0
	table.clear(set.counts)
	for _, cell in set.cells do
		local far: { Item } = {}
		local near: { Item } = {}
		for _, item in cell.all do
			local kind = KINDS[item.kind]
			if (kind.mesh and not kit) or (kind.blocks and kit) then
				continue
			end
			table.insert(if kind.near then near else far, item)
			set.total += 1
			set.counts[item.kind] = (set.counts[item.kind] or 0) + 1
		end
		cell.farCount = #far
		for _, item in near do
			table.insert(far, item)
		end
		cell.items = far
	end
end

return Decor
