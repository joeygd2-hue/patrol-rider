# 20 UI systems

The UI is where server state becomes something a player can read. Most UI bugs are not art problems. They are layout built in Offset, state duplicated on the client, and one ScreenGui trying to do five jobs.

## The problem

A screen that looks right on a 1920 by 1080 monitor can be unreadable on a phone: the timer is off-screen, the buy button sits under a notch, and the inventory grid has eleven columns of six-pixel icons. None of that is a design failure; it is a layout failure, and it is predictable.

The second is state. The client keeps its own copy of coins, inventory, and quests, then drifts after a reconnect or a rejected request. The player sees a sword they no longer own, clicks it, and gets an error that makes no sense.

The third is cost. A grid that recreates every row on every delta stutters on a phone, exactly when the player is trying to buy.

## Screen inventory

List every screen before designing any. For each: purpose, how often it is seen, whether it is a HUD or a modal, and which ScreenGui owns it.

| Screen | Frequency | Type | Container |
|---|---|---|---|
| HUD: health, currency, hotbar | Always | Persistent | `HudGui` |
| Quest tracker | Most sessions | Persistent | `HudGui` |
| Inventory | Frequent | Modal | `InventoryGui` |
| Shop | Frequent | Modal | `ShopGui` |
| Settings | Rare | Modal | `MenuGui` |
| Trade | Occasional | Modal, two panels | `TradeGui` |

One ScreenGui per concern. A gui with forty frames is hard to toggle, order, and hand to another developer. Inside each, use layers: content, modals, toasts. `DisplayOrder` is deliberate, not left at zero.

Set `ScreenInsets` to `DeviceSafeInsets` so the HUD respects notches and rounded corners. Set `ResetOnSpawn` per gui: the HUD usually resets, a shop usually should not.

## Scale versus Offset

Structural size and position use Scale, a fraction of the parent. Offset, in pixels, is for fixed details: a two-pixel divider, a minimum padding, an icon that must not shrink below a tap target.

The rules that prevent most phone bugs:

- Size and Position on frames, bars, and grids use Scale.
- `AnchorPoint` matches the corner the element belongs to: `(0, 0)` top-left, `(1, 0)` top-right, `(0.5, 1)` bottom-centre.
- `UICorner` radius uses Scale so it grows with the card.
- `UIAspectRatioConstraint` on icons, slots, and cards, so they do not stretch on ultrawide.
- `TextScaled` always paired with a `UITextSizeConstraint`. Without it, one long item name shrinks a whole row.
- `UIListLayout` and `UIGridLayout` use Scale padding and cell size. `ScrollingFrame` gets its canvas from the layout.

The test is mechanical: resize the viewport to phone width. If anything leaves the screen or overlaps, an Offset value is hiding in the hierarchy. Fix the structure, not the one device.

## State to UI

The client should render from one state object, and that object should come from the server. Snapshot on join, deltas after. The UI does not own truth; it owns a projection.

Give each screen a small state enum instead of a pile of booleans: `Loading`, `Ready`, `Empty`, `Error`, `Locked`. A screen in `Loading` shows a skeleton, not a zero balance. `Empty` shows art and a next action, not a blank grid. `Error` shows a retry, not a silent nothing.

Buttons send requests and wait for the server's answer. For a purchase or a trade confirm, disable the button until the reply arrives. Optimistic updates are fine for cosmetics and terrible for currency.

One-way flow: server state, client store, render. If a button handler edits the store directly, you have created a second writer, and the next delta will fight it.

```lua
-- client: one delta into the view model, then a pooled render pass
local function applyDelta(state, delta)
    if delta.kind == "add" or delta.kind == "update" then
        state.items[delta.rec.g] = delta.rec
    elseif delta.kind == "remove" then
        state.items[delta.g] = nil
    elseif delta.kind == "equipped" then
        state.equipped[delta.slot] = delta.g
    end
    render(state) -- reuses rows, binds by guid, never rebuilds the grid
end
```

## Pooling

A shop with sixty cards does not need sixty new Instances every time a tab changes, and an inventory does not need a full rebuild on every pickup. Pool the rows.

Keep a free list of row frames. On render, take a row from the pool, bind it to the record id, update the icon, name, count, and state, and parent it in order. On removal, unbind it and return it to the pool. The grid layout handles positions; the pool handles lifetime.

Pool by component type, not by item. An inventory slot and a shop card can share a slot component if the anatomy matches. If they do not, two pools are cheaper than one clever component with five branches.

Cap the pool. If a screen can show two hundred rows, pooling all two hundred is fine. If it can show two thousand, the screen needs paging or a different layout, not a bigger pool.

## The server/client split

The server sends facts: item records, balances, quest progress, prices. The client formats them: currency abbreviations, sort order, icons, colour, tooltips. Prices come from the server catalogue; the client may display a price but never send one.

The server should also send only what the screen needs. A shop does not need the player's full inventory to render; it needs ownership flags for the visible page. A smaller payload is a smaller thing to keep in sync.

## Failure cases

**The Offset HUD.** A timer placed at `Position = UDim2.fromOffset(1700, 40)` looks perfect on the designer's monitor and is off-screen on a phone. Convert the cluster to Scale, anchor it top-right, and re-test.

**TextScaled with no constraint.** A player with a long username makes their name tiny, then a short name becomes enormous. The `UITextSizeConstraint` is the missing piece, not a different font.

**The rebuild on every delta.** Every inventory change destroys the grid and recreates it. On a phone, the scroll position jumps and the frame drops. Pool the rows and update in place.

## Do this now

Run the device pass on one screen: small phone, large phone, tablet, 1080p desktop, and one wide viewport. Count the structural elements still using Offset. Fix those before changing any art. Then disconnect and reconnect mid-session and confirm the screen matches the server snapshot, not the state it had before.

## Failure modes

- Structural layout in Offset, which only looks right on one screen.
- `TextScaled` without a `UITextSizeConstraint`.
- Five accent colours, so no action reads as primary.
- Text baked into images, so it cannot be localised or edited.
- HUD elements in the centre of the screen, blocking play.
- Imported Figma output shipped without Scale conversion or renaming.
- Designing only at 1920 by 1080 and skipping the phone check.
- Tap targets below the comfortable thumb size.
- Rebuilding lists on every delta instead of pooling.
- Client state that diverges after a reconnect and is never reconciled.

Handoff: [21 The Blender pipeline](../part-4-art/21-blender.md), `skills/roblox-ui-design`, `skills/roblox-performance-budget`.
