--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Types = require(Shared.Types)

type VehicleDef = VehicleCatalog.VehicleDef

export type BuildOptions = { plate: string?, unit: string?, display: boolean? }
export type WheelAnchors = { FL: Vector3, FR: Vector3, RL: Vector3, RR: Vector3 }

local VehicleBuilder = {}

local Names = GameConfig.VehicleParts

-- Height of the chassis part centre above the ground at rest.
local function chassisCentreHeight(def: VehicleDef): number
	local body = def.body
	return body.rideHeight + (body.height - body.rideHeight) * 0.5
end

-- Wheel centre positions in chassis-part space at static ride height.
function VehicleBuilder.wheelAnchors(def: VehicleDef): WheelAnchors
	local body = def.body
	local y = body.wheelRadius - chassisCentreHeight(def)
	local front, rear = -body.wheelbase / 2, body.wheelbase / 2
	return {
		FL = Vector3.new(-body.trackFront / 2, y, front),
		FR = Vector3.new(body.trackFront / 2, y, front),
		RL = Vector3.new(-body.trackRear / 2, y, rear),
		RR = Vector3.new(body.trackRear / 2, y, rear),
	}
end

local function weld(part: BasePart, to: BasePart)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = to
	constraint.Part1 = part
	constraint.Parent = part
end

-- Builds an unparented vehicle Model (see docs/ARCHITECTURE.md §6.2). Pivot
-- is the chassis part centre, LookVector = vehicle forward (-Z of the part).
function VehicleBuilder.build(def: VehicleDef, _loadout: Types.Loadout, options: BuildOptions?): Model
	local body = def.body
	local display = options ~= nil and options.display == true

	local model = Instance.new("Model")
	model.Name = def.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local chassis = Instance.new("Part")
	chassis.Name = Names.Root
	chassis.Size = Vector3.new(body.width, body.height - body.rideHeight, body.length)
	chassis.CFrame = CFrame.new(0, chassisCentreHeight(def), 0)
	chassis.Color = Color3.fromRGB(235, 236, 240)
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.Anchored = display
	chassis.CollisionGroup = GameConfig.CollisionGroups.Vehicle
	chassis.Parent = model
	model.PrimaryPart = chassis

	if not display then
		local seat = Instance.new("VehicleSeat")
		seat.Name = Names.Seat
		seat.Size = Vector3.new(2, 0.5, 2)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.Massless = true
		seat.HeadsUpDisplay = false
		seat.MaxSpeed = 0
		seat.Torque = 0
		seat.TurnSpeed = 0
		seat.CFrame = chassis.CFrame * CFrame.new(-body.width * 0.22, 0, -body.length * 0.05)
		seat.Parent = model
		weld(seat, chassis)
	end

	for _, groupName in { Names.Body, Names.Lightbar, Names.Lamps } do
		local group = Instance.new("Model")
		group.Name = groupName
		group.Parent = model
	end

	local wheels = Instance.new("Model")
	wheels.Name = Names.Wheels
	wheels.Parent = model
	local anchors = VehicleBuilder.wheelAnchors(def)
	for name, offset in anchors :: { [string]: Vector3 } do
		-- Wheel contract: Model <name> with PrimaryPart "Hub" (invisible) at the
		-- wheel centre. On a drivable car the Hub is joined to the chassis by a
		-- Weld named "Mount" (Part0 = Chassis, Part1 = Hub, C0 = wheel anchor in
		-- chassis space); the vehicle controllers animate Mount.C0 for
		-- suspension travel, steering and spin. Every other wheel part is
		-- welded to the Hub.
		local wheelModel = Instance.new("Model")
		wheelModel.Name = name
		local hub = Instance.new("Part")
		hub.Name = "Hub"
		hub.Size = Vector3.new(0.4, 0.4, 0.4)
		hub.Transparency = 1
		hub.CanCollide = false
		hub.CanQuery = false
		hub.CanTouch = false
		hub.Massless = true
		hub.Anchored = display
		hub.CFrame = chassis.CFrame * CFrame.new(offset)
		hub.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
		hub.Parent = wheelModel
		wheelModel.PrimaryPart = hub

		local tire = Instance.new("Part")
		tire.Name = "Tire"
		tire.Shape = Enum.PartType.Cylinder
		tire.Size = Vector3.new(body.wheelWidth, body.wheelRadius * 2, body.wheelRadius * 2)
		tire.CFrame = hub.CFrame
		tire.Color = Color3.fromRGB(24, 24, 26)
		tire.CanCollide = false
		tire.CanQuery = false
		tire.CanTouch = false
		tire.Massless = true
		tire.Anchored = display
		tire.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
		tire.Parent = wheelModel
		wheelModel.Parent = wheels

		if not display then
			weld(tire, hub)
			local mount = Instance.new("Weld")
			mount.Name = "Mount"
			mount.Part0 = chassis
			mount.Part1 = hub
			mount.C0 = CFrame.new(offset)
			mount.Parent = hub
		end
	end

	return model
end

function VehicleBuilder.applyLoadout(_model: Model, _def: VehicleDef, _loadout: Types.Loadout) end

return VehicleBuilder
