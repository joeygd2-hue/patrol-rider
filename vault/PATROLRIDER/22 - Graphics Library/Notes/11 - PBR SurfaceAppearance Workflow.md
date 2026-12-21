---
tags: [graphics, pbr, surfaceappearance, texturing]
source-types: [official-docs, own-analysis]
licence: own words; facts from Roblox Creator Docs (CC BY 4.0)
---
# 11 — PBR `SurfaceAppearance` workflow

> **Takeaway:** `SurfaceAppearance` gives a `MeshPart` UV-mapped PBR maps (Color/Normal/Roughness/
> Metalness + Emissive mask). It is how reference-quality cars and props are made. It only works on
> MeshParts (Parts have no UVs), its maps can't be changed by game scripts, and every unique set costs
> memory and breaks instancing — so share **trim sheets** and **tint masks** across many meshes.

## Sources

- Roblox Creator Docs: *PBR textures* (`../Sources/Materials/art_modeling_surface-appearance.md`),
  *Texture specifications*, *Material reference*, *Beyond the Dark → Building architecture* (trim sheets,
  `_SA` naming, packages), *Duvall Drive → Materialize the world* (trim maps, Overlay tint masks,
  map down-sizing) — CC BY 4.0.

## Official facts to design around

- Five maps: Color (albedo, alpha allowed), Normal (**OpenGL tangent-space only**; flat = (127,127,255)),
  Roughness (0 = mirror, 1 = matte), Metalness (0 or 1 in most cases; metalness workflow only),
  Emissive mask (with `EmissiveStrength`, `EmissiveTint`).
- `AlphaMode`: `Opaque`, `Overlay` (alpha = where `SurfaceAppearance.Color`/part colour tints show
  through — the paint mask trick), `Transparency` (alpha = cut-out/see-through), `TintMask`.
- Adding a SurfaceAppearance overrides the part's `Color`, `Material`, `TextureID` (tinting goes through
  `SurfaceAppearance.Color` — scriptable — and alpha modes).
- Map properties are not script-writable (`ColorMap` PluginSecurity; `ColorMapContent` write
  PluginSecurity though it can hold an `EditableImage`); `Color`, `EmissiveStrength`, `EmissiveTint`
  are scriptable → paint colours and light-on/off states can change at runtime.
- `ResampleMode = Pixelated` for pixel art; all maps sampled on the colour map's pixel grid.
- Resolution guidance: 256² per 2×2×2-stud volume; textures up to 4096² accepted for images, but the
  UV-mapping section says maps up to 1024² — **plan for 1024² max per map** (the two pages disagree;
  1024² is safe and is the project budget).
- Roblox may downsample textures when many render at once.
- Duvall budget example: normal 1024, colour 512, roughness 256, no metalness — drop colour/roughness/
  metalness 1–2 sizes before normal.
- Importer gotcha (Duvall): textures imported with a mesh become `TextureID` and duplicate per import;
  delete `TextureID` when a packaged SurfaceAppearance is applied.

## Car paint without a unique texture per colour (Overlay tint)

1. In Blender/Substance, bake the body's AO + panel-line detail into the colour map **in greyscale**.
2. Put a paint mask in the colour map's **alpha**: black = paint (tint shows), white = keep texture
   (rubber seals, badges, carbon).
3. `AlphaMode = Overlay`; at runtime set `surfaceAppearance.Color = paintColor` (scriptable).
4. Roughness map: clear coat 0.15–0.25; matte finish 0.6; metalness 0 for paint (Roblox's metalness
   workflow can't layer clear coat over metal flakes — fake "metallic" with roughness 0.3 + metalness
   0.3–0.5 and accept it).

One SurfaceAppearance per body style then serves every paint colour — far cheaper than one texture
per colour.

## Material reference values (start points)

| Surface | Base colour | Roughness | Metalness |
|---|---|---|---|
| Gloss car paint | paint colour, value 0.15–0.8 | 0.15–0.25 | 0 |
| Chrome trim | (230,230,230) | 0.05–0.1 | 1 |
| Brushed aluminium wheel | (200,200,204) | 0.3–0.4 | 1 |
| Tyre rubber | (30,30,30) | 0.85–0.9 | 0 |
| Headlight housing (inner chrome) | (220,220,220) | 0.05 | 1 |
| Lens (clear polycarbonate) | use `Glass` part or alpha `Transparency` | 0.05 | 0 |
| Dashboard plastic | (36,36,38) | 0.7 | 0 |
| Leather | (60,40,32) | 0.5 | 0 |
| Concrete barrier | (165,163,158) | 0.85 | 0 |
| Galvanised guardrail | (165,170,175) | 0.4 | 1 |
| Retroreflective sign face | (0,105,62) green | 0.4 | 0 (+ emissive mask 0.15 at night) |

## Procedure (local session with Blender + Studio)

1. Model with real-world proportions in studs (1 stud = 0.28 m; Blender unit = 1 stud).
2. UV unwrap (single UV set, 0–1 space; overlaps allowed); for kits, unwrap onto a shared trim sheet.
3. Bake/texture; export maps at 1024 (normals) / 512 (others) unless close-up hero asset.
4. Import mesh via 3D Importer; delete auto-created `TextureID`; add `SurfaceAppearance` named
   `<Asset>_SA`; assign maps; convert to a package for reuse.
5. Save the model to `assets/models/...` (`.rbxm`) per `docs/LOCAL_SESSION.md` §D.

## Common mistakes

- DirectX-format (green-down) normal maps → lighting looks inverted. Roblox uses OpenGL (green-up).
- Baking lighting/shadows into albedo (double shading under Roblox lights).
- Metalness greys (0.5) on non-metals → dirty, dull look.
- A unique 1024² set for every small prop — memory blow-up on 2–4 GB phones.
- Forgetting `SurfaceAppearance` replaces part colour — paint scripts must write `SurfaceAppearance.Color`.

## Apply to PATROLRIDER

- [ ] Vehicle mesh contract (`docs/LOCAL_SESSION.md` §C): `Body` gets one SurfaceAppearance with
  Overlay paint mask; `VehicleBuilder.applyLoadout` writes `SurfaceAppearance.Color` for paint.
- [ ] Road kit meshes (barrier, guardrail, light pole, gantry) share **one** trim-sheet SurfaceAppearance.
- [ ] Record every uploaded map id in `src/shared/Config/AssetRegistry.luau` `Images`.
