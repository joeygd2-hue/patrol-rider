---
aliases: [Metamethod Reference, __index, __newindex, __call]
tags:
  - roblox-dev
  - luau/tables
type: api
last_updated: 2026-12-12
status: complete
---
# Metamethods
> Metamethods are the `__`-prefixed fields of a metatable that the VM invokes for indexing, assignment, calls, operators, iteration and conversion.

Up: [[MOC_Luau_Core]]

## Overview
This is the reference for the hooks that live in a [[Metatables|metatable]]. They let you build proxies, read-only tables, operator-overloaded value types and classes ([[OOP_with_Metatables]]). All of them are optional and are looked up with raw access on the metatable.

## Key API
- `__index(t, k)` or table: called for missing keys on read.
- `__newindex(t, k, v)` or table: called when assigning a key that does not exist yet.
- `__call(t, ...)`: makes the table callable; receives the table first.
- `__eq(a, b)`: called for `==` only when both operands are tables (or both userdata) and not rawequal.
- `__lt(a, b)`, `__le(a, b)`: `<` and `<=`.
- `__len(t)`: for `#t` on tables (Luau honors it for tables; check current docs for edge cases).
- `__concat(a, b)`: `..` operator.
- Arithmetic: `__add`, `__sub`, `__mul`, `__div`, `__mod`, `__pow`, `__unm`, and `__idiv` for `//`.
- `__tostring(t)`: used by `tostring` and `print`.
- `__iter(t)`: customizes `for ... in t` ([[Generalized_Iteration]]).
- `__metatable`: lock value returned by `getmetatable`.
- `__mode`: weakness ([[Weak_Tables]]).
- `__gc` is not available; use [[Cleanup_Libraries]] or explicit destroy methods.
- Bitwise operators are not overloadable (Luau has none; use [[Bitwise_Operators|bit32]]).

## Example
```lua
local Vec = {}
Vec.__index = Vec

function Vec.new(x: number, y: number)
	return setmetatable({ x = x, y = y }, Vec)
end
Vec.__add = function(a, b) return Vec.new(a.x + b.x, a.y + b.y) end
Vec.__eq = function(a, b) return a.x == b.x and a.y == b.y end
Vec.__tostring = function(v) return `({v.x}, {v.y})` end
Vec.__call = function(self, k) return Vec.new(self.x * k, self.y * k) end

local v = Vec.new(1, 2) + Vec.new(3, 4)
print(tostring(v), v == Vec.new(4, 6), tostring(v(2))) -- (4, 6) true (8, 12)

local readonly = setmetatable({}, {
	__index = { answer = 42 },
	__newindex = function() error("read-only", 2) end,
})
```

## Gotchas and best practices
- `__eq` does not fire against different types; `__lt` for mixed types needs both sides to share the metamethod.
- Assigning to an existing field bypasses `__newindex`; proxy tables must keep their real data in a separate table.
- `__index` functions run on every miss: cache results with `rawset` if appropriate.
- Metamethod errors should use `error(msg, 2)` to blame the caller.
- Prefer plain methods over operator overloading in performance-critical code; for math types use [[Vector_Type_and_Library|the native vector type]].
- `__call` objects are not functions: `type(x)` gives `"table"`, and some APIs such as `task.spawn` need real functions.

## Related
- [[Metatables]] — setting and locking metatables
- [[OOP_with_Metatables]] — class pattern using `__index`
- [[Generalized_Iteration]] — `__iter` details
- [[Error_Handling_pcall_xpcall]] — error levels
- [[Task_Library]] — spawn needs real functions or threads
- [[Instance_Class]] — engine objects are userdata with fixed metatables
