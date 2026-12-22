---
aliases: [Luau Core and Compiler]
tags:
  - roblox-dev
  - luau/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Luau Core and Compiler
> The language itself: syntax and libraries, the gradual type system, and what happens below it in the compiler, VM and garbage collector.

Up: [[Roblox_Dev_Home]]

## Language basics
- [[Luau_Language_Overview]] — Luau vs Lua 5.1: additions, removals, sandboxing, design goals
- [[ModuleScripts_and_require]] — require caching, cyclic requires, module patterns, require-by-string
- [[Error_Handling_pcall_xpcall]] — pcall/xpcall/error/assert, error objects, tracebacks, retry patterns
- [[Generalized_Iteration]] — for k,v in t without pairs, __iter, iteration order guarantees
- [[String_Interpolation]] — Backtick interpolation syntax, formatting, performance notes
- [[Number_Precision_and_Math]] — Doubles, integer range 2^53, float error, math library, deterministic math

## Type system
- [[Luau_Type_System]] — Gradual structural typing, type annotations, exported types, any/unknown/never
- [[Type_Checking_Modes]] — --!strict / --!nonstrict / --!nocheck, new type solver, when to use each
- [[Generics_and_Type_Functions]] — Generic functions/types, type packs, user-defined type functions
- [[Type_Refinement]] — typeof/type guards, nil refinement, discriminated unions, assertions (::)

## Tables, metatables and OOP
- [[Table_Library_and_Freezing]] — table.create/move/clone/freeze/isfrozen/clear/find, array vs dictionary
- [[Metatables]] — setmetatable/getmetatable, __metatable lock, metatable lookup chain
- [[Metamethods]] — __index, __newindex, __call, __eq, __lt, __len, __iter, __tostring etc.
- [[OOP_with_Metatables]] — Class pattern, inheritance, typed classes, composition over inheritance
- [[Weak_Tables]] — __mode k/v/kv, caches, ephemerons behavior, pitfalls with Instances
- [[Closures_and_Upvalues]] — Upvalue capture, closure cost, cached closures, functional patterns

## Concurrency
- [[Coroutines]] — coroutine library, yield/resume, wrap, status, yielding across C boundaries
- [[Task_Library]] — task.spawn/defer/delay/wait/cancel/synchronize/desynchronize

## Binary data and math libraries
- [[Buffer_Library]] — buffer.create/readu8/writef32/readstring, fixed-size mutable bytes, uses
- [[Bitwise_Operators]] — bit32 library: band/bor/bxor/lshift/rshift/extract/replace, 32-bit semantics
- [[Vector_Type_and_Library]] — Native vector type, vector library, Vector3 relationship, performance
- [[String_Library_and_Patterns]] — string functions, Lua patterns vs regex, string.pack/unpack, utf8 library

## Under the hood
- [[Luau_Bytecode_and_VM]] — Register VM, bytecode format, instruction dispatch, fastcalls, inline caching
- [[Luau_Compiler_Optimizations]] — Optimization levels, constant folding, inlining, loop unrolling, upvalue capture
- [[Native_Code_Generation]] — --!native and @native, when native codegen helps, type annotations and limits
- [[Garbage_Collection]] — Incremental mark-sweep GC, pacing, write barriers, what keeps objects alive
- [[Luau_C_API_and_Embedding]] — lua_State, stack API, userdata, embedding open-source Luau outside Roblox

## Bridges to other areas
- [[Parallel_Luau]] — Actors, desync/sync phases, thread safety levels, what parallelizes
- [[Luau_Micro_Optimizations]] — Locals, table.create, avoiding closures in hot loops, what no longer matters
- [[Buffer_Serialization_Pattern]] — Writing a cursor-based buffer writer/reader for remotes
- [[Luau_LSP]] — Language server: type definitions, sourcemaps, VS Code setup
- [[Notable_Luau_RFCs]] — Key accepted RFCs: generalized iteration, interpolation, buffers, type functions

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "01_LUAU_CORE_&_COMPILER" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
