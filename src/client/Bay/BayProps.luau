--!strict
--[[
	BayProps — the set pieces of the customisation bay's scene (BayScene):
	the big lettering, what lies under the hood and in the trunk, and the
	patrol car up on the lift. All local to this client.

		BayProps.title(folder, spot)
		BayProps.engine(folder, trayCFrame, size); BayProps.trunk(folder, trayCFrame, size)
		BayProps.guest(folder, spot, editedCarId)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldConfig = require(Shared.Config.WorldConfig)
local Log = require(Shared.Core.Log)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Theme = require(UI.Theme)

local make = Components.make
local log = Log.scope("Bay")

local BayProps = {}

BayProps.TITLE = "CUSTOMIZATION"
BayProps.TITLE_DISTANCE = 30 -- studs ahead of the ring: hidden by the car -> raise TITLE_HEIGHT
BayProps.TITLE_HEIGHT = 8.5
BayProps.TITLE_LAYERS = 6 -- depth of the letters: stacked copies, 0.22 studs apart

local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- A small anchored part that touches nothing.
function BayProps.prop(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material
)
	return make("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = material,
		Parent = parent,
	})
end

function BayProps.title(parent: Instance, spot: CFrame)
	local base = spot * CFrame.new(0, BayProps.TITLE_HEIGHT, -BayProps.TITLE_DISTANCE)
	for layer = BayProps.TITLE_LAYERS, 1, -1 do
		local front = layer == 1
		local sheet = BayProps.prop(
			parent,
			"Title",
			base * CFrame.new(0, 0, -(layer - 1) * 0.22),
			Vector3.new(60, 8, 0.05),
			Theme.Color.White,
			SMOOTH
		)
		sheet.Transparency = 1
		local gui = make("SurfaceGui", {
			Name = "Letters",
			Face = Enum.NormalId.Back, -- towards the car
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 14,
			LightInfluence = 0,
			Brightness = if front then 1.3 else 1,
			ZOffset = 0,
		})
		make("TextLabel", {
			Name = "Text",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Text = BayProps.TITLE,
			FontFace = Theme.Font.Block,
			TextSize = 62,
			TextColor3 = if front then Theme.Color.White else rgb(150, 154, 162),
			Parent = gui,
		})
		gui.Parent = sheet
	end
end

-- Engine, intake, battery and strut brace on a dark tray; seen only with the
-- hood up. `cf` is the tray's centre (world), `size` the opening.
function BayProps.engine(parent: Instance, cf: CFrame, size: Vector3)
	local w, l = size.X, size.Z
	local cast, dark = rgb(120, 124, 130), rgb(20, 21, 24)
	BayProps.prop(parent, "EngineTray", cf, Vector3.new(w * 0.94, 0.06, l * 0.92), dark, SMOOTH)
	BayProps.prop(
		parent,
		"EngineBlock",
		cf * CFrame.new(0, 0.2, l * 0.05),
		Vector3.new(w * 0.36, 0.36, l * 0.56),
		cast,
		METAL
	)
	for side = -1, 1, 2 do
		local bank = cf * CFrame.new(side * w * 0.17, 0.36, l * 0.05) * CFrame.Angles(0, 0, -side * 0.35)
		BayProps.prop(parent, "CamCover", bank, Vector3.new(w * 0.15, 0.16, l * 0.54), rgb(176, 26, 30), SMOOTH)
		for coil = 1, 4 do
			local z = (coil - 2.5) * l * 0.12
			BayProps.prop(parent, "Coil", bank * CFrame.new(0, 0.1, z), Vector3.new(0.14, 0.08, 0.2), dark, SMOOTH)
		end
	end
	BayProps.prop(
		parent,
		"Plenum",
		cf * CFrame.new(0, 0.5, l * 0.02),
		Vector3.new(w * 0.16, 0.2, l * 0.5),
		rgb(196, 200, 206),
		METAL
	)
	BayProps.prop(
		parent,
		"IntakePipe",
		cf * CFrame.new(-w * 0.2, 0.42, -l * 0.3) * CFrame.Angles(0, 0.7, 0),
		Vector3.new(w * 0.4, 0.2, 0.24),
		rgb(150, 154, 160),
		METAL
	)
	BayProps.prop(
		parent,
		"AirBox",
		cf * CFrame.new(-w * 0.35, 0.24, -l * 0.26),
		Vector3.new(w * 0.2, 0.4, l * 0.24),
		dark,
		SMOOTH
	)
	BayProps.prop(
		parent,
		"Battery",
		cf * CFrame.new(w * 0.36, 0.2, l * 0.28),
		Vector3.new(w * 0.16, 0.34, l * 0.18),
		dark,
		SMOOTH
	)
	BayProps.prop(
		parent,
		"BatteryTop",
		cf * CFrame.new(w * 0.36, 0.38, l * 0.28),
		Vector3.new(w * 0.15, 0.03, l * 0.17),
		rgb(206, 170, 40),
		SMOOTH
	)
	BayProps.prop(
		parent,
		"Radiator",
		cf * CFrame.new(0, 0.2, -l * 0.42),
		Vector3.new(w * 0.72, 0.34, 0.14),
		rgb(64, 68, 74),
		METAL
	)
	BayProps.prop(
		parent,
		"StrutBrace",
		cf * CFrame.new(0, 0.56, l * 0.24),
		Vector3.new(w * 0.86, 0.09, 0.14),
		rgb(226, 228, 232),
		METAL
	)
end

-- Duty kit in the trunk: cones, medical bag, equipment case.
function BayProps.trunk(parent: Instance, cf: CFrame, size: Vector3)
	local w, l = size.X, size.Z
	BayProps.prop(parent, "TrunkTray", cf, Vector3.new(w * 0.92, 0.06, l * 0.9), rgb(24, 25, 28), Enum.Material.Fabric)
	BayProps.prop(
		parent,
		"EquipmentCase",
		cf * CFrame.new(-w * 0.2, 0.18, 0),
		Vector3.new(w * 0.42, 0.3, l * 0.6),
		rgb(38, 42, 48),
		SMOOTH
	)
	BayProps.prop(
		parent,
		"CaseLatch",
		cf * CFrame.new(-w * 0.2, 0.2, l * 0.31),
		Vector3.new(w * 0.2, 0.1, 0.05),
		rgb(190, 194, 200),
		METAL
	)
	BayProps.prop(
		parent,
		"MedicalBag",
		cf * CFrame.new(w * 0.24, 0.2, -l * 0.1),
		Vector3.new(w * 0.3, 0.34, l * 0.4),
		rgb(176, 26, 30),
		Enum.Material.Fabric
	)
	BayProps.prop(
		parent,
		"MedicalStripe",
		cf * CFrame.new(w * 0.24, 0.38, -l * 0.1),
		Vector3.new(w * 0.3, 0.02, 0.12),
		rgb(236, 238, 242),
		SMOOTH
	)
	for index = 0, 1 do
		local at = cf * CFrame.new(w * (0.14 + index * 0.2), 0.12, l * 0.3)
		BayProps.prop(parent, "ConeBase", at, Vector3.new(0.6, 0.06, 0.6), rgb(240, 104, 24), SMOOTH)
		BayProps.prop(
			parent,
			"ConeTop",
			at * CFrame.new(0, 0.18, 0),
			Vector3.new(0.28, 0.3, 0.28),
			rgb(240, 104, 24),
			SMOOTH
		)
	end
end

-- A patrol car up on the lift, nose to the ring; never the car being edited.
BayProps.GUESTS = { "outrider", "sentinel" }
function BayProps.guest(parent: Instance, spot: CFrame, id: string)
	local guest = if BayProps.GUESTS[1] ~= id then BayProps.GUESTS[1] else BayProps.GUESTS[2]
	local def = VehicleCatalog.get(guest)
	if not def then
		return
	end
	local ok, result = pcall(function(): Model
		return VehicleBuilder.build(def, {}, { display = true } :: any)
	end)
	if not ok then
		log.warn("lift car %s failed: %s", guest, tostring(result))
		return
	end
	local car = result :: Model
	local room = WorldConfig.Hub.bay
	car.Name = "LiftCar"
	car:SetAttribute("Backdrop", true) -- its meshes are built after all others
	car:PivotTo(
		spot
			* CFrame.new(-room.liftX, room.liftRaise + Geometry.layout(def.body).chassisY, 0)
			* CFrame.Angles(0, -math.pi / 2, 0)
	)
	car.Parent = parent
end

return BayProps
