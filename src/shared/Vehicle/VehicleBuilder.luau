--!strict
--[[
	VehicleBuilder — builds a player vehicle Model from a catalog entry
	(ARCHITECTURE §6.2).

	Model contract:
	  * PrimaryPart `Chassis`: the only collidable, mass-bearing part
	    (invisible, RootPriority 127, centre = centre of mass); pivot at its
	    centre, LookVector = vehicle forward (-Z).
	  * `DriveSeat` (VehicleSeat, invisible, welded), absent in display builds.
	  * `Body` (panels, interior, ClusterScreen, DashScreen, plates on the
	    fascias, UnitNumber on the roof), `Wheels` (FL FR RL RR, Hub + Mount
	    rig, see Parts/Wheels), `Lightbar` (light modules, see Lightbar),
	    `Lamps` (twelve named lamps, see Parts/Lamps).
	  * Every other part: CanCollide/CanQuery/CanTouch false, Massless,
	    welded; ModelStreamingMode Atomic.
	  * Instance budget (ARCHITECTURE §9): <= INSTANCE_BUDGET instances per
	    drivable car, joints included. The core body and the loadout's
	    accessories always fit; optional details fill what is left in
	    DETAIL_ORDER, so raising the budget adds detail automatically.

	Attributes written here: BodySource ("parts" | "mesh"), Display,
	LightbarMount (CFrame, chassis space), LightPattern, LightScheme,
	LightbarKind, SirenSet, HornSound, DashTheme, Setup, TireSmoke,
	AmbientColor. Gameplay attributes (GameConfig.VehicleAttributes) are the
	server's business.
]]

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Types = require(Shared.Types)
local Kit = require(script.Parent.Parts.Kit)
local Geometry = require(script.Parent.Parts.Geometry)
local Exterior = require(script.Parent.Parts.Exterior)
local Interior = require(script.Parent.Parts.Interior)
local Lamps = require(script.Parent.Parts.Lamps)
local Wheels = require(script.Parent.Parts.Wheels)
local Labels = require(script.Parent.Parts.Labels)
local Accessories = require(script.Parent.Parts.Accessories)
local MeshBody = require(script.Parent.Parts.MeshBody)
local Lightbar = require(script.Parent.Lightbar)
local Looks = require(script.Parent.Styles.Looks)

type VehicleDef = VehicleCatalog.VehicleDef

export type BuildOptions = { plate: string?, unit: string?, display: boolean? }
export type WheelAnchors = { FL: Vector3, FR: Vector3, RL: Vector3, RR: Vector3 }

local VehicleBuilder = {}

VehicleBuilder.INSTANCE_BUDGET = 220
VehicleBuilder.ROOT_PRIORITY = 127

-- Optional details, most valuable first (names from Exterior/Interior.details).
VehicleBuilder.DETAIL_ORDER = {
	"Grille",
	"Hood",
	"Mirrors",
	"PassengerSeat",
	"Trunk",
	"RoofRails",
	"Scoop",
	"Intakes",
	"Bumpers",
	"Console",
	"Exhaust",
	"BPillars",
	"DoorCards",
	"RearBench",
	"SideSkirts",
	"InteriorMirror",
	"AmbientStrip",
	"APillars",
	"Antenna",
}

local Names = GameConfig.VehicleParts
local BLACK = Color3.fromRGB(22, 23, 26)
local log = Log.scope("VehicleBuilder")
local warned: { [string]: boolean } = {}

local detailsByName: { [string]: Exterior.Detail } = {}
for _, list in { Exterior.details, Interior.details } do
	for _, detail in list do
		detailsByName[detail.name] = detail
	end
end

-- Wheel centre positions in chassis-part space at static ride height.
function VehicleBuilder.wheelAnchors(def: VehicleDef): WheelAnchors
	return Geometry.wheelAnchors(def.body)
end

local function newGroup(parent: Instance, name: string): Model
	local group = Instance.new("Model")
	group.Name = name
	group.Parent = parent
	return group
end

local function newChassis(def: VehicleDef, display: boolean): Part
	local body = def.body
	local chassis = Instance.new("Part")
	chassis.Name = Names.Root
	chassis.Size = Vector3.new(body.width, body.height - body.rideHeight, body.length)
	chassis.CFrame = CFrame.new(0, Geometry.chassisCentreHeight(body), 0)
	chassis.Transparency = 1
	chassis.CastShadow = false
	chassis.Color = Color3.fromRGB(235, 236, 240)
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.Anchored = display
	chassis.CanCollide = true
	chassis.Massless = false
	chassis.RootPriority = VehicleBuilder.ROOT_PRIORITY
	chassis.CollisionGroup = GameConfig.CollisionGroups.Vehicle
	return chassis
end

