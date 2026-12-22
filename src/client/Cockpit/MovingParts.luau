--!strict
--[[
	MovingParts — turns a car's steering wheel, lever, pedals and 3D needles
	through their `Motion` joints (Shared/Vehicle/Parts/Motion).

	The same for part-built, uploaded and mesh-pack cars: `bind` finds the
	joints by part name (PartRoles.MOVING), `steer` and friends pose them.
	The steering wheel follows the front wheels' real road angle, read from
	the `Mount` weld, so remote cars need no extra data.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Motion = require(Shared.Vehicle.Parts.Motion)
local PartRoles = require(Shared.Vehicle.Mesh.PartRoles)
local Spring = require(Shared.Core.Spring)

type Joint = { weld: Weld, rest: CFrame, part: BasePart }
export type Rig = {
	model: Model,
	joints: { [string]: Joint },
	mount: Weld?, -- front right wheel: its axle gives the road angle
	lock: number, -- radians of road wheel at full lock
	turn: number, -- radians of steering wheel at full lock
	wheel: any, -- smoothed steering wheel angle, radians, positive = right
	throttle: any,
	brake: any,
}

local MovingParts = {}

local MOVING = CockpitConfig.Moving

-- Finds the moving parts of a car. `lock` in degrees (catalog), `turn` in
-- degrees of steering wheel at that lock. Never yields.
function MovingParts.bind(model: Model, lock: number, turn: number): Rig
	local joints: { [string]: Joint } = {}
	for _, name in PartRoles.MOVING do
		local part = model:FindFirstChild(name, true)
		local weld = Motion.find(part)
		if weld and part and part:IsA("BasePart") then
			local rest = weld:GetAttribute(Motion.REST)
			joints[name] = { weld = weld, rest = if typeof(rest) == "CFrame" then rest else weld.C0, part = part }
		end
	end
	local wheels = model:FindFirstChild(GameConfig.VehicleParts.Wheels)
	local front = wheels and wheels:FindFirstChild("FR")
	local hub = front and front:FindFirstChild("Hub")
	local mount = hub and hub:FindFirstChild("Mount")
	return {
		model = model,
		joints = joints,
		mount = if mount and mount:IsA("Weld") then mount else nil,
		lock = math.max(math.rad(lock), 0.05),
		turn = math.rad(turn),
		wheel = Spring.new(0, MOVING.wheelHz, 1),
		throttle = Spring.new(0, MOVING.pedalHz, 1),
		brake = Spring.new(0, MOVING.pedalHz, 1),
	}
end

-- True while every bound part is still on the car (a loadout change or a
-- distance level may replace them).
function MovingParts.valid(rig: Rig): boolean
	for _, joint in rig.joints do
		if not joint.part:IsDescendantOf(rig.model) then
			return false
		end
	end
	return true
end

-- Road-wheel angle in radians, positive to the right.
function MovingParts.roadAngle(rig: Rig): number
	local mount = rig.mount
	if not mount then
		return 0
	end
	local axle = mount.C0.RightVector
	return math.atan2(axle.Z, axle.X)
end

local function pose(rig: Rig, name: string, offset: CFrame)
	local joint = rig.joints[name]
	if joint then
		joint.weld.C0 = joint.rest * offset
	end
end

-- Turns the steering wheel with the road wheels; returns its angle in
-- radians (positive = right).
function MovingParts.steer(rig: Rig, dt: number): number
	rig.wheel.Target = math.clamp(MovingParts.roadAngle(rig) / rig.lock, -1.1, 1.1) * rig.turn
	local angle = rig.wheel:Step(dt)
	-- the joint axis points at the driver: right is clockwise, a negative turn
	pose(rig, "SteeringWheel", CFrame.Angles(-angle, 0, 0))
	return angle
end

function MovingParts.pedals(rig: Rig, throttle: number, brake: number, dt: number)
	rig.throttle.Target = throttle
	rig.brake.Target = brake
	pose(rig, "PedalThrottle", CFrame.Angles(math.rad(MOVING.throttleDegrees) * rig.throttle:Step(dt), 0, 0))
	pose(rig, "PedalBrake", CFrame.Angles(math.rad(MOVING.brakeDegrees) * rig.brake:Step(dt), 0, 0))
end

-- `fore` > 0 toward the driver, `side` > 0 to the right (degrees).
function MovingParts.lever(rig: Rig, fore: number, side: number)
	pose(rig, "Shifter", CFrame.Angles(math.rad(fore), 0, -math.rad(side)))
end

-- 3D needles, clockwise degrees from straight up.
function MovingParts.needles(rig: Rig, rpm: number, speed: number)
	pose(rig, "NeedleRpm", CFrame.Angles(-math.rad(rpm), 0, 0))
	pose(rig, "NeedleSpeed", CFrame.Angles(-math.rad(speed), 0, 0))
end

return MovingParts
