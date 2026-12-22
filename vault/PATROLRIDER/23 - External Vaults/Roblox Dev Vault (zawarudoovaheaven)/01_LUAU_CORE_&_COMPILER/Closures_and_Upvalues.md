---
aliases: [Closures, Upvalues, Lexical Scope]
tags:
  - roblox-dev
  - luau/functions
type: concept
last_updated: 2026-12-12
status: complete
---
# Closures and Upvalues
> A closure is a function bundled with the local variables (upvalues) it captures from enclosing scopes.

Up: [[MOC_Luau_Core]]

## Overview
Functions in Luau are first-class values with lexical scope. A function that references a local from an outer function captures it as an *upvalue*, and that variable lives as long as any closure references it. This underlies event handlers, iterators, memoization and module-private state, and it is also a common source of retained memory ([[Garbage_Collection]]).

## How it works
- Each time a `function` expression executes, a new closure object is created (unless the compiler can share one). Creating closures in a loop or per frame allocates.
- Upvalues are captured by reference while "open"; when the enclosing scope exits, the VM closes them into heap cells ([[Luau_Bytecode_and_VM]]). If the captured local is never reassigned after capture, the compiler can copy the value instead, making the closure cheaper ([[Luau_Compiler_Optimizations]]).
- A fresh loop variable in each iteration of `for` is a new local, so closures created in the loop capture distinct values.
- Module-level `local` variables act as private state, visible to functions in the same file, which is why [[ModuleScripts_and_require|ModuleScripts]] make good singletons.
- Event connections keep their handler closure, and everything it captures, alive until disconnected ([[Signals_and_Events]]).

## Example
```lua
local function counter(start: number)
	local n = start
	return function(): number
		n += 1
		return n
	end
end

local a, b = counter(0), counter(100)
print(a(), a(), b()) -- 1 2 101

-- Cached closure: avoid allocating per call
local function onTouch(part: BasePart) end
for _, p in workspace:GetDescendants() do
	if p:IsA("BasePart") then
		p.Touched:Connect(function(other) -- new closure per part, captures p
			onTouch(p)
		end)
	end
end
```

## Gotchas and best practices
- Disconnect or cancel handlers that capture large objects; otherwise they pin them in memory ([[Memory_Leaks]], [[Cleanup_Libraries]]).
- In hot loops, hoist the closure out of the loop or pass state through arguments to avoid allocation ([[Luau_Micro_Optimizations]]).
- Because handlers capture by reference, mutating a captured local later changes what the handler sees; use a fresh local to snapshot.
- Closures created with `task.spawn(function() ... end)` capture the same variables; yielding does not copy them ([[Task_Library]]).
- Closure-based "objects" are private but cannot be inspected or typed as easily as metatable classes ([[OOP_with_Metatables]]).
- Recursion needs the local declared before: `local function f()` or `local f; f = function`.

## Related
- [[Garbage_Collection]] — what closures keep alive
- [[Signals_and_Events]] — connections hold closures
- [[Coroutines]] — suspended threads keep upvalues alive
- [[Metatables]] — alternative to closure state
- [[Luau_Compiler_Optimizations]] — capture-by-value optimization
