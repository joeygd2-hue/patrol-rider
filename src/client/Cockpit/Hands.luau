--!strict
--[[
	Hands — the avatar's hands on the steering wheel (IKControl), as the chase
	view shows them. The cockpit view has its own arms (Cockpit/Arms).

	Two IKControls pull LeftHand and RightHand to attachments on the chassis
	that `step` moves with the wheel: the hands turn with the rim up to
	CockpitConfig.Hands.follow degrees, then let it slide through. On a lever
	change the right hand travels to the knob, stays a moment and returns.

	Everything is local to this client and optional: a character without the
	R15 limbs, or an engine refusal, simply keeps the sitting animation.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local Log = require(Shared.Core.Log)
local Motion = require(Shared.Vehicle.Parts.Motion)
local MovingParts = require(script.Parent.MovingParts)

local HANDS = CockpitConfig.Hands
local log = Log.scope("Cockpit")

type Side = { control: IKControl, target: Attachment, sign: number }
-- The right hand's way between the wheel and the lever
export type Travel = {
	reach: number, -- 0 on the wheel .. 1 on the lever
	stay: number, -- seconds left at the lever
}
export type Hands = { left: Side, right: Side, travel: Travel }

local Hands = {}

local function side(character: Model, humanoid: Humanoid, chassis: BasePart, name: string, sign: number): Side?
	local hand = character:FindFirstChild(name .. "Hand")
	local arm = character:FindFirstChild(name .. "UpperArm")
	if not hand or not arm then
		return nil
	end
	local target = Instance.new("Attachment")
	target.Name = "Grip" .. name
	target.Parent = chassis
	local control = Instance.new("IKControl")
	control.Name = "Cockpit" .. name
	control.Type = Enum.IKControlType.Transform
	control.ChainRoot = arm
	control.EndEffector = hand
	control.Target = target
	control.SmoothTime = HANDS.smoothTime
	control.Priority = 10
	control.Parent = humanoid
	return { control = control, target = target, sign = sign }
end

local function drop(one: Side?)
	if one then
		one.control:Destroy()
		one.target:Destroy()
	end
end

-- Puts the character's hands on the wheel; nil when the rig cannot do it.
function Hands.new(humanoid: Humanoid, chassis: BasePart): Hands?
	local character = humanoid.Parent
	if not character or not character:IsA("Model") then
		return nil
	end
	local left: Side?, right: Side? = nil, nil
	local ok, problem = pcall(function()
		left = side(character, humanoid, chassis, "Left", -1)
		right = side(character, humanoid, chassis, "Right", 1)
	end)
	if not ok or not left or not right then
		drop(left)
		drop(right)
		if not ok then
			log.warn("hands on the wheel unavailable: %s", tostring(problem))
		end
		return nil
	end
	return { left = left, right = right, travel = Hands.travel() }
end

function Hands.travel(): Travel
	return { reach = 0, stay = 0 }
end

-- Moves the hand on by `dt`; `shifting` while the lever moves by hand.
-- Returns its smoothed place, 0 on the wheel .. 1 on the lever.
function Hands.move(travel: Travel, shifting: boolean, dt: number): number
	travel.stay = if shifting then HANDS.rest else math.max(travel.stay - dt, 0)
	local goal = if travel.stay > 0 then 1 else 0
	local step = dt / HANDS.reach
	travel.reach += math.clamp(goal - travel.reach, -step, step)
	local t = travel.reach
	return t * t * (3 - 2 * t)
end

-- Grip pose in the wheel's joint frame (X axis toward the driver) for a hand
-- on side `sign` with the wheel turned `angle` radians to the right. Pure.
function Hands.grip(sign: number, angle: number, radius: number): CFrame
	local follow = math.rad(HANDS.follow)
	local around = sign * math.rad(HANDS.angle) + math.clamp(angle, -follow, follow)
	-- in the joint frame up is +Y and the driver's right is -Z
	-- (Motion.frame), clockwise as the driver sees it is a negative turn
	return CFrame.Angles(-around, 0, 0)
		* CFrame.new(0, radius * HANDS.grip, 0)
		* CFrame.Angles(sign * math.rad(HANDS.angle), 0, 0)
		* Hands.PALM
end

-- Hand axes in the joint frame: the forearm (hand +Y) points back at the
-- driver (joint +X), the thumb (hand -Z) up (joint +Y).
Hands.PALM = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, -1, 0))

-- Moves the hand targets. `angle` radians of steering wheel (right positive),
-- `shifting` true while the lever moves by hand. Never yields.
function Hands.step(hands: Hands, rig: MovingParts.Rig, angle: number, shifting: boolean, dt: number)
	local wheel = rig.joints.SteeringWheel
	if not wheel then
		return
	end
	local measured = wheel.part:GetAttribute("GripRadius")
	local size = wheel.part.Size
	local radius = if type(measured) == "number" then measured else math.max(size.X, size.Y, size.Z) / 2
	local frame = Motion.frame(wheel.rest.Position, wheel.rest.XVector)
	hands.left.target.CFrame = frame * Hands.grip(-1, angle, radius)
	local onWheel = frame * Hands.grip(1, angle, radius)

	local lever = rig.joints.Shifter
	local reach = Hands.move(hands.travel, shifting and lever ~= nil, dt)
	if lever and reach > 0 then
		local knob = lever.weld.C0 * lever.weld.C1:Inverse() * CFrame.new(0, lever.part.Size.Y / 2, 0)
		local onLever = CFrame.new(knob.Position) * CFrame.Angles(math.rad(35), 0, 0)
		hands.right.target.CFrame = onWheel:Lerp(onLever, reach)
	else
		hands.right.target.CFrame = onWheel
	end
end

function Hands.destroy(hands: Hands)
	drop(hands.left)
	drop(hands.right)
end

return Hands
