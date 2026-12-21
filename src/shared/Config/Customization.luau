--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local Types = require(script.Parent.Parent.Types)
local VehicleCatalog = require(script.Parent.VehicleCatalog)

export type SlotDef = { id: string, name: string, category: string }
export type ItemDef = {
	id: string,
	slot: string,
	name: string,
	price: number,
	unlockRank: number,
	passKey: string?,
	rarity: string,
}

type VehicleDef = VehicleCatalog.VehicleDef

local Customization = {}

Customization.slots = { { id = "paint", name = "Paint", category = "Exterior" } } :: { SlotDef }

local items: { [string]: ItemDef } = {
	paint_white = { id = "paint_white", slot = "paint", name = "Patrol White", price = 0, unlockRank = 1, rarity = "common" },
	paint_black = { id = "paint_black", slot = "paint", name = "Onyx", price = 500, unlockRank = 1, rarity = "common" },
}

function Customization.getItem(itemId: string): ItemDef?
	return items[itemId]
end

function Customization.itemsForSlot(slotId: string, _def: VehicleDef): { ItemDef }
	local list: { ItemDef } = {}
	for _, item in items do
		if item.slot == slotId then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a: ItemDef, b: ItemDef): boolean
		return a.price < b.price
	end)
	return list
end

function Customization.defaultLoadout(_def: VehicleDef): Types.Loadout
	return { paint = "paint_white" }
end

-- Drops unknown slots/options and anything not owned, fills defaults. Never errors.
function Customization.sanitize(def: VehicleDef, loadout: Types.Loadout, owns: (itemId: string) -> boolean): Types.Loadout
	local result = Customization.defaultLoadout(def)
	for slot, itemId in loadout do
		local item = items[itemId]
		if item and item.slot == slot and table.find(def.slots, slot) and (item.price == 0 or owns(itemId)) then
			result[slot] = itemId
		end
	end
	return result
end

return Customization
