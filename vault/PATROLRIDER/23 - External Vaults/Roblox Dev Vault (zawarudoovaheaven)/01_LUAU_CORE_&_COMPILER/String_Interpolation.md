---
aliases: [Backtick Strings, Template Strings]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# String Interpolation
> Backtick strings embed expressions with `{expr}` and are compiled to efficient formatting calls.

Up: [[MOC_Luau_Core]]

## Overview
Luau supports interpolated strings delimited by backticks: `` `Hello {name}` ``. Any expression can appear inside braces, and the result is converted with `tostring` rules. It was added via an RFC ([[Notable_Luau_RFCs]]) and is the idiomatic replacement for `..` chains and many `string.format` calls ([[String_Library_and_Patterns]]).

## How it works
- Syntax: `` `text {expression} more text` ``. Escape a literal brace with `\{`, and a backtick with `` \` ``. A raw line break is not allowed inside a backtick string: end the line with `\` to continue it (the newline is kept).
- Each embedded value is converted via `tostring`, so tables with `__tostring` ([[Metamethods]]) print nicely, and numbers use default formatting (no width control).
- For formatting control (padding, decimals), use `string.format` inside the braces: `` `{string.format("%.2f", x)}` ``. Format specifiers such as `{x:%.2f}` are not supported in the same style; verify in current docs.
- The compiler lowers interpolation to a single `string.format`-like operation, avoiding intermediate string concatenations ([[Luau_Compiler_Optimizations]]).
- Interpolated strings are expressions, not constants; they can appear anywhere a string is expected, including as function arguments and table keys.
- Types: result is `string`; embedded expressions can be anything with a printable value ([[Luau_Type_System]]).

## Example
```lua
local name = "Ava"
local coins = 1250
local pos = Vector3.new(1, 2, 3)

print(`{name} has {coins} coins at {pos}`)
print(`ratio: {string.format("%.1f%%", 0.4237 * 100)}`)
print(`sum = {1 + 2}, upper = {name:upper()}`)

local function label(player: Player): string
	return `[{player.Team and player.Team.Name or "None"}] {player.DisplayName}`
end

-- multi-line: a trailing backslash continues the string
local msg = `Line one\
Line two: {coins}`
```

## Gotchas and best practices
- Not for user text sent to others without filtering: moderation requirements still apply ([[Text_Filtering_TextService]]).
- Do not interpolate large tables; `tostring(t)` gives an address, not contents. Serialize with `HttpService:JSONEncode` when needed ([[HttpService_and_External_APIs]]).
- Inside hot loops, interpolation allocates a new string each time; cache or build only when needed ([[Luau_Micro_Optimizations]], [[Garbage_Collection]]).
- Do not interpolate untrusted values into patterns or `loadstring`-like contexts.
- Nested backticks inside braces are allowed; keep expressions short for readability.
- Number display of floats can show surprising digits ([[Number_Precision_and_Math]]); format explicitly.

## Related
- [[String_Library_and_Patterns]] — `string.format` and other formatting
- [[Metamethods]] — `__tostring` controls interpolated output
- [[Notable_Luau_RFCs]] — how interpolation was proposed
- [[Luau_Language_Overview]] — other syntax additions
