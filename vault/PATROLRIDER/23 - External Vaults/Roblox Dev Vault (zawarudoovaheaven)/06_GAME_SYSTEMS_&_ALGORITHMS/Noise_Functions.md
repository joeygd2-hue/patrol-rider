---
aliases: [math.noise, Perlin Noise, Fractal Noise]
tags:
  - roblox-dev
  - systems/procgen
type: api
last_updated: 2026-12-12
status: complete
---
# Noise Functions
> `math.noise` returns smooth, repeatable pseudo-random values for coordinates, and layering it into octaves builds natural-looking terrain, biomes, and variation.

Up: [[MOC_Game_Systems]]

## Overview
`math.noise(x, y, z)` (the y and z are optional) is a Perlin-style gradient noise function returning a number roughly in -1..1. Nearby inputs give nearby outputs, which is the whole point: continuous, hill-like randomness rather than white noise. It is deterministic for a given input, so it is safe for [[Procedural_Generation]] shared between server and clients.

## Key API and behavior
- **Integer inputs return 0.** Noise is zero at integer lattice points, so `math.noise(3, 5)` is flat. Always scale coordinates to fractions: `math.noise(x * 0.05, z * 0.05)`.
- **Seeds.** There is no seed argument. Offset the coordinates with a seed-derived constant, or use the third parameter as a seed layer: `math.noise(x * f, z * f, seed)` where `seed` is a non-integer such as `seed + 0.5`.
- **Range.** Values are roughly in -1..1 but not guaranteed to span it; remap with `(n + 1) / 2` and clamp.
- **Frequency** (`f`) sets feature size; **amplitude** sets height.

## Fractal octaves and warping
- *Fractal Brownian motion:* sum several octaves, each with doubled frequency (lacunarity ~2) and halved amplitude (gain ~0.5), then divide by the total amplitude.
- *Ridged noise:* `1 - abs(n)` gives sharp mountain ridges.
- *Domain warping:* offset the input coordinates by another noise sample before sampling, producing twisted, organic shapes.
- *Biomes:* use a low-frequency noise for temperature, another for moisture, and pick biomes from the pair.

## Example
```lua
local function fbm(x: number, z: number, seed: number, octaves: number): number
	local amp, freq, sum, norm = 1, 0.01, 0, 0
	for _ = 1, octaves do
		sum += math.noise(x * freq, z * freq, seed) * amp
		norm += amp
		amp *= 0.5
		freq *= 2
	end
	return sum / norm
end

local function heightAt(x: number, z: number): number
	local wx = x + math.noise(x * 0.005, z * 0.005, 7.5) * 40 -- domain warp
	local n = fbm(wx, z, 0.5, 5)
	return 20 + n * 60
end
```

## Gotchas and best practices
- Cache or precompute heightmaps into a table or [[Buffer_Library|buffer]] when sampled repeatedly; calling noise per voxel per octave is costly. Spread large grids over frames ([[Frame_Budgeting]]) or Actors ([[Parallel_Luau]]).
- Use the result to drive [[Terrain]] voxel fills with `FillBlock` or `WriteVoxels`, not millions of Parts.
- For white-noise needs (spawn jitter, drops) use `Random`, not noise.
- Keep octave count modest (4-6); extra octaves beyond visible detail waste time.
- Float precision degrades at very large coordinates; generate in chunk-local space ([[Number_Precision_and_Math]]).

## Related
- [[Procedural_Generation]] — seeds and chunking
- [[Terrain]] — consumer of heightmaps
- [[Number_Precision_and_Math]] — precision limits
- [[Buffer_Library]] — compact heightmap storage
- [[Parallel_Luau]] — batch sampling in Actors
- [[Wave_Function_Collapse]] — tile-based alternative
