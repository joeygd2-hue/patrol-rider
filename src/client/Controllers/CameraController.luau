--!strict
--[[
	CameraController — driving cameras for the local vehicle.

	Modes: "chase" (default), "hood", "cockpit", "cinematic". CameraCycle
	steps through them and saves the choice in the cameraMode setting;
	LookBack (held) turns the chase / hood view to face backwards.

	Chase: a heading spring follows the car's flattened forward vector, so
	the camera lags behind rotation and swings out in a slide; distance and
	field of view grow with speed (FOV also with Focus boost). Every smoothed
	value uses Core/Spring (closed form), so the camera behaves identically
	at 20 and 240 FPS. Impacts shake the view unless the cameraShake setting
	is off. Per-vehicle feel: distance and height scale with the body; the
	follow stiffness rises with the vehicle tier.

	Runs in a render-step binding right after the default camera priority.
	On exit the camera goes back to CameraType Custom on the humanoid with the
	default field of view.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Core.Spring)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local CameraController = { Priority = 40 }

CameraController.MODES = { "chase", "hood", "cockpit", "cinematic" }
CameraController.BASE_FOV = 70
CameraController.SPEED_FOV = 16 -- extra degrees at the governed top speed
CameraController.BOOST_FOV = 5
local BINDING = "PatrolriderVehicleCamera"
local SHAKE_DECAY = 5 -- 1/s
local SHAKE_STUDS = 0.9 -- offset at amount 1
local CINEMATIC_RANGE = 140 -- studs before the cinematic camera relocates

local mode = "chase"
local lookBack = false
local shakeAmount = 0
local clock = 0
local bound = false

-- Per-drive smoothing state.
local heading = Spring.new(Vector3.new(0, 0, -1), 1.6, 1)
local distance = Spring.new(16, 1.2, 1)
local fov = Spring.new(70, 2, 1)
local cinematicPoint: Vector3? = nil

type Feel = { distance: number, height: number, lookHeight: number, stiffness: number, topSpeed: number, length: number }
local feel: Feel = { distance = 16, height = 5, lookHeight = 2.5, stiffness = 1.6, topSpeed = 220, length = 18 }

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

-- Selects "chase" | "hood" | "cockpit" | "cinematic"; unknown modes are ignored.
function CameraController.setMode(newMode: string)
	if table.find(CameraController.MODES, newMode) then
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

local function setupFeel(vehicleId: string)
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return
	end
	local body = def.body
	feel.length = body.length
	feel.distance = body.length * 0.85 + 2
	feel.height = body.height * 0.95 + 1
	feel.lookHeight = body.height * 0.5
	feel.stiffness = 1.3 + 0.15 * def.tier -- sharper cars, tighter follow
	feel.topSpeed = def.topSpeed
	heading.Frequency = feel.stiffness
end

-- Pure camera pose for a car pose; used every frame and by tests.
function CameraController.computePose(
	carFrame: CFrame,
	speed: number,
	dt: number,
	boosting: boolean
): (CFrame, number)
	local position = carFrame.Position
	local forward = flat(carFrame.LookVector, Vector3.new(0, 0, -1))
	local speedFraction = math.clamp(math.abs(speed) / feel.topSpeed, 0, 1)
	fov.Target = CameraController.BASE_FOV
		+ CameraController.SPEED_FOV * speedFraction
		+ (if boosting then CameraController.BOOST_FOV else 0)
	local fieldOfView = fov:Step(dt)
	local up = Vector3.yAxis

	if mode == "hood" or mode == "cockpit" then
		local local_ = if mode == "hood"
			then Vector3.new(0, feel.lookHeight * 0.55, -feel.length * 0.18)
			else Vector3.new(-1.1, feel.lookHeight * 0.4, -feel.length * 0.02)
		local eye = carFrame * local_
		local look = if lookBack then -carFrame.LookVector else carFrame.LookVector
		return CFrame.lookAt(eye, eye + look * 10, carFrame.UpVector), fieldOfView
	elseif mode == "cinematic" then
		local point = cinematicPoint
		if point == nil or (point - position).Magnitude > CINEMATIC_RANGE then
			point = position + forward * 70 + carFrame.RightVector * 14 + up * 4
			cinematicPoint = point
		end
		return CFrame.lookAt(point :: Vector3, position), fieldOfView
	end

	-- chase
	heading.Target = forward
	local smoothed = flat(heading:Step(dt), forward)
	distance.Target = feel.distance * (1 + 0.25 * speedFraction)
	local back = distance:Step(dt)
	local direction = if lookBack then -forward else smoothed
	local eye = position - direction * back + up * feel.height
	local target = position + direction * (feel.length * 0.4) + up * feel.lookHeight
	return CFrame.lookAt(eye, target), fieldOfView
end

local function render(dt: number)
	clock += dt
	local cam = camera()
	local model = VehicleController.getModel()
	local root = model and model.PrimaryPart
	if not cam or not root then
		return
	end
	local state = VehicleController.getState()
	local speed = if state then state.speed else 0
	local pose, fieldOfView = CameraController.computePose(root.CFrame, speed, dt, VehicleController.isBoosting())
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = pose + shakeOffset(dt)
	cam.FieldOfView = fieldOfView
	cam.Focus = root.CFrame
end

local function onEntered(model: Model, vehicleId: string)
	setupFeel(vehicleId)
	local saved = ProfileController.getSetting("cameraMode")
	if type(saved) == "string" then
		CameraController.setMode(saved)
	end
	local root = model.PrimaryPart
	local forward = if root then flat(root.CFrame.LookVector, Vector3.new(0, 0, -1)) else Vector3.new(0, 0, -1)
	heading:Snap(forward)
	distance:Snap(feel.distance)
	fov:Snap(CameraController.BASE_FOV)
	shakeAmount = 0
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
		end
	end)
end

return CameraController
