--!strict
--[[
	Instancer — turns dressing Items into Instances on the client, reusing
	pooled parts and cloned car templates (no Instance churn in steady state
	beyond SurfaceGuis, beams and fires, which are few).

		local inst = Instancer.new(folder)
		local built = inst:build(item, night)   -- Built record (part or car model)
		inst:release(built)                     -- back to the pool
		Instancer.applyLook(part, look, lit)    -- Neon glow on / off
		Instancer.itemCost(item)                -- instances an item creates
		inst:detail(origin, radius, limit)      -- mesh cars near the player

	Parked cars are part-built. `Instancer.meshCar` (set by the client,
	CarMesh/ParkedMeshes) makes the mesh version of a template; `detail` swaps
	the nearest cars to it and back again.

	Parts are anchored, never touchable or queryable, and collide only when
	the item says so (parked cars collide through their Body part when the
	generator set item.collide, i.e. DressingConfig.parked.collide).
]]

local CivilianBuilder = require(script.Parent.Parent.Parent.Vehicle.CivilianBuilder)
local CivilianVehicles = require(script.Parent.Parent.Parent.Config.CivilianVehicles)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local Pieces = require(script.Parent.Pieces)
local Signage = require(script.Parent.Signage)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Item = Pieces.Item
type Look = DressingConfig.Look

export type Lamp = {
	part: BasePart,
	on: Color3,
	onMaterial: Enum.Material,
	off: Color3,
	offMaterial: Enum.Material,
	phase: number,
}

export type Built = {
	item: Item,
	instance: Instance,
	part: BasePart?, -- nil for cars
	count: number,
	gui: SurfaceGui?,
	beam: Beam?,
	lamps: { Lamp }?, -- car hazard / police lamps the controller blinks
	carKey: string?,
	facade: boolean?, -- a tagged window grid (untagged on release)
	meshed: boolean?, -- a parked car showing its mesh version
	piece: string?, -- a road kit piece (goes back to its own pool)
}

export type Instancer = {
	parent: Instance,
	alive: number,
	build: (self: Instancer, item: Item, night: boolean) -> Built,
	release: (self: Instancer, built: Built) -> (),
	pooled: (self: Instancer) -> number,
	detail: (self: Instancer, origin: Vector3, radius: number, limit: number) -> number,
}

local Instancer = {}
Instancer.__index = Instancer
-- Mesh version of a parked car's template, nil while there is none (yet).
Instancer.meshCar = nil :: ((plain: Model, spec: Pieces.CarSpec) -> Model?)?
-- Clones of the road kit (client CarMesh/RoadPieces), nil without it.
Instancer.roadPieces = nil :: {
	take: (piece: string, scale: Vector3, cframe: CFrame) -> BasePart,
	give: (piece: string, part: BasePart) -> (),
}?

local LOOKS = DressingConfig.Looks
local PARKED = DressingConfig.parked
local CAR_COST = CivilianBuilder.MAX_INSTANCES -- until a template is built and measured
local BEAM_COST = 3 -- two attachments and the beam
local AMBER = Color3.fromRGB(255, 160, 30)

local templates: { [string]: Model } = {}
local templateCost: { [string]: number } = {}

local function keyOf(spec: Pieces.CarSpec): string
	return `{spec.body}:{spec.color}:{if spec.police then "p" else ""}`
end

-- Instances an item creates when built (part or car, gui, beam, fire).
function Instancer.itemCost(item: Item): number
	if item.car then
		return templateCost[keyOf(item.car)] or CAR_COST
	end
	local cost = 1
	if item.gui then
		cost += Signage.instanceCount(item.gui)
	end
	if item.beam then
		cost += BEAM_COST
	end
	if item.fire then
		cost += 1
	end
	return cost
end

-- Applies a look to a part: lit glows (Neon, glow colour) when the look has one.
function Instancer.applyLook(part: BasePart, look: Look, lit: boolean)
	if lit and look.glow then
		part.Material = Enum.Material.Neon
		part.Color = look.glow
	else
		part.Material = look.material
		part.Color = look.color
	end
end

local function carTemplate(key: string, spec: Pieces.CarSpec): Model
	local template = templates[key]
	if template then
		return template
	end
	local model
	if spec.police then
		model = CivilianBuilder.buildPolice("")
		-- lights are blinked here, not by EmergencyLightsController
		model:RemoveTag(CivilianBuilder.EMERGENCY_TAG)
	else
		local index = CivilianVehicles.indexOf(spec.body) or 1
		model = CivilianBuilder.build(index, spec.color, "")
	end
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceGui") and PARKED.stripPlates then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = false -- Body is switched per item in build()
			d.CanQuery = false
		end
	end
	model.Name = "ParkedCar"
	templates[key] = model
	templateCost[key] = #model:GetDescendants() + 1
	return model
