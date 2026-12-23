--!strict
--[[
	Mirrors — the working mirrors of the player's own car in the cockpit view:
	a RearView on the glass of the inside and both door mirrors (their places
	are measured in Config/CockpitFit). Also makes the reversing camera's
	picture for the centre screen (`Mirrors.camera`).

		local m = Mirrors.new(vehicleId, model, chassis, low)   no glass without a measured car
		Mirrors.step(m, dt)      reads traffic and light by itself
		Mirrors.camera(m, parent) / Mirrors.closeCamera(m) / Mirrors.gap(m, range)
		Mirrors.destroy(m)

	Low graphics: only the inside mirror, at half the rate.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianBuilder = require(Shared.Vehicle.CivilianBuilder)
local CockpitFit = require(Shared.Config.CockpitFit)
local GameConfig = require(Shared.Config.GameConfig)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldData = require(Shared.World.WorldData)

local EnvironmentController = require(script.Parent.Parent.Controllers.EnvironmentController)
local RearScene = require(script.Parent.RearScene)
local RearView = require(script.Parent.RearView)
local TrafficController = require(script.Parent.Parent.Controllers.TrafficController)

local Mirrors = {}

Mirrors.HZ = 24
Mirrors.LOW_HZ = 12
Mirrors.PIXELS = 380 -- per stud of glass: blurry -> raise
Mirrors.LENSES = {
	-- wider than flat glass would show, like the curved glass of real door mirrors
	inner = { yaw = 0, pitch = 2, fov = 11, flank = false },
	left = { yaw = 9, pitch = 3, fov = 24, flank = true },
	right = { yaw = 9, pitch = 3, fov = 24, flank = true },
}
Mirrors.CAMERA = { pitch = 24, fov = 62 } -- the reversing camera over the rear plate

type Mount = { part: Part, gui: SurfaceGui, view: RearView.View }
export type Mirrors = {
	model: Model,
	chassis: BasePart,
	scene: RearScene.Scene,
	mounts: { Mount },
	back: RearView.View?,
	half: number,
	length: number,
	paint: Color3,
	low: boolean,
	timer: number,
	lightTimer: number,
	cars: { RearScene.Car },
}

local function add(m: Mirrors, name: string, fit: { number }, chassisY: number)
	local lens = (Mirrors.LENSES :: any)[name]
	local normal = Vector3.new(fit[4], fit[5], fit[6])
	local right = Vector3.yAxis:Cross(normal).Unit
	local centre = Vector3.new(fit[1], fit[2] - chassisY, fit[3])
	-- the Back face (+Z) lies on the glass, a hair in front of it
	local pose = CFrame.fromMatrix(centre + normal * 0.012, right, normal:Cross(right), normal)
	local part = Instance.new("Part")
	part.Name = "MirrorGlass"
	part.Size = Vector3.new(fit[7], fit[8], 0.01)
	part.Transparency = 1
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
	part.CFrame = m.chassis.CFrame * pose
	local weld = Instance.new("Weld")
	weld.Part0 = m.chassis
	weld.Part1 = part
	weld.C0 = pose
	weld.Parent = part
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Mirror"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Mirrors.PIXELS
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.MaxDistance = 20
	gui.ResetOnSpawn = false
	gui.Adornee = part
	local player = Players.LocalPlayer
	gui.Parent = (player and player:FindFirstChildOfClass("PlayerGui")) or part
	local view = RearView.new(gui, m.scene, {
		from = centre,
		yaw = lens.yaw,
		pitch = lens.pitch,
		fov = lens.fov,
		flank = lens.flank,
	})
	part.Parent = m.model
	table.insert(m.mounts, { part = part, gui = gui, view = view })
end

local shared: RearScene.Scene? = nil

function Mirrors.new(vehicleId: string, model: Model, chassis: BasePart, low: boolean): Mirrors?
	local fit = CockpitFit[vehicleId]
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return nil
	end
	local data = WorldData.get()
	local scene = shared or RearScene.new(data.graph :: any, data.plan.lanes)
	shared = scene
	local layout = Geometry.layout(def.body)
	local body = model:FindFirstChild("Body_door", true)
	local m: Mirrors = {
		model = model,
		chassis = chassis,
		scene = scene,
		mounts = {},
		back = nil,
		half = def.body.width / 2,
		length = def.body.length,
		paint = if body and body:IsA("BasePart") then body.Color else Color3.fromRGB(30, 31, 34),
		low = low,
		timer = math.huge,
		lightTimer = math.huge,
		cars = {},
	}
	for _, name in if low then { "inner" } else { "inner", "left", "right" } do
		if fit and fit[name] then
			add(m, name, fit[name], layout.chassisY)
		end
	end
	return m
end

-- The reversing camera above the rear plate.
function Mirrors.lens(length: number): RearView.Lens
	return {
		from = Vector3.new(0, 1.1, length / 2 + 0.1),
		yaw = 0,
		pitch = Mirrors.CAMERA.pitch,
		fov = Mirrors.CAMERA.fov,
		flank = false,
	}
end

-- Colours of the mirrored sky and light from the lighting shown now.
function Mirrors.lightNow(): RearView.Light
	local look = EnvironmentController.getLighting()
	if EnvironmentController.isCovered() then
		local wall = Color3.fromRGB(88, 92, 86)
		return {
			top = wall,
			horizon = wall,
			ambient = Color3.fromRGB(150, 148, 130),
			sun = Color3.fromRGB(40, 40, 36),
			shade = 0.9,
		}
	end
	local day = look.daylight
	local night = Color3.fromRGB(116, 92, 60) -- sodium light
	return {
		top = look.atmoDecay:Lerp(Color3.new(1, 1, 1), 0.12 * day),
		horizon = look.atmoColor:Lerp(Color3.new(1, 1, 1), 0.2 * day),
		ambient = night:Lerp(look.outdoor, day),
		sun = Color3.fromRGB(70, 54, 34):Lerp(Color3.fromRGB(235, 226, 214), day),
		shade = 0.88,
	}
end

-- Traffic, suspects and other patrol units, as the scene wants them.
local function collect(m: Mirrors)
	local cars = m.cars
	table.clear(cars)
	local origin = m.chassis.CFrame.Position
	local range = RearScene.CAR_RANGE
	local night = EnvironmentController.isNight()
	for _, car in TrafficController.getCars() do
		if (car.cframe.Position - origin).Magnitude < range then
			local look = CivilianBuilder.describe(car.info.body, car.info.color)
			table.insert(cars, {
				cframe = car.cframe,
				size = Vector3.new(look.width, look.height, look.length),
				color = look.paint,
				lights = night or car.flags.headlights == true,
				beacon = nil,
			})
		end
	end
	local blink = os.clock() * 3 % 1 < 0.5
	for _, model in CollectionService:GetTagged(VehicleBuilder.MODEL_TAG) do
		local root = if model:IsA("Model") and model ~= m.model then model.PrimaryPart else nil
		if root and model:GetAttribute("Display") ~= true and (root.CFrame.Position - origin).Magnitude < range then
			local id = model:GetAttribute("CarId")
			local def = if type(id) == "string" then VehicleCatalog.get(id) else nil
			if def then
				local stage = model:GetAttribute(GameConfig.VehicleAttributes.LightStage)
				table.insert(cars, {
					cframe = root.CFrame * CFrame.new(0, -Geometry.layout(def.body).chassisY, 0),
					size = Vector3.new(def.body.width, def.body.height, def.body.length),
					color = Color3.fromRGB(26, 27, 30),
					lights = true,
					beacon = if type(stage) == "number" and stage > 0
						then (if blink then Color3.fromRGB(255, 30, 40) else Color3.fromRGB(40, 90, 255))
						else nil,
				})
			end
		end
	end
end

-- Advances by dt seconds; draws at Mirrors.HZ. Never yields.
function Mirrors.step(m: Mirrors, dt: number)
	m.timer += dt
	m.lightTimer += dt
	if m.timer < 1 / (if m.low then Mirrors.LOW_HZ else Mirrors.HZ) then
		return
	end
	m.timer = 0
	collect(m)
	RearScene.update(m.scene, m.chassis.CFrame, m.cars, m.half, m.length, m.paint)
	local light = nil
	if m.lightTimer > 0.5 then
		m.lightTimer = 0
		light = Mirrors.lightNow()
	end
	local function show(view: RearView.View)
		RearView.draw(view, m.scene)
		if light then
			RearView.light(view, light)
		end
	end
	for _, mount in m.mounts do
		show(mount.view)
	end
	if m.back then
		show(m.back)
	end
end

-- The reversing camera's picture, filling `parent`.
function Mirrors.camera(m: Mirrors, parent: Instance)
	Mirrors.closeCamera(m)
	m.back = RearView.new(parent, m.scene, Mirrors.lens(m.length))
	m.timer, m.lightTimer = math.huge, math.huge
end

function Mirrors.closeCamera(m: Mirrors)
	if m.back then
		m.back.root:Destroy()
		m.back = nil
	end
end

-- Studs from the rear bumper to the nearest car straight behind, nil when
-- nothing is within `range`.
function Mirrors.gap(m: Mirrors, range: number): number?
	local best: number? = nil
	local frame = m.chassis.CFrame
	for _, car in m.cars do
		local at = frame:PointToObjectSpace(car.cframe.Position)
		local gap = at.Z - (m.length + car.size.Z) / 2
		if math.abs(at.X) < m.half + car.size.X / 2 and at.Z > 0 and gap < (best or range) then
			best = math.max(gap, 0)
		end
	end
	return best
end

function Mirrors.destroy(m: Mirrors)
	Mirrors.closeCamera(m)
	for _, mount in m.mounts do
		mount.gui:Destroy()
		mount.part:Destroy()
	end
	table.clear(m.mounts)
end

return Mirrors
