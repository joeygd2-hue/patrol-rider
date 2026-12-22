---
aliases: [Lua Classes, Luau OOP, Inheritance Pattern]
tags:
  - roblox-dev
  - luau/oop
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# OOP with Metatables
> The standard Luau class pattern stores methods in a class table, sets it as `__index` of instances, and optionally chains to a base class.

Up: [[MOC_Luau_Core]]

## Overview
Luau has no `class` keyword. A class is a table of methods; an instance is a table whose [[Metatables|metatable]] points `__index` at the class, so method lookup falls through. Inheritance chains another metatable. This pattern powers most Roblox gameplay code, from [[Combat_Framework_Design|abilities]] to [[Inventory_Systems|inventories]].

## Pattern
1. `local Class = {}`; `Class.__index = Class`.
2. `Class.new(...)` creates the instance with `setmetatable({}, Class)`.
3. Methods use `self` via `:` syntax.
4. Subclass: `setmetatable(Sub, { __index = Base })`, and call `Base.new` then re-set the metatable, or use a shared `init`.
5. Type it with an interface type plus a class type so [[Luau_Type_System|the checker]] sees fields and methods.
6. Add a `Destroy` method that disconnects events and nils references ([[Cleanup_Libraries]]).

## Example
```lua
--!strict
local Animal = {}
Animal.__index = Animal

export type Animal = typeof(setmetatable({} :: { name: string, hp: number }, Animal))

function Animal.new(name: string, hp: number): Animal
	return setmetatable({ name = name, hp = hp }, Animal)
end

function Animal.speak(self: Animal): string
	return `{self.name} makes a sound`
end

-- Subclass
local Dog = setmetatable({}, { __index = Animal })
Dog.__index = Dog

export type Dog = typeof(setmetatable({} :: { name: string, hp: number, tricks: { string } }, Dog))

function Dog.new(name: string): Dog
	local self = Animal.new(name, 10) :: any
	self.tricks = {}
	return setmetatable(self, Dog) :: Dog
end

function Dog.speak(self: Dog): string
	return `{self.name} barks`
end

print(Dog.new("Rex"):speak())
```

## Gotchas and best practices
- Prefer composition over deep inheritance: components, or plain data tables with module functions, are easier to type and cheaper.
- Method calls via `__index` chain are slower than direct calls; hot code can cache `local speak = Dog.speak`.
- Typed `self` and `typeof(setmetatable(...))` trick can be awkward; keep constructors returning an explicit type. Check current docs, as new-solver inference improves this.
- Do not store per-instance state on the class table by accident (mutating `Class.items`).
- Private state: use naming convention (`_field`) or closures ([[Closures_and_Upvalues]]); metatable locking does not stop exploiters ([[Server_Authority]]).
- Exported classes from a [[ModuleScripts_and_require|ModuleScript]] are singletons: the class table is shared across requirers.

## Related
- [[Metatables]] — the mechanism
- [[Metamethods]] — operators and `__tostring` on classes
- [[Closures_and_Upvalues]] — closure-based alternative
- [[Finite_State_Machines]] — a common class-based pattern
- [[ECS_Architecture]] — composition-first alternative