end

-- A new instancer parenting built instances to `parent`.
function Instancer.new(parent: Instance): Instancer
	local self = setmetatable({ parent = parent, alive = 0, _parts = {}, _cars = {}, _parked = {} }, Instancer)
	return (self :: any) :: Instancer
end

local function newPart(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function addBeam(part: BasePart, beamSpec: { length: number, width: number }, night: boolean): Beam
	local A = DressingConfig.Arena
	local a0 = Instance.new("Attachment")
	a0.Name = "BeamStart"
	a0.CFrame = CFrame.new()
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Name = "BeamEnd"
	a1.CFrame = CFrame.new(0, 0, -beamSpec.length)
	a1.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = beamSpec.width * 0.4
	beam.Width1 = beamSpec.width * 2.5
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 2
	beam.Segments = 1
	beam.Color = ColorSequence.new(A.searchlightColor)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, A.searchlightTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Enabled = night
	beam.Parent = part
	return beam
end

local function carLamps(model: Model, spec: Pieces.CarSpec): { Lamp }?
	local lamps: { Lamp } = {}
	if spec.hazards then
		for _, name in { "IndicatorL", "IndicatorR" } do
			local p = model:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				table.insert(lamps, {
					part = p,
					on = AMBER,
					onMaterial = Enum.Material.Neon,
					off = p.Color,
					offMaterial = p.Material,
					phase = 0,
				})
			end
		end
	end
	if spec.police then
		for index, name in { "L1", "R1" } do
			local p = model:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				local on = p:GetAttribute("OnColor")
				local off = p:GetAttribute("OffColor")
				table.insert(lamps, {
					part = p,
					on = if typeof(on) == "Color3" then on else Color3.fromRGB(255, 40, 40),
					onMaterial = Enum.Material.Neon,
					off = if typeof(off) == "Color3" then off else p.Color,
					offMaterial = p.Material,
					phase = (index - 1) * 0.5,
				})
			end
		end
	end
	return if #lamps > 0 then lamps else nil
end

-- Shows a parked car: a pooled or new copy of the template `key`.
local function showCar(self: any, built: Built, key: string, template: () -> Model)
	local item = built.item
	local pool = self._cars[key]
	local model: Model = if pool and #pool > 0 then (table.remove(pool) :: any) :: Model else template():Clone()
	model:PivotTo(item.cframe)
	local body = model:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		body.CanCollide = item.collide == true
	end
	model.Parent = self.parent
	built.instance = model
	built.count = templateCost[key] or CAR_COST
	built.carKey = key
	built.lamps = carLamps(model, item.car :: Pieces.CarSpec)
	self.alive += built.count
end

local function hideCar(self: any, built: Built)
	self.alive -= built.count
	local model = built.instance :: Model
	for _, lamp in built.lamps or {} do
		lamp.part.Color = lamp.off
		lamp.part.Material = lamp.offMaterial
	end
	model.Parent = nil
	local key = built.carKey :: string
	local pool = self._cars[key]
	if not pool then
		pool = {}
		self._cars[key] = pool
	end
	table.insert(pool, model)
end

-- Builds one item under the parent; returns its Built record. Never yields.
function Instancer.build(self: any, item: Item, night: boolean): Built
	local car = item.car
	if car then
		local key = keyOf(car)
		local built: Built = { item = item, instance = nil :: any, count = 0, meshed = false }
		showCar(self, built, key, function()
			return carTemplate(key, car)
		end)
		self._parked[built] = true
		return built
	end
	local piece, source = item.mesh, Instancer.roadPieces
	if piece and source then
		local part = source.take(piece, item.size, item.cframe)
		part.Name = piece
		local lens = LOOKS[item.look]
		if lens and lens.glow then
			Instancer.applyLook(part, lens, night) -- lamp glass: dark by day
		elseif item.tint then
			part.Color = item.tint -- every copy of such a piece brings its own
		end
		part.CanCollide = item.collide == true
		part.CanQuery = item.collide == true
		part.Parent = self.parent
		self.alive += 1
		return { item = item, instance = part, part = part, count = 1, piece = piece }
	end
	local look = LOOKS[item.look] or LOOKS.Concrete
	local part: Part = table.remove(self._parts) or newPart()
	part.Name = item.look
	part.Shape = item.shape or Enum.PartType.Block
	part.Size = item.size
	part.CFrame = item.cframe
	Instancer.applyLook(part, look, night)
	if item.tint then
		part.Color = item.tint
	end
	part.Transparency = look.transparency or 0
	part.Reflectance = look.reflectance or 0
	local collide = item.collide == true
	part.CanCollide = collide
	part.CanQuery = collide
	part.CastShadow = item.shadow == true
	local built: Built = { item = item, instance = part, part = part, count = 1 }
	if item.gui then
		local gui, count = Signage.build(part, item.gui)
		Signage.setNight(gui, night)
		built.gui = gui
		built.count += count
	end
	if item.beam then
		built.beam = addBeam(part, item.beam, night)
		built.count += BEAM_COST
	end
	if item.fire then
		local fire = Instance.new("Fire")
		fire.Size = 9
		fire.Heat = 16
		fire.Color = Color3.fromRGB(255, 150, 50)
		fire.SecondaryColor = Color3.fromRGB(255, 70, 20)
		fire.Enabled = true
		fire.Parent = part
		built.count += 1
	end
	local facade = item.facade
	if facade then
		-- the same contract as the server's tower panels (World/Build/Facades)
		part:SetAttribute("Cols", facade.cols)
		part:SetAttribute("Rows", facade.rows)
		part:SetAttribute("Seed", facade.seed)
		part:SetAttribute("Style", facade.style)
		part:SetAttribute("Frame", facade.frame)
		part:SetAttribute("CatsEye", facade.look)
		part:AddTag(WorldConfig.Facades.tag)
		part:AddTag(WorldConfig.Tags.CatsEye)
		built.facade = true
	end
	part.Parent = self.parent
	self.alive += built.count
	return built
end

-- Returns a built item's instances to the pools (guis, beams, fires are destroyed).
function Instancer.release(self: any, built: Built)
	self.alive -= built.count
	local part = built.part
	if part and built.piece and Instancer.roadPieces then
		Instancer.roadPieces.give(built.piece, part)
		return
	end
	if part then
		if built.count > 1 then
			part:ClearAllChildren()
		end
		part.Parent = nil
		if built.facade then
			part:RemoveTag(WorldConfig.Facades.tag)
			part:RemoveTag(WorldConfig.Tags.CatsEye)
			part:SetAttribute("CatsEye", nil)
		end
		table.insert(self._parts, part)
		return
	end
	self.alive += built.count -- hideCar takes it off
	hideCar(self, built)
	self._parked[built] = nil
end

-- Template of a car's mesh version, nil while the client has none.
local function meshTemplate(spec: Pieces.CarSpec, key: string): Model?
	local hook = Instancer.meshCar
	if not templates[key] and hook then
		local model = hook(carTemplate(keyOf(spec), spec), spec)
		if model then
			templates[key] = model
			templateCost[key] = #model:GetDescendants() + 1
		end
	end
	return templates[key]
end

-- The `limit` nearest parked cars within `radius` of `origin` show their mesh
-- version, all others the simple one. Returns how many are meshes.
function Instancer.detail(self: any, origin: Vector3, radius: number, limit: number): number
	if not Instancer.meshCar then
		return 0
	end
	local near: { { built: Built, distance: number } } = {}
	for built: Built in self._parked do
		local distance = (built.item.cframe.Position - origin).Magnitude
		if distance < radius * (if built.meshed then 1.15 else 1) then
			-- a mesh car gives way only to a clearly nearer one
			table.insert(near, { built = built, distance = if built.meshed then distance * 0.85 else distance })
		elseif built.meshed then
			hideCar(self, built)
			showCar(self, built, keyOf(built.item.car :: any), function()
				return carTemplate(keyOf(built.item.car :: any), built.item.car :: any)
			end)
			built.meshed = false
		end
	end
	table.sort(near, function(a: any, b: any): boolean
		return a.distance < b.distance
	end)
	local shown = 0
	for index, entry in near do
		local built = entry.built
		local spec = built.item.car :: Pieces.CarSpec
		local key = keyOf(spec) .. ":mesh"
		local template = if index <= limit then meshTemplate(spec, key) else nil
		if (template ~= nil) ~= (built.meshed == true) then
			hideCar(self, built)
			local plain = keyOf(spec)
			showCar(self, built, if template then key else plain, function()
				return template or carTemplate(plain, spec)
			end)
			built.meshed = template ~= nil
		end
		if template then
			shown += 1
		end
	end
	return shown
end

-- Parts and cars waiting in the pools.
function Instancer.pooled(self: any): number
	local n = #self._parts
	for _, pool in self._cars do
		n += #pool
	end
	return n
end

return Instancer
