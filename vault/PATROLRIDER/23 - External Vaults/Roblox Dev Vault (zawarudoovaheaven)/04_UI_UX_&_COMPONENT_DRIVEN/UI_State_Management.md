---
aliases: [UI State, Rodux, Reflex, Charm]
tags:
  - roblox-dev
  - ui/state
type: framework
last_updated: 2026-12-12
status: complete
---
# UI State Management
> Global UI stores (Rodux legacy, Reflex, Charm) hold shared state in one place, expose it through selectors, and sync with the authoritative server data.

Up: [[MOC_UI_UX]]

## Overview
Local component state is fine for a toggle; shared state such as currency, inventory, settings or the active menu needs a single source of truth. Rodux (a Redux port, paired with [[Roact_Legacy]]) was the classic answer and is now legacy. Reflex (Redux-like, with producers, selectors and a built-in way to share state between server and client) and Charm (atom-based reactive state) are common modern choices. Check each library's current docs for API details. For the UI frameworks that consume stores, see [[React_Lua]], [[Fusion]] and [[Vide]].

## How it works
- **Store/producer**: holds an immutable state tree; actions or producer methods return new state rather than mutating.
- **Selectors**: pure functions deriving what a component needs (`selectCoins(state)`), memoized so unrelated changes do not re-render.
- **Server sync**: the server owns truth ([[Server_Authority]]); it sends full snapshots on join and deltas afterwards over [[RemoteEvents]] or a buffer-based library ([[Zap_and_Blink_IDL]]). The client store applies them; the UI never writes authoritative values directly.
- **Optimistic updates**: apply locally for responsiveness, then reconcile when the server replies ([[Client_Prediction_and_Reconciliation]]).
- **Persistence** is a server concern: save through [[DataStoreService]] or [[ProfileStore]], not from UI state.

## Example
```lua
type State = { coins: number, menu: string? }

local function reduce(state: State, action: { type: string, amount: number?, menu: string? }): State
	if action.type == "AddCoins" then
		return { coins = state.coins + (action.amount or 0), menu = state.menu }
	elseif action.type == "OpenMenu" then
		return { coins = state.coins, menu = action.menu }
	end
	return state
end

local store = { state = { coins = 0, menu = nil } :: State, listeners = {} :: { (State) -> () } }

local function dispatch(action)
	store.state = reduce(store.state, action)
	for _, fn in store.listeners do
		fn(store.state)
	end
end
```

## Gotchas and best practices
- Never mutate store tables in place; use [[Table_Library_and_Freezing]] (`table.freeze`) in development to catch accidents.
- Send diffs, not whole inventories, on every change ([[Network_Bandwidth_Budget]]).
- Keep purely visual state (hover, animation phase) out of the global store.
- Validate everything the client sends back ([[Server_Validation]]); a store is not a trust boundary.
- Unsubscribe on teardown ([[Memory_Leaks]]).

## Related
- [[Roact_Legacy]] — Rodux's original partner
- [[React_Lua]] — hooks over a store
- [[Server_Authority]] — who owns state
- [[DataStoreService]] — persistence layer
- [[Network_Bandwidth_Budget]] — cost of syncing
- [[Table_Library_and_Freezing]] — immutability tools
