---
aliases: [Floating Point, Integer Precision, math library]
tags:
  - roblox-dev
  - luau/numbers
type: concept
last_updated: 2026-12-12
status: complete
---
# Number Precision and Math
> Luau has one numeric type, the IEEE 754 double, so integers are exact only up to 2^53 and float error is a design constraint.

Up: [[MOC_Luau_Core]]

## Overview
Every Luau `number` is a 64-bit double. Integers up to 2^53 (9,007,199,254,740,992) are represented exactly; beyond that, adjacent integers collapse. Decimals like 0.1 are not exact in binary, so `0.1 + 0.2 ~= 0.3`. Engine datatypes are lower precision: `Vector3` and `CFrame` store 32-bit floats ([[Vector_Type_and_Library]], [[CFrame_Math]]). Awareness of these limits prevents economy bugs and desyncs.

## How it works
- Arithmetic is IEEE: division by zero gives `inf` or `-inf`, `0/0` gives `nan`, and `nan ~= nan`. Test NaN with `x ~= x`.
- `//` is floor division; `%` takes the sign of the divisor (like Lua 5.1 floor-mod) for numbers.
- `math` library: `floor`, `ceil`, `round`, `abs`, `sqrt`, `clamp`, `sign`, `fmod`, `modf`, `log`, `exp`, trigonometry, `math.huge`, `math.pi`, `math.random`, `math.randomseed`, `math.noise` ([[Noise_Functions]]).
- `math.round` rounds half away from zero; `math.floor(x + 0.5)` differs for negatives.
- `Random.new(seed)` provides reproducible streams ([[Procedural_Generation]]); `math.random` is seeded per context and not suitable for synced determinism.
- Large IDs: Roblox UserIds and asset IDs fit well within 2^53, but never use doubles for 64-bit hashes or currency totals past that limit.
- Deterministic math: the same operation can differ across platforms for transcendental functions (`sin`, `exp`) and under native code or fused operations; do not use them for lockstep simulation without testing (check current docs).

## Example
```lua
print(0.1 + 0.2 == 0.3)                     -- false
print(math.abs(0.1 + 0.2 - 0.3) < 1e-9)     -- true: compare with a tolerance
print(2^53, 2^53 + 1)                       -- 9007199254740992 9007199254740992 (collapsed)

local nan = 0 / 0
print(nan ~= nan, math.huge > 1e308)        -- true true

-- exact money: store integer cents, never fractional currency
local cents = 1999
print(`${cents // 100}.{string.format("%02d", cents % 100)}`) -- $19.99
```

## Gotchas and best practices
- Store currency as integers and clamp to a safe maximum below 2^53 to prevent overflow-style exploits ([[Economy_Exploit_Prevention]]).
- Reject NaN and infinity in network input ([[Server_Validation]]); NaN can poison positions and physics.
- Accumulating `dt` in floats drifts; track time with `os.clock`/`time()` deltas and use integers for tick counts ([[RunService_and_Frame_Events]]).
- `bit32` truncates to 32 bits ([[Bitwise_Operators]]).
- Serialization: `writef64` keeps full precision, `writef32` loses it ([[Buffer_Library]], [[Quantization]]).
- Display of floats in strings can show noise; format explicitly ([[String_Interpolation]]).

## Related
- [[Bitwise_Operators]] — 32-bit integer ops
- [[Quantization]] — controlled precision loss
- [[Noise_Functions]] — math.noise behavior
- [[Server_Validation]] — NaN/inf checks
- [[Economy_Exploit_Prevention]] — integer currency
