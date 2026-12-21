---
tags: [graphics, textures, memory, upload, open-cloud, pipeline]
source-types: [official-docs, official-repo, community-tools, own-analysis]
licence: own words; facts from Roblox Creator Docs (CC BY 4.0) and tool READMEs (MIT)
---
# 23 — Textures, memory budgets and the upload workflow

> **Takeaway:** Texture memory is usually the biggest client memory category, and most players are on
> 2–4 GB Android phones. Budget **≤ ~60 unique texture maps** for the whole world+cars at launch, 1024²
> max (most 512²), reuse via trim sheets/MaterialVariant overrides, and upload through one repeatable
> pipeline: **Asphalt** (CLI, Open Cloud, lockfile) for images, the **3D Importer** for meshes, ids into
> `AssetRegistry.luau`. Every upload needs the owner's approval and passes moderation.

## Sources

- Roblox Creator Docs: *Texture specifications* (png/jpg/tga/bmp; up to 4096²; engine loads low mips
  first; 256² ≈ 5×5-stud object, 512² ≈ 10×10, 1024² ≈ 20×20; parts show 1024² per 8×8 studs),
  *Textures and decals* (texture streaming, StudsPerTile, offsets, animate), *Design for performance*
  (built-in materials far cheaper than custom textures; packages avoid duplicate ids), *Optimize your
  experience* (remove duplicate textures), *Open Cloud assets usage* — `../Sources/` (CC BY 4.0).
- research/05 §14 (audience hardware: ~65 % Android, ~60 % of those 2–4 GB), §16.4 (Assets API:
  `POST https://apis.roblox.com/assets/v1/assets`, scopes `asset:read` + `asset:write`, `Image` type
  < 8000×8000, moderation, poll operations).
- jackTabsCode/asphalt (MIT) — https://github.com/jackTabsCode/asphalt : `asphalt.toml`, `asphalt sync`
  (targets `cloud`/`studio`/`debug`), `--dry-run` for CI, `asphalt.lock.toml` committed, codegen of a
  Luau table, alpha-bleed for images, API key via `ASPHALT_API_KEY`; README advises the Studio 3D
  Importer (not the web API) for 3D models.
- rojo-rbx/tarmac (MIT) — https://github.com/rojo-rbx/tarmac : the older equivalent (Asphalt calls itself
  "a modern alternative").

## Budget (project numbers)

| Category | Unique maps | Size | Notes |
|---|---|---|---|
| Road: asphalt dry + wet variants | 6 (C/N/R ×2) | 1024 N, 512 C/R | MaterialVariant overrides |
| Concrete, metal, pavement overrides | 9 | 512 | |
| Facade atlases | 4 | 512 (RGBA) | note 13 |
| Road-kit trim sheet | 3 | 1024 N, 512 C/R | barriers, rails, poles, gantries |
| Signs (atlas of gantry text/arrows) | 1–2 | 1024 | |
| Skybox (2 skies × 6) | 12 | 1024 | dusk + night |
| Player cars (shared trim + per-body) | 4 × 3 + wheels 2 | 1024 body N, 512 others; wheels 512 | Overlay paint mask, no per-colour textures |
| Traffic cars | 1 shared atlas set (3) | 512 | |
| Decals (livery, plates atlas, cracks/patches) | 4–6 | 512 | |
| **Total** | **~60** | | ≈ 60–90 MB GPU at full mips worst case (rough estimate; real usage depends on streaming and downsampling) |

## Upload pipeline

1. **Author** in `assets/` (source) → `assets/export/` (final PNG/GLB). Power-of-two sizes, sRGB
   colour maps, linear normal/roughness/metalness, OpenGL normals.
2. **Images (Asphalt):** `asphalt.toml` at repo root (local session only; the API key lives in the
   local environment, never in git):

```toml
[creator]
type = "user"          # or "group" — owner decision
id = 0                 # owner's id; set on the owner's machine only

[codegen]
style = "nested"
strip_extensions = true

[inputs.textures]
path = "assets/export/textures/**/*.png"
output_path = "assets/generated"
bleed = true
```

   `asphalt sync --dry-run` (shows what would upload) → owner approves → `asphalt sync` →
   commit `asphalt.lock.toml`. Copy the ids into `src/shared/Config/AssetRegistry.luau` `Images`
   (the project's single source of truth; the generated Luau table can be used to fill it).
3. **Meshes:** 3D Importer in Studio (note 22) → `.rbxm` into `assets/models/`.
4. **Skyboxes:** six images through the same Asphalt input; ids into `AssetRegistry.Sky`.
5. **Moderation:** poll; never block gameplay on a fresh asset; code must fall back when
   `AssetRegistry.get` returns nil (already the contract).

## Texture authoring rules

- Tileables: no recognisable features; equal visual distribution (official guidance); test tiling at
  highway scale (24–32 `StudsPerTile`).
- Trim sheets: tile one axis; one sheet for the whole road kit.
- Down-size: colour/roughness one step below normal (Duvall example: N 1024, C 512, R 256, no metal).
- Leave metalness blank for non-metals (renders as non-metal).
- Alpha only where needed (Overlay/Transparency) — alpha costs memory and overdraw.

## Common mistakes

- Uploading the same texture twice (two ids → double memory, no batching).
- 2048²/4096² maps "for quality" on objects seen at 200 mph.
- DirectX normal maps; colour maps with baked lighting.
- Committing API keys or the owner's account id; the lockfile is fine to commit, keys are not.

## Apply to PATROLRIDER

- [ ] Local session: Asphalt install (Rokit `rokit add jacktabscode/asphalt`) and `asphalt.toml` as above.
- [ ] `src/shared/Config/AssetRegistry.luau`: keys `asphalt_dry_c/n/r`, `asphalt_wet_c/n/r`,
  `concrete_*`, `facade_a..d`, `roadkit_*`, `signs_atlas`; sky `dusk`, `night`.
- [ ] Cloud: every consumer (`WorldService`, builders, `EnvironmentController`) uses
  `AssetRegistry.get` and keeps the code-only fallback.
