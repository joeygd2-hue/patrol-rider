---
aliases: [string library, Lua patterns, utf8]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# String Library and Patterns
> Luau strings are immutable byte sequences with a `string` library built on Lua patterns (not regex), plus `string.pack`/`unpack` and a `utf8` library.

Up: [[MOC_Luau_Core]]

## Overview
Strings are interned, immutable arrays of bytes. They can hold arbitrary binary data, including `\0`. The library is accessible as methods (`s:upper()`) because strings share a [[Metatables|metatable]] whose `__index` is `string`. Patterns are a lightweight matching language, not full regular expressions: no alternation (`|`), no grouping quantifiers.

## Key API
- Basics: `len`, `sub(i, j)`, `upper`, `lower`, `rep`, `reverse`, `byte`, `char`, `format`.
- Search: `find(s, pat, init?, plain?)`, `match`, `gmatch`, `gsub(s, pat, repl, n?)`. Pass `plain = true` to `find` to disable patterns.
- Pattern syntax: `.` any, `%a %d %l %u %s %w %p` classes, `[...]` sets, `*`, `+`, `-` (lazy), `?`, anchors `^ $`, captures `( )`, `%b()` balanced, `%f[set]` frontier. Escape magic characters with `%`.
- `gsub` replacement may be a string (with `%1`), a table lookup, or a function.
- Binary: `string.pack(fmt, ...)`, `string.unpack(fmt, s, pos?)`, `string.packsize(fmt)` for fixed-layout data ([[Buffer_Library]] is usually faster and clearer for new code).
- `utf8` library: `utf8.char`, `utf8.codepoint`, `utf8.len`, `utf8.offset`, `utf8.codes`, `utf8.charpattern`. `#str` counts bytes, not characters.
- `string.format("%d %s %.2f %q")` formatting; see also [[String_Interpolation]].

## Example
```lua
local line = "name=Alice;score=42"
for key, value in line:gmatch("(%w+)=(%w+)") do
	print(key, value)
end

local trimmed = ("   hi  "):match("^%s*(.-)%s*$") -- "hi"
local snake = ("HelloWorld"):gsub("(%l)(%u)", "%1_%2"):lower() -- hello_world
print(trimmed, snake)

print(utf8.len("héllo"), #"héllo") -- 5 6
local packed = string.pack("<I4 f", 7, 1.5)
print(string.unpack("<I4 f", packed)) -- 7 1.5 9
```

## Gotchas and best practices
- Use `utf8` functions for user-visible text; `sub` can cut a multi-byte character in half. Text shown to players must also be filtered ([[Text_Filtering_TextService]]).
- `-` and `.` are magic in patterns; escape with `%` or use plain `find`.
- `gsub` returns two values (result, count); wrap in parentheses or assign to one local when passing as an argument.
- Concatenation in loops allocates many strings; collect in a table and `table.concat` ([[Table_Library_and_Freezing]]).
- Patterns cannot match balanced nesting except `%b`; for JSON use `HttpService:JSONDecode` ([[HttpService_and_External_APIs]]).
- Never build patterns from user input without escaping; expensive patterns can hang a thread.

## Related
- [[String_Interpolation]] — backtick formatting
- [[Buffer_Library]] — binary data alternative
- [[Bitpacking]] — packing data into numbers/bits
- [[Text_Filtering_TextService]] — moderation of strings
- [[Luau_Language_Overview]] — string facts in context
