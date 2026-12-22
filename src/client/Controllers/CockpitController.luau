--!strict
--[[
	CockpitController — working cockpits.

	Own car: instrument cluster (needles with inertia, rev limiter flutter,
	start-up sweep, odometer, tell-tales), police console with its pages
	(radar, map, radio, plates, reversing camera) on the centre screen, working
	mirrors, steering wheel, lever, pedals and 3D needles, the driver's hands,
	and what the cockpit camera needs (own head hidden, windows cleared).
	Other cars closer than CockpitConfig.DISTANCE: only the steering wheel.

	Works on whichever body is shown (part-built, uploaded, mesh pack): parts
	are found by name and looked up again when they change. Reads the drive
	state, RadarController and vehicle attributes; decides nothing and sends
	nothing. All of it is local to this client.

	The gauges are drawn only while someone can read them: in the cockpit
	view, or with the camera closer than DRAW_DISTANCE.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Instruments = require(Shared.Vehicle.Cockpit.Instruments)
local Lever = require(Shared.Vehicle.Cockpit.Lever)
local Log = require(Shared.Core.Log)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleLooks = require(Shared.Config.VehicleLooks)

local Cockpit = script.Parent.Parent.Cockpit
local Arms = require(Cockpit.Arms)
local Cluster = require(Cockpit.Cluster)
local CockpitCamera = require(Cockpit.CockpitCamera)
local Console = require(Cockpit.Console)
local Draw = require(Cockpit.Draw)
local Hands = require(Cockpit.Hands)
local Mirrors = require(Cockpit.Mirrors)
local MovingParts = require(Cockpit.MovingParts)
local ScreenFeed = require(Cockpit.ScreenFeed)
local Windscreen = require(Cockpit.Windscreen)
local PartBuilt = require(script.Parent.Parent.CarMesh.PartBuilt)
local AudioController = require(script.Parent.AudioController)
local EnvironmentController = require(script.Parent.EnvironmentController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local CockpitController = { Priority = 55 }

CockpitController.DRAW_DISTANCE = 14 -- studs from the camera to the car centre
CockpitController.GAP_RANGE = 40 -- studs the reversing camera warns about
CockpitController.CHECK_INTERVAL = 0.25 -- seconds between looks for changed parts and near cars
local BINDING = "PatrolriderCockpit"
local SWEEP = CockpitConfig.Needles.dialSweep
local Attr = GameConfig.VehicleAttributes
local HIGH_BEAM_MPH = VehicleLooks.Lights.head.highFromMph

local log = Log.scope("Cockpit")

type Own = {
	model: Model,
	root: BasePart,
	kit: CockpitConfig.Kit,
	def: VehicleCatalog.VehicleDef,
	gauges: Instruments.State,
	odometer: number?,
	lever: Lever.Lever,
	rig: MovingParts.Rig,
	hands: Hands.Hands?,
	cluster: Cluster.View?,
	clusterPart: BasePart?,
	console: Console.View?,
	consolePart: BasePart?,
	theme: string,
	lamps: { [string]: BasePart },
	drawn: boolean, -- drawing failed once: leave the screens alone
	inside: boolean, -- cockpit view dressing applied
	fades: { BasePart },
	arms: Arms.Arms?, -- cockpit view only
	glass: Windscreen.View?, -- rain and wipers, cockpit view only
	strokes: number,
	mirrors: Mirrors.Mirrors?, -- cockpit view only
	reflects: boolean, -- false once the mirrors failed: leave them alone
	reversing: boolean,
	input: Instruments.Input,
	extra: Cluster.Extra,
	info: Console.Info,
}

local own: Own? = nil
local others: { [Model]: MovingParts.Rig } = {}
local checkTimer = 0
local page = "radar" -- of the centre screen; kept while the player changes cars

local function kitOf(def: VehicleCatalog.VehicleDef): CockpitConfig.Kit
	return CockpitConfig.get(def.id, def.body.style, def.tier)
end

local function partNamed(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("BasePart") then found else nil
end

--------------------------------------------------------------------------
-- Screens
--------------------------------------------------------------------------

local function dropScreens(o: Own)
	if o.cluster then
		Cluster.destroy(o.cluster)
	end
	if o.console then
		Console.destroy(o.console)
	end
	o.cluster, o.clusterPart = nil, nil
	o.console, o.consolePart = nil, nil
end

-- Where a 3D needle's pivot lies on the cluster, in its design pixels.
local function needleSpot(o: Own, part: BasePart, name: string): Vector2?
	local joint = o.rig.joints[name]
	if not joint then
		return nil
	end
	local pivot = o.root.CFrame * joint.rest
	local at = part.CFrame:PointToObjectSpace(pivot.Position)
	return Draw.project(part, at, Cluster.widthOf(part), Cluster.HEIGHT)
end

local function buildScreens(o: Own)
	local clusterPart = partNamed(o.model, "ClusterScreen")
	local consolePart = partNamed(o.model, "DashScreen")
	local themeName = tostring(o.model:GetAttribute("DashTheme") or "patrol")
	if clusterPart == o.clusterPart and consolePart == o.consolePart and themeName == o.theme then
		return
	end
	dropScreens(o)
	o.theme = themeName
	o.clusterPart, o.consolePart = clusterPart, consolePart
	local theme = Cluster.theme(themeName)
	if clusterPart then
		local needles = {
			rpm = needleSpot(o, clusterPart, "NeedleRpm"),
			speed = needleSpot(o, clusterPart, "NeedleSpeed"),
		}
		-- physical needles need the dials they belong to
		local kind = if needles.rpm or needles.speed then "classic" else o.kit.cluster
		o.cluster = Cluster.build(clusterPart, kind, o.gauges.scale, theme, needles)
	end
	if consolePart then
		o.console = Console.build(consolePart, theme.accent, function(picked: string)
			page = picked
		end)
		o.reversing = false
	end
end

local function lit(part: BasePart?): boolean
	return part ~= nil and part.Material == Enum.Material.Neon
end

local function drawScreens(o: Own, reading: Instruments.Reading, drive: Types.DriveState, dt: number)
	local unit: Units.SpeedUnit = if ProfileController.getSetting("speedUnit") == "kph" then "kph" else "mph"
	local cluster = o.cluster
	if cluster then
		local extra = o.extra
		extra.clock = Lighting.ClockTime
		extra.unit = unit
		extra.left = lit(o.lamps.IndicatorFL)
		extra.right = lit(o.lamps.IndicatorFR)
		extra.lights = lit(o.lamps.TailL)
		extra.highBeam = extra.lights and reading.speed >= HIGH_BEAM_MPH
		extra.brakeWarning = drive.handbrake
		extra.traction = drive.slip > 0.35 and math.abs(drive.speed) > 8
		local stage = o.model:GetAttribute(Attr.LightStage)
		extra.emergency = if type(stage) == "number" then stage else 0
		Cluster.update(cluster, reading, extra, dt)
	end
	local console = o.console
	if console then
		local info = o.info
		info.page = page
		ScreenFeed.fill(info, o.model, drive.speed, unit, o.extra.emergency, dt)
		if console.reverse and o.mirrors then
			ScreenFeed.reverse(info, o.def, drive.steer, Mirrors.gap(o.mirrors, CockpitController.GAP_RANGE), unit)
		end
		Console.update(console, info, dt)
	end
end

--------------------------------------------------------------------------
-- Cockpit view dressing: own avatar away, driver's arms in, own windows clear
--------------------------------------------------------------------------

local function applyInside(o: Own)
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	for _, part in o.fades do
		if part.Parent and string.sub(part.Name, 1, #PartBuilt.PREFIX) ~= PartBuilt.PREFIX then
			part.LocalTransparencyModifier = 0
		end
	end
	table.clear(o.fades)
	if not o.inside then
		if o.arms then
			Arms.destroy(o.arms)
			o.arms = nil
		end
		if o.glass then
			Windscreen.destroy(o.glass)
			o.glass = nil
		end
		if o.console then
			Console.reversing(o.console, nil)
		end
		if o.mirrors then
			Mirrors.destroy(o.mirrors)
			o.mirrors = nil
		end
		o.reversing = false
		return
	end
	if not o.arms or o.arms.folder.Parent == nil then
		o.arms = Arms.new(o.model, o.root, CockpitCamera.eyeOf(o.def.id))
	end
	if character then
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 1
				table.insert(o.fades, part)
			end
		end
	end
	for _, part in o.model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part:GetAttribute("Skin") == "glass"
			and string.sub(part.Name, 1, #PartBuilt.PREFIX) ~= PartBuilt.PREFIX
		then
			part.LocalTransparencyModifier = CockpitConfig.Camera.glass
			table.insert(o.fades, part)
		end
	end
end

--------------------------------------------------------------------------
-- Own car
--------------------------------------------------------------------------

local function bindOwn(o: Own)
	o.rig = MovingParts.bind(o.model, o.def.chassis.steering.lock, o.kit.wheelTurn)
	table.clear(o.lamps)
	for _, name in { "IndicatorFL", "IndicatorFR", "TailL" } do
		local part = partNamed(o.model, name)
		if part then
			o.lamps[name] = part
		end
	end
end

local function leave()
	local o = own
	own = nil
	if not o then
		return
	end
	o.inside = false
	applyInside(o)
	dropScreens(o)
	if o.hands then
		Hands.destroy(o.hands)
	end
end

local function enter(model: Model, vehicleId: string)
	leave()
	local def = VehicleCatalog.get(vehicleId)
	local root = model.PrimaryPart
	if not def or not root then
		return
	end
	others[model] = nil
	local kit = kitOf(def)
	local miles = model:GetAttribute("OdometerMiles")
	local start = if type(miles) == "number" and miles >= 0 then miles else 0
	local gauges = Instruments.new(
		Instruments.scale(def.chassis.engine.redline, def.topSpeed),
		kit.cluster,
		start,
		-- the same car always starts with the same tank
		(#vehicleId * 37 + start * 0.013) % 1
	)
	local o: Own = {
		model = model,
		root = root,
		kit = kit,
		def = def,
		gauges = gauges,
		odometer = if type(miles) == "number" then miles else nil,
		lever = Lever.new(kit.shifter),
		rig = MovingParts.bind(model, def.chassis.steering.lock, kit.wheelTurn),
		hands = nil,
		cluster = nil,
		clusterPart = nil,
		console = nil,
		consolePart = nil,
		theme = "",
		lamps = {},
		drawn = true,
		inside = false,
		fades = {},
		arms = nil,
		glass = nil,
		strokes = 0,
		mirrors = nil,
		reflects = true,
		reversing = false,
		input = { speed = 0, rpm = 0, gear = 0, throttle = 0, brake = 0, handbrake = false, manual = false },
		extra = {
			clock = 0,
			unit = "mph",
			left = false,
			right = false,
			highBeam = false,
			lights = false,
			brakeWarning = false,
			traction = false,
			emergency = 0,
		},
		info = ScreenFeed.new(),
	}
	own = o
	bindOwn(o)
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		o.hands = Hands.new(humanoid, root)
	end
	Arms.prepare()
end

-- Rain on the windscreen: made with the first drops, gone when it is dry again.
local function stepGlass(o: Own, speed: number, dt: number)
	local rain = EnvironmentController.getLighting().rain
	local glass = o.glass
	if not glass then
		if rain <= 0.05 then
			return
		end
		glass = Windscreen.new(o.def.id, o.model, o.root, Geometry.layout(o.def.body).chassisY)
		o.glass, o.strokes = glass, 0
	end
	if glass then
		-- under a roof (tunnel) no new drops land
		local falling = if EnvironmentController.isCovered() then 0 else rain
		local strokes = Windscreen.step(glass, falling, speed, dt)
		if strokes ~= o.strokes then
			o.strokes = strokes
			AudioController.playOneShot("wiper", "effects", 0.5)
		end
		if not Windscreen.active(glass) then
			Windscreen.destroy(glass)
			o.glass = nil
		end
	end
end

-- The mirrors, and the reversing camera while the car is in reverse.
local function stepMirrors(o: Own, reverse: boolean, dt: number)
	local mirrors = o.mirrors
	if not mirrors then
		if not o.reflects then
			return
		end
		local ok, made =
			pcall(Mirrors.new, o.def.id, o.model, o.root, ProfileController.getSetting("graphicsLow") == true)
		if not ok or not made then
			o.reflects = false
			log.warn("mirrors unavailable: %s", tostring(made))
			return
		end
		mirrors = made :: Mirrors.Mirrors
		o.mirrors = mirrors
	end
	local console = o.console
	local working = mirrors :: Mirrors.Mirrors
	if console and reverse ~= o.reversing then
		o.reversing = reverse
		if reverse then
			Console.reversing(console, Mirrors.lens(o.def.body.length), function(parent: Instance)
				Mirrors.camera(working, parent)
			end)
		else
			Mirrors.closeCamera(working)
			Console.reversing(console, nil)
		end
	end
	Mirrors.step(working, dt)
end

local function stepOwn(o: Own, dt: number, check: boolean, eye: Vector3?)
	local drive = VehicleController.getState()
	if not drive or drive.model ~= o.model then
		return
	end
	local inside = CockpitCamera.isActive()
	if check then
		if not MovingParts.valid(o.rig) or partNamed(o.model, "ClusterScreen") ~= o.clusterPart then
			bindOwn(o)
		end
		if o.drawn then
			local ok, problem = pcall(buildScreens, o)
			if not ok then
				o.drawn = false
				log.warn("dashboard screens unavailable: %s", tostring(problem))
				pcall(dropScreens, o)
			end
		end
	end
	if check or inside ~= o.inside then
		if inside or o.inside then
			o.inside = inside
			applyInside(o)
		end
	end

	local miles = o.model:GetAttribute("OdometerMiles")
	if type(miles) == "number" and miles ~= o.odometer then
		o.odometer = miles
		Instruments.setOdometer(o.gauges, miles)
	end
	local input = o.input
	input.speed, input.rpm, input.gear = drive.speed, drive.rpm, drive.gear
	input.throttle, input.brake, input.handbrake = drive.throttle, drive.brake, drive.handbrake
	input.manual = drive.transmission == "manual"
	local reading = Instruments.step(o.gauges, input, dt)

	local angle = MovingParts.steer(o.rig, dt)
	MovingParts.pedals(o.rig, drive.throttle, drive.brake, dt)
	local fore, side, moving = Lever.step(o.lever, reading.selector, drive.gear, dt)
	MovingParts.lever(o.rig, fore, side)
	MovingParts.needles(o.rig, -SWEEP + 2 * SWEEP * reading.rpmFraction, -SWEEP + 2 * SWEEP * reading.speedFraction)
	if o.hands then
		-- paddles: the hand stays on the wheel for a sequential change
		Hands.step(o.hands, o.rig, angle, moving and o.kit.shifter ~= "sequential", dt)
	end
	if o.arms then
		Arms.step(o.arms, o.rig, angle, moving and o.kit.shifter ~= "sequential", dt)
	end
	if o.inside then
		stepGlass(o, drive.speed, dt)
		stepMirrors(o, drive.gear < 0, dt)
	end
	local close = eye ~= nil and (o.root.CFrame.Position - eye).Magnitude < CockpitController.DRAW_DISTANCE
	if o.drawn and (inside or close) then
		drawScreens(o, reading, drive, dt)
	end
end

--------------------------------------------------------------------------
-- Other cars
--------------------------------------------------------------------------

local function findOthers(eye: Vector3)
	local near: { [Model]: boolean } = {}
	local mine = own and own.model
	for _, model in CollectionService:GetTagged(VehicleBuilder.MODEL_TAG) do
		if not model:IsA("Model") or model:GetAttribute("Display") == true or model == mine then
			continue
		end
		local root = model.PrimaryPart
		if not root or (root.CFrame.Position - eye).Magnitude > CockpitConfig.DISTANCE then
			continue
		end
		near[model] = true
		local rig = others[model]
		if not rig or not MovingParts.valid(rig) or next(rig.joints) == nil then
			local id = model:GetAttribute("CarId")
			local def = if type(id) == "string" then VehicleCatalog.get(id) else nil
			if def then
				others[model] = MovingParts.bind(model, def.chassis.steering.lock, kitOf(def).wheelTurn)
			end
		end
	end
	for model in others do
		if not near[model] then
			others[model] = nil
		end
	end
end

-- Per-frame work. Never yields.
function CockpitController.update(dt: number)
	checkTimer -= dt
	local check = checkTimer <= 0
	if check then
		checkTimer = CockpitController.CHECK_INTERVAL
	end
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else nil
	if check and eye then
		findOthers(eye)
	end
	if own then
		stepOwn(own, dt, check, eye)
	end
	for _, rig in others do
		MovingParts.steer(rig, dt)
	end
end

-- What the own car's gauges show now, nil on foot (tests, HUD).
function CockpitController.getReading(): Instruments.Reading?
	return if own then own.gauges.reading else nil
end

-- Other cars whose steering wheel is animated (diagnostics).
function CockpitController.countOthers(): number
	local count = 0
	for _ in others do
		count += 1
	end
	return count
end

function CockpitController.Init(_self: any) end

function CockpitController.Start(_self: any)
	VehicleController.Entered:Connect(enter)
	VehicleController.Exited:Connect(leave)
	ScreenFeed.start()
	InputController.Action:Connect(function(action: string, pressed: boolean)
		if action == "ScreenNext" and pressed and own then
			page = Console.nextPage(page)
		end
	end)
	-- after the camera (+1) and the mesh rigs (+5)
	RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 6, function(dt: number)
		CockpitController.update(dt)
	end)
end

return CockpitController
