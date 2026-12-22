---
aliases: [Generics, Type Packs, Type Functions]
tags:
  - roblox-dev
  - luau/type-system
type: concept
last_updated: 2026-12-12
status: complete
---
# Generics and Type Functions
> Generics parameterize functions and type aliases over types, type packs parameterize over lists of types, and user-defined type functions compute types at analysis time.

Up: [[MOC_Luau_Core]]

## Overview
Generics let a single definition work across many types while the checker keeps the relationships precise. They matter most in library code: containers, signals, promises, state stores. Luau also supports *type packs* for variadic and multi-return signatures, and a newer, evolving feature of *user-defined type functions* for type-level computation (a result of an accepted RFC; see [[Notable_Luau_RFCs]] and check current docs for status, as it depends on the new solver).

## How it works
- Generic function: `function first<T>(list: { T }): T?`.
- Generic alias: `type Stack<T> = { items: { T }, push: (self: Stack<T>, T) -> () }`.
- Defaults: `type Map<K = string, V = number> = { [K]: V }`.
- Type packs: `<T...>` captures a list of types, e.g. `type Callback<A...> = (A...) -> ()` or `(...any) -> T...`. This is how typed event signals forward arguments.
- Constraints are structural: Luau has historically had no bounded generics like `T extends X` (check current docs/RFCs), but you can use intersections in parameters.
- Type functions (`type function name(ty) ... end`) run Luau code in a sandbox at check time and return a type. Built-ins like `keyof` and `rawkeyof` are provided; verify names against current docs.
- Generics are fully erased; they add no runtime cost.

## Example
```lua
--!strict
type Signal<T...> = {
	connect: (self: Signal<T...>, fn: (T...) -> ()) -> (),
	fire: (self: Signal<T...>, T...) -> (),
}

local function map<T, U>(list: { T }, fn: (T) -> U): { U }
	local out = table.create(#list) :: { U }
	for i, v in list do
		out[i] = fn(v)
	end
	return out
end

local names = map({ 1, 2, 3 }, function(n) return `n{n}` end) -- { string }
```

## Gotchas and best practices
- Generic recursion and self-referential aliases can confuse the old solver; keep aliases shallow.
- Annotating `self` explicitly in method types avoids inference surprises in [[OOP_with_Metatables|typed classes]].
- Generic functions do not specialize at runtime; do not expect performance differences.
- Prefer concrete types in public APIs when a union will do; generic signatures hurt readability in error messages.
- Typed signal libraries ([[Signal_Libraries]]) and [[Promise_Library|Promises]] use type packs heavily; check how a library annotates before wrapping it.

## Related
- [[Luau_Type_System]] — base types and aliases
- [[Type_Checking_Modes]] — new solver and strictness
- [[Type_Refinement]] — narrowing generic values
- [[Signals_and_Events]] — typed event argument lists
- [[Table_Library_and_Freezing]] — container functions to type
- [[Luau_RFC_Process]] — how these features were specified
