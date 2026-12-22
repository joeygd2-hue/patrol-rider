--!strict
--[[
	Dressing — the client-only world dressing of Meridian City (landmarks,
	district kits, billboards, parked cars, roadside life), generated from the
	plan on every client (pure, deterministic) and grouped so that
	DressingController builds only what is near the camera:

	  * cells (DressingConfig.cellSize) hold small / medium / large items, each
	    class with its own build radius;
	  * landmarks are whole set pieces with far (silhouette) and near
	    (detail) pieces and optional animation groups.

		local set = Dressing.build(plan)             -- everything at once (tests)
		local b = Dressing.builder(plan)             -- one phase per step() call
		repeat until b:step()                        -- (controller: one per frame)
		set.cells[key].medium, set.landmarks, set.counts

	The server never builds any of it (its part budget is full).
]]

local Clearance = require(script.Parent.Clearance)
local Pieces = require(script.Parent.Pieces)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)

type Plan = PlanTypes.Plan
type Item = Pieces.Item
export type Class = Pieces.Class

export type Anim = {
	group: string,
	kind: "spin" | "orbit", -- spin: rigid rotation; orbit: position only (gondolas stay level)
	pivot: CFrame, -- rotation about this frame's X axis
	rpm: number,
}

export type Landmark = {
	id: string,
	name: string,
	recipe: string,
	centre: Vector3,
	radius: number,
	items: { Item },
	anims: { Anim },
	farCount: number,
	nearCount: number,
}

export type Cell = {
	key: number,
	cx: number,
	cz: number,
	centre: Vector3,
	small: { Item },
	medium: { Item },
	large: { Item },
	skyline: { Item }, -- whole buildings and raised roads beside the Beltway
	distance: number,
}

export type DressingSet = {
	cellSize: number,
	cells: { [number]: Cell },
	landmarks: { Landmark },
	counts: { [string]: number }, -- items per kit
	total: number,
	clearance: Clearance.Clearance,
}

export type Ctx = {
	plan: Plan,
	set: DressingSet,
	clearance: Clearance.Clearance,
	rng: (self: Ctx, label: string) -> Rng.Rng,
	add: (self: Ctx, class: Class, kit: string, item: Item) -> (),
	addAll: (self: Ctx, class: Class, kit: string, items: { Item }) -> (),
	-- every item into the cell that contains `at` (a building streams as one)
	addTogether: (self: Ctx, class: Class, kit: string, at: Vector3, items: { Item }) -> (),
	addLandmark: (self: Ctx, landmark: Landmark) -> (),
}

export type Generator = (ctx: Ctx) -> ()

export type Builder = {
	set: DressingSet,
	phase: number,
	step: (self: Builder) -> boolean,
}

local Dressing = {}

-- Cell key for cell coordinates; unique for |c| < 32768.
function Dressing.key(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

local function newCtx(plan: Plan, set: DressingSet): Ctx
	local size = set.cellSize
	local ctx = {
		plan = plan,
		set = set,
		clearance = set.clearance,
	}
	function ctx.rng(_self: Ctx, label: string): Rng.Rng
		return Rng.new(plan.seed * 31 + 977):Fork(label)
	end
	local function put(class: Class, kit: string, p: Vector3, item: Item)
		local cx, cz = math.floor(p.X / size), math.floor(p.Z / size)
		local key = Dressing.key(cx, cz)
		local cell = set.cells[key]
		if not cell then
			cell = {
				key = key,
				cx = cx,
				cz = cz,
				centre = Vector3.new((cx + 0.5) * size, 0, (cz + 0.5) * size),
				small = {},
				medium = {},
				large = {},
				skyline = {},
				distance = 0,
			}
			set.cells[key] = cell
		end
		table.insert((cell :: any)[class], item)
		set.counts[kit] = (set.counts[kit] or 0) + 1
		set.total += 1
	end
	function ctx.add(_self: Ctx, class: Class, kit: string, item: Item)
		put(class, kit, item.cframe.Position, item)
	end
	function ctx.addTogether(_self: Ctx, class: Class, kit: string, at: Vector3, items: { Item })
		for _, item in items do
			put(class, kit, at, item)
		end
	end
	function ctx.addAll(self: Ctx, class: Class, kit: string, items: { Item })
		for _, item in items do
			self:add(class, kit, item)
		end
	end
	function ctx.addLandmark(_self: Ctx, landmark: Landmark)
		table.insert(set.landmarks, landmark)
		set.counts.Landmarks = (set.counts.Landmarks or 0) + #landmark.items
		set.total += #landmark.items
	end
	return (ctx :: any) :: Ctx
end

-- Generator phases, run in this order by every builder. Registered at
-- require time of Dressing/Generators (kept out of this module to avoid a
-- require cycle).
local phases: { Generator } = {}

-- Appends a generator phase. Call at require time, before any build.
function Dressing.addPhase(generator: Generator)
	table.insert(phases, generator)
end

-- Number of phases a builder runs (after the clearance phase).
function Dressing.phaseCount(): number
	return #phases
end

local BuilderMethods = {}
BuilderMethods.__index = BuilderMethods

-- Runs the next phase; true when the set is complete. Does not yield.
function BuilderMethods.step(self: any): boolean
	if self.phase > #phases then
		return true
	end
	if self.phase == 0 then
		self.set.clearance = Clearance.new(self.plan, self.trees)
		self.ctx = newCtx(self.plan, self.set)
	else
		phases[self.phase](self.ctx)
	end
	self.phase += 1
	return self.phase > #phases
end

-- An incremental builder for `plan`: one phase per step() call. `trees`
-- (client decor trunk positions) keeps dressing off them.
function Dressing.builder(plan: Plan, trees: { Vector3 }?): Builder
	local set: DressingSet = {
		cellSize = DressingConfig.cellSize,
		cells = {},
		landmarks = {},
		counts = {},
		total = 0,
		clearance = (nil :: any) :: Clearance.Clearance, -- filled by the first step
	}
	local self = setmetatable({ plan = plan, trees = trees, set = set, phase = 0, ctx = nil }, BuilderMethods)
	return (self :: any) :: Builder
end

-- The complete dressing set for `plan`. Pure; does not yield.
function Dressing.build(plan: Plan, trees: { Vector3 }?): DressingSet
	local builder = Dressing.builder(plan, trees)
	while not builder:step() do
	end
	return builder.set
end

return Dressing
