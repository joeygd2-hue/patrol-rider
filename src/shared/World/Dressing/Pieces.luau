--!strict
--[[
	Pieces — the data the dressing generators produce (pure: no Instances).

	An Item is one part (or one parked-car model) described by a Look name
	(DressingConfig.Looks), a CFrame and a size, with optional extras: a light
	the controller may attach at night, a SurfaceGui, a blink, a car spec, an
	animation group and, for landmarks, a level of detail.

		local P = Pieces.new()                     -- collector
		P:box("Steel", frame * CFrame.new(0, 5, 0), Vector3.new(1, 10, 1))
		P:cyl("TankWhite", cf, length, diameter)   -- cylinder axis = cframe X
		P:ball(...), P:wedge(...), P:car(...)
		P.items                                    -- { Item }
]]

export type Class = "small" | "medium" | "large" | "skyline"

export type GuiSpec = {
	face: Enum.NormalId,
	kind: string, -- "brand" | "text" | "diamond" | "callbox" | "board"
	brand: number?, -- DressingConfig.Brands index
	text: string?,
	sub: string?,
	ink: Color3?,
	back: Color3?,
	font: string?,
}

export type CarSpec = {
	body: string, -- CivilianVehicles body id
	color: number,
	hazards: boolean?,
	police: boolean?,
}

-- A window grid panel: FacadeController draws it, the night look lights it.
export type FacadeSpec = {
	cols: number,
	rows: number,
	seed: number,
	style: string, -- WorldConfig.Facades.styles key
	look: string, -- WorldConfig.NightLooks key
	frame: Color3, -- mullions and floors
}

export type Item = {
	look: string,
	cframe: CFrame,
	size: Vector3,
	shape: Enum.PartType?,
	collide: boolean?,
	shadow: boolean?,
	light: string?, -- DressingConfig.Lights key
	gui: GuiSpec?,
	blink: string?, -- DressingConfig.Blinks key
	phase: number?,
	car: CarSpec?,
	group: string?, -- landmark animation group
	near: boolean?, -- landmark detail piece (built within landmarkNear only)
	beam: { length: number, width: number }?, -- searchlight beam along the part's LookVector
	fire: boolean?, -- a built-in Fire effect on this part (near only)
	tint: Color3?, -- colour in place of the look's (looks without a glow only)
	facade: FacadeSpec?,
	mesh: string?, -- a road kit piece (RoadKitConfig); `size` is its scale, only with the kit
	blocks: boolean?, -- stands in for road kit pieces: only without the kit
}

export type Collector = {
	items: { Item },
	near: boolean, -- pieces added now are landmark detail
	group: string?, -- pieces added now belong to this animation group
	add: (self: Collector, item: Item) -> Item,
	box: (self: Collector, look: string, cframe: CFrame, size: Vector3) -> Item,
	cyl: (self: Collector, look: string, cframe: CFrame, length: number, diameter: number) -> Item,
	vcyl: (self: Collector, look: string, base: Vector3, height: number, diameter: number) -> Item,
	ball: (self: Collector, look: string, position: Vector3, diameter: number) -> Item,
	wedge: (self: Collector, look: string, cframe: CFrame, size: Vector3) -> Item,
	beamBetween: (self: Collector, look: string, a: Vector3, b: Vector3, thickness: number) -> Item,
	car: (self: Collector, spec: CarSpec, cframe: CFrame) -> Item,
}

local Pieces = {}
Pieces.__index = Pieces

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- cylinder X axis -> world Y

-- A new empty collector.
function Pieces.new(): Collector
	local self = setmetatable({ items = {}, near = false, group = nil }, Pieces)
	return (self :: any) :: Collector
end

-- Appends an item (stamping the current near flag and group). Returns it.
function Pieces.add(self: any, item: Item): Item
	if self.near then
		item.near = true
	end
	if self.group and not item.group then
		item.group = self.group
	end
	table.insert(self.items, item)
	return item
end

-- The items to show: with the modelled road kit, or the plain blocks.
function Pieces.version(items: { Item }, kit: boolean): { Item }
	local result: { Item } = {}
	for _, item in items do
		if (kit and not item.blocks) or (not kit and not item.mesh) then
			table.insert(result, item)
		end
	end
	return result
end

-- A block part.
function Pieces.box(self: any, look: string, cframe: CFrame, size: Vector3): Item
	return self:add({ look = look, cframe = cframe, size = size })
end

-- A cylinder whose axis is the cframe's X axis.
function Pieces.cyl(self: any, look: string, cframe: CFrame, length: number, diameter: number): Item
	return self:add({
		look = look,
		cframe = cframe,
		size = Vector3.new(length, diameter, diameter),
		shape = Enum.PartType.Cylinder,
	})
end

-- An upright cylinder standing on `base`.
function Pieces.vcyl(self: any, look: string, base: Vector3, height: number, diameter: number): Item
	return self:cyl(look, CFrame.new(base + Vector3.new(0, height / 2, 0)) * UPRIGHT, height, diameter)
end

-- A ball.
function Pieces.ball(self: any, look: string, position: Vector3, diameter: number): Item
	return self:add({
		look = look,
		cframe = CFrame.new(position),
		size = Vector3.new(diameter, diameter, diameter),
		shape = Enum.PartType.Ball,
	})
end

-- A wedge: thin edge at the cframe's -Z, full height at +Z (the sloped face
-- looks toward -Z and up), as CivilianBuilder's windscreens use it.
function Pieces.wedge(self: any, look: string, cframe: CFrame, size: Vector3): Item
	return self:add({ look = look, cframe = cframe, size = size, shape = Enum.PartType.Wedge })
end

-- A square bar from a to b (struts, braces, guy wires).
function Pieces.beamBetween(self: any, look: string, a: Vector3, b: Vector3, thickness: number): Item
	local length = (b - a).Magnitude
	local up = if math.abs((b - a).Unit.Y) > 0.99 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	return self:box(look, CFrame.lookAt((a + b) / 2, b, up), Vector3.new(thickness, thickness, length))
end

-- A parked or broken-down car model (CivilianBuilder body), pivot on the
-- ground at the footprint centre, LookVector forward.
function Pieces.car(self: any, spec: CarSpec, cframe: CFrame): Item
	return self:add({ look = "Black", cframe = cframe, size = Vector3.new(7, 5, 18), car = spec })
end

-- The axis-aligned half extents of an item's oriented box in world space.
function Pieces.halfExtents(item: Item): Vector3
	local cf, half = item.cframe, item.size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return Vector3.new(
		math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
		math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
		math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	)
end

return Pieces
