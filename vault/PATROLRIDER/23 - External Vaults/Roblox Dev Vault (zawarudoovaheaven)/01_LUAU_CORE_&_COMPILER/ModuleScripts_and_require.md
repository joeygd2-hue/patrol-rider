---
aliases: [require, ModuleScript, Cyclic Requires]
tags:
  - roblox-dev
  - luau/modules
type: concept
last_updated: 2026-12-12
status: complete
---
# ModuleScripts and require
> `require(module)` runs a ModuleScript once per environment, caches its single return value, and returns that same value to every caller.

Up: [[MOC_Luau_Core]]

## Overview
A ModuleScript must return exactly one value (usually a table). The first `require` executes it; later requires from the same context (server, or each client) return the cached value. Server and each client have separate caches, so a module required on both sides gives two independent copies ([[Script_RunContext]], [[Storage_Containers]]).

## How it works
- Caching: the result is stored by module instance; modifying the returned table affects every consumer, which makes modules natural singletons.
- Yielding: a `require` that triggers a module yielding at top level yields the requiring thread; avoid long yields at the top level or you can stall startup.
- Errors: if the module errors on load, `require` rethrows, and later requires of that module fail the same way (check current docs for re-execution behavior).
- Cyclic requires: A requires B requires A throws a "cyclic" error. Break cycles by moving shared code to a third module, passing dependencies in an `init` function, or lazy `require` inside functions.
- Require-by-string: Luau supports path-style requires (`require("./sibling")`, `require("@alias/mod")`) in standalone runtimes ([[Lune]]), and Roblox is rolling out support; check current docs for status in Studio. Tools like [[Rojo]], [[Darklua]] and the Wally package manager ([[Wally]]) build around it.
- Require by asset ID `require(123456)` loads a published module on the server only; this is a common backdoor vector ([[Backdoors_and_Malicious_Models]]).
- Typing: export types from a module with `export type`; consumers use `Module.TypeName` ([[Luau_Type_System]]).

## Example
```lua
-- ReplicatedStorage/Shared/Counter (ModuleScript)
local Counter = {}
local count = 0 -- private module state

function Counter.increment(): number
	count += 1
	return count
end

return Counter
```

```lua
-- Script
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Counter = require(ReplicatedStorage.Shared.Counter)
print(Counter.increment(), Counter.increment()) -- 1 2
```

## Gotchas and best practices
- Return exactly one value; returning nothing errors.
- Keep modules free of side effects at load time; export `init()` or `start()` functions and call them in order ([[Single_Script_Architecture]]).
- Never require untrusted asset IDs; audit free models ([[Backdoors_and_Malicious_Models]]).
- Do not store per-player state in module-level tables without cleanup ([[Memory_Leaks]]).
- Module state is not shared between server and client: replicate through remotes ([[RemoteEvents]]).
- To get a fresh copy of module state (tests), clone the ModuleScript instance and require the clone.

## Related
- [[Script_RunContext]] — where modules run
- [[Single_Script_Architecture]] — ordered bootstrapping
- [[Backdoors_and_Malicious_Models]] — require(id) risks
- [[Rojo]] — file system module layout
- [[OOP_with_Metatables]] — classes exported from modules
