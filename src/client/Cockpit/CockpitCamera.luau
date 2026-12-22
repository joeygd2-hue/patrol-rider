--!strict
--[[
	CockpitCamera — the first-person driving view (CameraController calls
	`step` while its mode is "cockpit").

	The eye sits at the pack's `EyeDriver` (or the seated head of the
	part-built car) and rides with the car; on top of that come a little head
	lag against acceleration, a lean into corners and road vibration, all
	small and spring-smoothed. The driver looks around with the right mouse
	button held, the right thumb stick or a one-finger drag, and over the
	shoulder with LookBack; the view returns to the front by itself.

	`headPose` is pure; tuning lives in Config/CockpitConfig.Camera.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Spring = require(Shared.Core.Spring)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleLooks = require(Shared.Config.VehicleLooks)
local MeshPack = require(Shared.Vehicle.Mesh.MeshPack)
local PackLibrary = require(Shared.Vehicle.Mesh.PackLibrary)

local CockpitCamera = {}

local CAMERA = CockpitConfig.Camera
local GRAVITY = 196.2 -- studs/s2 (docs/ARCHITECTURE.md)
local STICK_DEAD_ZONE = 0.15

export type Frame = { cframe: CFrame, fov: number, focus: CFrame }

local eye = Vector3.new(-1.4, 1, 0) -- chassis space
local topSpeed = 220
local lag = Spring.new(Vector3.zero, CAMERA.lagHz, 1)
local fov = Spring.new(CAMERA.fov, CAMERA.fovHz, 1)
local yaw = Spring.new(0, CAMERA.lookHz, 1)
local pitch = Spring.new(0, CAMERA.lookHz, 1)
local lastVelocity: Vector3? = nil
local clock = 0
local active = false

-- free look, degrees
local mouseYaw, mousePitch = 0, 0
local looking = false
local stick = Vector2.zero
local connected = false

-- Eye position in chassis space for a catalog car. Never yields.
function CockpitCamera.eyeOf(vehicleId: string): Vector3
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return Vector3.new(-1.4, 1, 0)
	end
	local g = Geometry.layout(def.body)
	local pack = PackLibrary.get(vehicleId)
	local empty = pack and MeshPack.empty(pack, "EyeDriver")
	if empty then
		return empty.position - Vector3.new(0, g.chassisY, 0)
	end
	local occupant = VehicleLooks.Occupant
	local height = g.seatPartTop + occupant.headBottom + (occupant.headTop - occupant.headBottom) * 0.5
	return Vector3.new(g.seatX, height - g.chassisY, g.seatZ + occupant.headForward - 0.45)
end

-- Eye pose relative to the chassis: `gs` acceleration in g (car axes),
-- `yawDegrees` positive to the left, `buzz` vibration offset. Pure.
function CockpitCamera.headPose(
	at: Vector3,
	gs: Vector3,
	yawDegrees: number,
	pitchDegrees: number,
	buzz: Vector3
): CFrame
	local sway = -gs * CAMERA.lag
	if sway.Magnitude > CAMERA.lagMax then
		sway = sway.Unit * CAMERA.lagMax
	end
	local behind = math.clamp((math.abs(yawDegrees) - 90) / (CAMERA.behindYaw - 90), 0, 1)
	local turned = CFrame.Angles(0, math.rad(yawDegrees), 0)
	return CFrame.new(at + sway + buzz + CAMERA.behindShift * behind)
		* turned
		* CFrame.Angles(math.rad(CAMERA.pitch * (1 - behind) + pitchDegrees), 0, 0)
		* CFrame.Angles(0, 0, math.rad(math.clamp(gs.X, -2, 2) * CAMERA.roll))
end

-- Resets the view for a car (entering, or switching to this mode).
function CockpitCamera.reset(vehicleId: string)
	eye = CockpitCamera.eyeOf(vehicleId)
	local def = VehicleCatalog.get(vehicleId)
	topSpeed = if def then def.topSpeed else 220
	lag:Snap(Vector3.zero)
	fov:Snap(CAMERA.fov)
	yaw:Snap(0)
	pitch:Snap(0)
	mouseYaw, mousePitch = 0, 0
	lastVelocity = nil
end

-- Where the view wants to turn, in degrees (left and up positive). Pure.
function CockpitCamera.lookTarget(steer: number, back: boolean, mouse: Vector2, thumb: Vector2): (number, number)
	if back then
		return -CAMERA.behindYaw, 0
	end
	local x = math.clamp(mouse.X - thumb.X * CAMERA.stick, -CAMERA.yawMax, CAMERA.yawMax)
	local y = math.clamp(mouse.Y + thumb.Y * CAMERA.pitchMax, -CAMERA.pitchMax, CAMERA.pitchMax)
	return x - steer * CAMERA.lookIn, y
end

-- The view for this frame. `velocity` world space, `steer` -1..1 (right
-- positive), `shake` whether the player allows camera shake.
function CockpitCamera.step(
	carFrame: CFrame,
	velocity: Vector3,
	steer: number,
	back: boolean,
	boostFov: number,
	shake: boolean,
	dt: number
): Frame
	active = true
	clock += dt
	local before = lastVelocity or velocity
	lastVelocity = velocity
	local acceleration = if dt > 0 then (velocity - before) / dt / GRAVITY else Vector3.zero
	if acceleration.Magnitude > 3 then
		acceleration = acceleration.Unit * 3 -- crashes are CameraController's shake
	end
	lag.Target = carFrame:VectorToObjectSpace(acceleration)
	local gs = lag:Step(dt)

	local free = looking or stick.Magnitude > 0
	local wantYaw, wantPitch = CockpitCamera.lookTarget(steer, back, Vector2.new(mouseYaw, mousePitch), stick)
	yaw.Frequency = if looking then 12 elseif free or back then 4 else CAMERA.lookReturn
	pitch.Frequency = yaw.Frequency
	yaw.Target, pitch.Target = wantYaw, wantPitch

	local fraction = math.clamp(velocity.Magnitude / topSpeed, 0, 1)
	fov.Target = CAMERA.fov + CAMERA.fovSpeed * fraction + boostFov
	local buzz = Vector3.zero
	if shake then
		local amount = CAMERA.vibration * fraction * fraction
		buzz = Vector3.new(math.noise(clock * 17, 0.4), math.noise(0.8, clock * 23), 0) * amount
	end
	local cframe = carFrame * CockpitCamera.headPose(eye, gs, yaw:Step(dt), pitch:Step(dt), buzz)
	return { cframe = cframe, fov = fov:Step(dt), focus = cframe * CFrame.new(0, 0, -CAMERA.focusAhead) }
end

-- CameraController left the mode (or the car).
function CockpitCamera.leave()
	active = false
	looking = false
	mouseYaw, mousePitch = 0, 0
	stick = Vector2.zero
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

-- True while the cockpit view is the one on screen.
function CockpitCamera.isActive(): boolean
	return active
end

local function turnBy(x: number, y: number)
	mouseYaw = math.clamp(mouseYaw - x * CAMERA.mouse, -CAMERA.yawMax, CAMERA.yawMax)
	mousePitch = math.clamp(mousePitch - y * CAMERA.mouse, -CAMERA.pitchMax, CAMERA.pitchMax)
end

local function release()
	looking = false
	mouseYaw, mousePitch = 0, 0
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

-- Listens for free-look input (once; ignored unless the view is active).
function CockpitCamera.connect()
	if connected then
		return
	end
	connected = true
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not active or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			looking = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch then
			looking = true
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, _processed: boolean)
		if not active then
			return
		end
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local v = Vector2.new(input.Position.X, input.Position.Y)
			stick = if v.Magnitude > STICK_DEAD_ZONE then v else Vector2.zero
		elseif
			looking
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			turnBy(input.Delta.X, input.Delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject, _processed: boolean)
		if
			looking
			and (
				input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			release()
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.zero
		end
	end)
	UserInputService.WindowFocusReleased:Connect(release)
end

return CockpitCamera
