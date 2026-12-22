---
aliases: [buffer, Byte Buffers]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# Buffer Library
> A `buffer` is a fixed-size, mutable block of bytes with typed read/write functions, ideal for compact serialization and numeric data.

Up: [[MOC_Luau_Core]]

## Overview
`buffer` is a native Luau type (and library) for raw memory: a contiguous array of bytes you size at creation. It is far more memory-efficient and faster than tables of numbers or strings built with `string.pack`, and it can be sent through remotes ([[RemoteEvents]]), which is the foundation of bandwidth-efficient networking ([[Bitpacking]], [[Buffer_Serialization_Pattern]]).

## Key API
- `buffer.create(size)` (zero-initialized), `buffer.len(b)`, `buffer.fromstring(s)`, `buffer.tostring(b)`.
- Reads/writes at byte offsets: `readu8/writeu8`, `readi8`, `readu16`, `readi16`, `readu32`, `readi32`, `readf32`, `readf64`, and matching `write*` functions. Multi-byte values are little-endian.
- `buffer.readstring(b, offset, count)` and `buffer.writestring(b, offset, s, count?)`.
- `buffer.readbits(b, bitOffset, bitCount)` and `buffer.writebits` for sub-byte fields (check current docs for availability).
- `buffer.copy(dst, dstOffset, src, srcOffset?, count?)` and `buffer.fill(b, offset, value, count?)`.
- Out-of-bounds access throws an error rather than reading unsafe memory.
- Type annotation: `buffer`.

## Example
```lua
--!strict
local function writePlayer(id: number, x: number, y: number, hp: number): buffer
	local b = buffer.create(4 + 4 + 4 + 1)
	buffer.writeu32(b, 0, id)
	buffer.writef32(b, 4, x)
	buffer.writef32(b, 8, y)
	buffer.writeu8(b, 12, hp)
	return b
end

local b = writePlayer(42, 1.5, -3.25, 100)
print(buffer.len(b)) -- 13
print(buffer.readu32(b, 0), buffer.readf32(b, 4), buffer.readu8(b, 12)) -- 42 1.5 100

buffer.writestring(b, 0, "hi")
print(buffer.readstring(b, 0, 2)) -- hi
```

## Gotchas and best practices
- Sizes are fixed: allocate with enough room, or implement growth by creating a bigger buffer and `buffer.copy` (the cursor-writer pattern: [[Buffer_Serialization_Pattern]]).
- Keep a single reused buffer in hot paths to avoid allocation ([[Object_Pooling]], [[Garbage_Collection]]).
- Floats are quantized to f32 on `writef32`; use [[Quantization]] to shrink further.
- Buffers pass through remotes by value (copied); budget the bytes ([[Network_Bandwidth_Budget]]).
- Offsets are in bytes and zero-based, unlike tables; off-by-one errors are the main source of bugs.
- Tooling: [[Zap_and_Blink_IDL]] generate buffer serializers so you do not hand-write offsets.
- Reads/writes are fast, especially under [[Native_Code_Generation]].

## Related
- [[Bitpacking]] — packing values below byte granularity
- [[Bitwise_Operators]] — shifts and masks for packing
- [[Custom_Serialization]] — schema layers on top of buffers
- [[Vector_Type_and_Library]] — vectors written as three f32s
- [[String_Library_and_Patterns]] — string.pack alternative
