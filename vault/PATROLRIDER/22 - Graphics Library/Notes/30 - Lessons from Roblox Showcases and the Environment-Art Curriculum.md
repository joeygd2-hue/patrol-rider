---
tags: [graphics, showcases, environment-art, process]
source-types: [official-docs]
licence: own-words summary; full texts copied in ../Sources/Showcases and ../Sources/EnvironmentArt (CC BY 4.0, Roblox Corporation)
---
# 30 — Lessons from Roblox's showcases and environment-art curriculum

> **Takeaway:** Roblox's own high-end projects (*Beyond the Dark*, *The Mystery of Duvall Drive*, the
> Environmental Art curriculum) all use the same recipe: **a strict grid + a small modular kit + a few
> trim sheets + MaterialVariant overrides + packages + Realistic lighting with strong atmosphere**, and
> they budget textures from day one. None of them relies on many unique assets.

## Sources (copies in `../Sources/`)

- *Beyond the Dark → Building architecture* (`Showcases/resources_beyond-the-dark_building-architecture.md`).
- *The Mystery of Duvall Drive → Materialize the world*, *Develop a moving world*, *Stream in
  immersion* (`Showcases/`).
- *Environmental Art curriculum*: *Develop polished assets*, *Assemble an asset library*, *Optimize your
  experience* (`EnvironmentArt/`); *Assemble modular environments* (use-case tutorial).
- The "residential/station" showcase names in our brief map to these: the *station* is Beyond the Dark's
  Kerr-Newman DSR-14; the *residential* showcase is Duvall Drive's house. No other showcase write-up was
  found in the cloned docs.

## Distilled lessons

1. **Grid first.** Beyond the Dark: 16-stud grid; curriculum: 5-stud increments, largest piece divisible
   by the smallest; consistent pivots (forward-most lower corner). → Our builders should snap building
   pieces to 4/8/12-stud multiples.
2. **Units = studs in the DCC.** "Studio … simply replaces the incoming units with the same units in
   studs"; 1 stud ≈ 28 cm. → Blender Unit System None (note 22).
3. **Few pieces, many uses.** "Have a few very versatile pieces and not a lot of one-offs"; more pieces
   cost time, memory and performance.
4. **Trim sheets carry 90 % of architecture** (Beyond the Dark). Keep trims clean — distinctive grime
   reveals repetition (Duvall); use unique 1:1 maps only for hero objects.
5. **Tint masks multiply reuse.** Duvall: `AlphaMode = Overlay` + alpha mask → one SurfaceAppearance,
   many colours (our car paint, building facades).
6. **MaterialVariant overrides restyle everything at once,** including terrain (Duvall overrode ~10 base
   materials for wet/puddled ground; `_MV` suffix). Terrain can only be customised by overriding the
   22 built-ins.
7. **Shrink maps.** Duvall leather: normal 1024, colour 512, roughness 256, no metalness. Delete
   duplicate `TextureID`s created by imports.
8. **Packages for everything** (1,000+ wall panel instances updated at once; SurfaceAppearance "material
   library" packages; `PackageLink.AutoUpdate`).
9. **Silhouette-level geometry for props**; distinct markers become noticeable when reused.
10. **Optimise at the end, deliberately:** review `CastShadow` on edge foliage, remove duplicate textures,
    merge mesh groups to cut draw calls (8 → 1 example), delete layered transparencies.
11. **Atmosphere and lighting do the final 30 %** — every showcase ends with global lighting, local
    lights and effects (clouds, dust particles).

## Apply to PATROLRIDER

- [ ] Encode grid constants in `src/shared/Config/WorldConfig.luau` (floor 12, bay 8, kit step 4).
- [ ] Track B: road-kit trim sheet + building trim sheet + facade atlas — 3 texture sets carry the city.
- [ ] Track B: MaterialVariant overrides (Asphalt, Concrete, Pavement, Metal, Grass) before any per-part art.
- [ ] Local session converts every imported asset to a package before placing copies.
