---
aliases: [Luau VM, Luau Bytecode]
tags:
  - roblox-dev
  - luau/vm
type: concept
last_updated: 2026-12-12
status: complete
---
# Luau Bytecode and VM
> Luau source is compiled to compact register-based bytecode that a hand-tuned interpreter executes, with fastcalls and inline caches for common operations.

Up: [[MOC_Luau_Core]]

## Overview
Every script is parsed and compiled to bytecode before it runs; the compiler lives alongside the VM and compilation is fast enough to happen at load. Like Lua 5.x, Luau uses a *register* machine rather than a stack machine, which reduces instruction count. The VM is a heavily modified Lua 5.1 core: new opcodes, different table layout, a different [[Garbage_Collection|GC]], and a sandboxed library set ([[Luau_Language_Overview]]). Hot code can additionally be compiled to machine code ([[Native_Code_Generation]]).

## How it works
- Each function compiles to a proto with up to 255 registers, a constant table, upvalue descriptors and nested protos. Locals live in registers; constants are referenced directly by many opcodes, so `x + 1` needs no load.
- Instruction dispatch uses computed goto (labels-as-values) where the C++ compiler supports it, falling back to a `switch`. Instructions are 32-bit words, with optional auxiliary words.
- Fastcalls: calls to known builtins such as `math.floor`, `bit32.band` or `vector` functions compile to specialized opcodes that skip the general call path, provided the global has not been redefined; accessing a library through a local alias still gets fastcall if the compiler can see it ([[Luau_Compiler_Optimizations]]).
- Inline caching: `GETIMPORT` caches global/library lookups, and table field access with constant string keys uses slot hints so repeated `t.field` accesses avoid hashing.
- Tables have an array part and a hash part; `table.create` presizes them ([[Table_Library_and_Freezing]]).
- Closures capture upvalues by reference; open upvalues point into a live stack until closed ([[Closures_and_Upvalues]]).
- Coroutines are separate VM stacks ([[Coroutines]]).
- Debugging: `debug.traceback`, `debug.info`, and Roblox's `debug.profilebegin` for [[MicroProfiler]] labels.

## Example
```lua
-- The compiler can turn this into specialized fastcall opcodes.
local floor = math.floor
local band = bit32.band

local sum = 0
for i = 1, 1e6 do
	sum += band(floor(i / 2), 0xFF)
end
print(sum)
```

## Gotchas and best practices
- Profile before optimizing: the VM is fast, and idiom changes rarely matter outside hot loops ([[Luau_Micro_Optimizations]]).
- Do not overwrite builtins like `math.floor` or use `getfenv`/`setfenv` in hot paths; this disables optimizations such as fastcalls and import caching for the script.
- Deep recursion hits a C-stack/call-depth limit (stack overflow error); convert to loops where needed.
- Bytecode is an internal format; do not rely on it across versions. Embedders use the API instead ([[Luau_C_API_and_Embedding]]).
- Script runtime costs show up in [[Script_Profiler]] captures.

## Related
- [[Luau_Compiler_Optimizations]] — what the compiler does before bytecode
- [[Native_Code_Generation]] — machine code backend
- [[Garbage_Collection]] — memory management in the VM
- [[Task_Scheduler]] — how the engine resumes VM threads
- [[Vector_Type_and_Library]] — native value type in the VM
