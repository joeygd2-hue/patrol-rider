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
	Images = {
		-- texture set 1, uploaded 2026-12-22 (sources: assets/textures/)
		facade_a = "rbxassetid://77526457216609",
		facade_a_night = "rbxassetid://75437193712774",
		facade_a_night_cool = "rbxassetid://106359247871948",
		facade_b = "rbxassetid://89032768237663",
		facade_b_night = "rbxassetid://123077947665053",
		facade_b_night_cool = "rbxassetid://116863422742165",
		facade_c = "rbxassetid://129589500669731",
		facade_c_night = "rbxassetid://90803746062336",
		facade_c_night_cool = "rbxassetid://130172683138066",
		facade_d = "rbxassetid://107470798366521",
		facade_d_night = "rbxassetid://113366124968629",
		facade_d_night_cool = "rbxassetid://113636127273313",
		asphalt_color = "rbxassetid://104917468421534",
		asphalt_normal = "rbxassetid://113778254834302",
		asphalt_rough = "rbxassetid://90015507117600",
		asphalt_wet_color = "rbxassetid://130856459576266",
		asphalt_wet_normal = "rbxassetid://121579208038678",
		asphalt_wet_rough = "rbxassetid://136344160573430",
		concrete_color = "rbxassetid://88392930931403",
		concrete_normal = "rbxassetid://84723236962982",
		concrete_rough = "rbxassetid://92094216765515",
	} :: { [string]: AssetId },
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
