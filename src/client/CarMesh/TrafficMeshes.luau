--!strict
--[[
	TrafficMeshes — mesh bodies for traffic cars, with the simple part-built
	car as the distant level of detail.

	One mesh set per body type (`Shared/CarMeshes/civ_<bodyId>`), at most ten
	MeshParts, cloned for every car on screen. TrafficController keeps moving
	a flat list of parts: `variant` returns such a list (with the collider
	first), and the controller swaps between it and the simple one in its
	distance pass. Nothing is created for body types without a pack.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianVehicles = require(Shared.Config.CivilianVehicles)
local GameConfig = require(Shared.Config.GameConfig)
local Labels = require(Shared.Vehicle.Parts.Labels)
local Lamps = require(Shared.Vehicle.Parts.Lamps)
local MeshFactory = require(script.Parent.MeshFactory)

local TrafficMeshes = {}

TrafficMeshes.DISTANCE = 420 -- studs: mesh traffic closer than this; lower it on weak devices
TrafficMeshes.DISTANCE_LOW = 180 -- with low graphics
TrafficMeshes.MARGIN = 1.15 -- a mesh car stays one until this much farther away
TrafficMeshes.PRIORITY = 2

-- What TrafficController needs to move and light one version of a car.
export type Variant = {
	parts: { BasePart },
	offsets: { CFrame },
	lamps: { [string]: { BasePart } },
}

-- Lamp roles (TrafficConfig.Client.LampParts) served by the merged parts.
local ROLES: { [string]: { string } } = {
	Brake = { "BrakeL", "BrakeR" },
	Left = { "IndicatorL" },
	Right = { "IndicatorR" },
	Head = { "Head", "Tail" },
}

local function idOf(bodyIndex: number): string?
	local body = CivilianVehicles.bodies[bodyIndex]
	return if body then MeshFactory.TRAFFIC_PREFIX .. body.id else nil
end

-- True when a car of this body `distance` studs away should be a mesh.
-- Requests the meshes on first use. Never yields.
function TrafficMeshes.wanted(bodyIndex: number, distance: number, isMesh: boolean, low: boolean): boolean
	local id = idOf(bodyIndex)
	if not id then
		return false
	end
	local limit = if low then TrafficMeshes.DISTANCE_LOW else TrafficMeshes.DISTANCE
	if distance > limit * (if isMesh then TrafficMeshes.MARGIN else 1) then
		return false
	end
	if MeshFactory.get(id) then
		return true
	end
	if MeshFactory.has(id) then
		MeshFactory.request(id, TrafficMeshes.PRIORITY, function() end)
	end
	return false
end

-- The mesh version of a built traffic car: `collider` (its PrimaryPart, kept
-- and made invisible by the caller) plus new unparented mesh parts, offsets
-- from the model pivot. nil while the meshes are not built. Never yields.
function TrafficMeshes.variant(
	bodyIndex: number,
	colorIndex: number,
	plate: string,
	collider: BasePart,
	colliderOffset: CFrame
): Variant?
	local id = idOf(bodyIndex)
	local set = id and MeshFactory.get(id)
	if not set then
		return nil
	end
	local paint = CivilianVehicles.colors[colorIndex]
	return TrafficMeshes.dress(set, if paint then paint.color else nil, plate, collider, colliderOffset)
end

-- The same for any traffic set and paint colour (parked cars use it too).
function TrafficMeshes.dress(
	set: MeshFactory.Set,
	paint: Color3?,
	plate: string,
	collider: BasePart,
	colliderOffset: CFrame
): Variant
	local parts: { BasePart }, offsets: { CFrame } = { collider }, { colliderOffset }
	local byName: { [string]: { BasePart } } = {}
	for _, piece in set.pieces do
		local part = piece.template:Clone()
		part.Anchored = true
		part.CollisionGroup = GameConfig.CollisionGroups.Traffic
		if piece.role.skin == "paint" and paint then
			part.Color = paint
			part.Reflectance = 0.06
		elseif piece.role.skin == "glass" then
			-- opaque dark glass like the simple cars: no overdraw
			part.Color = Color3.fromRGB(18, 22, 28)
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0.2
		elseif piece.role.skin == "lamp" then
			-- TrafficController switches the material only
			part.Color = Lamps.looks[Lamps.kindOf(piece.name) :: string].on
			part.Material = Enum.Material.SmoothPlastic
		end
		byName[piece.name] = byName[piece.name] or {}
		table.insert(byName[piece.name], part)
		table.insert(parts, part)
		table.insert(offsets, CFrame.new(piece.offset))
	end
	for name, quad in set.quads do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(math.max(quad.width, 0.05), math.max(quad.height, 0.05), 0.05)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Color = Color3.fromRGB(242, 242, 236)
		part.Material = Enum.Material.SmoothPlastic
		part.CollisionGroup = GameConfig.CollisionGroups.Traffic
		local gui = Labels.gui("Plate", Enum.NormalId.Front, plate, Color3.fromRGB(24, 34, 80), 60)
		Labels.fit(gui:FindFirstChild("Text") :: TextLabel, Labels.PLATE_CHARS, part.Size.X, part.Size.Y)
		gui.Parent = part
		table.insert(parts, part)
		table.insert(offsets, quad.cframe * CFrame.new(0, 0, 0.025))
	end
	local lamps: { [string]: { BasePart } } = {}
	for role, names in ROLES do
		local found: { BasePart } = {}
		for _, name in names do
			for _, part in byName[name] or {} do
				table.insert(found, part)
			end
		end
		if #found > 0 then
			lamps[role] = found
		end
	end
	return { parts = parts, offsets = offsets, lamps = lamps }
end

return TrafficMeshes
