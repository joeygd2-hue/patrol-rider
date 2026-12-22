---
aliases: [Luau GC, Memory Management]
tags:
  - roblox-dev
  - luau/memory
type: concept
last_updated: 2026-12-12
status: complete
---
# Garbage Collection
> Luau uses an incremental mark-and-sweep collector with write barriers; objects stay alive while reachable from roots.

Up: [[MOC_Luau_Core]]

## Overview
Luau automatically frees Lua objects (tables, closures, strings, threads, userdata) that are no longer reachable. The collector is *incremental*: work is sliced across allocation so it does not stop the world for long pauses, and it is *tri-color* mark-and-sweep with write barriers to stay correct while mutator code runs between slices. Collection of Roblox `Instance` objects is related but distinct: an Instance lives until `:Destroy()`/unparenting and no remaining references.

## How it works
- Roots: the registry, globals, the running thread stacks, and anything referenced by the engine (connected signal callbacks, for instance).
- Mark phase colors reachable objects; sweep frees white ones. Pacing parameters (internally goal and step multipliers) control how aggressively GC runs relative to allocation; Roblox tunes them, and you generally cannot.
- `collectgarbage("count")` returns memory in KB, useful for diagnostics. Forcing a full collection is not available the Lua 5.1 way in the Roblox sandbox ([[Luau_Language_Overview]]).
- What keeps objects alive: strong references in tables, upvalues of live closures ([[Closures_and_Upvalues]]), connected event handlers ([[Signals_and_Events]]), threads suspended on task or signal waits, and global/module state ([[ModuleScripts_and_require]]).
- [[Weak_Tables]] hold references that do not prevent collection.
- Strings are interned and immutable; building large strings in loops creates garbage.

## Example
```lua
local cache = setmetatable({}, { __mode = "k" })

local function track(player: Player)
	local data = { joined = os.time() }
	cache[player] = data
end

local before = collectgarbage("count")
for i = 1, 1e5 do
	local t = { i, i + 1 } -- short-lived garbage
end
print(collectgarbage("count") - before) -- KB of allocation not yet collected
```

## Gotchas and best practices
- Most "leaks" are reachability bugs: an un-disconnected connection or a table keyed by Player that is never cleaned. See [[Memory_Leaks]] and [[Cleanup_Libraries]].
- Reduce allocation in hot loops: reuse tables, avoid per-frame closures and string concatenation ([[Object_Pooling]], [[Luau_Micro_Optimizations]]).
- Monitor with the Developer Console memory categories ([[Memory_Categories]]).
- `Instance:Destroy()` disconnects events and parents to nil; it does not free your own references.
- GC pauses can show up as hitches; spread allocations and use [[Frame_Budgeting]] techniques.

## Related
- [[Weak_Tables]] — non-owning references
- [[Memory_Leaks]] — reachability bugs in practice
- [[Memory_Categories]] — measuring heap usage
- [[Luau_Bytecode_and_VM]] — where the collector lives
- [[Instance_Lifecycle_and_Destroy]] — engine-side object lifetime
- [[Object_Pooling]] — reducing allocation churn
