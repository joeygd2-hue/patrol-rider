---
aliases: [Luau Native Codegen, --!native, "@native"]
tags:
  - roblox-dev
  - luau/compiler
type: concept
last_updated: 2026-12-12
status: complete
---
# Native Code Generation
> Native codegen compiles Luau bytecode to machine code for scripts or functions marked `--!native` or `@native`, speeding up numeric and table-heavy hot code.

Up: [[MOC_Luau_Core]]

## Overview
Native code generation (NCG) is an optional backend that translates [[Luau_Bytecode_and_VM|bytecode]] to x64 or arm64 machine code. It is opt-in: put `--!native` at the top of a script, or put the `@native` attribute on individual functions. Platform support and rollout details have changed over time, so check current docs and release notes ([[Release_Notes_and_Beta_Tracking]]). Code semantics are identical; only speed differs.

## How it works
NCG shines on tight loops doing arithmetic, `vector` math, array indexing and `buffer` reads/writes, where it can avoid dispatch overhead and use type knowledge. It uses type information from annotations: an `x: number` or `vector` parameter lets the compiler emit direct arithmetic instead of generic type checks with a slow-path fallback. See [[Luau_Type_System]] for annotation rules.

What helps:
- Annotated numeric parameters and locals, and use of [[Vector_Type_and_Library|vector]] math and [[Buffer_Library|buffers]].
- Fixed-shape tables with predictable fields; `table.create` and array loops ([[Table_Library_and_Freezing]]).
- Functions that run often and long, such as per-frame simulations in [[Parallel_Luau]] actors.

What does not help: code dominated by engine API calls (Instance property access, Remote calls), string building, `pcall`, coroutines yields, or code run only once. Native code also increases memory use and compile time, and code with excess polymorphism can fall back to slower paths.

## Example
```lua
--!native
--!strict
local function dot(a: buffer, b: buffer, n: number): number
	local s = 0
	for i = 0, n - 1 do
		s += buffer.readf32(a, i * 4) * buffer.readf32(b, i * 4)
	end
	return s
end

@native
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
```

## Gotchas and best practices
- Measure with the [[Script_Profiler]] and [[Benchmarking_Methodology|a controlled benchmark]]; native is not always faster, particularly for small or branchy functions.
- Mark only hot functions with `@native` rather than whole modules to limit memory and startup cost.
- Debugging and tracebacks can differ; debug the interpreted version first.
- Do not rely on it to fix algorithmic problems ([[Frame_Budgeting]]).
- Behavior with `getfenv`/`setfenv` and builtin shadowing may disable optimizations ([[Luau_Compiler_Optimizations]]).

## Related
- [[Luau_Bytecode_and_VM]] — the source of native code
- [[Luau_Compiler_Optimizations]] — preceding compile stage
- [[Luau_Micro_Optimizations]] — what still matters in hot code
- [[Number_Precision_and_Math]] — numeric semantics preserved
- [[Parallel_Luau]] — common home for heavy native loops
