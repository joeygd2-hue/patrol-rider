--!strict
--[[
	Arms — the driver's own arms in the cockpit view: gloved hands closed round
	the rim and uniform sleeves (pack `kit_driver`,
	assets/blender/carkit/driver.py).

	The avatar cannot play this part: its hands are about as wide as the
	steering wheel, its arms (1.6 studs) end short of a wheel that is 2 to 2.5
	studs from the eye, and its chest sits in front of the camera. So the
	cockpit view hides the avatar (CockpitController) and shows these arms.
	Other players and the chase view keep the avatar.

	Every limb is one or more parts on the chassis by a Weld; `step` poses the
	welds each frame. The shoulders hang from the eye point and lean forward
	when a hand would not reach. Until the meshes are built, or where the
	experience does not allow them, slim plain parts stand in.

	`grip`, `atLever` and `elbow` are pure. Nothing here yields.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Hands = require(script.Parent.Hands)
local MeshFactory = require(script.Parent.Parent.CarMesh.MeshFactory)
local Motion = require(Shared.Vehicle.Parts.Motion)
local MovingParts = require(script.Parent.MovingParts)

local ARMS = CockpitConfig.Arms
local HANDS = CockpitConfig.Hands

type Limb = { name: string, weld: Weld, offset: CFrame }
export type Arms = {
	chassis: BasePart,
	eye: Vector3, -- chassis space
	folder: Folder,
	limbs: { Limb },
	light: Attachment, -- the cabin light
	meshes: boolean, -- modelled arms, not the stand-ins
	travel: Hands.Travel,
}

local Arms = {}

Arms.PACK = "kit_driver"
Arms.FOLDER = "DriverArms"

-- Sizes drawn in driver.py, millimetres -> studs
local MM = 280
Arms.FOREARM = 255 / MM
Arms.UPPER = 285 / MM
Arms.WRIST = Vector3.new(34, -16, 92) / MM -- in the glove's axes, right hand

-- Glove axes (x away from the hub, y to the thumb, z to the driver) in the
-- wheel's joint frame, whose X axis points at the driver.
local RIGHT = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.zAxis, Vector3.xAxis)
local LEFT = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, -Vector3.zAxis, Vector3.xAxis)

-- Glove on the rim's centre line (`radius`) with the wheel turned `angle`
-- radians to the right; `sign` -1 left hand, 1 right hand. Joint frame. Pure.
function Arms.grip(sign: number, angle: number, radius: number): CFrame
	local follow = math.rad(HANDS.follow)
	local around = sign * math.rad(HANDS.angle) + math.clamp(angle, -follow, follow)
	return CFrame.Angles(-around, 0, 0) * CFrame.new(0, radius, 0) * (if sign > 0 then RIGHT else LEFT)
end

-- Right glove over a lever's knob: palm on top, thumb to the driver. Pure.
function Arms.atLever(knob: Vector3): CFrame
	return CFrame.fromMatrix(knob, Vector3.yAxis, -Vector3.xAxis, Vector3.zAxis)
end

-- Two bones from `shoulder` to `wrist`: the elbow, and the shoulder, which
-- comes forward when the wrist is further than the slightly bent arm. Pure.
function Arms.elbow(shoulder: Vector3, wrist: Vector3, sign: number): (Vector3, Vector3)
	local upper, fore = Arms.UPPER, Arms.FOREARM
	local line = wrist - shoulder
	local far = (upper + fore) * ARMS.bend
	local near = math.abs(upper - fore) + 0.05
	local length = math.clamp(line.Magnitude, near, far)
	local direction = if line.Magnitude > 1e-4 then line.Unit else -Vector3.zAxis
	shoulder = wrist - direction * length
	local along = (upper * upper - fore * fore + length * length) / (2 * length)
	local aside = math.sqrt(math.max(upper * upper - along * along, 0))
	local pole = Vector3.new(sign * ARMS.elbow.X, ARMS.elbow.Y, ARMS.elbow.Z)
	pole -= direction * pole:Dot(direction)
	pole = if pole.Magnitude > 1e-4 then pole.Unit else -Vector3.yAxis
	return shoulder + direction * along + pole * aside, shoulder
end

