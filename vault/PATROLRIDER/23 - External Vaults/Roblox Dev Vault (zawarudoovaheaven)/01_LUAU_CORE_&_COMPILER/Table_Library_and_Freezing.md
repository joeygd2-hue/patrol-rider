---
aliases: [table library, table.freeze, table.create]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# Table Library and Freezing
> The `table` library covers array manipulation plus Luau additions `create`, `clone`, `freeze`, `clear`, `find` and `move` for performance and safety.

Up: [[MOC_Luau_Core]]

## Overview
Luau tables have an *array part* (dense integer keys 1..n) and a *hash part*. Array-style tables (sequences) are fastest and are what `#`, `table.insert` and ipairs-style iteration assume ([[Generalized_Iteration]]). Dictionaries use the hash part. The library below helps you choose and manage that shape.

## Key API
- `table.create(count, value?)`: preallocates an array of `count` slots, avoiding rehash growth. `table.create(n)` yields nils; pass a value to fill.
- `table.insert(t, [pos,] v)`, `table.remove(t, [pos])`: shift elements; `remove` from the front is O(n).
- `table.find(t, v, init?)`: linear search, returns the index or nil.
- `table.move(a, f, e, t [, dst])`: copy a range, also within the same table.
- `table.clone(t)`: shallow copy; the copy is not frozen. Check current docs for how the metatable is handled before relying on it.
- `table.clear(t)`: empties a table while keeping allocated capacity: good for reuse ([[Object_Pooling]]).
- `table.freeze(t)` / `table.isfrozen(t)`: makes a table read-only; writes error. Freezing is shallow and irreversible.
- `table.concat`, `table.sort(t, cmp)`, `table.unpack`, `table.pack`.

## Example
```lua
local DEFAULTS = table.freeze({
	speed = 16,
	jump = 50,
})

local function newConfig(): { speed: number, jump: number }
	return table.clone(DEFAULTS) -- clone of a frozen table is NOT frozen
end

local cfg = newConfig()
cfg.speed = 20
print(table.isfrozen(DEFAULTS), table.isfrozen(cfg)) -- true false

local grid = table.create(100, 0) -- 100 zeros, no growth
table.clear(grid)

local ok = pcall(function() DEFAULTS.speed = 99 end)
print(ok) -- false
```

## Gotchas and best practices
- Freeze constant data (enum-like tables, configs) to catch accidental writes; it is cheap. Freeze deeply with a recursive helper if you need nested immutability.
- `#t` is undefined for tables with holes; prefer storing counts or using arrays without nils ([[Luau_Micro_Optimizations]]).
- Do not insert into a table while iterating over it with `ipairs`; build a new table or iterate backward when removing.
- `table.sort` comparator must be a strict weak order, or you get "invalid order function" errors.
- `table.remove(t, 1)` in loops is slow; use indexes or a queue ([[Frame_Budgeting]]).
- Shared tables across threads need care: use [[Actors_and_SharedTable|SharedTable]] for parallel data, not plain tables.
- Frozen tables cannot have metatables replaced ([[Metatables]]).

## Related
- [[Metatables]] — frozen tables and metatables
- [[Generalized_Iteration]] — iterating arrays and dicts
- [[Object_Pooling]] — `table.clear` reuse
- [[Actors_and_SharedTable]] — cross-actor tables
- [[Luau_Bytecode_and_VM]] — array/hash layout
