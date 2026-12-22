# Texture set 1 (facades, asphalt, concrete)

All textures generated procedurally by the local session on 2026-12-22; original work, no third-party sources.

Nothing here has been uploaded or seen in the engine. Every Roblox use below is a suggestion and is
UNVERIFIED until tried in Studio. File name (without `.png`) = the `AssetRegistry.Images` key.
Preview: `assets/previews/textures_preview.jpg` (each texture tiled 2x2, plus 1:1 crops across the seam).

## Facade atlases (`facade/`, 512x512, tile in both directions)

Day atlases are RGBA as `docs/VISUAL_UPGRADE_PLAN.md` B4 and graphics note 13 ask: frames and walls
opaque, glass transparent (a faint dark tint at the top of each pane, alpha up to about 0.3), about
30 % of the cells covered by opaque blinds. RGB under transparent pixels is bled from the neighbours, so
there is no light or dark halo. Night files are opaque RGB, black except the lit cells.

| File | Bytes | Grid per tile | What it is | Intended Roblox use | StudsPerTile (U x V) |
|---|---|---|---|---|---|
| `facade_a.png` | 58,345 | 8 x 12 | Office tower: slim mullions, spandrel band per floor, dark metal frame (88,92,98) | `Texture` on the transparent shell around a tower core (note 13 texture route) | 64 x 144 (8-stud bays, 12-stud floors); 32 x 72 for a denser grid |
| `facade_b.png` | 181,408 | 6 x 8 | Residential block: light render wall, punched windows with sills, balcony + railing in every 3rd column, floor slab lines | same | 48 x 96 |
| `facade_c.png` | 58,677 | 2 x 2 bays, 12 panes each | Warehouse: ribbed metal panels (rib every 16 px, seam every 128 px), high strip windows | same | 48 x 48 |
| `facade_d.png` | 37,953 | 4 x 2 bays | Shopfront / podium: fascia band, pilasters, large glazing, doors in alternate bays, stall riser, roller shutters | same, on the podium only | 48 x 28 (one row = one 14-stud podium floor) |
| `facade_a_night.png` .. `facade_d_night.png` | 56,587 / 38,478 / 15,233 / 28,526 | same grids | Night emissive companion: 38 to 40 % of cells lit, about 70 % warm (255,214,150), 25 % cool (205,225,255), 5 % TV blue, per-cell brightness 0.7 to 1.0, soft gradient, dim glow behind half-drawn blinds | Unlit image over the same face: `SurfaceGui` (`LightInfluence = 0`, `Brightness` > 1) with a tiled `ImageLabel`, or the emissive input of a `SurfaceAppearance` / `MaterialVariant` if the engine version has one | same as the day atlas, same offsets |
| `facade_a_night_cool.png` .. `facade_d_night_cool.png` | 56,908 / 38,712 / 15,233 / 28,376 | same grids | Same lit cells with warm and cool swapped (about 70 % cool white), for the "mostly cool white" look of the reference | same | same |

Lit cells are always a subset of the cells that are transparent in the day atlas, so the day and night
files line up when both use the same `OffsetStudsU/V`. `Texture.Color3` multiplies, so one atlas can be
tinted darker per building for variety.

## Road and barrier PBR sets (`road/`, tile in both directions)

Normal maps are OpenGL (green = up), 8-bit RGB. Roughness is greyscale stored as RGB.

| File | Size | Bytes | What it is | Intended Roblox use | StudsPerTile |
|---|---|---|---|---|---|
| `asphalt_color.png` | 1024 | 1,446,535 | Dry asphalt, mean (52,54,58), dense aggregate speckle, faint large blotches | `MaterialVariant` `Asphalt` (base `Asphalt`) `ColorMap` | 24 (16 for coarser grain); `MaterialPattern = Organic` |
| `asphalt_normal.png` | 1024 | 2,516,554 | Normal from the same aggregate height field | `NormalMap` | same |
| `asphalt_rough.png` | 1024 | 589,057 | Roughness 0.80 to 0.97, mean 0.90 | `RoughnessMap` | same |
| `asphalt_wet_color.png` | 1024 | 1,324,058 | Dry colour x 0.65 | `MaterialVariant` `AsphaltWet` `ColorMap` | same |
| `asphalt_wet_normal.png` | 1024 | 1,886,956 | Dry normal at half strength, flat inside puddles (plan B3 "normal x 0.5") | `AsphaltWet` `NormalMap` | same |
| `asphalt_wet_rough.png` | 1024 | 683,781 | Roughness 0.15 to 0.40, glossy puddle blotches over about 29 % of the tile | `AsphaltWet` `RoughnessMap` | same |
| `concrete_color.png` | 512 | 311,072 | Light grey concrete, mean (168,166,160), stains and drip streaks, formwork seams every 128 px, tie holes, pores | `MaterialVariant` `ConcreteBarrier` (base `Concrete`) `ColorMap` | 16 (a formwork panel = 4 studs); `MaterialPattern = Regular` so the seams stay straight |
| `concrete_normal.png` | 512 | 457,235 | Normal: seams, tie holes, pores, fine grain | `NormalMap` | same |
| `concrete_rough.png` | 512 | 199,565 | Roughness 0.66 to 0.95, mean 0.82 | `RoughnessMap` | same |

Plan B3 suggests 512 for colour and roughness; these are 1024 and can be halved before upload.

## Regenerating

Generator scripts (Node.js, no dependencies, fixed seeds, same bytes on every run): `lib.js`,
`gen_road.js`, `gen_facade.js`, `preview.js`, `verify.py` (Blender headless re-open and seam check).
They are in `assets/textures/gen/` (also `label.ps1` for the preview labels). Paths inside them point at
the folder they were first run from; pass or edit the output folder before a rerun.
