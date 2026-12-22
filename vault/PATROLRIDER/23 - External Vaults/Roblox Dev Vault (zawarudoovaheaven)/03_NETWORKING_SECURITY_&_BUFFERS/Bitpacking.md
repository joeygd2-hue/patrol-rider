---
aliases: [Bit Packing, Bit-packing]
tags:
  - roblox-dev
  - networking/serialization
  - luau/bitwise
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Bitpacking
> Bitpacking stores several small values (bools, enums, quantized numbers) inside shared bits instead of whole bytes.

Up: [[MOC_Networking_Security]]

## Overview
Remote arguments carry per-value overhead, so ten booleans sent as arguments cost far more than ten bits. Packing combines flags, enums and quantized numbers into integers or a [[Buffer_Library|buffer]], using [[Bitwise_Operators|bit operations]]. It pairs with [[Quantization]] (reduce precision first, then pack) and feeds the savings tracked in [[Network_Bandwidth_Budget]]. Generated code from [[Zap_and_Blink_IDL]] does this for you.

## Pattern
- Choose bit widths from value ranges: an enum with 5 states needs 3 bits; a bool 1 bit; a 0-100 health value 7 bits.
- Compose with `bit32.lshift`, `bit32.bor`, `bit32.band`, `bit32.rshift` (or the extract/replace helpers `bit32.extract` and `bit32.replace`) into a 32-bit word. Luau numbers are doubles, so bit32 works on 32-bit integers; beyond that, use several words or buffer writes.
- Write words with `buffer.writeu32`, or write fields with `buffer.writebits` (check current docs for availability) to avoid manual shifting.
- Keep a single shared layout definition used by both writer and reader, and version it so mismatched clients cannot misread data. See [[Custom_Serialization]].
- The receiver must still validate unpacked values (an enum field of 3 bits can hold 5, 6, 7 even if only 0-4 are defined): [[Server_Validation]].

## Example
```lua
--!strict
-- layout: [0] sprint, [1] crouch, [2] grounded, [3..5] weapon id (0-7), [6..12] health (0-127)
local function pack(sprint: boolean, crouch: boolean, grounded: boolean, weapon: number, health: number): number
	local v = 0
	v = bit32.replace(v, sprint and 1 or 0, 0, 1)
	v = bit32.replace(v, crouch and 1 or 0, 1, 1)
	v = bit32.replace(v, grounded and 1 or 0, 2, 1)
	v = bit32.replace(v, weapon, 3, 3)
	v = bit32.replace(v, health, 6, 7)
	return v
end

local function unpack(v: number)
	return bit32.extract(v, 0, 1) == 1, bit32.extract(v, 1, 1) == 1,
		bit32.extract(v, 2, 1) == 1, bit32.extract(v, 3, 3), bit32.extract(v, 6, 7)
end

local b = buffer.create(4)
buffer.writeu32(b, 0, pack(true, false, true, 5, 100))
```

## Gotchas and best practices
- Document the bit layout in one table; ad-hoc shifts become unreadable fast.
- Clamp inputs before packing; a value wider than its field is truncated or corrupts the layout depending on the helper (check current docs).
- Byte alignment matters: saving 3 bits is worthless if you then pad to a whole byte per message; pack across the whole message.
- Bitpacking trades debuggability for size; use it only on hot paths proven by [[Network_Bandwidth_Budget]] measurements.
- Do not pack security-relevant fields in ways that make validation harder.
- Endianness is irrelevant for in-engine buffers, but be consistent in layout.

## Related
- [[Bitwise_Operators]] — operators used
- [[Buffer_Library]] — storage for packed words
- [[Quantization]] — precision reduction before packing
- [[Network_Bandwidth_Budget]] — why it matters
- [[Zap_and_Blink_IDL]] — generated packing
- [[Custom_Serialization]] — wrapping layouts in schemas
- [[Server_Validation]] — validate unpacked values
