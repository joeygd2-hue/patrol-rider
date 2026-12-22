--!strict
--[[
	PackLibrary — finds and opens the car mesh packs in Shared/CarMeshes.

	`get(id)` requires only the pack's header (part list and empties), so the
	server may call it too (VehicleBuilder seats the driver by the pack). The
	geometry stays in the child modules until MeshFactory reads it. A damaged
	header is logged once and treated as "no pack".
]]

local Shared = script.Parent.Parent.Parent
local Log = require(Shared.Core.Log)
local MeshPack = require(script.Parent.MeshPack)

local PackLibrary = {}

PackLibrary.FOLDER = "CarMeshes"

local log = Log.scope("CarMeshes")
local cache: { [string]: { module: ModuleScript, pack: MeshPack.Pack? } } = {}

local function moduleOf(id: string): ModuleScript?
	local folder = Shared:FindFirstChild(PackLibrary.FOLDER)
	local found = folder and folder:FindFirstChild(id)
	return if found and found:IsA("ModuleScript") then found else nil
end

-- The opened pack for a car id, nil when there is none (or it is damaged).
-- Never yields.
function PackLibrary.get(id: string): MeshPack.Pack?
	local module = moduleOf(id)
	if not module then
		return nil
	end
	local entry = cache[id]
	if entry and entry.module == module then
		return entry.pack
	end
	local pack, problems = MeshPack.open(module)
	if not pack then
		log.warn("mesh pack %s is damaged, keeping the part-built car: %s", id, table.concat(problems, "; "))
	end
	cache[id] = { module = module, pack = pack }
	return pack
end

-- True when car `id` has a modelled body. The garage shows the others as
-- "coming soon" and the server neither sells nor lends them; a car opens by
-- itself as soon as its pack is in the game.
function PackLibrary.modelled(id: string): boolean
	return moduleOf(id) ~= nil
end

-- Destroys this client's copy of a pack's base64 text once its meshes are
-- built (hundreds of kilobytes per car). The header stays usable.
function PackLibrary.release(id: string)
	local module = moduleOf(id)
	if module then
		module:ClearAllChildren()
	end
end

return PackLibrary
