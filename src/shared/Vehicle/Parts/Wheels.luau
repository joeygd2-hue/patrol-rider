--!strict
--[[
	Wheels — the wheel rig every drivable car shares (part-built or mesh).

	Contract (read by VehicleController / RemoteVehicleController): the
	`Wheels` model holds models FL FR RL RR. Each has PrimaryPart `Hub`
	(invisible, 0.4 cube) at the wheel centre. On a drivable car the Hub is
	joined to the chassis by a Weld named `Mount` (Part0 = Chassis, Part1 =
	Hub, C0 = wheel anchor in chassis space); the controllers animate
	`Mount.C0` for suspension travel, steering and spin. Every other wheel
	part is welded to the Hub. A display build anchors everything instead.

	Part-built visual: a Rubber cylinder tyre plus a slightly wider Metal
	cylinder rim whose faces show on both sides (Cylinder axis = part X =
	the axle, research/05 §12.2).
]]

local Kit = require(script.Parent.Kit)

type Kit = Kit.Kit

local Wheels = {}

Wheels.ORDER = { "FL", "FR", "RL", "RR" }
Wheels.RIM_RATIO = 0.72 -- rim diameter / tyre diameter

local TIRE = Color3.fromRGB(30, 30, 32)
local RIM = Color3.fromRGB(190, 192, 196)

-- Creates the four wheel models with Hub + Mount and returns the hubs by
-- name. `visual` adds the tyre/rim parts to each (pass nil for mesh wheels).
function Wheels.rig(
	kit: Kit,
	parent: Instance,
	chassis: BasePart,
	anchors: { [string]: Vector3 },
	visual: ((kit: Kit, wheel: Model, hub: BasePart, name: string) -> ())?
): { [string]: BasePart }
	local hubs: { [string]: BasePart } = {}
	for _, name in Wheels.ORDER do
		local offset = anchors[name]
		local wheel = Instance.new("Model")
		wheel.Name = name
		local hub = Instance.new("Part")
		hub.Name = "Hub"
		hub.Size = Vector3.new(0.4, 0.4, 0.4)
		hub.Transparency = 1
		hub.CFrame = chassis.CFrame * CFrame.new(offset)
		hub.CastShadow = false
		Kit.makeVisual(hub, kit.display)
		hub.Parent = wheel
		wheel.PrimaryPart = hub
		wheel.Parent = parent
		if not kit.display then
			local mount = Instance.new("Weld")
			mount.Name = "Mount"
			mount.Part0 = chassis
			mount.Part1 = hub
			mount.C0 = CFrame.new(offset)
			mount.Parent = hub
		end
		hubs[name] = hub
		if visual then
			local wheelKit = Kit.new(hub, kit.display)
			-- wheel parts are placed at hub.CFrame (already world space)
			visual(wheelKit, wheel, hub, name)
		end
	end
	return hubs
end

-- Tyre + rim visual for the part-built car (two parts per wheel).
function Wheels.partVisual(radius: number, width: number): (kit: Kit, wheel: Model, hub: BasePart, name: string) -> ()
	return function(kit: Kit, wheel: Model, hub: BasePart, _name: string)
		Kit.part(
			kit,
			wheel,
			"Tire",
			Vector3.new(width, radius * 2, radius * 2),
			hub.CFrame,
			TIRE,
			Enum.Material.Rubber,
			{ shape = Enum.PartType.Cylinder, skin = "tire", shadow = true }
		)
		local rim = radius * 2 * Wheels.RIM_RATIO
		Kit.part(
			kit,
			wheel,
			"Rim",
			Vector3.new(width + 0.06, rim, rim),
			hub.CFrame,
			RIM,
			Enum.Material.Metal,
			{ shape = Enum.PartType.Cylinder, skin = "rim", reflectance = 0.2, shadow = false }
		)
	end
end

return Wheels
