--!strict
--[[
	Looks — resolves a loadout into the concrete visual values the vehicle
	builder applies (colours, materials, accessory kinds, attributes).

	Every Config/Customization item may carry a `visual` table: a partial
	Look. Items are merged in slot order over DEFAULT, so an item only states
	what it changes. Unknown or mismatched items are ignored (loadouts are
	sanitised by the server, but the builder never trusts them either).
]]

local Shared = script.Parent.Parent.Parent
local Customization = require(Shared.Config.Customization)
local Types = require(Shared.Types)

export type Look = {
	paint: Color3,
	paintMaterial: string, -- Enum.Material name
	paintReflectance: number,
	secondary: Color3, -- livery colour
	livery: { [string]: string }, -- panel role -> "primary" | "secondary" | "black"
	markings: string, -- door text, "" for none
	markingColor: Color3,
	glass: Color3,
	glassTransparency: number,
	rim: Color3,
	rimMaterial: string,
	rimReflectance: number,
	rimRatio: number,
	tire: Color3,
	tireSmoke: Color3,
	lightbar: string,
	aux: string,
	pushbar: string,
	spoiler: string,
	scheme: string,
	pattern: string,
	interior: Color3,
	dash: Color3,
	dashTheme: string,
	seat: Color3,
	seatMaterial: string,
	wheel: Color3,
	ambient: Color3,
	plate: Color3,
	plateInk: Color3,
	plateHead: string, -- name in the strip along the top, "" = no strip
	plateBand: Color3, -- colour of that strip
	plateHeadInk: Color3,
	siren: string,
	horn: string,
	setup: string,
}

local Looks = {}

-- Slots applied in this order (later slots may refine earlier ones).
Looks.SLOT_ORDER = {
	"paint",
	"finish",
	"livery",
	"tint",
	"rims",
	"tires",
	"lightbar",
	"lightcolor",
	"pattern",
	"aux",
	"pushbar",
	"spoiler",
	"interior",
	"dash",
	"seats",
	"wheel",
	"plate",
	"siren",
	"horn",
	"setup",
}

Looks.DEFAULT = {
	paint = Color3.fromRGB(22, 23, 26),
	paintMaterial = "SmoothPlastic",
	paintReflectance = 0.12, -- local session, seen in Studio on the mesh Sentinel: 0.08 is matte, 0.22 blows out under street lamps
	secondary = Color3.fromRGB(22, 23, 26),
	livery = {},
	markings = "",
	markingColor = Color3.fromRGB(20, 30, 70),
	glass = Color3.fromRGB(20, 24, 30),
	glassTransparency = 0.3,
	rim = Color3.fromRGB(190, 192, 196),
	rimMaterial = "Metal",
	rimReflectance = 0.2,
	rimRatio = 0.72,
	tire = Color3.fromRGB(30, 30, 32),
	tireSmoke = Color3.fromRGB(225, 225, 225),
	lightbar = "led",
	aux = "none",
	pushbar = "none",
	spoiler = "none",
	scheme = "redblue",
	pattern = "standard",
	interior = Color3.fromRGB(32, 32, 35),
	dash = Color3.fromRGB(32, 32, 35),
	dashTheme = "patrol",
	seat = Color3.fromRGB(40, 38, 36),
	seatMaterial = "Leather",
	wheel = Color3.fromRGB(26, 26, 28),
	ambient = Color3.fromRGB(90, 120, 255),
	plate = Color3.fromRGB(242, 242, 236),
	plateInk = Color3.fromRGB(24, 34, 80),
	plateHead = "",
	plateBand = Color3.fromRGB(242, 242, 236),
	plateHeadInk = Color3.fromRGB(24, 34, 80),
	siren = "standard",
	horn = "standard",
	setup = "balanced",
} :: Look

-- The look for a loadout. Pure; never yields.
function Looks.resolve(loadout: Types.Loadout): Look
	local look = table.clone(Looks.DEFAULT) :: any
	look.livery = {}
	for _, slot in Looks.SLOT_ORDER do
		local itemId = loadout[slot]
		local item = if type(itemId) == "string" then Customization.getItem(itemId) else nil
		local visual = item and item.slot == slot and (item :: any).visual
		if type(visual) == "table" then
			for key, value in visual do
				if key == "livery" and type(value) == "table" then
					look.livery = table.clone(value)
				elseif (Looks.DEFAULT :: any)[key] ~= nil then
					look[key] = value
				end
			end
		end
	end
	return look :: Look
end

-- A loadout as one attribute string ("paint=...;tint=...", slots sorted). Pure.
function Looks.encode(loadout: Types.Loadout): string
	local pairs_: { string } = {}
	for slot, itemId in loadout do
		if type(slot) == "string" and type(itemId) == "string" then
			table.insert(pairs_, slot .. "=" .. itemId)
		end
	end
	table.sort(pairs_)
	return table.concat(pairs_, ";")
end

-- The loadout in an attribute string; {} for anything else. Pure.
function Looks.decode(text: any): Types.Loadout
	local loadout: any = {}
	if type(text) == "string" then
		for slot, itemId in string.gmatch(text, "([%w_]+)=([%w_%-%.]+)") do
			loadout[slot] = itemId
		end
	end
	return loadout
end

-- Enum.Material from a stored name, with a fallback.
function Looks.material(name: string, fallback: Enum.Material): Enum.Material
	local ok, value = pcall(function(): any
		return (Enum.Material :: any)[name]
	end)
	if ok and typeof(value) == "EnumItem" then
		return value :: Enum.Material
	end
	return fallback
end

return Looks
