--!strict
--[[
	RemoteVehicleController — animates the wheels of other players' vehicles.

	Their chassis runs on the owner's client; here only the body replicates.
	Each frame (PreRender) every tagged PlayerVehicle that is not ours and is
	within VISUAL_RANGE of the camera gets its wheel Mount welds written from
	the replicated velocity: spin from forward speed, a steer angle that
	matches the measured yaw rate (kinematic bicycle model), suspension at
	ride height. Models stream in and out at any time; the tag signals keep
	the set current.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChassisBridge = require(Shared.Vehicle.ChassisBridge)
local ChassisTypes = require(Shared.Vehicle.ChassisTypes)
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local RemoteVehicleController = { Priority = 45 }

RemoteVehicleController.VISUAL_RANGE = 600 -- studs
local STEER_RATE = 10 -- 1/s smoothing of the estimated steer angle

local Attr = GameConfig.VehicleAttributes
local Parts = GameConfig.VehicleParts

type Tracked = {
	model: Model,
	root: BasePart,
	mounts: { Weld },
	anchors: { Vector3 },
	radius: number,
	wheelbase: number,
	lock: number,
	spin: number,
	steer: number,
}

local tracked: { [Model]: Tracked } = {}

local function track(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local player = Players.LocalPlayer
	if player and instance:GetAttribute(Attr.OwnerUserId) == player.UserId then
		return -- our own car is animated by VehicleController
	end
	local vehicleId = instance:GetAttribute(Attr.VehicleId)
	local def = if type(vehicleId) == "string" then VehicleCatalog.get(vehicleId) else nil
	local root = instance.PrimaryPart
	local wheels = instance:FindFirstChild(Parts.Wheels)
	if not def or not root or not wheels then
		return
	end
	local mounts: { Weld } = {}
	local anchors: { Vector3 } = {}
	for index, name in ChassisTypes.WHEEL_NAMES do
		local wheel = wheels:FindFirstChild(name)
		local hub = wheel and wheel:FindFirstChild("Hub")
		local mount = hub and hub:FindFirstChild("Mount")
		if not mount or not mount:IsA("Weld") then
			return
		end
		mounts[index] = mount
		anchors[index] = mount.C0.Position
	end
	tracked[instance] = {
		model = instance,
		root = root,
		mounts = mounts,
		anchors = anchors,
		radius = def.body.wheelRadius,
		wheelbase = def.body.wheelbase,
		lock = math.rad(def.chassis.steering.lock),
		spin = 0,
		steer = 0,
	}
end

local function untrack(instance: Instance)
	tracked[instance :: Model] = nil
end

-- Advances every tracked vehicle's wheel visuals by `dt` seconds.
function RemoteVehicleController.update(dt: number)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else nil
	local alpha = 1 - math.exp(-STEER_RATE * dt)
	for model, entry in tracked do
		local root = entry.root
		if model.Parent == nil or root.Parent == nil then
			tracked[model] = nil
			continue
		end
		local frame = root.CFrame
		if eye and (frame.Position - eye).Magnitude > RemoteVehicleController.VISUAL_RANGE then
			continue
		end
		local velocity = root.AssemblyLinearVelocity
		local speed = velocity:Dot(frame.LookVector)
		local yawRate = root.AssemblyAngularVelocity:Dot(frame.UpVector)
		local target = 0
		if math.abs(speed) > 2 then
			-- positive yaw rate turns left; steer is positive to the right
			target = math.clamp(-math.atan(entry.wheelbase * yawRate / speed), -entry.lock, entry.lock)
		end
		entry.steer += (target - entry.steer) * alpha
		entry.spin = (entry.spin + speed / entry.radius * dt) % (2 * math.pi)
		for index = 1, 4 do
			local steer = if index <= 2 then entry.steer else 0
			entry.mounts[index].C0 = ChassisBridge.wheelC0(entry.anchors[index], 0, steer, entry.spin)
		end
	end
end

-- Number of vehicles currently animated (for tests and diagnostics).
function RemoteVehicleController.count(): number
	local n = 0
	for _ in tracked do
		n += 1
	end
	return n
end

function RemoteVehicleController.Init(_self: any) end

function RemoteVehicleController.Start(_self: any)
	local tag = GameConfig.Tags.PlayerVehicle
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
	for _, instance in CollectionService:GetTagged(tag) do
		track(instance)
	end
	RunService.PreRender:Connect(RemoteVehicleController.update)
end

return RemoteVehicleController
