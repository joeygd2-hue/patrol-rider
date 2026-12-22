---
aliases: [vector type, vector library, Vector3 native]
tags:
  - roblox-dev
  - luau/stdlib
type: api
last_updated: 2026-12-12
status: complete
---
# Vector Type and Library
> Luau has a native `vector` primitive (3-wide in Roblox) with a `vector` library, distinct from but related to the `Vector3` datatype.

Up: [[MOC_Luau_Core]]

## Overview
Luau's VM includes a built-in value type `vector`, stored inline without heap allocation and with arithmetic handled directly by the VM, which makes math cheap and GC-free. In Roblox the embedder defines `Vector3` as this native vector, so `Vector3` values behave like primitives (no allocation) and operators work at VM speed. Component count and exact exposure depend on the embedder; for details see current docs. For embedding see [[Luau_C_API_and_Embedding]].

## Key API
- Constructor: `vector.create(x, y, z)` (Roblox code normally uses `Vector3.new`).
- Arithmetic: `+ - * / //` between vectors, and between vector and number.
- Library: `vector.magnitude`, `vector.normalize`, `vector.dot`, `vector.cross`, `vector.angle`, `vector.floor`, `vector.ceil`, `vector.abs`, `vector.sign`, `vector.clamp`, `vector.max`, `vector.min`, `vector.lerp` (check current docs for the current list).
- Constants: `vector.zero`, `vector.one`.
- Field access: `.x .y .z` (also `.X .Y .Z` on Roblox `Vector3`).
- Type name: `vector` in annotations; Roblox code usually annotates `Vector3` ([[Luau_Type_System]]).
- Vectors are immutable values: operations return new vectors without GC pressure.

## Example
```lua
--!native
local function steer(pos: Vector3, target: Vector3, speed: number, dt: number): Vector3
	local delta = target - pos
	local dist = delta.Magnitude
	if dist < 1e-3 then
		return pos
	end
	return pos + delta / dist * math.min(speed * dt, dist)
end

local p = Vector3.new(0, 0, 0)
for _ = 1, 3 do
	p = steer(p, Vector3.new(10, 0, 0), 5, 0.5)
end
print(p) -- 7.5, 0, 0
print(vector.dot(vector.create(1, 2, 3), vector.create(4, 5, 6))) -- 32
```

## Gotchas and best practices
- Vector components are stored as 32-bit floats, so precision is lower than Lua doubles ([[Number_Precision_and_Math]]). Position error far from the origin grows quickly.
- Never use `==` for approximate equality; compare with a tolerance or use `:FuzzyEq` on `Vector3`.
- `Vector3` operators vary slightly from `vector` library semantics; read engine docs before mixing.
- Prefer vectors over separate x/y/z numbers in hot loops and for [[Native_Code_Generation|native]] code; no allocation means less GC ([[Garbage_Collection]]).
- Writing vectors to [[Buffer_Library|buffers]]: three `writef32` calls; further shrink with [[Quantization]].
- For orientation use [[CFrame_Math|CFrames]]; vectors do not carry rotation.
- Replicate positions sparingly ([[Network_Bandwidth_Budget]]).

## Related
- [[CFrame_Math]] — rotation plus position
- [[Raycasting_and_Spatial_Queries]] — vectors drive ray origin/direction
- [[Quantization]] — shrinking vectors for networking
- [[Native_Code_Generation]] — vector fast paths
- [[Luau_Bytecode_and_VM]] — inline value storage
