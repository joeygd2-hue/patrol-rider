# 18 Trading

Trading is the highest-risk system in a Roblox game. Every dupe story and most scam stories start in a trade window.

## The problem

Two players, two profiles, one swap. The server must move items and currency so nothing is created, nothing is lost, and neither side is tricked by a last-second change. Each is easy alone; together they are the hardest state problem here.

The failure is asymmetric. A shop bug costs one item. A trade dupe costs the economy: the duplicated item can be traded again, sold, and multiplied before anyone notices.

## The data model

One session per pair, one trade per player, enforced server-side:

```lua
-- server: trade session shape, one per active trade
session = {
    Id = "guid", A = playerA, B = playerB,
    Offers = {
        A = { Guids = {}, Currency = 0 },
        B = { Guids = {}, Currency = 0 },
    },
    Version = 1, Phase = 1,
    Confirms = { A = false, B = false }, -- valid only for Version
    ExpiresAt = os.clock() + 180,
}
```

Alongside the session, the server keeps a lock table per player: `locked[player][guid] = true`. Every inventory mutator that could remove or use an item (drop, consume, sell, equip-and-use, offer in another trade) consults it. A lock only the trade code respects is not a lock.

Stackable offers reserve a count, not a GUID. If a player offers 50 of a 120 stack, the other 70 stay usable and the 50 are untouchable. Model that explicitly or forbid partial stacks.

## Atomic swaps

Execution has two phases. First, re-validate: both players present, both profiles active, every offered GUID still owned by its offerer and locked to this session, both balances sufficient, both receivers have capacity. Second, mutate.

The mutation is one non-yielding sequence. Remove from A, insert into B, remove from B, insert into A, move both currency amounts, clear locks, close the session. Order inside it does not matter; nothing can interleave without a yield. That is the dupe defence.

If a re-validation fails, cancel cleanly with locks released and nothing moved. Never partially apply.

## Both sides confirm

Every offer change increments the session version and clears both confirmations. A confirmation is valid only for the version the client saw. A stale confirm is rejected, not applied to the new offer.

The flow has two phases. Phase one: both players accept the current offer. Phase two: a final review showing exactly what each gives and receives. Both confirm again, then execution runs. Any change during either phase returns to phase one with confirmations cleared.

This is the anti-last-second-swap rule. Without it, A confirms a fair offer, B swaps in a lookalike common item, and A's confirm still stands because it was a boolean with no version.

```lua
-- server: a confirm is valid only for the version the client saw
function Trade.Confirm(player, version)
    local session = sessionsByPlayer[player]
    if not session or version ~= session.Version then return false end
    local side = (player == session.A) and "A" or "B"
    session.Confirms[side] = true
    if session.Confirms.A and session.Confirms.B then
        if session.Phase == 1 then
            session.Phase = 2
            session.Confirms.A, session.Confirms.B = false, false
        else
            execute(session) -- re-validate, then one non-yielding swap
        end
    end
    return true
end
```

## Anti-dupe rules

- No yields inside the swap. No `task.wait` for a sparkle, no remote call, no DataStore call for a log. Effects and logs happen after the atomic block.
- Re-validate at execution, not only at offer time. Another grant may fill the receiver, a bug may remove the item, an exploiter may fire a stale remote.
- Locks release on every exit path: decline, cancel, timeout, disconnect, shutdown, failed re-validation. A leaked lock bricks an item, and support cannot tell it from a lost one.
- The client never names the partner or trade id. The session is looked up by the sender; accepting a trade id lets a player act on someone else's session.
- Log every completed trade: timestamp, both UserIds, GUIDs and ids both ways, currency, session id. Logs resolve scam reports without guessing.

## Scam patterns

Design counters, not warnings. A warning is not a fix.

| Trick | Counter |
|---|---|
| Last-second item swap | Versioned confirms, reset on change, two-phase review |
| Lookalike item or fake rarity | UI shows server definition name, rarity, and metadata |
| Count trick, 99 shown as 9 | Exact counts in the final review, changed values highlighted |
| Fake middleman or "trust trade" | In-game warnings and a report path; never endorse a middleman |
| Currency formatting confusion | Show give and receive totals, formatted identically, in both phases |
| Lag-switch confirm | Server version check rejects stale confirms |

The UI is part of the security model. Show the exact item the server has, including metadata. Hidden metadata is a scam vector.

## The server/client split

The server owns sessions, locks, versions, and execution. The client renders offer state from server replication and sends add, remove, set currency, confirm, cancel. Every request carries the version the client saw; a mismatch is rejected and the client re-renders.

Replicate the offer after every change, with identities and counts for both sides. On final review, the client shows exactly what will move. Do not let it compute the summary from its own copy; a stale frame is what a scammer wants.

## Failure cases

**The yield dupe.** Swap code removes an item from A, waits for a particle effect, then adds it to B. A disconnects during the wait. A's save has no item and B never receives it. In the mirrored bug, B receives it and A's save still has it. Effects go after the atomic block.

**The last-second swap.** Confirms are booleans with no version. A confirms, B replaces the rare item with a common one, and the trade executes on A's stale confirm. Versioning plus a final review closes it.

**The leaked lock.** A cancel path forgets to unlock. The item cannot be dropped, sold, or traded, and the player reports a lost item. Enumerate every exit path, then disconnect at each one.

## Do this now

Write the list of every path that can end a trade: decline, timeout, either player leaving, either player dying, server shutdown, re-validation failure. For each, state what unlocks and what the other player sees. Then run the disconnect drill at each phase in a two-client Studio session and confirm no item is stuck and no item is duplicated.

## Failure modes

- A yield inside the swap, producing a dupe or a loss on disconnect.
- Offered items still usable, droppable, or sellable during negotiation.
- Confirms with no version, enabling the last-second swap.
- Validation only at offer time, not at execution.
- Receiver capacity not checked before the swap, deleting items on overflow.
- Locks that leak on one cancel path, bricking the item.
- A remote that accepts the partner or trade id from the client.
- No trade log, so a scam report cannot be resolved.

Handoff: [19 NPCs and enemies](19-npcs.md), `skills/roblox-trading-system`, `skills/roblox-inventory-system`.
