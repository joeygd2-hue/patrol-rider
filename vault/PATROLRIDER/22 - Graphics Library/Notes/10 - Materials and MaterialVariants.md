---
tags: [graphics, materials, materialvariant, pbr]
source-types: [official-docs, own-analysis]
licence: own words; facts from Roblox Creator Docs (CC BY 4.0)
---
# 10 — Materials and MaterialVariants

> **Takeaway:** Built-in materials are PBR, cost far less memory than custom textures, and are the
> right default for a code-built world — *if* you pick the right base material and colour for each
> surface. `MaterialVariant`s (tileable PBR sets in `MaterialService`) are the upgrade path for roads,
> concrete and facades; their texture maps can only be set in the place file/Studio, not by scripts.

## Sources

- Roblox Creator Docs: *Materials* (Material Manager, custom materials, overrides, adaptive materials,
  physical-property priority), *Design for performance* ("Built-in materials use far less memory than
  custom textures"), *Texture specifications* (parts show 1024² over an 8×8-stud face; terrain 512² over
  8×8), *Materialize the world* (Duvall Drive), *Assemble an asset library* — `../Sources/Materials/`,
  `../Sources/Showcases/`, `../Sources/EnvironmentArt/` (CC BY 4.0).
- API (cloned reference): `MaterialVariant.ColorMap/NormalMap/RoughnessMap/MetalnessMap` and their
  `*Content` forms = **PluginSecurity** (not settable by game scripts); `StudsPerTile`,
  `EmissiveStrength` = scriptable; `BaseMaterial` write = PluginSecurity; `MaterialPattern`
  (`Regular`/`Organic`); `AlphaMode`; `CustomPhysicalProperties`.
  `MaterialService:SetBaseMaterialOverride` scriptable; `MaterialService.Use2022Materials`
  RobloxScriptSecurity (leave as is).

## Key facts

- A part using a variant: set `BasePart.MaterialVariant = "Name"` (string; Studio sets `Material` to the
  variant's base material). Renaming a variant later breaks the link — by design ("adaptive materials").
- Overrides: one variant can replace a base material **everywhere** (parts and terrain) — the cheapest
  way to restyle a whole code-built city: author `Concrete`, `Asphalt`, `Pavement`, `Metal` overrides
  once and every builder part changes with no code change.
- Terrain can only be customised through overrides of the 22 built-in terrain materials (Duvall note).
- Physical properties priority: part `CustomPhysicalProperties` > variant's > override's > material
  default. Visual swaps don't change driving physics unless the variant sets physics.
- Unspecified maps stay blank. Square textures work best. Naming: `PascalCase` with base first
  (`AsphaltWet`, `ConcreteBarrier`) or Duvall's `_MV` suffix.
- `MaterialPattern = Organic` breaks visible tiling on large surfaces (roads, terrain).

## Built-in palette for PATROLRIDER (code-only, today)

| Surface | Material | Colour (RGB) | Notes |
|---|---|---|---|
| Highway asphalt | `Asphalt` | (52,54,58) day value; wet (30,32,36) | Slightly lighter than now so markings and tyre-darkened lanes read. |
| Shoulder | `Asphalt` | (66,66,68) | Lighter/older surface than the lanes — visible lane-edge cue. |
| Lane markings | `SmoothPlastic` | white (222,222,214), yellow (226,180,40) | Avoid pure (255,255,255) — blooms by day. |
| Concrete median barrier | `Concrete` | (168,166,160) | Add a darker grime base strip (130,128,124). |
| Bridge deck sides / piers | `Concrete` | (150,150,146) | Piers slightly darker than decks for form separation. |
| Guardrail | `Metal` | (150,156,162) | Galvanised; posts `Metal` (110,114,118). |
| Light poles | `Metal` | (96,100,106) | |
| Sidewalk | `Pavement` | (150,148,142) | |
| Curb | `Concrete` | (176,174,168) | |
| Office tower glass | `Glass` | (60,78,96), Transparency 0 | Glass at Transparency 0 renders as reflective dark facade; avoid transparency (overdraw). |
| Office spandrel / frame | `Concrete` or `Metal` | (88,92,98) | Alternating bands with glass = floor rhythm. |
| Residential walls | `Plaster` / `Brick` | warm mid values | |
| Roofs | `Slate` / `RoofShingles` | (70,72,76) | |
| Warehouse | `CorrodedMetal` / `Metal` | (150,154,160) | |
| Grass verge | `Grass` (terrain or part) | (68,98,56) | Darker, less saturated than default grass. |
| Rock cut (tunnel portals) | `Rock` / `Slate` | (98,92,86) | |

## Rojo: authoring MaterialVariants in the place file (track B)

Rojo writes properties into the file at build time, so PluginSecurity doesn't apply. Example
(`default.project.json`, ids from `AssetRegistry`):

```json
"MaterialService": {
  "$className": "MaterialService",
  "AsphaltWet": {
    "$className": "MaterialVariant",
    "$properties": {
      "BaseMaterial": "Asphalt",
      "ColorMap": "rbxassetid://<color id>",
      "NormalMap": "rbxassetid://<normal id>",
      "RoughnessMap": "rbxassetid://<roughness id>",
      "StudsPerTile": 24,
      "MaterialPattern": "Organic"
    }
  }
}
```

If the pinned Rojo version doesn't know a property (e.g. newer `*Content` forms), use the classic
`ColorMap`/`NormalMap` ContentId names, which Rojo has known for years — UNVERIFIED for Rojo 7.8;
validate with one build.

## Procedure

1. List every surface type the builders create (Kit categories) → map to the palette above.
2. Change colours/materials in `WorldConfig.Colors` and builders; screenshot day/night.
3. When maps exist: create variants, then **override** base materials globally (Asphalt, Concrete,
   Pavement, Metal) instead of per-part `MaterialVariant` strings.
4. Check tiling at 200 mph camera height — use 16–32 `StudsPerTile` for roads, `Organic` pattern.

## Common mistakes

- `SmoothPlastic` everywhere (current vehicles and markings): reads as toy plastic; use `Metal`,
  `Concrete`, `Asphalt`, `Glass` with sensible colours.
- Saturated or near-white colours on large surfaces: bloom by day and look cartoonish.
- Uploading a new texture per building/part: breaks instancing and memory budgets — reuse 6–10 variants.
- Trying to create MaterialVariant maps from a game script (PluginSecurity — fails).

## Apply to PATROLRIDER

- [ ] `src/shared/Config/WorldConfig.luau` `Colors`: Asphalt (46,48,52) → (52,54,58); add `Shoulder`
  (66,66,68), `Marking` (222,222,214), `Yellow` (226,180,40), `Curb`, `PierConcrete`, `GuardrailPost`.
- [ ] `src/shared/World/Build/Buildings.luau`: tower `Glass` bodies at Transparency 0 are fine; add
  spandrel bands (note 13).
- [ ] `src/shared/Vehicle/*Builder.luau`: body `SmoothPlastic` → see note 17 (paint look).
- [ ] Track B: `MaterialService` block in `default.project.json` (overrides for Asphalt, Concrete,
  Pavement, Metal + `AsphaltWet`).
