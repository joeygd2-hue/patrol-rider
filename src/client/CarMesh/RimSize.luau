--!strict
--[[
	RimSize — bigger or smaller rims on a mesh car (VehicleStyle `rimSize`).

	The wheel keeps its outer diameter, as on a real car: the rim grows by whole
	inches and the tyre's sidewall gets that much lower. The rim is scaled
	(`factor`), the tyre is rebuilt from the pack's tyre with its inner edge
	moved (`reshape`), once per pack and size (`request`).
]]

local MeshFactory = require(script.Parent.MeshFactory)
local MeshPack = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Vehicle.Mesh.MeshPack)

type Mesh = MeshPack.Mesh
export type Tyres = { [string]: { MeshFactory.Piece } } -- "WheelTire" / "RearTire"

local RimSize = {}

RimSize.INCHES = { small = -1, stock = 0, plus1 = 1, plus2 = 2 } :: { [string]: number }
RimSize.MAX_RATIO = 0.88 -- rim to tyre: some sidewall always stays
local HALF_INCH = 25.4 / 280 / 2 -- studs of radius per inch of diameter

-- How much larger the rim gets in diameter. Radii in studs. Pure.
function RimSize.factor(choice: string, rimRadius: number, tyreRadius: number): number
	local inches = RimSize.INCHES[choice] or 0
	if inches == 0 or rimRadius <= 0 then
		return 1
	end
	local wanted = rimRadius + inches * HALF_INCH
	if inches > 0 then
		wanted = math.min(wanted, math.max(tyreRadius * RimSize.MAX_RATIO, rimRadius))
	end
	return wanted / rimRadius
end

-- The tyre (axle along X) with its inner edge at `factor` times the radius and
-- the tread where it was. Pure.
function RimSize.reshape(mesh: Mesh, factor: number): Mesh
	local radii: { number } = {}
	for index, v in mesh.vertices do
		radii[index] = math.sqrt(v.Y * v.Y + v.Z * v.Z)
	end
	local inner: number = math.huge
	local outer: number = 0
	for _, r in radii do
		inner = math.min(inner, r)
		outer = math.max(outer, r)
	end
	local height = outer - inner
	local squeeze: number = 1
	if height > 0 then
		squeeze = (outer - inner * factor) / height
	end
	local vertices: { Vector3 } = {}
	for index, v in mesh.vertices do
		local r = radii[index]
		local k: number = 1
		if r > 1e-6 then
			k = (outer - (outer - r) * squeeze) / r
		end
		vertices[index] = Vector3.new(v.X, v.Y * k, v.Z * k)
	end
	return { vertices = vertices, normals = mesh.normals, colors = mesh.colors, triangles = mesh.triangles }
end

-- Factor of one axle ("Wheel" | "Rear") of a pack, 1 when it is unknown.
function RimSize.of(set: MeshFactory.Set, axle: string, choice: string): number
	local rim: number, tyre: number = 0, 0
	for _, piece in set.pieces do
		if piece.name == axle .. "Rim" then
			rim = math.max(rim, piece.offset.Y + piece.template.Size.Y / 2)
		elseif piece.name == axle .. "Tire" then
			tyre = math.max(tyre, piece.offset.Y + piece.template.Size.Y / 2)
		end
	end
	return RimSize.factor(choice, rim, tyre)
end

type Slot = { tyres: Tyres?, waiting: { (Tyres) -> () } }
local slots: { [MeshFactory.Set]: { [string]: Slot } } = {}

-- Runs `callback(tyres)` when the pack's tyres for `choice` exist: at once
-- when they were made before, never when the engine refuses.
function RimSize.request(set: MeshFactory.Set, choice: string, callback: (Tyres) -> ())
	local bySize = slots[set]
	if not bySize then
		bySize = {}
		slots[set] = bySize
	end
	local slot = bySize[choice]
	if slot then
		if slot.tyres then
			callback(slot.tyres)
		else
			table.insert(slot.waiting, callback)
		end
		return
	end
	local new: Slot = { tyres = nil, waiting = { callback } }
	bySize[choice] = new
	task.spawn(function()
		local tyres: Tyres = {}
		for name, mesh in set.tyres do
			local factor = RimSize.of(set, string.sub(name, 1, -5), choice)
			local made = MeshFactory.pieces(name, RimSize.reshape(mesh, factor))
			if not made then
				return -- the stock wheels stay
			end
			tyres[name] = made
		end
		new.tyres = tyres
		for _, waiting in new.waiting do
			task.spawn(waiting, tyres)
		end
		table.clear(new.waiting)
	end)
end

return RimSize
