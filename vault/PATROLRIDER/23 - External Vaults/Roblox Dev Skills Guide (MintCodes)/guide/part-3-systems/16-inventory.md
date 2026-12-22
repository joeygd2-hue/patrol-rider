# 16 Inventory

An inventory looks like a list. It is a set of identities, and each identity is a promise about what the player owns.

## The problem

Beginners merge three separate ideas: the item definition, the item instance, and the view. A definition is what a health potion is. An instance is this player's potion, with its own id and its own metadata. The view is the grid the client draws.

Merge them and two bugs become normal. Duplication: two code paths believe they own the same item, or a client sends the contents it thinks it has. Loss: capacity is checked after the purchase, or a save shape drops a field nobody remembered. Both are support problems; duplication is also an economy problem, because the extra items are real.

The model that survives is three layers with one writer: server-owned instances, a client-side picture, and every change a validated operation that replicates a delta.

## The data model

Definitions live in a shared, read-only catalogue. Each has a stable id, display name, icon, category, stackable flag, max stack, equip slot, and tradeable flag. Ids never change after launch. Display names can change freely; an id change orphans every save that references it.

Instances live in the profile as records. A non-stackable record carries a GUID, definition id, count, and metadata. A stackable record carries a GUID, definition id, and count. Use short keys to keep the save lean:

```lua
-- server: inventory record shapes inside profile.Data.Inventory
-- { g = "guid", id = "iron_sword", n = 1, m = { Durability = 87 } }
-- { g = "guid", id = "health_potion", n = 12 }
-- profile.Data.Equipped = { Weapon = "guid" }
```

GUIDs come from `HttpService:GenerateGUID(false)` on the server. They let trading, support, and dupe investigations refer to this sword rather than a sword. Do not regenerate a GUID on load.

Equipped slots hold references, not copies. `Equipped.Weapon` is a GUID that must still exist in the inventory. If the item is removed, dropped, or traded, the reference is cleared in the same operation. A copy in the slot is how one sword becomes two.

## Stacking

Stackable counts are integers between 1 and the definition's max stack. Zero-count stacks are deleted, never saved. Negative or fractional counts are rejected at the mutator, not cleaned up later.

Decide whether stacks auto-merge. If they do, every add scans for an existing record of the same id, which is fine for a few hundred records and wrong for a few thousand. If they do not, the UI has to explain why two stacks of the same potion exist.

Metadata on a stack is a trap. One enchanted potion makes the whole stack enchanted. If an item can carry durability, an enchant, a serial, or a custom name, it is an instance, not a stack.

## Hotbar

The hotbar is a small array of references, not a second inventory. Each slot holds a GUID or a definition id, and the client draws whatever that reference resolves to in live data. When the item is consumed or traded, the slot clears or shows the new count. A hotbar holding a snapshot keeps working after the item is gone, which is the dupe someone reports as a bug.

Save hotbar order as a view preference in a separate field from the item records. The moment order becomes authoritative data, drag and drop becomes an attack surface, and you are validating grid coordinates for no gameplay reason.

## Saving and the UI handoff

The profile field is an array of records plus an equipped table. Cap the array. A few hundred instances is a reasonable ceiling; an unbounded inventory hits the key size limit and slows every save. Measure with `HttpService:JSONEncode` on a full profile before you raise the cap.

Unknown ids need a written policy: an item removed in an update can still be in a save. Keep it, convert it, or refund it, but never crash the load.

The client gets a snapshot, then deltas. Delta kinds are small: `add`, `update`, `remove`, `equipped`. Sorting, filtering, search, and drag preview are client work. The client may not send its inventory back. A "sync inventory" remote is a free item generator.

Tooltips come from the definition plus the instance metadata the server sent. A stat the client invents is a stat players will believe.

## The server/client split

Every mutator follows the same shape: profile active check, definition lookup, ownership check, bounds check, mutate, replicate delta, return a result. No yields between the check and the mutation. `Add` checks capacity before the world pickup is removed or the currency is charged. `Remove` fails closed if the GUID is not in this player's inventory.

```lua
-- server: add with stack bounds and capacity, no yield
function Inventory.Add(player, itemId, count)
    local def, profile = Items[itemId], PlayerData.Get(player)
    count = math.floor(tonumber(count) or 0)
    if not def or count <= 0 or not profile or not profile:IsActive() then
        return false, "bad_request"
    end
    local inv = profile.Data.Inventory
    for _, rec in inv do
        if def.Stackable and rec.id == itemId and rec.n + count <= def.MaxStack then
            rec.n += count
            return true -- replicate update delta
        end
    end
    if #inv >= MAX_INSTANCES then return false, "inventory_full" end
    table.insert(inv, {
        g = HttpService:GenerateGUID(false), id = itemId, n = count,
    })
    return true -- replicate add delta
end
```

Consume is the same shape with one extra rule: remove first, apply the effect in the same non-yielding block, animate afterward. If you animate between the check and the decrement, a spammer heals ten times from one potion.

## Failure cases

**The client sync.** A remote accepts the client's full item table after a drag "to save server work". Someone syncs ninety-nine of the rarest item. The client must never send contents at all.

**The potion spam.** Consume checks the count, plays a drink animation with `task.wait(1)`, then decrements. Ten fires during the wait pass the check. One potion, ten heals, a negative count.

**The stale hotbar.** The hotbar holds a copy of the sword record. The sword is traded away, the copy still swings, and the new owner has it too. Hold a reference and resolve it every time.

## Do this now

Classify every item in your game as stackable or instance, and write the unknown-id policy. Then run two tests before shipping anything: fire the consume remote fifty times for one potion and confirm exactly one effect, and request an equip with another player's GUID and confirm a rejection. Both take minutes and catch the two bugs that cost the most.

## Failure modes

- Inventory contents, counts, or metadata accepted from the client.
- A yield between the ownership check and the mutation.
- Equipped slots holding copies instead of references.
- Item ids renamed after launch, orphaning saves.
- Zero or negative stacks persisted, producing ghost rows.
- Unbounded instances, until saves slow down and fail.
- Capacity checked after charging, deleting a paid item into a full bag.
- Hotbar entries that outlive the item they point to.
- Metadata stored on a stackable, enchanting the whole stack.

Handoff: [17 Quests](17-quests.md), `skills/roblox-inventory-system`, `skills/datastore-profileservice`.
