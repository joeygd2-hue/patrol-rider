---
aliases: [Inventory Systems, Inventory Design, Item System]
tags:
  - roblox-dev
  - systems/economy
type: architecture
last_updated: 2026-12-12
status: complete
---
# Inventory Systems
> A sound inventory keeps item definitions as static data, player holdings as small id-and-count records on the server, and the UI as a read-only mirror driven by replication.

Up: [[MOC_Game_Systems]]

## Overview
Split three concerns. **Definitions** (`ItemDefs`): name, stack size, rarity, icon, behavior, never saved per player. **Holdings:** what the player owns, saved. **Presentation:** backpack UI, hotbar, tools. Only holdings change at runtime, and only the server changes them ([[Server_Authority]]).

## How it works
- **Data model.** Stackable items: `{ [itemId] = count }`. Unique items (rolled stats, durability): `{ uid, itemId, state }` entries keyed by a generated uid (`HttpService:GenerateGUID` or a counter). Slot-based inventories add a `slot` index; grid inventories add x/y and size.
- **Operations.** One module exposes `add(player, id, n)`, `remove`, `move`, `has`, `canFit`. Each validates against definitions, mutates atomically, then notifies. Never expose a "set" API; mutations must be reasoned about for duplication ([[Economy_Exploit_Prevention]]).
- **Stacking.** Respect `maxStack`; splitting overflow into new slots; reject when full and tell the caller so the reward flow can retry.
- **Sync to client.** Send the full inventory once on load, then small deltas (`{ op, slot, id, count }`) over [[RemoteEvents]]; or mirror to [[Attributes]] for small, flat sets. Clients render and send intents ("equip slot 3") that the server validates ([[Server_Validation]]).
- **Tools.** The Roblox Backpack and `Tool` objects are optional; many games keep inventory as data and clone one equipped model on demand to avoid replicating dozens of tools.
- **Persistence.** Save compact holdings through [[DataStoreService]] with versioning ([[Data_Versioning_and_Migration]]); validate item ids on load and drop or replace retired items.

## Example
```lua
local ItemDefs = { Potion = { maxStack = 20 }, Sword = { maxStack = 1 } }
local inventories: { [Player]: { [string]: number } } = {}

local function add(player: Player, id: string, n: number): boolean
	local def = ItemDefs[id]
	local inv = inventories[player]
	if not def or not inv or n <= 0 or n % 1 ~= 0 then return false end
	local have = inv[id] or 0
	if have + n > def.maxStack * 30 then return false end -- capacity guard
	inv[id] = have + n
	return true -- caller then fires a delta to the client
end
```

## Gotchas and best practices
- Trades and gifts move items between two inventories in one critical section; see [[Economy_Exploit_Prevention]].
- Client UI must tolerate out-of-order deltas; resync on mismatch.
- Large inventories: use virtualized lists in [[UI_Layouts_and_Constraints]] and pooled slot widgets ([[Object_Pooling]]).
- Item behavior should live in modules keyed by item id, not in per-item scripts ([[ModuleScripts_and_require]]).

## Related
- [[Economy_Design]] — what items are worth
- [[Economy_Exploit_Prevention]] — dupe-proof transfers
- [[DataStoreService]] — persistence
- [[RemoteEvents]] — delta sync
- [[UI_Layouts_and_Constraints]] — grid and list UI
- [[Server_Authority]] — the governing rule