local function newSeat(model: Model, chassis: BasePart, g: Geometry.Layout, hip: Vector3?)
	local seat = Instance.new("VehicleSeat")
	seat.Name = Names.Seat
	seat.Size = Vector3.new(1.8, 0.4, 1.8)
	seat.Transparency = 1
	seat.CastShadow = false
	seat.CanCollide = false
	seat.CanTouch = true -- characters sit by touching the seat
	seat.Massless = true
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
	-- The SeatWeld holds the character a fixed height above the seat top, so
	-- the seat sits as low as the occupant's head needs (Geometry.layout,
	-- VehicleLooks.Occupant); a mesh body's SeatDriver empty may not be higher.
	seat.CFrame = if hip
		then CFrame.new(hip.X, math.min(hip.Y, g.seatPartTop) - 0.2, hip.Z)
		else CFrame.new(g.seatX, g.seatPartTop - 0.2, g.seatZ)
	seat.Parent = model
	Kit.weld(seat, chassis)
end

-- Builds an unparented vehicle Model (see header). Never yields.
function VehicleBuilder.build(def: VehicleDef, loadout: Types.Loadout, options: BuildOptions?): Model
	local display = options ~= nil and options.display == true
	local plateText = (options and options.plate) or "MHP 000"
	local unitText = (options and options.unit) or GameConfig.DepartmentShort

	local model = Instance.new("Model")
	model.Name = def.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local chassis = newChassis(def, display)
	chassis.Parent = model
	model.PrimaryPart = chassis

	local g = Geometry.layout(def.body)
	local body = newGroup(model, Names.Body)
	local wheels = newGroup(model, Names.Wheels)
	newGroup(model, Names.Lightbar)
	local lamps = newGroup(model, Names.Lamps)
	local kit = Kit.new(chassis, display)

	-- lightbar over the front half of the roof (chassis space)
	local mount = CFrame.new(0, g.H - g.chassisY, g.wsTop + (g.rgTop - g.wsTop) * 0.35)
	local hip: Vector3? = nil
	local source = "parts"
	local template = MeshBody.find("vehicles", def.id)
	if template then
		local ok, problems, info = MeshBody.validate(template, def.body)
		if ok and info then
			MeshBody.build(template :: Model, info, kit, chassis, body, lamps, wheels, g.chassisY, plateText)
			source = "mesh"
			hip = info.empties.SeatDriver
			local top = info.empties.LightbarMount
			if top then
				mount = CFrame.new(top.X, top.Y - g.chassisY, top.Z)
			end
			-- unit number on a transparent carrier just behind the lightbar
			local carrier = Kit.part(
				kit,
				body,
				"UnitNumber",
				Vector3.new(1.6, 0.05, 0.9),
				CFrame.new(0, g.chassisY, 0) * mount * CFrame.new(0, 0.03, 1.4),
				Color3.new(1, 1, 1),
				Enum.Material.SmoothPlastic,
				{ transparency = 1, shadow = false }
			)
			local gui = Labels.gui("Gui", Enum.NormalId.Top, unitText, Color3.fromRGB(16, 16, 18), 400)
			gui.Parent = carrier
		elseif not warned[def.id] then
			warned[def.id] = true
			log.warn(
				"mesh model for %s is invalid, using the part-built body: %s",
				def.id,
				table.concat(problems, "; ")
			)
		end
	end
	if source == "parts" then
		Exterior.core(kit, body, g)
		Interior.core(kit, body, g)
		Lamps.build(kit, lamps, g)
		Wheels.rig(
			kit,
			wheels,
			chassis,
			VehicleBuilder.wheelAnchors(def) :: any,
			Wheels.partVisual(def.body.wheelRadius, def.body.wheelWidth)
		)
		Labels.build(body, g, plateText, unitText)
	end
	if not display then
		newSeat(model, chassis, g, hip)
	end

	model:SetAttribute("BodySource", source)
	model:SetAttribute("Display", display)
	model:SetAttribute("LightbarMount", mount)

	VehicleBuilder.applyLoadout(model, def, loadout)
	return model
end

-- Instances the model costs as a drivable car (joints included). Never yields.
function VehicleBuilder.countInstances(model: Model): number
	return Kit.drivableCount(model, model:GetAttribute("Display") == true)
end

local function removeOptional(model: Model)
	local doomed: { Instance } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:GetAttribute("Optional") ~= nil then
			table.insert(doomed, descendant)
		end
	end
	for _, instance in doomed do
		instance:Destroy()
	end
end

local function addDetails(model: Model, kit: Kit.Kit, body: Instance, g: Geometry.Layout, display: boolean)
	local free = VehicleBuilder.INSTANCE_BUDGET - Kit.drivableCount(model, display)
	for _, name in VehicleBuilder.DETAIL_ORDER do
		local detail = detailsByName[name]
		local cost = detail.parts * 2
		if cost <= free and (detail.when == nil or detail.when(g)) then
			detail.build(kit, body, g)
			free -= cost
		end
	end
end

