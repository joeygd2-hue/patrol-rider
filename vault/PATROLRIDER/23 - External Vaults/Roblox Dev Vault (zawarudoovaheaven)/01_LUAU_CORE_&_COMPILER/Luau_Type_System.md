---
aliases: [Luau Types, Gradual Typing]
tags:
  - roblox-dev
  - luau/type-system
type: concept
last_updated: 2026-12-12
status: complete
---
# Luau Type System
> Luau uses gradual, structural typing: annotations are optional, erased at runtime, and checked by a static analyzer.

Up: [[MOC_Luau_Core]]

## Overview
Types in Luau never change runtime behavior; they are analyzed by the type checker (Studio script analysis, [[Luau_LSP]], or the `luau-analyze` CLI) and then stripped. The system is *gradual*: unannotated code is inferred or treated as `any`, so you can adopt types file by file with [[Type_Checking_Modes]]. It is *structural*: two table types are compatible if their fields match, regardless of name.

## How it works
Primitive types: `nil`, `boolean`, `number`, `string`, `thread`, `buffer`, `vector`, plus `any`, `unknown` and `never`.
- `any` turns off checking for a value, both reading and writing.
- `unknown` is the safe top type: you must narrow it first ([[Type_Refinement]]).
- `never` is the empty type, e.g. the result of a function that always errors.
- Optional types: `T?` is `T | nil`. Unions `A | B` and intersections `A & B` are supported.
- Table types: `{ name: string, hp: number }` (record), `{ number }` (array), `{ [string]: number }` (dictionary). Tables may be marked `read` or `write` only on properties (check current docs for availability).
- Function types: `(number, string?) -> boolean`, with variadics `...number`.
- Aliases and exports: `export type Item = { id: string }` makes the alias importable from a ModuleScript via `Module.Item` ([[ModuleScripts_and_require]]).
- `typeof(expr)` captures the type of an expression, handy for singletons and Roblox classes (`typeof(workspace)`).
- Generics: see [[Generics_and_Type_Functions]]. Singleton string/boolean types allow enum-like unions: `"idle" | "run"`.

## Example
```lua
--!strict
export type Item = {
	id: string,
	count: number,
	tags: { string }?,
}

local function addStack(a: Item, b: Item): Item
	assert(a.id == b.id, "mismatched item")
	return { id = a.id, count = a.count + b.count, tags = a.tags }
end

local function describe(x: unknown): string
	if typeof(x) == "string" then
		return x -- refined to string
	end
	return "not a string"
end
```

## Gotchas and best practices
- Types are erased: they do not validate remote arguments or data from DataStores. Validate at the boundary ([[Server_Validation]]).
- `any` is contagious; prefer `unknown` plus refinement.
- Roblox classes are typed (`Part`, `Player`); `Instance:FindFirstChild` returns `Instance?`, so cast with `::` or refine ([[Instance_Class]]).
- The new type solver changes inference behavior in places; see [[Type_Checking_Modes]] and check current docs.
- Annotate function signatures and exported tables; let locals be inferred.
- Typed classes: see [[OOP_with_Metatables]].

## Related
- [[Type_Checking_Modes]] — per-script strictness
- [[Type_Refinement]] — narrowing unions and unknown
- [[Generics_and_Type_Functions]] — parametric types
- [[Native_Code_Generation]] — annotations help native codegen
- [[Luau_Language_Overview]] — language context
- [[Luau_LSP]] — editor tooling that surfaces type errors
