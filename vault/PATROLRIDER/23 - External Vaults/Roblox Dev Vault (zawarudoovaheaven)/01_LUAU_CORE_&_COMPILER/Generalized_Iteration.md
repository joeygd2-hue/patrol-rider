---
aliases: [for in loops, __iter, pairs ipairs]
tags:
  - roblox-dev
  - luau/language
type: concept
last_updated: 2026-12-12
status: complete
---
# Generalized Iteration
> In Luau you can write `for k, v in t do` directly over a table, with `__iter` available to customize traversal.

Up: [[MOC_Luau_Core]]

## Overview
Generalized iteration (an accepted RFC, see [[Notable_Luau_RFCs]]) makes `pairs`/`ipairs` optional. If the expression after `in` is a table without `__iter`, the loop traverses it like `pairs` would, but with an optimized fast path in the VM ([[Luau_Bytecode_and_VM]]). If it is a function (iterator), the classic protocol still works: `for ... in iterator, state, control do`.

## How it works
- Plain table: array-part elements `1..n` are visited first in order, then hash-part entries in unspecified order. The array portion order is stable in practice for sequences, but treat dictionary order as undefined.
- `ipairs(t)` stops at the first nil and iterates exactly the sequence part; `pairs(t)` is equivalent to the bare table. Use `ipairs` when you want to stop at holes and document that.
- `__iter` metamethod: if the table's metatable has `__iter`, it is called with the table and must return the iterator triple (function, state, control) ([[Metamethods]]).
- `next(t, k)` is the underlying primitive; `next(t) == nil` tests emptiness.
- Modification during iteration: assigning to or clearing existing fields is allowed; adding new keys is undefined behavior and can skip or repeat entries; removing the current key during iteration is safe.
- Generic `for` over generators: functions that yield/`coroutine.wrap` can act as iterators ([[Coroutines]]).
- Typing: the checker infers key/value types for typed tables and arrays ([[Luau_Type_System]]).

## Example
```lua
local scores = { alice = 10, bob = 7 }
for name, s in scores do
	print(name, s) -- order undefined
end

for i, v in { "a", "b", "c" } do
	print(i, v) -- 1 a, 2 b, 3 c
end

local Queue = {}
Queue.__index = Queue
Queue.__iter = function(self)
	return function(_, i: number)
		i += 1
		local v = self.items[i]
		if v ~= nil then return i, v end
		return nil
	end, self, 0
end

local q = setmetatable({ items = { "x", "y" } }, Queue)
for i, item in q do print(i, item) end
```

## Gotchas and best practices
- Do not depend on dictionary order; sort keys first when deterministic output matters (saving data, replication) ([[Table_Library_and_Freezing]]).
- Do not add keys while looping; collect changes and apply after.
- `for i = 1, #t` is slightly faster than `for i, v in t` in some hot loops, but not enough to matter outside profiled code ([[Luau_Micro_Optimizations]]).
- Iterating `workspace:GetDescendants()` returns a snapshot array: safe to modify the DataModel while looping ([[Instance_Class]]).
- Arrays with nil holes produce confusing results; avoid them.
- `__iter` objects slow iteration relative to plain tables; use for abstractions like sets and queues.

## Related
- [[Metamethods]] — `__iter` and others
- [[Table_Library_and_Freezing]] — array vs dictionary layout
- [[Coroutines]] — generator-style iterators
- [[Luau_Language_Overview]] — language additions
- [[CollectionService_and_Tags]] — GetTagged returns arrays you can iterate directly
