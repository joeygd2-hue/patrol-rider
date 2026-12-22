--!strict
--[[
	CarRig — one vehicle model wearing its mesh pack.

		local rig = CarRig.new(model, set, def)
		rig:setLevel("near" | "mid" | "off")
		rig:refresh()     after a loadout change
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
	and moved onto the mesh's surface (MeshFit).

	Levels: "near" everything; "mid" without interior, moving parts, discs and
	calipers; "off" shows the part-built car.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colouring = require(Shared.Vehicle.Styles.Colouring)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Kit = require(Shared.Vehicle.Parts.Kit)
local Labels = require(Shared.Vehicle.Parts.Labels)
local Looks = require(Shared.Vehicle.Styles.Looks)
local Motion = require(Shared.Vehicle.Parts.Motion)
local PartRoles = require(Shared.Vehicle.Mesh.PartRoles)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Wheels = require(Shared.Vehicle.Parts.Wheels)
local MeshFactory = require(script.Parent.MeshFactory)
local MeshFit = require(script.Parent.MeshFit)
local PartBuilt = require(script.Parent.PartBuilt)

type Piece = MeshFactory.Piece

type Entry = { part: BasePart, home: Instance, near: boolean, accessory: boolean }
type Caliper = { weld: Weld, mount: Weld, offset: CFrame }

local CarRig = {}
CarRig.__index = CarRig

CarRig.CONTAINER = "MeshCar"
local FLIP = CFrame.Angles(0, math.pi, 0)
local PLATE_THICKNESS = 0.02

type Fields = {
	model: Model,
	set: MeshFactory.Set,
	chassis: BasePart,
	display: boolean,
	layout: Geometry.Layout,
	level: string,
	container: Model,
	entries: { Entry },
	own: { [Instance]: boolean }, -- mesh parts: never hidden
	hidden: PartBuilt.Hidden,
	calipers: { Caliper },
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
			Labels.gui("Gui", Enum.NormalId.Front, "", Color3.fromRGB(24, 34, 80), 90).Parent = part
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
			set = set,
			chassis = chassis,
			display = model:GetAttribute("Display") == true,
			layout = Geometry.layout(def.body),
			level = "off",
			container = container,
			entries = {},
			own = {},
			hidden = {},
			calipers = {},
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

-- Light modules, push bar and spoiler: clones moved onto the mesh.
local function addAccessories(rig: CarRig)
	local chassisInverse = rig.chassis.CFrame:Inverse()
	local toBuild = rig.toChassis:Inverse()
	local lightbar = rig.model:FindFirstChild("Lightbar")
	for source, saved in rig.hidden do
		if not source:IsA("BasePart") or source:GetAttribute("Optional") ~= "accessory" then
			continue
		end
		local part = source:Clone()
		for _, child in part:GetChildren() do
			child:Destroy()
		end
		part.Name = saved.name
		part.LocalTransparencyModifier = 0
		part.CastShadow = saved.shadow == true
		part:SetAttribute("Optional", nil)
		part:SetAttribute("Group", saved.group)
		local built = toBuild * (chassisInverse * source.CFrame)
		local at = MeshFit.place(
			saved.name,
			if type(saved.group) == "string" then saved.group else nil,
			built,
			part.Size,
			rig.layout,
			rig.set.hits,
			rig.set.empties
		)
		join(rig, part, rig.chassis, rig.toChassis * at)
		local home = if lightbar and source.Parent == lightbar then lightbar else rig.container
		add(rig, part, home, false, true)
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

-- Applies the model's current `Loadout` attribute: hides what the builder
-- just made, moves accessories, colours everything. Never yields.
function CarRig.refresh(self: CarRig)
	if self.level == "off" then
		return
	end
	dropAccessories(self)
	PartBuilt.hide(self.model, self.hidden, self.own)
	addAccessories(self)

	local look = Looks.resolve(Looks.decode(self.model:GetAttribute("Loadout")))
	for _, entry in self.entries do
		Colouring.part(entry.part, look)
	end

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
			end
		end
	end
	place(self)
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
	self.container:Destroy()
end

return CarRig
