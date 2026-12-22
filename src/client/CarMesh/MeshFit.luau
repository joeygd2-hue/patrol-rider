--!strict
--[[
	MeshFit — where the bolt-on parts of a car sit on its mesh body.

	Light bars, push bars, spoilers, unit number and door markings are built
	for the part-built body (Parts/Accessories, Lightbar). A mesh car has
	other surfaces, so each of them is moved: to the pack's empty when it has
	one (LightbarMount, PushbarMount, SpoilerMount, UnitNumber), else onto the
	body surface found by a few probe rays (MeshPack.probe) while the pack was
	being built. Everything is in build space (studs, ground y = 0).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local MeshPack = require(Shared.Vehicle.Mesh.MeshPack)

type Layout = Geometry.Layout
type Probe = MeshPack.Probe
export type Hits = { [string]: Vector3 }

local MeshFit = {}

local GAP = 0.05 -- studs between an accessory and the surface behind it
-- Heights looked up along the bonnet, studs behind the front of the layout:
-- a mesh nose starts up to 0.7 behind it (long bumpers) or ahead of it.
local BONNET = { 0.4, 0.7, 1.0, 1.3, 1.6, 1.9 }
local EDGE = 0.25 -- the bonnet edge is at least this far behind the nose
local LOW = 0.72 -- lower than this share of the layout's height is a bumper or the grille

local function probe(axis: string, sign: number, x: number, y: number, z: number): Probe
	return { axis = axis, sign = sign, at = Vector3.new(x, y, z), point = nil, normal = nil }
end

-- Rays shot at the body panels, for a car's layout. Pure.
function MeshFit.probes(g: Layout): { [string]: Probe }
	local doorZ = (g.archRearF + g.archFrontR) / 2
	local all = {
		noseMid = probe("Z", -1, 0, g.lipTop + 0.8, 0),
		noseSide = probe("Z", -1, g.W * 0.3, g.lipTop + 0.8, 0),
		grille = probe("Z", -1, g.W * 0.12, g.archTop - 0.32, 0),
		roof = probe("Y", 1, 0, 0, g.wsTop + 1.4),
		roofRear = probe("Y", 1, 0, 0, g.rgTop + 0.15),
		deck = probe("Y", 1, 0, 0, g.rear - 0.5),
		doorR = probe("X", 1, 0, g.belt - 0.55, doorZ),
		mirror = probe("X", 1, 0, g.belt + 0.2, math.max(g.wsBase, g.archRearF) + 0.45),
	}
	for index, behind in BONNET do
		all["bonnet" .. index] = probe("Y", 1, 0, 0, g.front + behind)
	end
	return all
end

-- Height of the front edge of the bonnet behind a nose at `nose`; the
-- layout's height when no probe found it. Pure.
function MeshFit.bonnetEdge(g: Layout, hits: Hits, nose: number): number
	for index in BONNET do
		local point = hits["bonnet" .. index]
		if point and point.Z > nose + EDGE and point.Y > g.fenderTop * LOW then
			return point.Y
		end
	end
	return g.fenderTop
end

-- The ray shot at the glass: where the rear deck lights may go under it. Pure.
function MeshFit.glassProbes(g: Layout): { [string]: Probe }
	return { rearGlass = probe("Y", 1, g.gw * 0.22, 0, g.rgBase - 0.3) }
end

-- Points of the probes that found a surface.
function MeshFit.collect(into: Hits, probes: { [string]: Probe })
	for name, entry in probes do
		if entry.point then
			into[name] = entry.point
		end
	end
end

--[[
	New build-space CFrame for an accessory part: `name`, `group` (light
	module group, nil for others), its CFrame on the part-built car, its size.
	Returns the unchanged CFrame when nothing is known about the surface.
]]
function MeshFit.place(
	name: string,
	group: string?,
	cf: CFrame,
	size: Vector3,
	g: Layout,
	hits: Hits,
	empties: { [string]: Vector3 }
): CFrame
	local p = cf.Position
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z) * cf.Rotation
	end
	if name == "PushBar" then
		local mount = empties.PushbarMount
		if mount then
			return at(mount.X, mount.Y, mount.Z - size.Z / 2)
		end
		local mid, side = hits.noseMid, hits.noseSide
		local z = math.min(if mid then mid.Z else math.huge, if side then side.Z else math.huge)
		return if z < math.huge then at(p.X, p.Y, z - size.Z / 2 - GAP) else cf
	elseif name == "Spoiler" then
		local onRoof = p.Y > g.belt + g.gh * 0.7
		local mount = empties.SpoilerMount
		if onRoof then
			local top = hits.roofRear
			return if top then at(p.X, top.Y + size.Y / 2, p.Z) else cf
		elseif mount then
			return at(mount.X, mount.Y + (p.Y - g.fenderTop), mount.Z)
		end
		local top = hits.deck
		return if top then at(p.X, top.Y + (p.Y - g.fenderTop), p.Z) else cf
	elseif string.sub(name, 1, 6) == "Grille" then
		local nose = hits.grille
		return if nose then at(p.X, p.Y, nose.Z - size.Z / 2) else cf
	elseif string.sub(name, 1, 11) == "MirrorLight" then
		local side = hits.mirror
		return if side then at(math.sign(p.X) * (side.X + size.X / 2), p.Y, p.Z) else cf
	elseif string.sub(name, 1, 4) == "Deck" then
		local glass = hits.rearGlass
		return if glass then at(p.X, glass.Y - 0.12 - size.Y / 2, p.Z) else cf
	elseif string.sub(name, 1, 7) == "Advisor" then
		local top = hits.deck
		return if top then at(p.X, top.Y + size.Y / 2 + GAP, p.Z) else cf
	elseif string.sub(name, 1, 4) == "Push" then
		local nose = hits.noseSide or hits.noseMid
		return if nose then at(p.X, p.Y, nose.Z - size.Z / 2 - GAP) else cf
	elseif group ~= nil or name == "Housing" then
		-- roof bar, beacon or visor: move with the roof
		local mount = empties.LightbarMount or hits.roof
		if mount then
			local builtMount = Vector3.new(0, g.H, g.wsTop + (g.rgTop - g.wsTop) * 0.35)
			local height = if empties.LightbarMount then mount.Y else mount.Y + 0.01
			local z = if empties.LightbarMount then mount.Z else builtMount.Z
			return cf + Vector3.new(mount.X, height - builtMount.Y, z - builtMount.Z)
		end
	end
	return cf
end

export type Label = { cframe: CFrame, size: Vector3, face: Enum.NormalId }

-- The carrier of the roof unit number: a thin part lying on the roof.
function MeshFit.unitNumber(g: Layout, hits: Hits, empties: { [string]: Vector3 }): Label?
	local point = empties.UnitNumber
	if not point then
		local roof = hits.roof
		local mount = empties.LightbarMount
		if not roof then
			return nil
		end
		point = Vector3.new(0, roof.Y, if mount then math.max(mount.Z + 1.4, roof.Z) else roof.Z)
	end
	return {
		cframe = CFrame.new(point.X, point.Y + 0.05, point.Z),
		size = Vector3.new(1.6, 0.05, 0.9),
		face = Enum.NormalId.Top,
	}
end

-- The carrier of a door's livery text: a thin upright part on the door skin.
function MeshFit.marking(g: Layout, hits: Hits, side: number): Label?
	local door = hits.doorR
	if not door then
		return nil
	end
	return {
		cframe = CFrame.new(side * (door.X + 0.05), door.Y, door.Z),
		size = Vector3.new(0.05, 1, math.max((g.archFrontR - g.archRearF) * 0.8, 2)),
		face = if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right,
	}
end

return MeshFit
