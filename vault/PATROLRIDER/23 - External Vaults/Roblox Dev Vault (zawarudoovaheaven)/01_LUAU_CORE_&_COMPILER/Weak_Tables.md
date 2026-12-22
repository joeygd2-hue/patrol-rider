---
aliases: [Weak References, __mode]
tags:
  - roblox-dev
  - luau/memory
type: concept
last_updated: 2026-12-12
status: complete
---
# Weak Tables
> A table whose metatable sets `__mode` holds its keys, values or both weakly, so entries vanish once nothing else references them.

Up: [[MOC_Luau_Core]]

## Overview
Weak tables are the standard way to build caches and side-tables keyed by objects without extending those objects' lifetime. Set `__mode` on the metatable ([[Metatables]]) to `"k"` (weak keys), `"v"` (weak values) or `"kv"` (both). The [[Garbage_Collection|collector]] removes an entry when its weak part is collectable.

## How it works
- `"k"`: key is weak. Entry is removed when the key is otherwise unreachable. Luau treats these as ephemeron-like: a value that references its own key does not keep the entry alive on its own (verify against current docs for edge cases).
- `"v"`: value is weak. Good for object caches: `cache[id] = obj`.
- `"kv"`: removed if either is collected.
- Only objects (tables, functions, threads, userdata) are collectable. Strings, numbers and booleans are values, not weak-collectable, so entries with those as weak keys/values are never removed.
- Collection timing is non-deterministic; entries linger until a GC cycle runs.
- Roblox `Instance` and `Player` are userdata: weak keys work for them, but an Instance referenced by the engine (still in the DataModel) stays alive regardless. After `:Destroy()` the Instance object can still be referenced by your Lua code, so do not expect an entry to vanish immediately.

## Example
```lua
local Players = game:GetService("Players")

-- per-player scratch data that never keeps a Player alive
local scratch = setmetatable({} :: { [Player]: { combo: number } }, { __mode = "k" })

Players.PlayerAdded:Connect(function(player)
	scratch[player] = { combo = 0 }
end)

-- weak-valued cache: an entry drops once its value (a table/function) is unused elsewhere
local memo = setmetatable({}, { __mode = "v" })
local function getCached(key: string, build: () -> any)
	local v = memo[key]
	if v == nil then
		v = build()
		memo[key] = v
	end
	return v
end
```

## Gotchas and best practices
- Explicit cleanup is still better for gameplay data: remove entries in `PlayerRemoving` rather than waiting for GC ([[Players_Service]], [[Memory_Leaks]]).
- Do not iterate a weak table expecting a stable size; entries can disappear mid-loop.
- Weak values holding closures that capture the key defeat the purpose ([[Closures_and_Upvalues]]).
- A weak-valued cache of strings or numbers never evicts; use a bounded structure instead.
- For connection/instance cleanup prefer deterministic tools ([[Cleanup_Libraries]]).
- Frozen tables ([[Table_Library_and_Freezing]]) cannot have a metatable changed afterward, so set `__mode` before freezing.

## Related
- [[Garbage_Collection]] — collector behavior
- [[Metatables]] — where `__mode` lives
- [[Memory_Leaks]] — the problem weak tables help avoid
- [[Instance_Lifecycle_and_Destroy]] — Instance lifetime vs references
- [[Cleanup_Libraries]] — deterministic alternative