-- Limb frame: origin at `from`, +Y toward `to`.
local function bone(from: Vector3, to: Vector3): CFrame
	local y = (to - from).Unit
	local helper = if math.abs(y.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local z = helper:Cross(y).Unit
	return CFrame.fromMatrix(from, y:Cross(z), y, z)
end

--------------------------------------------------------------------------
-- Parts
--------------------------------------------------------------------------

-- name -> size, offset, colour and shape of the plain stand-ins
local function plain(name: string): (Vector3, CFrame, Color3, Enum.PartType)
	local along = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X
	if name == "Forearm" then
		return Vector3.new(Arms.FOREARM, 0.29, 0.29),
			CFrame.new(0, Arms.FOREARM / 2, 0) * along,
			ARMS.sleeve,
			Enum.PartType.Cylinder
	elseif name == "UpperArm" then
		return Vector3.new(Arms.UPPER, 0.36, 0.36),
			CFrame.new(0, Arms.UPPER / 2, 0) * along,
			ARMS.sleeve,
			Enum.PartType.Cylinder
	end
	local side = if name == "GloveL" then -1 else 1
	return Vector3.new(0.17, 0.32, 0.4), CFrame.new(side * 0.07, 0, 0.1), ARMS.glove, Enum.PartType.Block
end

local function attach(arms: Arms, name: string, part: BasePart, offset: CFrame)
	part.Name = name
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
	part.CFrame = arms.chassis.CFrame
	local weld = Instance.new("Weld")
	weld.Name = "Arm"
	weld.Part0 = arms.chassis
	weld.Part1 = part
	weld.Parent = part
	part.Parent = arms.folder
	table.insert(arms.limbs, { name = name, weld = weld, offset = offset })
end

local PIECES = { "GloveL", "GloveR", "Forearm", "UpperArm" }

local function build(arms: Arms)
	arms.folder:ClearAllChildren()
	table.clear(arms.limbs)
	local set = MeshFactory.get(Arms.PACK)
	arms.meshes = set ~= nil
	local function add(name: string, piece: string)
		if set then
			for _, one in set.pieces do
				if one.name == piece then
					attach(arms, name, one.template:Clone(), CFrame.new(one.offset))
				end
			end
			return
		end
		local size, offset, color, shape = plain(piece)
		local part = Instance.new("Part")
		part.Shape = shape
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.Fabric
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		attach(arms, name, part, offset)
	end
	for _, piece in PIECES do
		if string.sub(piece, 1, 5) == "Glove" then
			add(piece, piece)
		else
			add(piece .. "L", piece)
			add(piece .. "R", piece)
		end
	end
end

-- Has the meshes built ahead of time (called when the player sits down).
function Arms.prepare()
	MeshFactory.request(Arms.PACK, ARMS.priority, function() end)
end

local function cabinLight(chassis: BasePart, eye: Vector3): Attachment
	local look = CockpitConfig.CabinLight
	local at = Instance.new("Attachment")
	at.Name = "CabinLight"
	at.Position = eye + look.at
	local light = Instance.new("PointLight")
	light.Color = look.color
	light.Brightness = look.brightness
	light.Range = look.range
	light.Shadows = false
	light.Parent = at
	at.Parent = chassis
	return at
end

-- Arms and cabin light on `chassis` for an eye at `eye` (chassis space), shown
-- at once.
function Arms.new(model: Model, chassis: BasePart, eye: Vector3): Arms
	local folder = Instance.new("Folder")
	folder.Name = Arms.FOLDER
	local arms: Arms = {
		chassis = chassis,
		eye = eye,
		folder = folder,
		limbs = {},
		light = cabinLight(chassis, eye),
		meshes = false,
		travel = Hands.travel(),
	}
	build(arms)
	folder.Parent = model
	return arms
end

function Arms.destroy(arms: Arms)
	arms.folder:Destroy()
	arms.light:Destroy()
	table.clear(arms.limbs)
end

--------------------------------------------------------------------------
-- Poses
--------------------------------------------------------------------------

-- Rim centre line of the bound steering wheel.
local function rimOf(wheel: BasePart): number
	local measured = wheel:GetAttribute("GripRadius")
	if type(measured) == "number" then
		return measured
	end
	return math.max(wheel.Size.X, wheel.Size.Y, wheel.Size.Z) / 2 - ARMS.rim
end

-- Poses both arms. `angle` radians of steering wheel (right positive),
-- `shifting` true while the lever moves by hand. Never yields.
function Arms.step(arms: Arms, rig: MovingParts.Rig, angle: number, shifting: boolean, dt: number)
	local wheel = rig.joints.SteeringWheel
	if not wheel then
		return
	end
	if not arms.meshes and MeshFactory.get(Arms.PACK) then
		build(arms)
	end
	local radius = rimOf(wheel.part)
	local frame = Motion.frame(wheel.rest.Position, wheel.rest.XVector)
	local left = frame * Arms.grip(-1, angle, radius)
	local right = frame * Arms.grip(1, angle, radius)
	local lever = rig.joints.Shifter
	local reach = Hands.move(arms.travel, shifting and lever ~= nil, dt)
	if lever and reach > 0 then
		local knob = lever.weld.C0 * lever.weld.C1:Inverse() * CFrame.new(0, lever.part.Size.Y / 2, 0)
		right = right:Lerp(Arms.atLever(knob.Position), reach)
	end
	local poses: { [string]: CFrame } = { GloveL = left, GloveR = right }
	for sign, hand in { [-1] = left, [1] = right } :: { [number]: CFrame } do
		local side = if sign < 0 then "L" else "R"
		local wrist = hand * Vector3.new(sign * Arms.WRIST.X, Arms.WRIST.Y, Arms.WRIST.Z)
		local rest = arms.eye + Vector3.new(sign * ARMS.shoulder.X, ARMS.shoulder.Y, ARMS.shoulder.Z)
		local elbow, shoulder = Arms.elbow(rest, wrist, sign)
		poses["Forearm" .. side] = bone(wrist, elbow)
		poses["UpperArm" .. side] = bone(elbow, shoulder)
	end
	for _, limb in arms.limbs do
		limb.weld.C0 = poses[limb.name] * limb.offset
	end
end

return Arms
