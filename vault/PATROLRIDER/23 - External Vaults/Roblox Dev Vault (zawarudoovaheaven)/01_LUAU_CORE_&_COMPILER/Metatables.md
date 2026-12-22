---
aliases: [setmetatable, getmetatable]
tags:
  - roblox-dev
  - luau/tables
type: concept
last_updated: 2026-12-12
status: complete
---
# Metatables
> A metatable attaches behavior to a table through special `__` fields, letting you customize indexing, calls, comparison and more.

Up: [[MOC_Luau_Core]]

## Overview
Every table (and userdata) can have one metatable. The VM consults it when an operation is not directly defined on the value: reading a missing key, assigning a new key, calling the table, comparing, and so on. The hooks themselves are catalogued in [[Metamethods]]; classes are built on top in [[OOP_with_Metatables]]. Luau stores metatables outside the table, so adding one does not change the table's contents.

## How it works
- `setmetatable(t, mt)` sets and returns `t`; `getmetatable(t)` returns `mt`.
- `__metatable` field: if set, `getmetatable` returns that value instead and `setmetatable` on the table errors with "cannot change a protected metatable". Use it to lock a metatable or hide it.
- The lookup chain: for `t.k`, the VM does a raw get; if nil and `mt.__index` exists, it consults it. A table `__index` is indexed in turn (recursively, so you get inheritance chains); a function `__index` is called as `(t, k)`.
- `rawget`, `rawset`, `rawequal` and `rawlen` bypass metamethods.
- Strings share a metatable whose `__index` is the `string` library, which is why `("x"):rep(3)` works.
- `__mode` makes a table weak ([[Weak_Tables]]).
- Frozen tables ([[Table_Library_and_Freezing]]) cannot change their metatable or contents.
- Roblox datatypes like `Vector3` are userdata with engine-defined metatables you cannot alter.

## Example
```lua
local defaults = { speed = 16, jump = 50 }

local settings = setmetatable({}, {
	__index = defaults,       -- fall back to defaults
	__metatable = "locked",   -- protect it
})

print(settings.speed)               -- 16 (from defaults)
settings.speed = 20
print(settings.speed, rawget(settings, "jump")) -- 20, nil
print(getmetatable(settings))       -- "locked"
print(pcall(setmetatable, settings, {})) -- false, protected metatable error
```

## Gotchas and best practices
- Metatable lookups slow down hot paths versus plain field access; keep deep `__index` chains short ([[Luau_Micro_Optimizations]]).
- `__index` on a typed class needs explicit types for Luau to see inherited fields ([[Luau_Type_System]]).
- `getmetatable(x).__index` on a locked table fails; design APIs knowing the lock hides internals.
- Do not use metatables to hide server data from exploiters: client memory is readable ([[Server_Authority]]).
- `#t` respects `__len` only in some contexts; see [[Metamethods]] and verify behavior in current docs.
- `__newindex` does not fire for keys that already exist.

## Related
- [[Metamethods]] — the `__` hooks themselves
- [[OOP_with_Metatables]] — classes and inheritance
- [[Weak_Tables]] — `__mode`
- [[Generalized_Iteration]] — `__iter`
- [[Instance_Class]] — engine objects behave like userdata with metatables
