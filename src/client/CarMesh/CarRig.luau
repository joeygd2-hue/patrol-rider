--!strict
--[[
	CarRig — one vehicle model wearing its mesh pack.

		local rig = CarRig.new(model, set, def)
		rig:setLevel("near" | "mid" | "off")
		rig:refresh()     after a loadout change
		rig:setKit(kit)   modelled light bars, push bars, spoilers
		rig:step()        every frame while near (brake calipers)
		rig:destroy()

	Mesh parts are clones of the pack's templates, local to this client,
	non-colliding and massless. They hang on the server's Chassis and wheel
	Hubs by explicit Welds (never WeldConstraints: those would measure the
	offset from wherever the moving car is), so suspension, steering and spin
	come from the existing `Mount` welds. Display cars (garage, menu) are
	anchored: their parts are placed once and follow PivotTo.

	The parts carry the same names, `Skin`, `Panel`, `LampKind` and light
	`Group` attributes as the part-built ones, which PartBuilt hides, so the
	colouring code, EmergencyLightsController and RoadLights treat them alike.
	Accessories of the loadout (light bar, push bar, spoiler, ...) are cloned
	and moved onto the mesh's surface (MeshFit), or swapped for the modelled
	police equipment once its pack is built (`rig:setKit`, Equipment).

	Levels: "near" everything; "mid" without interior, moving parts, discs and
	calipers; "off" shows the part-built car.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Banner = require(Shared.Vehicle.Parts.Banner)
local Colouring = require(Shared.Vehicle.Styles.Colouring)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Kit = require(Shared.Vehicle.Parts.Kit)
local Labels = require(Shared.Vehicle.Parts.Labels)
local Looks = require(Shared.Vehicle.Styles.Looks)
local Motion = require(Shared.Vehicle.Parts.Motion)
local PartRoles = require(Shared.Vehicle.Mesh.PartRoles)
local StyleApply = require(Shared.Vehicle.StyleApply)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Wheels = require(Shared.Vehicle.Parts.Wheels)
local Equipment = require(script.Parent.Equipment)
local MeshFactory = require(script.Parent.MeshFactory)
local MeshFit = require(script.Parent.MeshFit)
local PartBuilt = require(script.Parent.PartBuilt)
local RimSize = require(script.Parent.RimSize)

type Piece = MeshFactory.Piece

type Entry = { part: BasePart, home: Instance, near: boolean, accessory: boolean }
type Wheel = { name: string, hub: BasePart, left: boolean, entry: Entry, piece: Piece }
type Caliper = { weld: Weld, mount: Weld, offset: CFrame }

local CarRig = {}
CarRig.__index = CarRig

CarRig.CONTAINER = "MeshCar"
local FLIP = CFrame.Angles(0, math.pi, 0)
local PLATE_THICKNESS = 0.02

type Fields = {
	model: Model,
	vehicleId: string,
	set: MeshFactory.Set,
	kit: MeshFactory.Set?, -- modelled equipment, nil: simple parts
	chassis: BasePart,
	display: boolean,
	layout: Geometry.Layout,
	level: string,
	container: Model,
	entries: { Entry },
	own: { [Instance]: boolean }, -- mesh parts: never hidden
	hidden: PartBuilt.Hidden,
	calipers: { Caliper },
	wheels: { Wheel }, -- rims and tyres
	rimSize: string, -- VehicleStyle choice they are made for
	toChassis: CFrame, -- build space -> chassis space
}
export type CarRig = typeof(setmetatable({} :: Fields, CarRig))

local function join(rig: CarRig, part: BasePart, to: BasePart, offset: CFrame): Weld?
	part.CFrame = to.CFrame * offset
	if rig.display then
		part.Anchored = true
		return nil
	end
	local weld = Instance.new("Weld")
	weld.Name = "Joint"
	weld.Part0 = to
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	return weld
end

local function add(rig: CarRig, part: BasePart, home: Instance, near: boolean, accessory: boolean?)
	rig.own[part] = true
	table.insert(rig.entries, { part = part, home = home, near = near, accessory = accessory == true })
end

local function addBodyPieces(rig: CarRig)
	local lamps = rig.model:FindFirstChild("Lamps") or rig.container
	for _, piece in rig.set.pieces do
		local group = piece.role.group
		if group == "wheel" then
			continue
		end
		local part = piece.template:Clone()
		local offset = rig.toChassis * CFrame.new(piece.offset)
		local pivot = rig.set.pivots[piece.name]
		if group == "moving" and pivot then
			offset = rig.toChassis * CFrame.new(pivot.position + piece.offset)
			part.CFrame = rig.chassis.CFrame * offset
			if rig.display then
				part.Anchored = true
			else
				local frame = rig.toChassis * Motion.frame(pivot.position, pivot.axis)
				Motion.join(part, rig.chassis, rig.chassis.CFrame * frame)
			end
		else
			join(rig, part, rig.chassis, offset)
		end
		add(rig, part, if group == "lamp" then lamps else rig.container, piece.role.near)
	end
end

local function addWheels(rig: CarRig)
	local wheels = rig.model:FindFirstChild("Wheels")
	if not wheels then
		return
	end
	local byName: { [string]: { Piece } } = {}
	for _, piece in rig.set.pieces do
		if piece.role.group == "wheel" then
			byName[piece.name] = byName[piece.name] or {}
			table.insert(byName[piece.name], piece)
		end
	end
	for _, name in Wheels.ORDER do
		local wheel = wheels:FindFirstChild(name)
		local hub = wheel and wheel:FindFirstChild("Hub")
		if not hub or not hub:IsA("BasePart") then
			continue
		end
		local left, rear = string.sub(name, 2, 2) == "L", string.sub(name, 1, 1) == "R"
		for _, wanted in { "Rim", "Tire", "Disc" } do
			local list = (if rear then byName["Rear" .. wanted] else nil) or byName["Wheel" .. wanted]
			for _, piece in list or {} do
				local part = piece.template:Clone()
				join(rig, part, hub, (if left then FLIP else CFrame.identity) * CFrame.new(piece.offset))
				add(rig, part, rig.container, piece.role.near)
				if wanted ~= "Disc" then
					local entry = rig.entries[#rig.entries]
					table.insert(
						rig.wheels,
						{ name = piece.name, hub = hub, left = left, entry = entry, piece = piece }
					)
				end
			end
		end
		local mount = hub:FindFirstChild("Mount")
		local caliper = if left then "CaliperL" else "Caliper"
		for _, piece in (if rear then byName["Rear" .. caliper] else nil) or byName["Wheel" .. caliper] or {} do
			local part = piece.template:Clone()
			part.Name = "WheelCaliper"
			local offset = CFrame.new(piece.offset)
			local anchor = rig.chassis.CFrame:ToObjectSpace(hub.CFrame).Position
			local weld = join(rig, part, rig.chassis, CFrame.new(anchor) * offset)
			if weld and mount and mount:IsA("Weld") then
				table.insert(rig.calipers, { weld = weld, mount = mount, offset = offset })
			end
			add(rig, part, rig.container, piece.role.near)
		end
	end
end

-- Plates and screens: thin parts whose Front face is the visible side.
local function addQuads(rig: CarRig)
	for name, quad in rig.set.quads do
		local role = PartRoles.get(name) :: PartRoles.Role
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(math.max(quad.width, 0.05), math.max(quad.height, 0.05), PLATE_THICKNESS)
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CastShadow = false
		Kit.makeVisual(part, rig.display)
		part:SetAttribute("Skin", role.skin)
		part:SetAttribute("Face", "Front")
		-- LookVector is the viewing side; sink the part so its face lies on the quad
		join(rig, part, rig.chassis, rig.toChassis * quad.cframe * CFrame.new(0, 0, PLATE_THICKNESS / 2))
		if role.skin == "plate" then
			part.Material = Enum.Material.SmoothPlastic
			local gui = Labels.gui("Gui", Enum.NormalId.Front, "", Color3.fromRGB(24, 34, 80), 90)
			Labels.fit(gui:FindFirstChild("Text") :: TextLabel, Labels.PLATE_CHARS, part.Size.X, part.Size.Y)
			gui.Parent = part
		else
			part.Color = Color3.fromRGB(8, 10, 14)
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0.04
		end
		add(rig, part, rig.container, role.near)
	end
end

-- A rig for `model`, built but not shown yet (call setLevel). Never yields.
function CarRig.new(model: Model, set: MeshFactory.Set, def: VehicleCatalog.VehicleDef): CarRig?
	local chassis = model.PrimaryPart
	if not chassis then
		return nil
	end
	local container = Instance.new("Model")
	container.Name = CarRig.CONTAINER
	local rig = setmetatable(
		{
			model = model,
			vehicleId = def.id,
			set = set,
			kit = nil,
			chassis = chassis,
			display = model:GetAttribute("Display") == true,
			layout = Geometry.layout(def.body),
			level = "off",
			container = container,
			entries = {},
			own = {},
			hidden = {},
			calipers = {},
			wheels = {},
			rimSize = "stock",
			toChassis = CFrame.new(0, -Geometry.chassisCentreHeight(def.body), 0),
		} :: Fields,
		CarRig
	)
	addBodyPieces(rig)
	addWheels(rig)
	addQuads(rig)
	return rig
end

--------------------------------------------------------------------------
-- Loadout
--------------------------------------------------------------------------

local function labelText(gui: Instance?): TextLabel?
	local label = gui and gui:FindFirstChild("Text")
	return if label and label:IsA("TextLabel") then label else nil
end

local function carrier(rig: CarRig, name: string, label: MeshFit.Label): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = label.size
	part.Transparency = 1
	part.CastShadow = false
	Kit.makeVisual(part, rig.display)
	join(rig, part, rig.chassis, rig.toChassis * label.cframe)
	add(rig, part, rig.container, false, true)
	return part
end

-- Copies a hidden text gui onto a mesh carrier.
local function copyText(source: Instance?, to: Instance, face: Enum.NormalId): boolean
	if not source or not source:IsA("SurfaceGui") then
		return false
	end
	local gui = source:Clone()
	gui.Name = "Gui"
	gui.Enabled = true
	gui.Face = face
	gui:SetAttribute("Optional", nil)
	gui.Parent = to
	return true
end

local function guiNamed(rig: CarRig, name: string): Instance?
	local found = PartBuilt.find(rig.hidden, name)
	if found and not found:IsA("SurfaceGui") then
		return found:FindFirstChildWhichIsA("SurfaceGui")
	end
	return found
end

local LIGHT_ATTRIBUTES = { "Side", "Index", "Pos", "Color", "OnColor", "OffColor", "AltColor" }
local CLEAR = Color3.fromRGB(176, 182, 190) -- unlit clear optics
local DOME_TRANSPARENCY = 0.3 -- shows the reflectors inside
local LENS_TRANSPARENCY = 0.8

type Accessory = { part: BasePart, group: any, shadow: boolean, home: Instance, at: CFrame, size: Vector3? }

-- One mesh of the police equipment; a light takes over the attributes of the
-- simple module it replaces.
local function addEquipment(rig: CarRig, entry: Equipment.Placed, from: Accessory?)
	local part = entry.piece.template:Clone()
	part.Size *= entry.scale
	local light = entry.piece.role.group == "light"
	if from then
		part.Name = entry.source or part.Name
		part:SetAttribute("Group", from.group)
		for _, name in LIGHT_ATTRIBUTES do
			part:SetAttribute(name, from.part:GetAttribute(name))
		end
		part.Color = from.part.Color
		part.Transparency = if string.sub(entry.piece.name, 1, 4) == "led."
			then from.part.Transparency
			else DOME_TRANSPARENCY
	elseif light then
		part.Color = CLEAR
	elseif string.sub(entry.piece.name, -5) == ".Lens" then
		part.Transparency = LENS_TRANSPARENCY
	end
	join(rig, part, rig.chassis, rig.toChassis * entry.cframe)
	add(rig, part, if from then from.home else rig.container, false, true)
end

-- Light modules, push bar and spoiler: the modelled equipment, or clones of
-- the simple parts moved onto the mesh.
local function addAccessories(rig: CarRig, look: Looks.Look)
	local chassisInverse = rig.chassis.CFrame:Inverse()
	local toBuild = rig.toChassis:Inverse()
	local lightbar = rig.model:FindFirstChild("Lightbar")
	local found: { [string]: Accessory } = {}
	local sources: { Equipment.Source } = {}
	for source, saved in rig.hidden do
		if not source:IsA("BasePart") or source:GetAttribute("Optional") ~= "accessory" then
			continue
		end
		local group = if type(saved.group) == "string" then saved.group else nil
		local built = toBuild * (chassisInverse * source.CFrame)
		local at = MeshFit.place(saved.name, group, built, source.Size, rig.layout, rig.set.hits, rig.set.empties)
		local size: Vector3? = nil
		if saved.name == Banner.NAME then
			local measured, area = Banner.measured(rig.vehicleId)
			at, size = measured or at, area
		end
		found[saved.name] = {
			part = source,
			group = saved.group,
			shadow = saved.shadow == true,
			home = if lightbar and source.Parent == lightbar then lightbar else rig.container,
			at = at,
			size = size,
		}
		table.insert(sources, { name = saved.name, group = group, at = at, size = source.Size })
	end

	local covered: { [string]: boolean } = {}
	if rig.kit then
		local placed: { Equipment.Placed }
		placed, covered = Equipment.plan(sources, look, rig.layout, rig.set.hits, rig.set.empties, rig.kit)
		for _, entry in placed do
			addEquipment(rig, entry, if entry.source then found[entry.source] else nil)
		end
	end
	for name, entry in found do
		if covered[name] then
			continue
		end
		local part = entry.part:Clone()
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceGui") then
				child.Name = "Gui" -- hidden and renamed on the part-built source
				child.Enabled = true
			else
				child:Destroy()
			end
		end
		part.Name = name
		part.LocalTransparencyModifier = 0
		part.CastShadow = entry.shadow
		part:SetAttribute("Optional", nil)
		part:SetAttribute("Group", entry.group)
		if entry.size then
			part.Size = entry.size
			Banner.fit(part)
		end
		join(rig, part, rig.chassis, rig.toChassis * entry.at)
		add(rig, part, entry.home, false, true)
	end
end

local function dropAccessories(rig: CarRig)
	for index = #rig.entries, 1, -1 do
		local entry = rig.entries[index]
		if entry.accessory then
			table.remove(rig.entries, index)
			rig.own[entry.part] = nil
			entry.part:Destroy()
		end
	end
end

local function place(rig: CarRig)
	for _, entry in rig.entries do
		local shown = rig.level == "near" or (rig.level == "mid" and not entry.near)
		local parent = if shown then entry.home else nil
		if entry.part.Parent ~= parent then
			entry.part.Parent = parent
		end
	end
	rig.container.Parent = if rig.level == "off" then nil else rig.model
end

-- Puts rims and tyres of `choice` on the hubs. Another size than the pack's
-- needs tyres that may still be made: the car is refreshed when they are.
local function applyRims(rig: CarRig, choice: string)
	if choice == rig.rimSize then
		return
	end
	rig.rimSize = choice
	local function put(tyres: RimSize.Tyres)
		for _, wheel in rig.wheels do
			local entry, piece = wheel.entry, wheel.piece
			local scale = Vector3.one
			if string.sub(piece.name, -3) == "Rim" then
				local k = RimSize.of(rig.set, string.sub(piece.name, 1, -4), choice)
				scale = Vector3.new(1, k, k)
			elseif tyres[piece.name] then
				piece = tyres[piece.name][1]
			end
			local part = piece.template:Clone()
			part.Size *= scale
			join(
				rig,
				part,
				wheel.hub,
				(if wheel.left then FLIP else CFrame.identity) * CFrame.new(piece.offset * scale)
			)
			part.Parent = entry.part.Parent
			rig.own[entry.part] = nil
			rig.own[part] = true
			entry.part:Destroy()
			entry.part = part
		end
	end
	if RimSize.INCHES[choice] == 0 then
		put({})
		return
	end
	local later = false
	RimSize.request(rig.set, choice, function(tyres: RimSize.Tyres)
		if rig.rimSize == choice then
			put(tyres)
			if later then
				rig:refresh()
			end
		end
	end)
	later = true
end

-- Applies the model's current `Loadout` attribute: hides what the builder
-- just made, moves accessories, colours everything. Never yields.
function CarRig.refresh(self: CarRig)
	if self.level == "off" then
		return
	end
	dropAccessories(self)
	PartBuilt.hide(self.model, self.hidden, self.own)
	local look = Looks.resolve(Looks.decode(self.model:GetAttribute("Loadout")))
	local style = VehicleStyle.decode(self.model:GetAttribute(StyleApply.ATTRIBUTE))
	addAccessories(self, look)
	applyRims(self, VehicleStyle.value(style, "rimSize"))

	for _, entry in self.entries do
		Colouring.part(entry.part, look)
	end
	StyleApply.recolor(self.model, Looks.decode(self.model:GetAttribute("Loadout")), style)

	for _, name in { "PlateFront", "PlateRear" } do
		local source = labelText(guiNamed(self, name))
		for _, entry in self.entries do
			if entry.part.Name == name then
				local label = labelText(entry.part:FindFirstChildOfClass("SurfaceGui"))
				if source and label then
					label.Text = source.Text
				end
				Colouring.plate(entry.part, look)
			end
		end
	end
	local number = MeshFit.unitNumber(self.layout, self.set.hits, self.set.empties)
	local unit = guiNamed(self, "UnitNumber")
	if number and unit then
		copyText(unit, carrier(self, "UnitNumber", number), number.face)
	end
	for side, name in { [-1] = "DoorL", [1] = "DoorR" } do
		local door = PartBuilt.find(self.hidden, name)
		local markings = door and door:FindFirstChild(PartBuilt.PREFIX .. "Markings")
		local label = MeshFit.marking(self.layout, self.set.hits, side)
		if markings and label then
			local part = carrier(self, "Markings" .. string.sub(name, 5), label)
			copyText(markings, part, label.face)
			local text = labelText(part:FindFirstChild("Gui"))
			if text then
				text.Size = UDim2.fromScale(0.9, 0.8)
				text.Position = UDim2.fromScale(0.5, 0.5)
				Labels.fit(text, #text.Text, math.max(label.size.X, label.size.Z), label.size.Y)
			end
		end
	end
	place(self)
end

-- Hands the rig the built police equipment. Never yields.
function CarRig.setKit(self: CarRig, kit: MeshFactory.Set)
	if self.kit ~= kit then
		self.kit = kit
		self:refresh()
	end
end

-- Shows a level of detail (see header). Never yields.
function CarRig.setLevel(self: CarRig, level: string)
	if self.level == level then
		return
	end
	local before = self.level
	self.level = level
	if level == "off" then
		dropAccessories(self)
		PartBuilt.show(self.hidden)
		place(self)
	elseif before == "off" then
		self:refresh()
		self:step()
	else
		place(self)
	end
end

-- Keeps the brake calipers upright on their hubs. Cheap: up to four welds.
function CarRig.step(self: CarRig)
	if self.level ~= "near" then
		return
	end
	for _, caliper in self.calipers do
		local hub = caliper.mount.C0
		-- the axle turns with the steering but not with the spin
		local right = hub.RightVector
		local back = right:Cross(Vector3.yAxis)
		if back.Magnitude > 1e-3 then
			back = back.Unit
			caliper.weld.C0 = CFrame.fromMatrix(hub.Position, right, back:Cross(right), back) * caliper.offset
		end
	end
end

-- Removes the mesh parts and shows the part-built car.
function CarRig.destroy(self: CarRig)
	self:setLevel("off")
	for _, entry in self.entries do
		entry.part:Destroy()
	end
	table.clear(self.entries)
	table.clear(self.own)
	table.clear(self.calipers)
	table.clear(self.wheels)
	self.container:Destroy()
end

return CarRig
