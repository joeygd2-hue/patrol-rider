--!strict
--[[
	RoadPieces — clones of the modelled road furniture and buildings (the packs in
	RoadKitConfig.packs) for everything that builds world decoration on the
	client.

		RoadPieces.whenReady(callback)              -- once, when every piece is built
		RoadPieces.ready()
		local part = RoadPieces.take(piece, scale, cframe)   -- not parented yet
		RoadPieces.give(piece, part)                -- back to the pool

	The meshes are built once by MeshFactory; clones share them, so a hundred
	barriers cost one mesh. Where the experience does not allow meshes the
	callback never comes and callers keep their plain blocks. Nothing yields.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoadKitConfig = require(Shared.Config.RoadKitConfig)

local MeshFactory = require(script.Parent.MeshFactory)

type Source = { template: MeshPart, offset: Vector3, size: Vector3, pool: { BasePart } }

local RoadPieces = {
	PRIORITY = 3.8, -- right after the player's own car (CarMeshController.PRIORITY)
}

local sources: { [string]: Source } = {}
local waiting: { () -> () } = {}
local complete = false
local requested = false

local function adopt(kit: MeshFactory.Set)
	if complete then
		return
	end
	for _, piece in kit.pieces do
		local look = RoadKitConfig.looks[piece.name]
		if look then
			local template = piece.template
			template.Transparency = look.transparency or 0
			template.Reflectance = look.reflectance or 0
			template.CollisionGroup = "Default" -- the factory's templates are car parts
			sources[piece.name] = { template = template, offset = piece.offset, size = template.Size, pool = {} }
		end
	end
	for name in RoadKitConfig.looks do
		if not sources[name] then
			return -- a pack is still missing or incomplete: everybody keeps the blocks
		end
	end
	complete = true
	for _, callback in waiting do
		callback()
	end
	table.clear(waiting)
end

-- Calls back once every piece can be cloned (at once when that is already so).
function RoadPieces.whenReady(callback: () -> ())
	if complete then
		callback()
		return
	end
	table.insert(waiting, callback)
	if not requested then
		requested = true
		for _, pack in RoadKitConfig.packs do
			MeshFactory.request(pack, RoadPieces.PRIORITY, adopt)
		end
	end
end

function RoadPieces.ready(): boolean
	return complete
end

-- An anchored, non-colliding copy of a piece at `cframe`, stretched by
-- `scale`; the caller parents it. Only when `ready()`.
function RoadPieces.take(piece: string, scale: Vector3, cframe: CFrame): BasePart
	local source = sources[piece]
	local part = table.remove(source.pool)
	if not part then
		local fresh = source.template:Clone()
		fresh.Anchored = true
		part = fresh
	end
	local found = part :: BasePart
	found.Size = source.size * scale
	found.CFrame = cframe * CFrame.new(source.offset * scale)
	return found
end

-- Returns a copy to its pool.
function RoadPieces.give(piece: string, part: BasePart)
	part.Parent = nil
	part.CanCollide = false
	part.CanQuery = false
	table.insert(sources[piece].pool, part)
end

-- Copies waiting in the pools.
function RoadPieces.pooled(): number
	local count = 0
	for _, source in sources do
		count += #source.pool
	end
	return count
end

return RoadPieces
