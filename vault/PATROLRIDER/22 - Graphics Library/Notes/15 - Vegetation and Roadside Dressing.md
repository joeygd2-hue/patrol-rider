---
tags: [graphics, vegetation, props, terrain, roadside]
source-types: [official-docs, reference-frames, own-analysis]
licence: own words
---
# 15 — Vegetation and roadside dressing

> **Takeaway:** Night Rider's highway is framed by **dense tree silhouettes** against a foggy sky; Ghost
> Driver's by trees, noise walls and buildings close to the road. Empty verges are the biggest "unfinished"
> tell after flat lighting. Code-only trees made of 3–5 parts (trunk + overlapping `LeafyGrass`/`Grass`
> balls) placed in clumps, terrain grass with `Decoration`, noise walls on urban stretches and
> repeated small props (km posts, delineators, fences) fix it cheaply.

## Sources

- Reference frames: `nightrider/trailer_sheet1.jpg`, `trailer_t0175.jpg` (tree masses, dark blue),
  `ghostdriver/trailer_sheet3.jpg`, `trailer_sheet4.jpg` (trees, noise walls, overpasses).
- Roblox Creator Docs: *Terrain* (materials, `Decoration` animated grass, `GrassLength`),
  *Global wind* (`Workspace.GlobalWind` moves grass), *Optimize your experience* (disable `CastShadow`
  on edge foliage; avoid layered transparent foliage overdraw) — `../Sources/` (CC BY 4.0).
- Poly Haven CC0 models (track B; ids verified via its public API): `jacaranda_tree`, `island_tree_01`,
  `pine_tree_01`, `fir_tree_01`, `tree_small_02`, `wild_rooibos_bush` — very high-poly photogrammetry;
  decimate heavily or use only as sculpt reference.
- Quaternius / Kenney CC0 nature kits (low poly; see `../Repositories and Assets.md`).

## Code-only tree (no meshes)

```lua
--!strict
-- 4-part broadleaf tree; ~28 studs tall. Variation from rng.
local function tree(kit, pos: Vector3, rng)
	local h = rng:Range(20, 32)
	local trunkH = h * 0.35
	kit:part("Trees", { size = Vector3.new(1.4, trunkH, 1.4), cframe = CFrame.new(pos + Vector3.new(0, trunkH/2, 0)),
		color = Color3.fromRGB(70, 56, 44), material = Enum.Material.Wood })
	local leaf = Color3.fromRGB(rng:NextInteger(44, 60), rng:NextInteger(66, 86), rng:NextInteger(40, 52))
	for i = 1, 3 do
		local r = h * rng:Range(0.22, 0.32)
		local off = Vector3.new(rng:Range(-2.5, 2.5), trunkH + r * (0.6 + 0.35 * i), rng:Range(-2.5, 2.5))
		kit:part("Trees", { size = Vector3.new(r*2, r*1.7, r*2), cframe = CFrame.new(pos + off),
			color = leaf, material = Enum.Material.LeafyGrass, shape = Enum.PartType.Ball, shadow = true })
	end
end
```

(`Kit.part` currently creates `Part` with `shape` support — `Ball` exists in `Enum.PartType`.)
Conifers: 3 stacked `Cylinder`/cone-like balls shrinking upward, colour (34,58,40).

Placement rules:
- **Clumps, not rows:** Poisson-disc clusters of 5–15 trees, 8–14 studs apart, clump spacing 60–200.
- Distance bands: none within 20 studs of the guardrail (clear zone), dense 30–150 studs, sparse
  silhouettes 150–600.
- Colour shift with distance: farther clumps darker/bluer so Atmosphere layering reads.
- Budget: 4 parts/tree; 2,000 trees ≈ 8,000 parts — use streaming; or 1,200 trees concentrated on the
  rural/east side (crests) and riverbanks.
- `CastShadow`: canopy true within the city/highway near field, false for trees > 150 studs from roads.

## Terrain verge

- Replace flat `Grass` parts beside the highway with Terrain `Grass` (FillBlock 4-stud aligned) so
  `Terrain.Decoration = true` animated grass appears near the camera (cost: terrain voxels; generate
  only the 60-stud verge band). `Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(70,96,56))`
  for a less toy-green tone. `GrassLength` 0.7. Wind via `GlobalWind`.
- Embankments: `FillWedge` slopes along bridge ramps and overpass approaches instead of floating decks.

## Roadside props (cheap rhythm)

| Prop | Spec | Spacing |
|---|---|---|
| Delineator post | 0.3 × 3.4 × 0.3 white `SmoothPlastic` + 0.25 × 0.6 amber/white Neon cap reflector (dim, (150,120,60)) | 100 studs on rural shoulders |
| Kilometre/mile marker | 1.2 × 2.4 green plate on post, SurfaceGui number | 3,600 studs (≈ 1 km) |
| Noise wall (urban stretches) | `Concrete` panels 14 tall × 20 wide with 0.6 vertical ribs, colour (150,146,138) / (120,128,120) alternating; top cap | continuous near city blocks |
| Fence (rural) | posts every 12 + 2 thin wires (0.08) | outer verge |
| Overpass piers graffiti-free concrete | — | — |
| Gantry cameras/ITS boxes | small dark boxes on poles | every 1,000 |

## Common mistakes

- Trees as single green balls on sticks in straight lines.
- Saturated green (Roblox default grass colour) — reads as toy; desaturate 20–30 %.
- Transparent leaf cards stacked deep (overdraw; official optimisation guidance).
- Trees inside the clear zone (also gameplay hazard).

## Apply to PATROLRIDER

- [ ] New builder `src/shared/World/Build/Vegetation.luau` (jobs like `Buildings.jobs`) using `Kit.part`
  with category `Trees`; seed-deterministic; register in `WorldBuilder.luau`.
- [ ] `src/shared/World/Build/Roads.luau` `groundJobs()`: terrain verge band + `SetMaterialColor`.
- [ ] `src/shared/World/Props/StreetFurniture.luau`: delineators, km markers, noise walls near
  `Downtown`/`Northgate` districts.
- [ ] Track B: one low-poly tree mesh set (3 species × 2 LODs) from Quaternius/Kenney CC0 → `assets/models/props/`.
