---
tags: [graphics, buildings, modular, skyline, city]
source-types: [official-docs, reference-frames, own-analysis]
licence: own words; modular-kit rules summarised from Roblox Creator Docs (CC BY 4.0)
---
# 13 — Modular building kits and skyline tricks

> **Takeaway:** Ghost Driver's city reads as real because facades have **floor rhythm and window grids**
> (texture), heights vary with a **dense tall core**, and roofs have **silhouette detail**. Our towers
> are plain boxes with 2–5 neon ribbons. Code-only: add per-floor spandrel bands, setbacks, roof crowns,
> masts with aviation lights, and sparse lit window cells. Best: one uploaded **facade atlas** image used
> as `Texture`s over a lit core — window grids for every building at the cost of a handful of images.

## Sources

- Roblox Creator Docs: *Develop polished assets* (modular kits: consistent pivots, sizes divisible by the
  smallest piece, e.g. 5-stud grid; trim sheets tile on one axis), *Assemble modular environments*
  (pivot consistency, snapping, reduce visible repetition, decorative props), *Beyond the Dark →
  Building architecture* (16-stud grid; "all units are imported as studs"; 1 stud ≈ 28 cm; keep pieces
  few; packages; 90 % of architecture from a handful of trim sheets) — `../Sources/EnvironmentArt/`,
  `../Sources/Showcases/` (CC BY 4.0).
- Reference frames: `ghostdriver/trailer_sheet1.jpg`, `trailer_sheet3.jpg`, `thumb1.jpg`.
- API: `Texture.StudsPerTileU/V`, `OffsetStudsU/V` (scriptable); decals/textures still render on parts
  with `Transparency = 1`; `Model.ModelStreamingMode` (`Persistent` etc., set from server Scripts only).

## Kit rules (for code-built and mesh-built buildings alike)

1. **Grid:** floor height 12 studs (≈ 3.4 m), bay width 8 studs; all kit dimensions multiples of 4.
2. **Base / shaft / crown:** every tower = podium (1–2 floors, wider, lit shopfronts) + shaft
   (repeating floors) + crown (setback, mechanical box, mast). The crown is what reads in silhouette.
3. **Value contrast between neighbours:** alternate dark glass towers (60,78,96) with light concrete
   ones (170,166,156); never two identical neighbours.
4. **Height map:** downtown core 180–420 studs, ring 80–160, commercial 14–40, houses 10–16. Tallest
   towers should line up along the highway's sightlines (they are seen from the road for minutes).
5. **Variety from few pieces:** rotate, mirror, recolour within a palette, vary setback heights — not
   more unique pieces.

## Code-only facade recipe (parts)

Per tower (footprint x × z, height h, floors n = floor(h/12)):

| Piece | Geometry | Count |
|---|---|---|
| Core | box x × h × z, `Glass` (60,78,96) or `Concrete` | 1 |
| Spandrel bands | box (x+0.4) × 1.6 × (z+0.4) at every floor line, `Concrete`/`Metal` (88,92,98) | n (merge to every 2nd floor on > 20 floors) |
| Vertical fins (corners) | 1.2 × h × 1.2 at the four corners, darker | 4 |
| Setback | upper 25–40 % at 70 % footprint | 1 |
| Crown | mechanical box 40 % footprint × 8; parapet ring 4 × slabs 0.8 tall | 5 |
| Mast + beacon | 0.6 × 30 Metal mast + 0.6 Neon ball red | 2 (towers > 120) |
| Lit window cells (night) | inset 0.15 behind the spandrel plane: 8–24 boxes per tower of 1–3 bays × 0.7 floor, Neon warm/cool, tagged `BuildingWindow` | 8–24 |

≈ 30 parts per tower × 156 towers ≈ 4,700 parts (current towers ≈ 6–8 parts each ≈ 1,100). Budget note:
combined with note 12 this exceeds the 25,000 soft budget → raise to ~32,000 (streaming keeps client
cost local) or apply the texture route below.

