--!strict
--[[
	MeshBody — loads a mesh vehicle delivered by the local session
	(docs/LOCAL_SESSION.md "Vehicle mesh contract v1"):
	`assets/models/vehicles/<vehicleId>.rbxm` -> ReplicatedStorage.Assets.vehicles.<id>.

	The game keeps its own invisible Chassis collider, seat and wheel
	Hub/Mount rig; the template supplies the look:
	  Body (paintable shell), Trim, Glass, Interior, Wheel (one wheel, axle
	  along X, instanced four times, left side turned 180 degrees), the twelve
	  lamps, PlateFront/PlateRear/ClusterScreen/DashScreen quads, and empties
	  (Attachments or tiny parts) WheelFL/FR/RL/RR, SeatDriver, LightbarMount.
	Optional paint panels `Body_<panel>` (MeshBody.PANELS: Body_door, Body_roof,
	...) take the livery colour of that panel; `Body` is the rest of the shell.
	Names of the mesh-pack contract work here too (Mesh/PartRoles): `Metal`,
	separate `WheelRim`, `WheelTire`, `WheelDisc`, `WheelCaliper` instead of
	`Wheel` (saved like it: on one spot, axle along X, outer face +X), and the
	moving parts (SteeringWheel, Shifter, pedals, needles), each with an
	Attachment `Pivot` whose axis (X) is the one it turns about.

	The template frame is recovered from the wheel empties (their centroid is
	the centre of the wheelbase/track; the ground is one wheel radius below),
	so it does not matter where the model sat when it was saved. Forward must
	be -Z (checked). `validate` never touches the template; `build` clones it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent.Parent
local Types = require(Shared.Types)
local PartRoles = require(script.Parent.Parent.Mesh.PartRoles)
local Kit = require(script.Parent.Kit)
local Lamps = require(script.Parent.Lamps)
local Motion = require(script.Parent.Motion)
local Wheels = require(script.Parent.Wheels)
local Labels = require(script.Parent.Labels)

type Kit = Kit.Kit

local MeshBody = {}

MeshBody.SIZE_TOLERANCE = 0.03 -- contract: overall size within 3 % of the BodySpec
MeshBody.SIZE_FLOOR = 0.15 -- studs: never fail on less than this
MeshBody.MAX_PARTS = 38 -- visual parts (excluding empties and the wheel templates)
MeshBody.EMPTIES = { "WheelFL", "WheelFR", "WheelRL", "WheelRR", "SeatDriver", "LightbarMount" }
MeshBody.SHELL = { "Body", "Trim", "Glass", "Interior" }
MeshBody.PANELS = PartRoles.PANELS
MeshBody.WHEEL_PARTS = { "WheelRim", "WheelTire", "WheelDisc", "WheelCaliper" }
MeshBody.REAR_PARTS = { "RearRim", "RearTire", "RearDisc", "RearCaliper" } -- optional: replace the Wheel* ones there
MeshBody.QUADS = { PlateFront = "Front", PlateRear = "Back", ClusterScreen = "Back", DashScreen = "Back" }

export type Info = {
	frame: CFrame, -- template frame (template space -> build space is frame:Inverse())
	empties: { [string]: Vector3 }, -- build space
	parts: number,
}

-- The delivered template for `name` under ReplicatedStorage.Assets.<category>
-- (any class: `validate` rejects non-Models), or nil when it was never
-- delivered. Never yields.
function MeshBody.find(category: string, name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(category)
	return folder and folder:FindFirstChild(name)
end

local function emptyPosition(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.CFrame.Position
	elseif instance:IsA("Attachment") then
		local parent = instance.Parent
		if parent and parent:IsA("BasePart") then
			return (parent.CFrame * instance.CFrame).Position
		end
	end
	return nil
end

-- "Body" -> "body", "Body_door" -> "door"; nil when the name is not a paint
-- shell. The panel is returned as written: `validate` rejects unknown ones.
local function panelOf(name: string): string?
	if name == "Body" then
		return "body"
	end
	return string.match(name, "^Body_(.+)$")
end

local function isWheel(instance: Instance): boolean
	local name = instance.Name
	return name == "Wheel"
		or table.find(MeshBody.WHEEL_PARTS, name) ~= nil
		or table.find(MeshBody.REAR_PARTS, name) ~= nil
end

local function isEmpty(instance: Instance): boolean
	return table.find(MeshBody.EMPTIES, instance.Name) ~= nil
end

-- Checks a template against the contract. Returns ok, the problems found
-- (each naming what failed) and, when ok, the frame and empties. Pure.
function MeshBody.validate(template: Instance, spec: Types.BodySpec): (boolean, { string }, Info?)
	local problems: { string } = {}
	if not template:IsA("Model") then
		return false, { "template is a " .. template.ClassName .. ", not a Model" }, nil
	end
	local bodyPart = template:FindFirstChild("Body", true)
	if not bodyPart or not bodyPart:IsA("BasePart") then
		table.insert(problems, "missing BasePart 'Body'")
	end
	local wheel = template:FindFirstChild("Wheel", true)
	local rim, tire = template:FindFirstChild("WheelRim", true), template:FindFirstChild("WheelTire", true)
	local whole = wheel ~= nil and wheel:IsA("BasePart")
	local split = rim ~= nil and rim:IsA("BasePart") and tire ~= nil and tire:IsA("BasePart")
	if not whole and not split then
		table.insert(problems, "missing BasePart 'Wheel' (or 'WheelRim' and 'WheelTire')")
	end
	local raw: { [string]: Vector3 } = {}
	for _, name in { "WheelFL", "WheelFR", "WheelRL", "WheelRR" } do
		local found = template:FindFirstChild(name, true)
		local position = found and emptyPosition(found)
		if position then
			raw[name] = position
		else
			table.insert(problems, "missing wheel empty '" .. name .. "'")
		end
	end
	local visual = 0
	for _, d in template:GetDescendants() do
		if d:IsA("BasePart") and not isEmpty(d) and not isWheel(d) then
			visual += 1
			local panel = panelOf(d.Name)
			if panel and panel ~= "body" and not table.find(MeshBody.PANELS, panel) then
				table.insert(problems, "unknown paint panel '" .. d.Name .. "'")
			end
		end
	end
	if visual > MeshBody.MAX_PARTS then
		table.insert(problems, string.format("%d visual parts (max %d)", visual, MeshBody.MAX_PARTS))
	end
	if #problems > 0 then
		return false, problems, nil
	end

	local fl, fr, rl, rr = raw.WheelFL, raw.WheelFR, raw.WheelRL, raw.WheelRR
	if (fl.Z + fr.Z) / 2 >= (rl.Z + rr.Z) / 2 then
		table.insert(problems, "front wheels are not toward -Z (forward must be -Z)")
	end
	if fl.X >= fr.X or rl.X >= rr.X then
		table.insert(problems, "left wheels are not toward -X")
	end
	local centre = (fl + fr + rl + rr) / 4
	local frame = CFrame.new(centre.X, centre.Y - spec.wheelRadius, centre.Z)

	-- overall size from the shell parts, in template-frame axes
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, part in template:GetDescendants() do
		if part:IsA("BasePart") and (table.find(MeshBody.SHELL, part.Name) or panelOf(part.Name)) then
			local cf = frame:ToObjectSpace(part.CFrame)
			local half = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
						minV = Vector3.new(math.min(minV.X, p.X), math.min(minV.Y, p.Y), math.min(minV.Z, p.Z))
						maxV = Vector3.new(math.max(maxV.X, p.X), math.max(maxV.Y, p.Y), math.max(maxV.Z, p.Z))
					end
				end
			end
		end
	end
	local size = maxV - minV
	for _, axis in
		{ { "length", size.Z, spec.length }, { "width", size.X, spec.width }, { "height", maxV.Y, spec.height } }
	do
		local label, got, want = axis[1] :: string, axis[2] :: number, axis[3] :: number
		local allowed = math.max(want * MeshBody.SIZE_TOLERANCE, MeshBody.SIZE_FLOOR)
		if math.abs(got - want) > allowed then
			table.insert(
				problems,
				string.format("%s %.2f studs, BodySpec says %.2f (allowed +/- %.2f)", label, got, want, allowed)
			)
		end
	end
	if #problems > 0 then
		return false, problems, nil
	end

	local empties: { [string]: Vector3 } = {}
	for _, name in MeshBody.EMPTIES do
		local found = template:FindFirstChild(name, true)
		local position = found and emptyPosition(found)
		if position then
			empties[name] = frame:PointToObjectSpace(position)
		end
	end
	return true, problems, { frame = frame, empties = empties, parts = visual }
end

-- Clones a validated template into the vehicle model: shell parts into
-- `body`, lamps into `lamps`, a wheel rig at the template's wheel empties.
-- `chassis` must sit at (0, chassisY, 0); returns the wheel anchors used
-- (chassis space). Never yields.
function MeshBody.build(
	template: Model,
	info: Info,
	kit: Kit,
	chassis: BasePart,
	body: Model,
	lamps: Model,
	wheels: Model,
	chassisY: number,
	plateText: string
): { [string]: Vector3 }
	local clone = template:Clone()
	local toBuild = info.frame:Inverse()
	local wheelTemplates: { BasePart } = {}
	local wheelNames: { [string]: boolean } = {}
	local placed: { BasePart } = {}
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			if isWheel(d) then
				table.insert(wheelTemplates, d)
				wheelNames[d.Name] = true
			elseif not isEmpty(d) then
				table.insert(placed, d)
			end
		end
	end
	for _, part in placed do
		local cf = toBuild * part.CFrame
		local pivot = part:FindFirstChild("Pivot")
		local motion = if pivot and pivot:IsA("Attachment") then cf * pivot.CFrame else nil
		for _, child in part:GetChildren() do
			-- drop empties, imported joints and anything that is not visual
			if child:IsA("Attachment") or child:IsA("JointInstance") or child:IsA("WeldConstraint") then
				child:Destroy()
			end
		end
		part.Parent = nil
		Kit.makeVisual(part, kit.display)
		part.CFrame = cf
		local kind = Lamps.kindOf(part.Name)
		if kind and table.find(Lamps.NAMES, part.Name) then
			Lamps.tag(part, kind)
			part.Parent = lamps
		else
			local panel = panelOf(part.Name)
			if panel then
				part:SetAttribute("Skin", "paint")
				part:SetAttribute("Panel", panel)
			else
				local role = PartRoles.get(part.Name)
				if role and (role.skin == "glass" or role.skin == "seat") then
					part:SetAttribute("Skin", role.skin)
				end
			end
			local face = MeshBody.QUADS[part.Name]
			if face then
				if part.Name == "PlateFront" or part.Name == "PlateRear" then
					part:SetAttribute("Skin", "plate")
					local gui =
						Labels.gui("Gui", (Enum.NormalId :: any)[face], plateText, Color3.fromRGB(24, 34, 80), 90)
					Labels.fit(
						gui:FindFirstChild("Text") :: TextLabel,
						Labels.PLATE_CHARS,
						math.max(part.Size.X, part.Size.Z),
						part.Size.Y
					)
					gui.Parent = part
				else
					part:SetAttribute("Face", face)
				end
			end
			part.Parent = body
		end
		if not kit.display then
			if motion then
				-- build space is chassis space shifted by the chassis height
				Motion.join(part, chassis, chassis.CFrame * CFrame.new(0, -chassisY, 0) * motion)
			else
				Kit.weld(part, chassis)
			end
		end
	end

	local anchors: { [string]: Vector3 } = {}
	for _, name in Wheels.ORDER do
		local p = info.empties["Wheel" .. name]
		anchors[name] = Vector3.new(p.X, p.Y - chassisY, p.Z)
	end
	Wheels.rig(kit, wheels, chassis, anchors, function(wheelKit: Kit, wheel: Model, hub: BasePart, name: string)
		local left, rear = string.sub(name, 2, 2) == "L", string.sub(name, 1, 1) == "R"
		for _, wheelTemplate in wheelTemplates do
			local part = wheelTemplate.Name -- "Wheel", "WheelRim", "RearRim", ...
			if string.sub(part, 1, 4) == "Rear" then
				if not rear then
					continue
				end
			elseif rear and wheelNames["Rear" .. string.sub(part, 6)] then
				continue
			end
			local copy = wheelTemplate:Clone()
			for _, child in copy:GetChildren() do
				if child:IsA("Attachment") or child:IsA("JointInstance") or child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			copy.CFrame = hub.CFrame
				* (if left then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
				* (toBuild * wheelTemplate.CFrame).Rotation
			local role = PartRoles.get(copy.Name)
			local skin = if role and (role.skin == "rim" or role.skin == "tire") then role.skin else "meshwheel"
			copy:SetAttribute("Skin", skin)
			Kit.makeVisual(copy, wheelKit.display)
			copy.Parent = wheel
			if not wheelKit.display then
				Kit.weld(copy, hub)
			end
		end
	end)
	clone:Destroy()
	return anchors
end

return MeshBody
