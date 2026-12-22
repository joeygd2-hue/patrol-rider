---
aliases: [Embedding Luau, lua_State, Luau C API]
tags:
  - roblox-dev
  - luau/embedding
type: architecture
last_updated: 2026-12-12
status: complete
---
# Luau C API and Embedding
> Luau is open source and designed to be embedded: a C/C++ host creates a `lua_State`, registers functions and runs bytecode through a stack-based API derived from Lua 5.1.

Up: [[MOC_Luau_Core]]

## Overview
Roblox itself embeds Luau; so can you. The repository at https://github.com/luau-lang/luau builds the compiler, VM, analyzer, CLI tools, and optional native codegen. The host owns the process and decides which libraries and capabilities scripts get, which is how the Roblox sandbox is constructed. Knowing the model explains many engine behaviors: why yielding across C boundaries fails ([[Coroutines]]), why only some globals exist ([[Luau_Language_Overview]]), and how [[Lune]] runs scripts outside Roblox.

## How it works
- Pipeline: source text, then `luau_compile` produces bytecode, then `luau_load` loads it into a `lua_State`, then `lua_pcall` runs it ([[Luau_Bytecode_and_VM]]). Compile options set optimization and debug levels ([[Luau_Compiler_Optimizations]]).
- Stack API: values are exchanged via a virtual stack (`lua_pushnumber`, `lua_tostring`, `lua_gettop`, index conventions with negative from the top). Functions registered from C read arguments from the stack and push returns.
- Userdata: `lua_newuserdata` with optional tags and destructors; light userdata for raw pointers. Roblox datatypes are userdata with metatables ([[Metatables]]).
- Threads: `lua_newthread` creates coroutines sharing one global state; each has its own stack.
- Sandboxing: `luaL_sandbox` and `luaL_sandboxthread` make the globals read-only and give each script its own environment, preventing one script from altering shared libraries (a design reason for the safe-environment rules in Roblox).
- Memory: a custom allocator can be supplied to `lua_newstate` for limits and tracking ([[Garbage_Collection]]).
- Extra pieces: `luau-analyze` for the type checker ([[Type_Checking_Modes]]), `luau-compile` to inspect output, and codegen via `luau_codegen_*` ([[Native_Code_Generation]]).

## Example
```lua
-- Luau-side: the code a host would load. The C++ host is not shown;
-- the host registers `host_log` and sandboxes the state before running.
--!strict
-- host_log is a global the host registers with lua_register. For the type checker,
-- describe it in a definitions file (declare function host_log(msg: string): ()),
-- since `declare` is only valid in definition files, not in runnable code.

local function main()
	host_log("hello from embedded Luau")
end

main()
```
(Host side, in C++: create state with `luaL_newstate`, call `luaL_openlibs`, `luaL_sandbox`, compile the source with `luau_compile`, `luau_load`, then `lua_pcall`. Check the repository docs for exact signatures.)

## Gotchas and best practices
- API names and signatures change between releases; consult the repository headers (`lua.h`, `lualib.h`, `luacode.h`) for your version.
- Always sandbox untrusted code and cap memory and execution time; Luau has interrupt callbacks for timeouts.
- Strings from scripts are not NUL-terminated safe; use length-aware APIs.
- Bytecode versions are not stable for storage across Luau releases; recompile when you upgrade.
- For configuration and tests in tooling, use an existing runtime such as [[Lune]] rather than embedding, unless you need a custom host ([[Testing_Frameworks]]).
- Roblox-specific APIs (`task`, `Instance`) do not exist in a bare embed.

## Related
- [[Luau_Bytecode_and_VM]] — what the API executes
- [[Luau_Compiler_Optimizations]] — compile options
- [[Lune]] — a ready-made standalone host
- [[Luau_RFC_Process]] — how language changes land in the repo
- [[Backdoors_and_Malicious_Models]] — why sandbox boundaries matter
