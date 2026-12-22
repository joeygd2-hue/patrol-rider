---
aliases: [Luau Optimization Levels, optimize 2]
tags:
  - roblox-dev
  - luau/compiler
type: concept
last_updated: 2026-12-12
status: complete
---
# Luau Compiler Optimizations
> The Luau compiler applies constant folding, inlining, loop unrolling and builtin specialization at configurable optimization levels before emitting bytecode.

Up: [[MOC_Luau_Core]]

## Overview
Luau's compiler is a single-pass-oriented design tuned for fast compile times, and it does a respectable amount of optimization. Levels are 0 (none), 1 (baseline, the default) and 2 (adds inlining and unrolling, at the cost of more compile effort and some debuggability). Roblox has historically compiled at level 1 in Studio and level 2 for live servers and clients, but exact behavior of Roblox's own compile flags may change; check current docs. The output is [[Luau_Bytecode_and_VM|bytecode]] the VM runs, optionally machine-compiled by [[Native_Code_Generation]].

## How it works
- Constant folding and propagation: `local SECONDS = 60 * 60` becomes a constant; `if DEBUG then` with a known-false `local` can drop the branch.
- Builtin specialization: `math.*`, `bit32.*`, `string.byte` and similar calls become fastcalls when the library is untouched.
- Inlining (level 2): small local functions that are never reassigned and are called directly can be inlined at call sites. Functions captured as upvalues or used as values are not inlined.
- Loop unrolling (level 2): constant-bounded small `for` loops can be unrolled.
- Upvalue capture: immutable locals captured by closures are copied by value instead of boxed in an upvalue, making [[Closures_and_Upvalues|closures]] cheaper. Assigning a captured local after capture forces a by-reference upvalue.
- Table constructor presizing, string interpolation lowering to `string.format` ([[String_Interpolation]]), and import resolution for global chains such as `math.floor` or `Vector3.new` (method calls like `game:GetService` are not imports).
- Hot comment `--!optimize 2` requests the level per script; also set by tooling.

## Example
```lua
--!optimize 2
local TILE = 4
local function area(w: number, h: number): number
	return w * h * TILE * TILE -- TILE folded into a constant
end

local total = 0
for i = 1, 4 do -- small constant loop: unrollable
	total += area(i, i)
end
print(total)
```

## Gotchas and best practices
- Do not write code to "help" the compiler without measuring ([[Benchmarking_Methodology]]); gains are usually small compared to algorithmic changes.
- Mutating `_G`, using `getfenv`/`setfenv`, or shadowing builtins disables many optimizations for that script.
- Prefer `local` declarations never reassigned: they are folded and cheaper to capture. Use `const`-style naming and do not reassign.
- Inlined frames can alter tracebacks and breakpoints, so level 2 may make debugging harder; check current docs.
- Check what was actually emitted with `luau-compile` from the open-source repository (https://github.com/luau-lang), see [[Luau_C_API_and_Embedding]].
- Many classic micro-tricks are now unnecessary ([[Luau_Micro_Optimizations]]).

## Related
- [[Luau_Bytecode_and_VM]] — the target format
- [[Native_Code_Generation]] — second compilation stage
- [[Type_Checking_Modes]] — separate `--!` comments for analysis
- [[Script_Profiler]] — measure the effect
- [[Luau_Language_Overview]] — language context
