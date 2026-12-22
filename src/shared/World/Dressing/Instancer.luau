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
}

export type Instancer = {
	parent: Instance,
	alive: number,
	build: (self: Instancer, item: Item, night: boolean) -> Built,
	release: (self: Instancer, built: Built) -> (),
	pooled: (self: Instancer) -> number,
}

local Instancer = {}
Instancer.__index = Instancer

local LOOKS = DressingConfig.Looks
local PARKED = DressingConfig.parked
local CAR_COST = CivilianBuilder.MAX_INSTANCES -- until a template is built and measured
local BEAM_COST = 3 -- two attachments and the beam
local AMBER = Color3.fromRGB(255, 160, 30)

local templates: { [string]: Model } = {}
local templateCost: { [string]: number } = {}

-- Instances an item creates when built (part or car, gui, beam, fire).
function Instancer.itemCost(item: Item): number
	if item.car then
		local key = `{item.car.body}:{item.car.color}:{if item.car.police then "p" else ""}`
		return templateCost[key] or CAR_COST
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
	local self = setmetatable({ parent = parent, alive = 0, _parts = {}, _cars = {} }, Instancer)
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

-- Builds one item under the parent; returns its Built record. Never yields.
function Instancer.build(self: any, item: Item, night: boolean): Built
	local car = item.car
	if car then
		local key = `{car.body}:{car.color}:{if car.police then "p" else ""}`
		local pool = self._cars[key]
		local model: Model = if pool and #pool > 0
			then (table.remove(pool) :: any) :: Model
			else carTemplate(key, car):Clone()
		model:PivotTo(item.cframe)
		local body = model:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			body.CanCollide = item.collide == true
		end
		model.Parent = self.parent
		local count = templateCost[key] or CAR_COST
		self.alive += count
		return { item = item, instance = model, count = count, carKey = key, lamps = carLamps(model, car) }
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

-- Parts and cars waiting in the pools.
function Instancer.pooled(self: any): number
	local n = #self._parts
	for _, pool in self._cars do
		n += #pool
	end
	return n
end

return Instancer
