--!strict
--[[
	CameraController — driving cameras for the local vehicle.

	Modes: "near" (default: low and close behind the car), "chase" (the same,
	further back), "cockpit", "hood", "bumper", "wheel" (beside the rear wheel,
	looking along the car), "cinematic". CameraCycle steps through them, says
	which one it is and saves the choice in the cameraMode setting; LookBack
	(held) turns every view but the cinematic one to face backwards.

	Chase: a heading spring follows the car's flattened forward vector, so
	the camera lags behind rotation and swings out in a slide. Distance,
	height, pitch and field of view come from speed keys in
	Config/VehicleLooks.Camera through Vehicle/ChaseCamera (the car is ~35 %
	of the view width parked, ~14 % at 55 mph, ~9.5 % at 150 mph); the speed
	that drives them is smoothed by a spring, the FOV by another (Focus boost
	adds to it). The eye's height follows the car through a spring too, so road
	seams do not shake the view. Every smoothed value uses Core/Spring (closed form), so the
	camera behaves identically at 20 and 240 FPS. Impacts shake the view
	unless the cameraShake setting is off. Vehicle/SpeedFeel adds the jolt:
	acceleration, upshifts and the boost let the car run away from the camera
	and widen the view, braking does the opposite (chase and hood views; a
	quarter of it when the player asked for reduced motion). Per-vehicle feel: framing scales
	with the body width; the follow stiffness rises with the vehicle tier.

	Runs in a render-step binding right after the default camera priority.
	On exit the camera goes back to CameraType Custom on the humanoid with the
	default field of view. In Studio the Workspace attribute DebugFreeCamera
	(GameConfig.DebugAttributes) pauses all camera writes for screenshots.

	The cockpit view (eye, head movement, free look, FOV) is
	Cockpit/CockpitCamera; this file only switches to it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseCamera = require(Shared.Vehicle.ChaseCamera)
local GameConfig = require(Shared.Config.GameConfig)
local Spring = require(Shared.Core.Spring)
local SpeedFeel = require(Shared.Vehicle.SpeedFeel)
local Units = require(Shared.Core.Units)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleLooks = require(Shared.Config.VehicleLooks)

local InputController = require(script.Parent.InputController)
local NotificationController = require(script.Parent.NotificationController)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)
local CockpitCamera = require(script.Parent.Parent.Cockpit.CockpitCamera)
local Layout = require(script.Parent.Parent.UI.Layout)

local CameraController = { Priority = 40 }

CameraController.MODES = { "near", "chase", "cockpit", "hood", "bumper", "wheel", "cinematic" }
local NAMES: { [string]: string } = {
	near = "CHASE",
	chase = "FAR CHASE",
	cockpit = "COCKPIT",
	hood = "HOOD",
	bumper = "BUMPER",
	wheel = "WHEEL",
	cinematic = "CINEMATIC",
}
local LOOKS = VehicleLooks.Camera
CameraController.BASE_FOV = 70 -- on foot and in hood at rest
CameraController.SPEED_FOV = 16 -- hood: extra degrees at the governed top speed
CameraController.BOOST_FOV = LOOKS.boostFov
local BINDING = "PatrolriderVehicleCamera"
local IS_STUDIO = RunService:IsStudio()
local SHAKE_DECAY = 5 -- 1/s
local SHAKE_STUDS = 0.9 -- offset at amount 1
-- Bumper view: eye above the road and ahead of the bumper, studs.
local BUMPER_HEIGHT, BUMPER_GAP = 2, 0.35
-- Wheel view: eye beside the body, above the road, and behind the middle as a
-- share of the length (just behind the rear wheel).
local WHEEL_OUT, WHEEL_HEIGHT, WHEEL_BACK = 1.7, 1.9, 0.52
local CINEMATIC_RANGE = 140 -- studs before the cinematic camera relocates

local mode = "near"
local lookBack = false
local shakeAmount = 0
local clock = 0
local bound = false
local drivenId = ""

-- Per-drive smoothing state.
local heading = Spring.new(Vector3.new(0, 0, -1), 1.6, 1)
local chaseMph = Spring.new(0, LOOKS.speedFrequency, 1) -- speed (mph) that drives the chase framing
local eyeHeight = Spring.new(0, LOOKS.heightFrequency, 1) -- smoothed height of the car, world Y
local fov = Spring.new(70, LOOKS.fovFrequency, 1)
local cinematicPoint: Vector3? = nil
local speedFeel = SpeedFeel.new()
local kick: SpeedFeel.Kick = SpeedFeel.kick(0)

type Feel = {
	lookHeight: number,
	stiffness: number,
	topSpeed: number,
	length: number,
	centreHeight: number,
	body: ChaseCamera.Body,
}
local feel: Feel = {
	lookHeight = 2.5,
	stiffness = 1.6,
	topSpeed = 220,
	length = 18,
	centreHeight = 2.975,
	body = LOOKS.reference,
}

local function camera(): Camera?
	return workspace.CurrentCamera
end

local function flat(vector: Vector3, fallback: Vector3): Vector3
	local v = Vector3.new(vector.X, 0, vector.Z)
	if v.Magnitude < 1e-3 then
		return fallback
	end
	return v.Unit
end

-- Current camera mode.
function CameraController.getMode(): string
	return mode
end

-- Selects one of MODES; unknown modes are ignored.
function CameraController.setMode(newMode: string)
	if table.find(CameraController.MODES, newMode) then
		if newMode ~= mode then
			CockpitCamera.leave()
			CockpitCamera.reset(drivenId)
		end
		mode = newMode
		cinematicPoint = nil
	end
end

-- Adds camera shake (0..1, larger values clamp); ignored when cameraShake is off.
function CameraController.shake(amount: number)
	if amount ~= amount or ProfileController.getSetting("cameraShake") == false then
		return
	end
	shakeAmount = math.clamp(shakeAmount + amount, 0, 1.5)
end

local function shakeOffset(dt: number): Vector3
	if shakeAmount <= 1e-3 then
		shakeAmount = 0
		return Vector3.zero
	end
	shakeAmount *= math.exp(-SHAKE_DECAY * dt)
	local a = shakeAmount * SHAKE_STUDS
	return Vector3.new(math.noise(clock * 13, 0.3) * a, math.noise(0.7, clock * 11) * a, math.noise(clock * 9, 2.1) * a)
end

-- Fine tremble at the top end; same switch as the impact shake.
local function trembleOffset(speed: number): Vector3
	local amount = SpeedFeel.tremble(Units.toMph(speed))
	if amount <= 0 or ProfileController.getSetting("cameraShake") == false or Layout.reducedMotion() then
		return Vector3.zero
	end
	return Vector3.new(math.noise(clock * 17, 5.3) * amount, math.noise(8.1, clock * 21) * amount, 0)
end

local function setupFeel(vehicleId: string)
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return
	end
	local body = def.body
	feel.length = body.length
	feel.lookHeight = body.height * 0.5
	feel.centreHeight = body.rideHeight + (body.height - body.rideHeight) * 0.5
	feel.body = body
	feel.stiffness = 1.3 + 0.15 * def.tier -- sharper cars, tighter follow
	feel.topSpeed = def.topSpeed
	speedFeel = SpeedFeel.new(def.zeroToSixty)
	heading.Frequency = feel.stiffness
end

-- Pure camera pose for a car pose; used every frame and by tests.
function CameraController.computePose(
	carFrame: CFrame,
	speed: number,
	dt: number,
	boosting: boolean,
	aim: Vector3?
): (CFrame, number)
	local position = carFrame.Position
	local forward = flat(carFrame.LookVector, Vector3.new(0, 0, -1))
	local boost = if boosting then CameraController.BOOST_FOV else 0
	chaseMph.Target = math.max(Units.toMph(math.abs(speed)), chaseMph.Target - LOOKS.speedFall * dt)
	local near = mode == "near"
	local keys = if near then LOOKS.near else LOOKS.chase
	local framing = ChaseCamera.frame(feel.body, math.max(chaseMph:Step(dt), 0), keys)
	if near or mode == "chase" then
		fov.Target = framing.fov + boost
	else
		local speedFraction = math.clamp(math.abs(speed) / feel.topSpeed, 0, 1)
		fov.Target = CameraController.BASE_FOV + CameraController.SPEED_FOV * speedFraction + boost
	end
	-- the kick has its own spring, so it goes on top of the smoothed framing
	local fieldOfView = math.clamp(fov:Step(dt) + kick.fov, 40, LOOKS.fovMax)
	framing.distance += kick.distance * feel.body.width / LOOKS.reference.width * (if near then LOOKS.nearKick else 1)
	local up = Vector3.yAxis

	if mode == "hood" then
		local eye = carFrame * Vector3.new(0, feel.lookHeight * 0.55, -feel.length * 0.18)
		local look = if lookBack then -carFrame.LookVector else carFrame.LookVector
		return CFrame.lookAt(eye, eye + look * 10, carFrame.UpVector), fieldOfView
	elseif mode == "bumper" or mode == "wheel" then
		-- `end_`: which end of the car the eye rides at, the other way round when looking back
		local end_ = if lookBack then -1 else 1
		local eye: Vector3
		local look: Vector3
		if mode == "bumper" then
			eye = Vector3.new(0, BUMPER_HEIGHT - feel.centreHeight, -end_ * (feel.length / 2 + BUMPER_GAP))
			look = eye + Vector3.new(0, 0, -end_ * 10)
		else
			local side = -feel.body.width / 2
			eye = Vector3.new(side - WHEEL_OUT, WHEEL_HEIGHT - feel.centreHeight, end_ * feel.length * WHEEL_BACK)
			look = Vector3.new(side - WHEEL_OUT * 0.55, eye.Y - 0.25, -end_ * feel.length * 0.5)
		end
		return CFrame.lookAt(carFrame * eye, carFrame * look, carFrame.UpVector), fieldOfView
	elseif mode == "cinematic" then
		local point = cinematicPoint
		if point == nil or (point - position).Magnitude > CINEMATIC_RANGE then
			point = position + forward * 70 + carFrame.RightVector * 14 + up * 4
			cinematicPoint = point
		end
		return CFrame.lookAt(point :: Vector3, position), fieldOfView
	end

	-- near and far chase
	heading.Target = aim or forward
	local fast = math.clamp((chaseMph.Value - 60) / 100, 0, 1)
	heading.Frequency = feel.stiffness * (1 + LOOKS.headingSpeedGain * fast)
	if math.abs(position.Y - eyeHeight.Value) > LOOKS.heightSnap then
		eyeHeight:Snap(position.Y)
	end
	eyeHeight.Target = position.Y
	local centre = Vector3.new(position.X, eyeHeight:Step(dt), position.Z)
	local smoothed = flat(heading:Step(dt), forward)
	local direction = if lookBack then -forward else smoothed
	return ChaseCamera.pose(centre, feel.centreHeight, direction, framing), fieldOfView
end

local function render(dt: number)
	clock += dt
	if IS_STUDIO and workspace:GetAttribute(GameConfig.DebugAttributes.FreeCamera) == true then
		return
	end
	local cam = camera()
	local model = VehicleController.getModel()
	local root = model and model.PrimaryPart
	if not cam or not root then
		return
	end
	local state = VehicleController.getState()
	local speed = if state then state.speed else 0
	kick = speedFeel:step(
		speed,
		if state then state.gear else 0,
		if state then state.throttle else 0,
		VehicleController.isBoosting(),
		dt
	)
	if Layout.reducedMotion() then
		kick = SpeedFeel.kick(kick.surge * LOOKS.feel.reducedMotion)
	end
	if mode == "cockpit" then
		local view = CockpitCamera.step(
			root.CFrame,
			root.AssemblyLinearVelocity,
			if state then state.steer else 0,
			lookBack,
			if VehicleController.isBoosting() then CameraController.BOOST_FOV else 0,
			ProfileController.getSetting("cameraShake") ~= false,
			dt
		)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = view.cframe + shakeOffset(dt) * 0.35
		cam.FieldOfView = view.fov
		cam.Focus = view.focus
		return
	end
	local nose = flat(root.CFrame.LookVector, Vector3.new(0, 0, -1))
	local aim = ChaseCamera.direction(nose, root.AssemblyLinearVelocity, if state then state.drift else 0)
	local pose, fieldOfView = CameraController.computePose(root.CFrame, speed, dt, VehicleController.isBoosting(), aim)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = pose + shakeOffset(dt) + trembleOffset(speed)
	cam.FieldOfView = fieldOfView
	cam.Focus = root.CFrame
end

local function onEntered(model: Model, vehicleId: string)
	setupFeel(vehicleId)
	drivenId = vehicleId
	CockpitCamera.reset(vehicleId)
	local saved = ProfileController.getSetting("cameraMode")
	if type(saved) == "string" then
		CameraController.setMode(saved)
	end
	local root = model.PrimaryPart
	local forward = if root then flat(root.CFrame.LookVector, Vector3.new(0, 0, -1)) else Vector3.new(0, 0, -1)
	heading:Snap(forward)
	chaseMph:Snap(0)
	eyeHeight:Snap(if root then root.CFrame.Position.Y else 0)
	fov:Snap(ChaseCamera.frame(feel.body, 0, if mode == "near" then LOOKS.near else LOOKS.chase).fov)
	shakeAmount = 0
	kick = SpeedFeel.kick(0)
	lookBack = false
	cinematicPoint = nil
	if not bound then
		bound = true
		RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 1, render)
	end
	local cam = camera()
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
end

local function onExited()
	CockpitCamera.leave()
	if bound then
		bound = false
		RunService:UnbindFromRenderStep(BINDING)
	end
	local cam = camera()
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = CameraController.BASE_FOV
	local player = Players.LocalPlayer
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		cam.CameraSubject = humanoid
	end
end

function CameraController.Init(_self: any) end

function CameraController.Start(_self: any)
	CockpitCamera.connect()
	VehicleController.Entered:Connect(onEntered)
	VehicleController.Exited:Connect(onExited)
	VehicleController.Impact:Connect(function(relativeSpeed: number, _position: Vector3)
		CameraController.shake(relativeSpeed / 80)
	end)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if actionId == "LookBack" then
			lookBack = pressed
		elseif actionId == "CameraCycle" and pressed and VehicleController.getModel() then
			local index = table.find(CameraController.MODES, mode) or 1
			local nextMode = CameraController.MODES[index % #CameraController.MODES + 1]
			CameraController.setMode(nextMode)
			ProfileController.setSetting("cameraMode", nextMode)
			NotificationController.toast({
				kind = "info",
				title = `{NAMES[nextMode]} VIEW`,
				duration = 1.4,
				slot = "camera",
			})
		end
	end)
end

return CameraController
