--!strict
--[[
	VehicleController — drives the local player's own vehicle.

	Starts when the local character sits in the DriveSeat of a model whose
	OwnerUserId attribute is the local player, and stops when it leaves the
	seat or the model goes away. While driving, once per rendered frame:

	  PreSimulation   the road under and ahead of the four wheels (ChassisProbe;
	                  casts exclude the vehicle and all characters) ->
	                  ChassisSim.step -> world-space VectorForce
	                  and Torque on a centre-of-mass attachment, held by the
	                  engine through its 240 Hz physics steps
	  PostSimulation  read back the velocity, fire Impact on a velocity
	                  discontinuity, write each wheel Hub's Mount weld C0
	                  (suspension travel, steer, spin), refresh DriveState

	The engine owns the body; ChassisSim only supplies forces. Network
	ownership is assigned by the server (VehicleService); forces written
	before it arrives are ignored by the engine, harmlessly.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChassisBridge = require(Shared.Vehicle.ChassisBridge)
local ChassisProbe = require(Shared.Vehicle.ChassisProbe)
local ChassisSim = require(Shared.Vehicle.ChassisSim)
local ChassisSpec = require(Shared.Vehicle.ChassisSpec)
local ChassisTuning = require(Shared.Vehicle.ChassisTuning)
local ChassisTypes = require(Shared.Vehicle.ChassisTypes)
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Trove = require(Shared.Core.Trove)
local Types = require(Shared.Types)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local InputController = require(script.Parent.InputController)
local NotificationController = require(script.Parent.NotificationController)
local ProfileController = require(script.Parent.ProfileController)

local log = Log.scope("Vehicle")

local Attr = GameConfig.VehicleAttributes
local Parts = GameConfig.VehicleParts

local VehicleController = {
	Priority = 30,
	Entered = Signal.new() :: Signal.Signal<Model, string>,
	Exited = Signal.new() :: Signal.Signal<>,
	-- (relative speed in studs/s, world position)
	Impact = Signal.new() :: Signal.Signal<number, Vector3>,
}

-- Velocity jump (studs/s) beyond what the held force explains that counts as an impact.
VehicleController.IMPACT_THRESHOLD = 18
local IMPACT_COOLDOWN = 0.25
local FILTER_REFRESH = 1 -- seconds between refreshes of the cast exclusion list
local MASS_REFRESH = 1

type Session = {
	model: Model,
	root: BasePart,
	seat: VehicleSeat,
	humanoid: Humanoid,
	vehicleId: string,
	stock: ChassisTypes.ChassisSpec, -- as in the catalog, on this model's wheels
	spec: ChassisTypes.ChassisSpec, -- with the fitted performance parts
	refit: boolean, -- parts changed: rebuild `spec` before the next step
	state: ChassisTypes.ChassisState,
	input: ChassisTypes.ChassisInput,
	body: ChassisTypes.BodyState,
	contacts: { ChassisTypes.WheelContact },
	cast: ChassisProbe.Cast,
	mounts: { Weld? },
	anchors: { Vector3 },
	force: VectorForce,
	torque: Torque,
	params: RaycastParams,
	trove: Trove.Trove,
	drive: Types.DriveState,
	mass: number,
	velocityBefore: Vector3,
	appliedForce: Vector3,
	lastImpact: number,
	filterTimer: number,
	massTimer: number,
	clock: number,
}

local session: Session? = nil
local shiftUpLatched = false
local shiftDownLatched = false
local boostKey = false
local boostExternal = false

-- Live state of the locally driven vehicle; nil when not driving. Do not mutate.
function VehicleController.getState(): Types.DriveState?
	return if session then session.drive else nil
end

-- The model being driven, or nil.
function VehicleController.getModel(): Model?
	return if session then session.model else nil
end

-- True while the Focus boost is actually adding power this frame.
function VehicleController.isBoosting(): boolean
	return session ~= nil and session.state.boosting
end

-- Focus boost (pursuit); the chassis applies a short power increase while true.
function VehicleController.setBoost(active: boolean)
	boostExternal = active
end

local function readMass(root: BasePart): number
	local ok, mass = pcall(function(): number
		return root.AssemblyMass
	end)
	if ok and type(mass) == "number" and mass > 0 then
		return mass
	end
	return root:GetMass()
end

local function refreshFilter(s: Session)
	local exclude: { Instance } = { s.model }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	s.params.FilterDescendantsInstances = exclude
end

local function isOwnDriveSeat(seat: Instance?): (boolean, Model?)
	if seat == nil or not seat:IsA("VehicleSeat") or seat.Name ~= Parts.Seat then
		return false, nil
	end
	local model = seat.Parent
	if model == nil or not model:IsA("Model") then
		return false, nil
	end
	local owner = model:GetAttribute(Attr.OwnerUserId)
	local player = Players.LocalPlayer
	return player ~= nil and owner == player.UserId, model
end

local function transmission(): "auto" | "manual"
	return if ProfileController.getSetting("transmission") == "manual" then "manual" else "auto"
end

local function exit()
	local s = session
	if not s then
		return
	end
	session = nil
	s.trove:Clean()
	if s.model.Parent then
		for index = 1, 4 do
			local mount = s.mounts[index]
			if mount then
				mount.C0 = CFrame.new(s.anchors[index])
			end
		end
	end
	s.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	InputController.setDriving(false)
	log.debug("left %s", s.vehicleId)
	VehicleController.Exited:Fire()
end

local function preSimulation(s: Session, dt: number)
	local root = s.root
	s.clock += dt
	s.filterTimer -= dt
	if s.filterTimer <= 0 then
		s.filterTimer = FILTER_REFRESH
		refreshFilter(s)
	end
	s.massTimer -= dt
	if s.massTimer <= 0 then
		s.massTimer = MASS_REFRESH
		s.mass = readMass(root)
	end

	if s.refit then
		s.refit = false
		s.spec = ChassisTuning.apply(s.stock, s.model)
	end

	local gravity = workspace.Gravity
	local velocity = root.AssemblyLinearVelocity
	ChassisBridge.writeBody(s.body, root.CFrame, velocity, root.AssemblyAngularVelocity, s.mass, root.Size, gravity)

	ChassisProbe.update(s.spec, s.body, s.contacts, dt, s.cast)

	local drive = InputController.getDrive()
	local input = s.input
	input.throttle = drive.throttle
	input.brake = drive.brake
	input.steer = drive.steer
	input.handbrake = drive.handbrake
	input.shiftUp = shiftUpLatched
	input.shiftDown = shiftDownLatched
	shiftUpLatched, shiftDownLatched = false, false
	input.boost = boostKey or boostExternal
	input.manual = s.drive.transmission == "manual"
	input.steerAssist = ProfileController.getSetting("steeringAssist") ~= false
	local traction = ProfileController.getSetting("tractionControl") ~= false
	input.tcs = if traction then nil else false -- nil: the car's own setting
	input.stability = input.tcs

	local out = ChassisSim.step(s.spec, s.state, input, s.body, s.contacts, dt)
	local force = Vector3.new(out.fx, out.fy, out.fz)
	s.force.Force = force
	s.torque.Torque = Vector3.new(out.tx, out.ty, out.tz)
	s.velocityBefore = velocity
	s.appliedForce = force
end

local function postSimulation(s: Session, dt: number)
	local root = s.root
	local velocity = root.AssemblyLinearVelocity
	local jump = ChassisBridge.impactSpeed(s.velocityBefore, velocity, s.appliedForce, s.mass, workspace.Gravity, dt)
	if jump > VehicleController.IMPACT_THRESHOLD and s.clock - s.lastImpact > IMPACT_COOLDOWN then
		s.lastImpact = s.clock
		VehicleController.Impact:Fire(jump, root.CFrame.Position)
	end

	local out = s.state.out
	for index = 1, 4 do
		local mount = s.mounts[index]
		if mount then
			local wheel = out.wheels[index]
			mount.C0 = ChassisBridge.wheelC0(s.anchors[index], wheel.offset, wheel.steer, wheel.spin)
		end
	end

	local drive = s.drive
	local input = s.input
	drive.speed = out.speed
	drive.rpm = out.rpm
	drive.gear = out.gear
	drive.throttle = s.state.throttle
	drive.brake = input.brake
	drive.steer = input.steer
	drive.handbrake = input.handbrake
	drive.slip = out.slip
	drive.drift = out.drift
	drive.grounded = out.grounded
	drive.shifting = out.shifting
	drive.transmission = transmission()
end

-- Starts driving `model` (the local player's vehicle) from `seat`.
local function enter(model: Model, seat: VehicleSeat, humanoid: Humanoid)
	exit()
	local vehicleId = model:GetAttribute(Attr.VehicleId)
	local def = if type(vehicleId) == "string" then VehicleCatalog.get(vehicleId) else nil
	local root = model.PrimaryPart
	if not def or not root then
		log.warn("cannot drive %s: unknown vehicle or no chassis part", model.Name)
		return
	end

	-- Wheel anchors as built (Mount.C0, chassis space); a body whose wheels
	-- are not where the catalog dimensions put them gets matching geometry.
	local stock = def.chassis
	local wheels = model:FindFirstChild(Parts.Wheels)
	local mounts: { Weld? } = {}
	local anchors: { Vector3 } = {}
	local g = stock.geometry
	for index, name in ChassisTypes.WHEEL_NAMES do
		local fallback = Vector3.new(g.wheelX[index], g.wheelY[index], g.wheelZ[index])
		local wheel = wheels and wheels:FindFirstChild(name)
		local hub = wheel and wheel:FindFirstChild("Hub")
		local mount = hub and hub:FindFirstChild("Mount")
		if mount and mount:IsA("Weld") then
			mounts[index] = mount
			anchors[index] = mount.C0.Position
		else
			anchors[index] = fallback
		end
	end
	local expected = {}
	for index = 1, 4 do
		expected[index] = Vector3.new(g.wheelX[index], g.wheelY[index], g.wheelZ[index])
	end
	if ChassisBridge.anchorsDiffer(anchors, expected, 0.05) then
		stock = ChassisSpec.withGeometry(
			stock,
			ChassisSpec.geometryFromHubs(ChassisBridge.hubsFromAnchors(anchors), g.radius[1])
		)
	end

	local spec = ChassisTuning.apply(stock, model)

	local trove = Trove.new()
	local attachment = Instance.new("Attachment")
	attachment.Name = "ChassisCenter"
	local force = Instance.new("VectorForce")
	force.Name = "ChassisForce"
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Attachment0 = attachment
	local torque = Instance.new("Torque")
	torque.Name = "ChassisTorque"
	torque.RelativeTo = Enum.ActuatorRelativeTo.World
	torque.Torque = Vector3.zero
	torque.Attachment0 = attachment
	attachment.Parent = root
	force.Parent = root
	torque.Parent = root
	trove:Add(force)
	trove:Add(torque)
	trove:Add(attachment)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true

	local state = ChassisSim.newState(spec)
	local s: Session = {
		model = model,
		root = root,
		seat = seat,
		humanoid = humanoid,
		vehicleId = vehicleId :: string,
		stock = stock,
		spec = spec,
		refit = false,
		state = state,
		input = {
			throttle = 0,
			brake = 0,
			steer = 0,
			handbrake = false,
			shiftUp = false,
			shiftDown = false,
			boost = false,
			manual = false,
		},
		body = ChassisBridge.newBody(),
		contacts = ChassisBridge.newContacts(),
		cast = ChassisBridge.caster(params),
		mounts = mounts,
		anchors = anchors,
		force = force,
		torque = torque,
		params = params,
		trove = trove,
		drive = {
			model = model,
			vehicleId = vehicleId :: string,
			speed = 0,
			rpm = spec.engine.idle,
			redline = spec.engine.redline,
			gear = 1,
			gearCount = #spec.gearbox.ratios,
			throttle = 0,
			brake = 0,
			steer = 0,
			handbrake = false,
			slip = 0,
			drift = 0,
			grounded = false,
			shifting = false,
			transmission = transmission(),
		},
		mass = readMass(root),
		velocityBefore = Vector3.zero,
		appliedForce = Vector3.zero,
		lastImpact = -math.huge,
		filterTimer = 0,
		massTimer = MASS_REFRESH,
		clock = 0,
	}
	refreshFilter(s)
	session = s

	trove:Add(RunService.PreSimulation:Connect(function(dt: number)
		if session == s then
			preSimulation(s, dt)
		end
	end))
	trove:Add(RunService.PostSimulation:Connect(function(dt: number)
		if session == s then
			postSimulation(s, dt)
		end
	end))
	trove:Add(model.AttributeChanged:Connect(function(name: string)
		if ChassisTuning.isAttribute(name) then
			s.refit = true -- the server writes one attribute per category: once per frame is enough
		end
	end))
	trove:Add(model.AncestryChanged:Connect(function()
		if model.Parent == nil and session == s then
			exit()
		end
	end))
	trove:Add(model.Destroying:Connect(function()
		if session == s then
			exit()
		end
	end))

	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	InputController.setDriving(true)
	log.debug("driving %s", vehicleId)
	VehicleController.Entered:Fire(model, vehicleId :: string)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Seated:Connect(function(active: boolean, seatPart: BasePart?)
		if active then
			local own, model = isOwnDriveSeat(seatPart)
			if own and model then
				enter(model, seatPart :: VehicleSeat, humanoid)
			end
		elseif session and session.humanoid == humanoid then
			exit()
		end
	end)
	humanoid.Died:Connect(function()
		if session and session.humanoid == humanoid then
			exit()
		end
	end)
end

local function onAction(actionId: string, pressed: boolean)
	if actionId == "ShiftUp" then
		shiftUpLatched = shiftUpLatched or pressed
	elseif actionId == "ShiftDown" then
		shiftDownLatched = shiftDownLatched or pressed
	elseif actionId == "Boost" then
		boostKey = pressed
	elseif not pressed then
		return
	elseif actionId == "Traction" then
		if session then
			local on = ProfileController.getSetting("tractionControl") == false
			ProfileController.setSetting("tractionControl", on)
			NotificationController.toast({
				kind = "info",
				title = if on then "TRACTION CONTROL ON" else "TRACTION CONTROL OFF",
				body = if on
					then "The car grips and catches itself."
					else "Flick with the handbrake, stay on the gas, steer the angle.",
				duration = 2.5,
			})
		end
	elseif actionId == "Recover" then
		if session then
			Net.fire("RequestRecover")
		end
	elseif actionId == "ExitVehicle" then
		local s = session
		if s then
			s.humanoid.Sit = false
			exit()
		end
	end
end

function VehicleController.Init(_self: any) end

function VehicleController.Start(_self: any)
	InputController.Action:Connect(onAction)
	local player = Players.LocalPlayer
	if not player then
		return
	end
	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(watchCharacter, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return VehicleController
