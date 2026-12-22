--!strict
--[[
	Kit — the part factory every vehicle builder uses.

	Each visual part is non-colliding, non-queryable, massless, in the
	VehicleDetail collision group and welded to the root (the Chassis or,
	for wheel parts, the wheel Hub) with one WeldConstraint. In display mode
	(garage previews) parts are anchored instead and no joints are made.

	Parts carry a `Skin` attribute naming how the loadout colours them
	("paint", "glass", "black", "trim", "chrome", "interior", "seat", "dash",
	"wheel", "tire", "rim", "lamp", "plate", "screen", "light") and, for
	paint, a `Panel` role the livery maps to a colour.
]]

local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local Motion = require(script.Parent.Motion)

export type Kit = {
	root: BasePart,
	display: boolean,
	origin: CFrame, -- build space -> world (identity while building)
}

export type PartOptions = {
	shape: Enum.PartType?,
	skin: string?,
	panel: string?,
	transparency: number?,
	reflectance: number?,
	shadow: boolean?,
	weldTo: BasePart?, -- defaults to the kit root
	optional: string?, -- "accessory" | "detail": removed and rebuilt by applyLoadout
	pivot: CFrame?, -- build space: joined by a Motion weld turning about its X axis
}

local Kit = {}

local DETAIL_GROUP = GameConfig.CollisionGroups.VehicleDetail

-- A kit that welds to `root` (anchors everything instead when `display`).
-- `origin` maps build-space CFrames to the world; pass it when adding parts
-- to a car that has already been moved.
function Kit.new(root: BasePart, display: boolean, origin: CFrame?): Kit
	return { root = root, display = display, origin = origin or CFrame.identity }
end

-- WeldConstraint joining `part` to `to`, parented to the part.
function Kit.weld(part: BasePart, to: BasePart)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = to
	constraint.Part1 = part
	constraint.Parent = part
end

-- Makes the physics flags of a visual part (also used on cloned mesh parts).
function Kit.makeVisual(part: BasePart, anchored: boolean)
	part.Anchored = anchored
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CollisionGroup = DETAIL_GROUP
end

-- Creates, parents and welds one visual Part. Sizes in studs; `cframe` in
-- build space. Never yields.
function Kit.part(
	kit: Kit,
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	options: PartOptions?
): Part
	local part = Instance.new("Part")
	part.Name = name
	if options and options.shape then
		part.Shape = options.shape
	end
	part.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	part.CFrame = kit.origin * cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options and options.transparency then
		part.Transparency = options.transparency
	end
	if options and options.reflectance then
		part.Reflectance = options.reflectance
	end
	local shadow = if options and options.shadow ~= nil then options.shadow else (size.X * size.Y * size.Z) > 1
	part.CastShadow = shadow
	Kit.makeVisual(part, kit.display)
	if options and options.skin then
		part:SetAttribute("Skin", options.skin)
	end
	if options and options.panel then
		part:SetAttribute("Panel", options.panel)
	end
	if options and options.optional then
		part:SetAttribute("Optional", options.optional)
	end
	part.Parent = parent
	if not kit.display then
		if options and options.pivot then
			Motion.join(part, kit.root, kit.origin * options.pivot)
		else
			Kit.weld(part, (options and options.weldTo) or kit.root)
		end
	end
	return part
end

-- Instances a model costs when drivable: every descendant plus the model,
-- adding the joints and seat a display build leaves out. Never yields.
function Kit.drivableCount(model: Model, display: boolean): number
	local count = 1
	local parts = 0
	for _, descendant in model:GetDescendants() do
		count += 1
		if descendant:IsA("BasePart") then
			parts += 1
		end
	end
	if display then
		-- one joint per part except the root, plus the seat and its weld
		count += math.max(parts - 1, 0) + 2
	end
	return count
end

return Kit
