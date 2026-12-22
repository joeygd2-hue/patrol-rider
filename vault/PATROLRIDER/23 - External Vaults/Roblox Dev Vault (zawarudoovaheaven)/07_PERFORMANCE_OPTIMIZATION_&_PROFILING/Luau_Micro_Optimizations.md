---
aliases: [Luau Micro Optimizations, Luau Performance Tips]
tags:
  - roblox-dev
  - performance/luau
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Luau Micro Optimizations
> Most Luau micro-tricks matter only in measured hot loops; knowing which old advice is obsolete saves you from cargo-cult code.

Up: [[MOC_Performance]]

## Overview
Algorithmic wins (caching, fewer instances touched, doing less per frame) dwarf micro-tuning. Profile with the [[Script_Profiler]] first, then apply these inside the few hot functions it points at. The [[Luau_Compiler_Optimizations|compiler]] already does constant folding, inlining of simple local functions and fastcalls for builtins, which retired several old tricks.

## Pattern
Things that still help in hot paths:
- **Preallocate arrays**: `table.create(n)` or `table.create(n, value)` avoids repeated resizing. See [[Table_Library_and_Freezing]].
- **Cache lookups in locals**: `local floor = math.floor` is less necessary than in plain Lua, but caching expensive Instance property reads and `FindFirstChild` results still pays, since those cross into the C++ engine.
- **Avoid per-iteration closure creation**: defining functions inside loops allocates; hoist them. See [[Closures_and_Upvalues]].
- **Avoid garbage**: string concatenation in loops, throwaway tables and `{...}` packing create GC work; see [[Garbage_Collection]]. Reuse tables with `table.clear`.
- **Use the vector type** for math-heavy code instead of separate x/y/z numbers; in Roblox `Vector3` already is the native, allocation-free vector, so `Vector3.new` in a loop is cheap. See [[Vector_Type_and_Library]].
- **Typed code and [[Native_Code_Generation]]**: `--!native` or `@native` can speed numeric loops; annotate types and benchmark.
- **Use buffers** for dense binary data rather than tables of numbers; see [[Buffer_Library]].

What no longer matters much: `math.floor` aliasing for fastcalls, manual loop unrolling, replacing `pairs` with numeric loops for array tables (generalized iteration is fast; see [[Generalized_Iteration]]).

## Example
```lua
--!strict
local function sumLengths(parts: {BasePart}): number
	local total = 0
	for _, p in parts do
		total += p.Size.Magnitude
	end
	return total
end

-- Preallocate and reuse a scratch table instead of allocating per call
local scratch: {number} = table.create(256)
local function collectHeights(parts: {BasePart}): {number}
	table.clear(scratch)
	for i, p in parts do
		scratch[i] = p.Position.Y
	end
	return scratch
end
```

## Gotchas and best practices
- Reused scratch tables are hazardous if the caller stores the result; document ownership.
- Never optimize without a before and after number; follow [[Benchmarking_Methodology]].
- Property access on Instances is the dominant cost in most game scripts; reduce those first.
- Do not sacrifice readability across the codebase; keep tuned code in small, commented functions.
- Do not use `Parent` as the second argument to `Instance.new`; set properties first and Parent last.
- String-keyed table fields are fast; avoid dynamic string building for keys in hot loops.

## Related
- [[Luau_Compiler_Optimizations]] — what the compiler already handles
- [[Native_Code_Generation]] — the larger lever for numeric code
- [[Frame_Budgeting]] — structural alternative when the work is simply too large
- [[Luau_Bytecode_and_VM]] — why fastcalls and inline caching work
