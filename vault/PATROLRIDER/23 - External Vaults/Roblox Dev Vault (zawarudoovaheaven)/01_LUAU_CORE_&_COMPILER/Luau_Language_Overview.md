---
aliases: [Luau Overview, Luau vs Lua 5.1]
tags:
  - roblox-dev
  - luau/language
type: concept
last_updated: 2026-12-12
status: complete
---
# Luau Language Overview
> Luau is Roblox's open-source, gradually typed, sandboxed descendant of Lua 5.1 with its own compiler, VM and standard library additions.

Up: [[MOC_Luau_Core]]

## Overview
Luau started as a fork of Lua 5.1 and has diverged substantially. It keeps Lua's small syntax and table-centric data model but adds a [[Luau_Type_System|gradual type system]], a faster register VM ([[Luau_Bytecode_and_VM]]), optional [[Native_Code_Generation|native code generation]], and a sandbox suited to running untrusted user code on Roblox servers and clients. It is developed in the open at https://github.com/luau-lang and documented at https://luau.org.

## How it works
Additions over Lua 5.1 (check current docs for the full list):
- Type annotations, type aliases, `export type`, generics, and casts with `::`.
- `continue` in loops, compound assignment (`+=`, `..=`), `if ... then ... else` expressions, and [[String_Interpolation|backtick string interpolation]].
- [[Generalized_Iteration]] (`for k, v in t do`) with `__iter`.
- Libraries: `bit32`, `buffer`, `vector`, `utf8`, extended `table` and `math` ([[Table_Library_and_Freezing]], [[Buffer_Library]], [[Bitwise_Operators]]).
- Integer-ish literals such as `1_000_000`, binary `0b1010`, and attributes like `@native`.

Removals and changes: no `goto`, no `setfenv`/`getfenv` as dynamic environment mutation in the normal sense (the sandbox restricts them), `loadstring` is disabled by default in Roblox, and the `os`/`io` libraries are largely absent. Roblox adds the [[Task_Library]] and engine APIs on top. All numbers are doubles ([[Number_Precision_and_Math]]).

Design goals: performance, safety (sandboxing, no memory-unsafe operations from script), and approachability for new programmers, with types being optional.

## Example
```lua
--!strict
type Point = { x: number, y: number }

local function dist(a: Point, b: Point): number
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

local total = 0
for i = 1, 10 do
	if i % 2 == 0 then continue end
	total += i
end
print(`total = {total}`, dist({ x = 0, y = 0 }, { x = 3, y = 4 }))
```

## Gotchas and best practices
- Lua 5.2+ features (`goto`, integer division operator `//` semantic differences, bit operators) are not all present; Luau has `//` for floor division but use `bit32` for bitwise work.
- Arrays are 1-indexed; `#t` is only reliable for sequences without holes.
- Roblox ships a Luau version that may lag the open-source release; check current docs before relying on a new feature.
- Start new scripts with `--!strict` ([[Type_Checking_Modes]]) to catch errors early.
- Embedding the runtime outside Roblox is possible: see [[Luau_C_API_and_Embedding]] and, for scripting tools, [[Lune]].

## Related
- [[Luau_Type_System]] — the gradual type system
- [[Luau_Bytecode_and_VM]] — how code executes
- [[Task_Scheduler]] — engine scheduling of Luau threads