local function colorPart(part: BasePart, look: Looks.Look)
	local skin = part:GetAttribute("Skin")
	if skin == "paint" then
		local panel = part:GetAttribute("Panel") :: string? or "body"
		local source = look.livery[panel] or "primary"
		part.Color = if source == "secondary" then look.secondary elseif source == "black" then BLACK else look.paint
		part.Material = Looks.material(look.paintMaterial, Enum.Material.SmoothPlastic)
		part.Reflectance = look.paintReflectance
	elseif skin == "glass" then
		part.Color = look.glass
		part.Transparency = look.glassTransparency
	elseif skin == "rim" then
		part.Color = look.rim
		part.Material = Looks.material(look.rimMaterial, Enum.Material.Metal)
		part.Reflectance = look.rimReflectance
		local tire = part.Parent and part.Parent:FindFirstChild("Tire")
		if tire and tire:IsA("BasePart") then
			local d = tire.Size.Y * look.rimRatio
			part.Size = Vector3.new(part.Size.X, d, d)
		end
	elseif skin == "tire" then
		part.Color = look.tire
	elseif skin == "seat" then
		part.Color = look.seat
		part.Material = Looks.material(look.seatMaterial, Enum.Material.Leather)
	elseif skin == "dash" then
		part.Color = look.dash
	elseif skin == "interior" then
		part.Color = look.interior
	elseif skin == "wheel" then
		part.Color = look.wheel
	elseif skin == "ambient" then
		part.Color = look.ambient
	end
end

local function colorPlates(model: Model, look: Looks.Look)
	for _, name in { "PlateFront", "PlateRear" } do
		local carrier = model:FindFirstChild(name, true)
		local gui = carrier
			and (if carrier:IsA("SurfaceGui") then carrier else carrier:FindFirstChildOfClass("SurfaceGui"))
		local label = gui and gui:FindFirstChild("Text")
		if label and label:IsA("TextLabel") then
			label.TextColor3 = look.plateInk
			if label.BackgroundTransparency < 1 then
				label.BackgroundColor3 = look.plate
			end
		end
		if carrier and carrier:IsA("BasePart") then
			carrier.Color = look.plate
		end
	end
end

-- Applies every visual loadout item to a built model: rebuilds accessories
-- and details, recolours panels, writes the light/siren/setup attributes.
-- Safe on a deployed car (positions follow the chassis). Never yields.
function VehicleBuilder.applyLoadout(model: Model, def: VehicleDef, loadout: Types.Loadout)
	local chassis = model.PrimaryPart
	if not chassis then
		return
	end
	local look = Looks.resolve(loadout)
	local display = model:GetAttribute("Display") == true
	local g = Geometry.layout(def.body)
	local origin = chassis.CFrame * CFrame.new(0, -g.chassisY, 0)
	local kit = Kit.new(chassis, display, origin)
	local body = model:FindFirstChild(Names.Body) :: Instance
	local lightbar = model:FindFirstChild(Names.Lightbar) :: Instance
	local isParts = model:GetAttribute("BodySource") ~= "mesh"

	removeOptional(model)

	local mountAttr = model:GetAttribute("LightbarMount")
	local mount = if typeof(mountAttr) == "CFrame" then mountAttr else CFrame.new(0, g.H - g.chassisY, 0)
	-- the mount is stored in chassis space; Lightbar.build wants build space
	Lightbar.build(kit, lightbar, look.lightbar, CFrame.new(0, g.chassisY, 0) * mount, g, look.scheme)
	Lightbar.buildAux(kit, lightbar, look.aux, g, look.scheme)
	if table.find(def.slots, "pushbar") then
		Accessories.pushbar(kit, body, look.pushbar, g)
	end
	Accessories.spoiler(kit, body, look.spoiler, g)
	if isParts then
		Accessories.markings(body, look.markings, look.markingColor)
		addDetails(model, kit, body, g, display)
	end

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			colorPart(descendant, look)
		end
	end
	colorPlates(model, look)

	model:SetAttribute("LightbarKind", look.lightbar)
	model:SetAttribute("LightScheme", look.scheme)
	model:SetAttribute("LightPattern", look.pattern)
	model:SetAttribute("SirenSet", look.siren)
	model:SetAttribute("HornSound", look.horn)
	model:SetAttribute("DashTheme", look.dashTheme)
	model:SetAttribute("Setup", look.setup)
	model:SetAttribute("TireSmoke", look.tireSmoke)
	model:SetAttribute("AmbientColor", look.ambient)
end

-- Sets the text of a named text carrier ("PlateFront", "PlateRear",
-- "UnitNumber"). Returns false when the model has no such carrier.
function VehicleBuilder.setText(model: Model, name: string, text: string): boolean
	return Labels.setText(model, name, text)
end

-- Lamp part names every drivable car exposes in its `Lamps` model.
VehicleBuilder.LAMP_NAMES = Lamps.NAMES

return VehicleBuilder
