---
aliases: [Float Quantization, Reducing Precision]
tags:
  - roblox-dev
  - networking/serialization
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Quantization
> Quantization maps continuous values (angles, positions, normals) onto a small integer range to cut network size.

Up: [[MOC_Networking_Security]]

## Overview
A Luau number is a 64-bit double and a Vector3 stores three 32-bit floats, far more precision than a replicated animation, aim direction or position needs. Quantizing picks a range and a step size, converts to an integer, and sends fewer bits via [[Bitpacking]] or a [[Buffer_Library|buffer]]. The loss is bounded and predictable, which is what makes it safe. Related precision hazards are in [[Number_Precision_and_Math]].

## Pattern
- **Linear range quantization:** for a value in [min, max] with `bits` bits: `q = round((v - min) / (max - min) * (2^bits - 1))`; decode with the inverse. Error is at most half a step.
- **Angles:** yaw 0 to 2 pi in 8 to 10 bits is plenty for most gameplay (about 1.4 degrees at 8 bits).
- **Positions relative to an origin:** send an offset from a known anchor (the previous snapshot or a zone center) in a tight range instead of absolute world coordinates; this is the basis of [[Delta_Compression_and_Snapshots]].
- **Unit vectors:** send two angles, or drop the largest component ("smallest three") for quaternions and normals.
- Decide tolerance from what the client does with the value; interpolation hides small error. Server-authoritative values (see [[Server_Authority]]) should stay full precision on the server and be quantized only for transmission.

## Example
```lua
--!strict
local function quantize(v: number, min: number, max: number, bits: number): number
	local levels = 2 ^ bits - 1
	local t = math.clamp((v - min) / (max - min), 0, 1)
	return math.floor(t * levels + 0.5)
end

local function dequantize(q: number, min: number, max: number, bits: number): number
	return min + (q / (2 ^ bits - 1)) * (max - min)
end

-- yaw in [-pi, pi] at 10 bits
local q = quantize(1.2345, -math.pi, math.pi, 10)
local back = dequantize(q, -math.pi, math.pi, 10) -- within ~0.003 rad
```

## Gotchas and best practices
- Clamp before quantizing; out-of-range values wrap or overflow silently in packed fields.
- Never feed quantized values back into server simulation as if they were exact; both sides should agree on the same rounding if they simulate (see [[Client_Prediction_and_Reconciliation]]).
- Check for NaN before encoding; `math.clamp` of NaN stays NaN.
- Stack with [[Packet_Compression]] ideas only after quantization, since quantized data compresses better.
- Wrap-around angles need modular distance when decoding for interpolation.
- Choose bits per use case in a shared constants module so writer and reader never diverge.

## Related
- [[Bitpacking]] — where the quantized integers go
- [[Number_Precision_and_Math]] — why doubles differ from floats
- [[Delta_Compression_and_Snapshots]] — relative encoding
- [[Network_Bandwidth_Budget]] — sizing savings
- [[Buffer_Library]] — compact storage
- [[CFrame_Math]] — orientation encodings
- [[Client_Prediction_and_Reconciliation]] — keeping sim deterministic
