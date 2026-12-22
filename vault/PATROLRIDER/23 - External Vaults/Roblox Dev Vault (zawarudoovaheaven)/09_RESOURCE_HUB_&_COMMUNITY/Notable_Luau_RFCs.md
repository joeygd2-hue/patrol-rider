---
aliases: [Notable Luau RFCs, Key Luau RFCs, Luau Features History]
tags:
  - roblox-dev
  - community/rfcs
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Notable Luau RFCs
> A tour of the accepted Luau proposals that shaped everyday code: iteration, interpolation, buffers, type functions and more.

Up: [[MOC_Resource_Hub]]

Synthesized summaries, not quotes; read the RFCs in https://github.com/luau-lang for exact wording and status. Release state in Roblox may lag standalone Luau: check current docs.

## Overview
Each RFC below changed what idiomatic Luau looks like. Understanding the motivation helps you use the feature correctly. The process is described in [[Luau_RFC_Process]].

## How it works
- **Generalized iteration**: `for k, v in t do` without `pairs`/`ipairs`, with an `__iter` metamethod for custom iteration. Faster and simpler; see [[Generalized_Iteration]] and [[Metamethods]].
- **String interpolation**: backtick strings with `{expression}` holes, replacing many `..` and `string.format` calls. See [[String_Interpolation]].
- **Buffer type**: a fixed-size mutable byte array with typed read/write functions, enabling compact serialization and fast binary work. See [[Buffer_Library]], [[Bitpacking]] and [[Buffer_Serialization_Pattern]].
- **User-defined type functions**: functions that compute types at check time, for advanced generics. See [[Generics_and_Type_Functions]].
- **If-then-else expressions**: `local x = if cond then a else b`, a typed alternative to the `and/or` idiom, which fails when `a` is falsy.
- **Type refinements and singleton types**: string and boolean literal types, enabling discriminated unions; see [[Type_Refinement]] and [[Luau_Type_System]].
- **Function attributes** such as `@native`, `@checked` and `@deprecated`: annotate functions for codegen and diagnostics; see [[Native_Code_Generation]].
- **Read-only and write-only table properties**: refine API contracts in types.
- **Vector library and native vector type**: faster vector math; see [[Vector_Type_and_Library]].
- **Compound assignment** (`+=`, `-=`, `..=`), **continue**, **table.freeze/clone**, **integer-like numeric formatting** and similar quality-of-life additions; see Table Library and Freezing.

## Example
Several accepted features together:
```lua
--!strict
type Shape =
	{ kind: "circle", radius: number }
	| { kind: "rect", w: number, h: number }

local function area(s: Shape): number
	if s.kind == "circle" then
		return math.pi * s.radius ^ 2
	else
		return s.w * s.h
	end
end

local shapes: {Shape} = { { kind = "circle", radius = 2 }, { kind = "rect", w = 3, h = 4 } }
local total = 0
for _, s in shapes do
	total += area(s)
end
print(`total area: {total}`)
```

## Gotchas and best practices
- Not every proposal was accepted; do not assume a feature from another language exists.
- Check `--!strict` behavior and the new type solver differences before relying on advanced typing; see Type Checking Modes.
- Tooling must support the syntax; update Luau LSP and StyLua together.
- Features can arrive in beta first; see Release Notes and Beta Tracking.
- Use `@native` and buffers only after measuring; see Benchmarking Methodology.

## Related
- [[Luau_RFC_Process]] — how these were accepted
- [[Luau_Language_Overview]] — language orientation
- [[Historical_Engine_Changes]] — the broader timeline
