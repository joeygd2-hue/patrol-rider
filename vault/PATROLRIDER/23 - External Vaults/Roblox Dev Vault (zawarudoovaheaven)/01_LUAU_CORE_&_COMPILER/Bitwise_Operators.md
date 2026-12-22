---
aliases: [bit32, Bit Manipulation]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# Bitwise Operators
> Luau has no bitwise operator syntax; the `bit32` library provides 32-bit unsigned bitwise operations as functions.

Up: [[MOC_Luau_Core]]

## Overview
Bit manipulation in Luau goes through `bit32`, which treats operands as unsigned 32-bit integers: numbers are truncated modulo 2^32 before the operation, and results are in `[0, 2^32 - 1]`. This is the tool for flags, masks, hashes and compact serialization ([[Bitpacking]], [[Buffer_Library]]). Because numbers are doubles ([[Number_Precision_and_Math]]), values above 2^32 lose their high bits when passed to `bit32`.

## Key API
- `bit32.band(...)`, `bit32.bor(...)`, `bit32.bxor(...)`, `bit32.bnot(n)`.
- `bit32.btest(...)`: true if the AND of its arguments is nonzero.
- `bit32.lshift(n, disp)` / `bit32.rshift(n, disp)`: logical shifts; shifting by 32 or more yields 0. `bit32.arshift` is the arithmetic (sign-extending) shift.
- `bit32.lrotate` / `bit32.rrotate`: rotate within 32 bits.
- `bit32.extract(n, field, width?)` and `bit32.replace(n, v, field, width?)`: read or write a bit range cleanly.
- `bit32.countlz`, `bit32.countrz`, and `bit32.byteswap` exist in Luau (check current docs).
- All are fastcalls in the VM ([[Luau_Bytecode_and_VM]]), so cache `local band = bit32.band` is unnecessary but harmless.

## Example
```lua
local FLAG_POISON = bit32.lshift(1, 0)
local FLAG_STUN = bit32.lshift(1, 1)
local FLAG_BURN = bit32.lshift(1, 2)

local status = bit32.bor(FLAG_POISON, FLAG_BURN)
print(bit32.btest(status, FLAG_STUN)) -- false
status = bit32.bor(status, FLAG_STUN)
status = bit32.band(status, bit32.bnot(FLAG_POISON)) -- clear poison
print(status) -- 6

-- pack three fields: 4-bit type, 12-bit id, 16-bit value
local packed = bit32.replace(0, 5, 0, 4)
packed = bit32.replace(packed, 1234, 4, 12)
packed = bit32.replace(packed, 40000, 16, 16)
print(bit32.extract(packed, 4, 12)) -- 1234
```

## Gotchas and best practices
- Results are unsigned: `bit32.bnot(0)` is `4294967295`, not `-1`. Convert with `if n >= 2^31 then n -= 2^32 end` for signed values.
- 53-bit integers cannot be manipulated with `bit32`; split into hi/lo halves or use [[Buffer_Library|buffers]] (`readu32` / `writef64`).
- Use `bit32.extract` and `replace` instead of manual shift/mask pairs; clearer and less error-prone.
- Status-flag systems may be cleaner as sets of strings unless you replicate over the network ([[Status_Effects]], [[Network_Bandwidth_Budget]]).
- Hashing and PRNG code must account for 32-bit wrap, and results should be validated for determinism ([[Number_Precision_and_Math]]).
- When sending to remotes, pack with bit32 but validate unpacked ranges server-side ([[Server_Validation]]).

## Related
- [[Bitpacking]] — network packing built on these ops
- [[Buffer_Library]] — byte-level storage
- [[Quantization]] — float to integer step
- [[Luau_Language_Overview]] — why there are no operators
- [[Number_Precision_and_Math]] — double limits
