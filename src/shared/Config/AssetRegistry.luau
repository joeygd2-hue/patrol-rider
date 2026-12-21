--!strict
--[[
	AssetRegistry — ids of assets that were uploaded to Roblox (textures,
	sounds, standalone meshes). Edited by the LOCAL session after each
	approved upload; read by game code, which must treat 0 / missing as
	"not available yet" and fall back gracefully.

	Mesh vehicles and props are not listed here: they are delivered as
	.rbxm files under assets/models (ReplicatedStorage.Assets).

	Format: name = "rbxassetid://123456789", or 0 when not uploaded.
]]

export type AssetId = string | number

local AssetRegistry = {
	-- PBR / image textures: Images.asphalt_color = "rbxassetid://…"
	Images = {} :: { [string]: AssetId },
	-- Sounds, keyed by the ids used in Config/AudioManifest
	Sounds = {} :: { [string]: AssetId },
	-- Standalone meshes that are not part of an .rbxm model
	Meshes = {} :: { [string]: AssetId },
	-- Sky faces: Sky.night = { Bk = "…", Dn = "…", Ft = "…", Lf = "…", Rt = "…", Up = "…" }
	Sky = {} :: { [string]: { [string]: AssetId } },
}

-- Returns the content string for an uploaded asset, or nil when it has not
-- been uploaded yet.
function AssetRegistry.get(category: string, name: string): string?
	local group = (AssetRegistry :: any)[category]
	if type(group) ~= "table" then
		return nil
	end
	local value = group[name]
	if type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

return AssetRegistry
