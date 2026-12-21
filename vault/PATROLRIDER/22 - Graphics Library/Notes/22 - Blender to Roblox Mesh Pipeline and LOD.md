---
tags: [graphics, blender, meshes, lod, pipeline]
source-types: [official-docs, official-repo, community, own-analysis]
licence: own words; settings from Roblox Creator Docs (CC BY 4.0); Roblox Blender plugin README (MIT) summarised
---
# 22 — Blender → Roblox mesh pipeline and LODs

> **Takeaway:** Model in Blender with **Unit System = None** (1 Blender unit = 1 stud), export **glTF**
> (no scale fuss) or FBX with **Apply Scalings = FBX Unit Scale**, **Forward = Z, Up = Y**, import with
> the 3D Importer (**Scale Unit = Stud**, World Forward = Front, World Up = Top), keep every mesh
> ≤ 20,000 triangles (our budgets are far lower), reuse one uploaded mesh many times (instancing), and
> rely on `RenderFidelity = Automatic` for distance LOD (< 250 studs high, 250–500 medium, > 500 low).

## Sources

- Roblox Creator Docs: *Blender* setup (units, axes, FBX scale) — `../Sources/Meshes/art_blender.md`;
  *Export settings* (FBX: Path Mode Copy + Embed Textures, Apply Scalings FBX Unit Scale, no leaf
  bones, no bake animation), *Modeling specifications* (≤ 20,000 tris per mesh, watertight, quads,
  volume), *Meshes* (RenderFidelity distances, CollisionFidelity options), *3D Export (glTF, beta)*,
  *Roblox Blender plugin* — `../Sources/Meshes/` (CC BY 4.0).
- Roblox/roblox-blender-plugin (MIT) — https://github.com/Roblox/roblox-blender-plugin : uploads selected
  objects/collections as **packages** via Open Cloud OAuth; Blender ≥ 3.2; "Install Dependencies" once;
  re-upload updates the package (stored as `Roblox Package ID` custom property; delete it to create a
  new asset); `PackageLink.AutoUpdate` pulls new versions.
- research/05 §12.3 (`MeshPart.MeshId` not script-writable; `AssetService:CreateMeshPartAsync`), §16.4
  (Open Cloud `Model` uploads: `.fbx`, `.gltf`, `.glb`).
- Community (own words): export small and shrink in Blender to avoid resize prompts; merge-by-distance
  to cut triangle counts; colours may need re-applying in Studio —
  https://devforum.roblox.com/t/blender-basics-and-export-guide/254394 ,
  https://devforum.roblox.com/t/chapter-1-a-dummies-guide-to-mesh-exportation/761498

## Settings checklist

**Blender scene:** Properties ⟩ Scene ⟩ Units: Unit System **None**, Rotation **Degrees**.
Orientation: the docs prescribe export Forward = **Z Forward**, Up = **Y Up** but do not say which
Blender direction becomes Roblox −Z (the vehicle contract's forward). Before modelling, export a
one-arrow test mesh with these settings, import it, and record in `assets/blender/README` which way
the arrow must point in Blender so the car front lands on Roblox −Z (UNVERIFIED until done once). Fix
orientation in Blender by rotating the object and applying rotation, never in Studio.

**Export (FBX):** Limit to Selected; Apply Scalings = FBX Unit Scale; Forward Z, Up Y; Path Mode Copy +
Embed Textures; Armature: Add Leaf Bones off; Bake Animation off.
**Export (glTF 2.0):** Forward Z / Up Y equivalents (glTF is +Y up natively); no scale settings needed
(official note).

**Studio 3D Importer:** File General: Import Only as a Model (multi-part car), Upload to Roblox (creates
asset ids; owner approval), Creator = owner/group, Insert Using Scene Position; File Transform: World
Forward Front, World Up Top; File Geometry: Scale Unit Stud.

**After import:** delete auto `TextureID`s where a shared SurfaceAppearance is used; set
`CollisionFidelity = Box` (decor) / `Hull` (props) — vehicles: `CanCollide = false`, `Massless = true`
per contract (the game adds its own collider); `RenderFidelity = Automatic`; `CastShadow` per note 07;
`DoubleSided = false` unless thin geometry (leaves, signs).

## LOD strategy

- **Engine LOD:** `RenderFidelity.Automatic` switches internal simplifications at 250/500 studs; `Precise`
  everywhere is listed as a common performance problem; `Performance` forces the low version.
- **Authored LOD:** ship `Body_LOD1` at ~40 % triangles (contract) — swap on the client by distance
  (> 300 studs) for traffic cars, or use LOD1 as the only traffic mesh.
- **Model LOD for static scenery:** `Model.LevelOfDetail = SLIM` (edit-time models only — note 27).
- **Silhouette first:** budget triangles where they change the outline (wheel arches, roofline,
  spoilers); flat panels need only bevels + normal map detail.

## Triangle budgets (project)

| Asset | LOD0 | LOD1 |
|---|---|---|
| Player car body + trim | ≤ 12k | ~5k |
| Interior | ≤ 6k | none (cull > 60 studs) |
| Wheel (instanced ×4) | ≤ 1.5k | 400 |
| Traffic car (all parts) | ≤ 4k | ≤ 1.2k |
| Road-kit piece (barrier 20-stud module) | ≤ 300 | — |
| Light pole | ≤ 400 | — |
| Gantry | ≤ 2k | — |
| Building kit module | ≤ 1k | — |
| Tree | ≤ 1.5k | 300 |

## Procedure (local session)

1. `assets/blender/<name>/<name>.blend` — model, bevel, UV, materials named per contract.
2. Bake/texture (note 11); export `assets/export/<name>/<name>.glb` (or `.fbx`).
3. Import with the settings above (owner approves the upload batch).
4. Arrange to contract; Save to File → `assets/models/vehicles/<id>.rbxm` or `assets/models/props/`.
5. `NOTES.md` beside the source: dimensions, tri counts per LOD, materials, licence of any base asset.
6. Commit; the cloud session's builder loads it from `ReplicatedStorage.Assets`.

## Common mistakes

- Blender metric units → 100× scale surprises with FBX defaults.
- Applying rotation fixes in Studio instead of Blender (re-import loses them).
- Importing the whole city as one file → duplicate mesh ids, no instancing (official warning).
- `PreciseConvexDecomposition` collisions on decorative meshes.
- N-gons and non-manifold geometry → import errors or shading artefacts.

## Apply to PATROLRIDER

- [ ] `docs/LOCAL_SESSION.md` §C–D already define the contract and folders — follow them.
- [ ] Cloud: vehicle builder loads `ReplicatedStorage.Assets.vehicles[<id>]` when present, else the
  code-only interim body (note 17).
- [ ] Road kit as meshes replaces part-built barriers/rails later (one mesh id per module → instancing).
