---
aliases: [Procedural Generation, Procgen, Random Level Generation]
tags:
  - roblox-dev
  - systems/procgen
type: concept
last_updated: 2026-12-12
status: complete
---
# Procedural Generation
> Procedural generation builds content from algorithms plus a seed, so the same seed reproduces the same world on server and clients while storing almost nothing.

Up: [[MOC_Game_Systems]]

## Overview
Determinism is the central idea. If the generator is a pure function of `(seed, coordinates)`, then the server can send a single number and every client rebuilds an identical world, or a chunk can be regenerated on demand after streaming out. Non-deterministic sources (`os.time`, `tick`, iteration order of dictionaries, unseeded `math.random`) break this and are the usual cause of "my dungeon differs between players".

## How it works
- **Seeded randomness.** `Random.new(seed)` gives an isolated generator with `NextInteger`, `NextNumber`, `Shuffle`, and `Clone`. Prefer it over `math.random`, whose state is global and shared with other scripts. Derive a per-chunk seed by hashing `(worldSeed, cx, cz)` so chunks generate in any order.
- **Chunks.** Divide the world into a grid, generate chunks near players, and unload far ones. The per-chunk seed makes regeneration identical. Combine with [[StreamingEnabled]] and [[Frame_Budgeting]] so generation never freezes a frame.
- **Layouts.** Rooms and corridors: place non-overlapping rectangles, connect them with a minimum spanning tree plus a few extra loops, then carve corridors. Other common methods: BSP partitioning, random walks, cellular automata for caves, [[Noise_Functions|noise]] for terrain, and constraint solving ([[Wave_Function_Collapse]]).
- **Validation.** Run a flood fill or [[PathfindingService]] check that start connects to exit, and regenerate (next sub-seed) if it fails.
- **Placement.** Spawn from a pool of hand-authored prefabs; clone from [[Storage_Containers|ServerStorage]] and weld or anchor. Parts and cleanup rules in [[Object_Pooling]] reduce churn.

## Example
```lua
local WORLD_SEED = 12345

local function chunkRng(cx: number, cz: number): Random
	-- cheap integer hash; any stable mix of the inputs works
	local h = bit32.bxor(WORLD_SEED, cx * 73856093, cz * 19349663)
	return Random.new(h)
end

local function generateChunk(cx: number, cz: number)
	local rng = chunkRng(cx, cz)
	for i = 1, rng:NextInteger(3, 8) do
		local x = cx * 64 + rng:NextNumber(0, 64)
		local z = cz * 64 + rng:NextNumber(0, 64)
		placeTree(Vector3.new(x, groundHeight(x, z), z), rng:NextNumber(0.8, 1.4))
	end
end
```
`bit32` operations are covered in [[Bitwise_Operators]]; `placeTree` and `groundHeight` are your own functions.

## Gotchas and best practices
- Share the seed through [[Attributes]] or a remote; do not send the whole map ([[Network_Bandwidth_Budget]]).
- Iterating dictionaries with `pairs` is not guaranteed stable for determinism-sensitive code; sort keys or use arrays ([[Generalized_Iteration]]).
- Floating-point results can differ in the last digits across platforms; avoid relying on exact float equality ([[Number_Precision_and_Math]]).
- Log the seed with bug reports.
- For large terrain, write voxels in batches ([[Terrain]]).

## Related
- [[Noise_Functions]] — smooth randomness
- [[Wave_Function_Collapse]] — constraint-based tile maps
- [[StreamingEnabled]] — chunk lifetime
- [[Frame_Budgeting]] — spread generation across frames
- [[Terrain]] — voxel output
- [[Number_Precision_and_Math]] — determinism limits