Lit-cell rules: 25–55 % of floors have lit cells at 21 h, fading to 10–20 % at 3 h (client switches a
deterministic subset by hash of the part position — no server traffic). Mix: 70 % warm (255,214,150),
25 % cool office (205,225,255), 5 % blue TV flicker.

## Texture route — window grids everywhere (one uploaded image, or EditableImage)

1. Make a 512² facade atlas: 4 columns × 8 rows of window cells; frames opaque dark grey, glass cells
   **transparent**, ~30 % cells opaque "blinds" (dark). (Track B: upload as `Image`; or generate it with
   `EditableImage` at runtime — note 21 — needs the "Enable Mesh / Image APIs" toggle.)
2. Building = inner core box (Neon warm at night / dark `Glass` by day) + an outer shell box 0.2 studs
   larger with `Transparency = 1` and four `Texture`s (one per side face), `StudsPerTileU = 32`
   (4 bays × 8), `StudsPerTileV = 96` (8 floors × 12), random `OffsetStudsU/V` per building so patterns
   don't align.
3. Day: core is dark glass → facade reads as windows with frames. Night: core neon → lit windows show
   through transparent cells, blinds stay dark → instant lit-office grid.
4. Cost per tower: 2 parts + 4 textures. Textures don't batch (one draw call each) and the transparent
   cells add overdraw — fine for ~600 faces, test on a phone. UNVERIFIED visual: confirm in Studio that
   a texture's transparent pixels show the inner neon box.

## Skyline beyond the streaming radius

- `StreamingTargetRadius = 3072`: towers farther than that stream out and vanish. Group the 30–60 tallest
  towers' **simplified silhouettes** (core + crown, 3–4 parts each, no windows) into one `Model` named
  `Skyline` with `ModelStreamingMode = Persistent` (server Script) so they are always visible; hide
  the detailed tower when its own model is streamed in (client: set skyline piece `LocalTransparencyModifier`
  or keep both; the silhouette sits inside the detailed one).
- SLIM (`Model.LevelOfDetail = SLIM`) would do this automatically **but only for models that exist at
  edit time** (docs) — our world is generated at runtime, so SLIM does not apply unless the city is
  baked into the place file (note 27).
- Outside the Beltway: a ring of low hills (Terrain `FillBall`/`FillBlock` with `Grass`/`Rock`) and
  distant low-rise blocks at 1,500–4,000 studs gives the horizon a skyline instead of a flat edge;
  Atmosphere melts them.

## Common mistakes

- Neon ribbons wrapping whole floors (current) → reads as stripes.
- Uniform heights and colours; all roofs flat with no crown.
- Unique texture per building (memory), or high-res facades used at 2,000 studs.
- Windows coplanar with walls (z-fighting) — inset or offset by ≥ 0.15.
- Forgetting the podium: towers that meet the ground like extruded boxes.

## Apply to PATROLRIDER

- [ ] `src/shared/World/Build/Buildings.luau` `tower()`: spandrels per floor, corner fins, crown,
  mast + beacon (> 120 studs), lit cells tagged `WorldConfig.Tags.Window`; `windowBand()` retired for
  towers; commercial podium shopfront glass + sign tubes (note 08).
- [ ] `src/client/Controllers/EnvironmentController.luau` `applyWindow()`: deterministic per-part lit
  subset by clock (hash of position), colour mix; beacon blink 1 Hz.
- [ ] `src/shared/World/Plan/*` (block heights): bias tall towers toward the highway sightlines;
  downtown core taller (180–420).
- [ ] `src/server/Services/WorldService.luau`: build a `Skyline` persistent model (simplified tallest
  towers) — `ModelStreamingMode = Enum.ModelStreamingMode.Persistent`.
- [ ] Track B: facade atlas image(s) → `AssetRegistry.Images.facade_a…d`.
