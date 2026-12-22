---
tags: [reference, vfx, roblox, beam, water]
created: 2026-11-14
updated: 2026-11-14
---
# community Water VFX Breakdown
> [!info] What this is
> A community waterfall pack is a **stylised waterfall VFX pack**: three colour variants of the same rig (`WaterfallG` green-teal, `WaterfallB` blue, `WaterfallD` deep blue + grey mist) in `Workspace.WaterfallVariants`. Each waterfall = **12 Beams stacked on one Top→Bottom attachment pair** for the falling sheet + **15 ParticleEmitters** for the lip spray, the splash pool and the mist. No scripts, no meshes: it is always on (every emitter `Enabled`, `Rate` > 0). Studied for **the game** (the game). Layer-by-layer tricks, rebuild recipe and the the game plan: community Water Layer Study. Related: [[VFX Guide]]

> [!tip] The one-line lesson
> Water that looks hand-painted = **many cheap unlit Beams on the same two attachments**, each with its own texture, **scroll speed** and **ZOffset**, plus bell-shaped transparency so no beam shows its ends.

## Tree (what's in the box)
```
WaterfallVariants (Folder)
  WaterfallG / B / D (Part 8×18×1, invisible, anchored, no collide, no shadow)
    Top (Attachment)     pos (0, 9.36, 0)    rot (-74, 0, -90)
    Bottom (Attachment)  pos (0, -9.36, 0.78) rot (0, 0, -90)
    .Beams (Folder)      12 Beams, all A0=Top A1=Bottom
    StartPart (Part 8.5×1×2, at the lip, y 18.6)   3× water splash + singlefoam
    FoamPart  (Part 9.9×1×2, at the pool, y 0.5, 1.5 studs toward camera)
      Center (Attachment)  4 flat ripple emitters (WaterCircle, WaterCircle2, Circle, Ring)
      Water1, Water2, 2× ParticleParticle, Foam   (splash going up)
    Around (Part 12×18×7, surrounds the fall)   Translucent + Edges mist (D: TGrayScale)
```
- Waterfalls sit 26 studs apart on X (D 4.4, G -21.6, B -47.7), y 9.36, z -5.35. Folder `.Beams` starts with a dot so it sorts first in Explorer.
- The **Top attachment is tilted -74°** and Bottom sits 0.78 studs forward, so with `CurveSize0` 3–5 the sheet **bulges out over the lip and falls straight**. Both rolled -90° on Z so the beam's width runs along the part's X.

## The beam stack (falling sheet), WaterfallG values
All: `TextureMode Stretch`, `LightInfluence 0` (unlit), `FaceCamera false`, `CurveSize1 0` unless noted. Listed bottom layer → top layer (by ZOffset).

| ZOffset | Beam | Texture | W0→W1 | Curve0 | Segs | TexLen | Speed | LightEm | Bright | Colour (G) | Transparency |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | GradientLinear | <id> | 6→10 | 3 | 20 | 1 | 2 | 0 | **14** | `#17382D`→`#071F51`→`#25449A` | 0→1 linear |
| 0.05 | WaterEFoam | <id> | **16→22** | 3 | 28 | 0.6 | 1 | 0 | 0.9 | grey→white | 1, 0.35 @.25, **0 @.48**, 0.79, 1 (band in the middle) |
| 0.1 | WavyGradient | <id> | 9→14 | 5 | 20 | 0.1 | 0.45 | 0 | **14** | `#04312A`→`#4E9A97` | 0→1 |
| 0.15 | WaterFoam | <id> | 6→12 | 5 / **-3** | 14 | 0.4 | 0.4 | 1 | 0.1 | white | 0 → fades out by 0.8 |
| 0.15 | Texturizing | <id> | 13→24 | 5 | 28 | 0.2 | 0.45 | 1 | 0.2 | white | bell, min 0.5 mid |
| 0.18 | WaterElement | <id> | 12→23 | 3 | 28 | 0.35 | 0.6 | 0 | 4 | grey→white | bell, min 0.19 near top |
| 0.299 | Overlay (fast) | <id> | 8→14 | 3 | 28 | **4** | **6** | 0 | 2 | `#81F9FF`→`#5477B0` | 0→1 |
| 0.3 | Overlay (slow) | <id> | 9→14 | 3 | 28 | 0.5 | 2 | 0 | 3 | same | 0→1 |
| 0.31 | OverlayWhite | <id> | 12→19 | 3 | 28 | 0.5 | 0.99 | 1 | 0.4 | white | 0→1 |
| 0.31 | OverlayColor | <id> | 12→19 | 3 | 28 | 0.6 | 0.9 | 1 | 0.4 | `#58FFBF` | 0→1 |
| 0.32 | overlayblack | <id> | 12→19 | 3 | 28 | 0.3 | 0.4 | 0.5 | 0.4 | **black** | 0→1 |
| 0.4 | Chroma | <id> | 7→14 | 3 | 20 | 0.6 | 0.7 | 0 | 4 | `#1A8D80` | bell, min 0.45 mid |

Patterns:
- **Width grows ~1.5–2× top→bottom** on every beam: the fall spreads as it drops.
- **Same texture twice at different TextureLength/Speed** (Overlay 0.5/2 vs 4/6) = two scroll rates on one image → parallax depth for free.
- **Additive (LightEmission 1) for whites, normal blend (0) for the colour body, black at 0.5** to cut dark streaks into the sheet.
- **Brightness 14 on the base gradients** pushes the dark colours up so they don't read as mud under Bloom (Threshold 2).
- Transparency keys go **above 1** (1.11, 2.5) in a few curves: they were drawn as Bezier curves (`Transparency_BezierHandles` attribute = the editor's curve handles) and clamp to invisible.

## Lip spray (StartPart, top edge)
| Emitter | Texture | Rate | Life | Speed | Spread | Dir | Accel Y | Drag | Size | Notes |
|---|---|---|---|---|---|---|---|---|---|---|
| water #1 | <id> | 24.8 | 0.15–0.6 | 2.3–3.5 | 180 | Back | -26.6 | 4 | 0.96→4.5 | flipbook 2×2 loop, `#77FFE8`→`#1F2F43` |
| water #2 | <id> | 12.4 | 0.32–0.8 | 1.3–3.9 | 0 | Back | -22.6 | 4 | 0.8→2.8 | **Grid8x8 OneShot** 2.5 fps, additive, green→blue |
| water #3 | <id> | 14.8 | 0.25–1 | 2.1–3.1 | 180 | Back | -7.4 | 4 | 1.4→6.7 | Grid4x4 OneShot; **D swaps it for `waterg`: Brightness 150, LightEmission 1, starts 70% transparent** (a hot glow puff) |
| singlefoam | <id> | 15 | 0.4–0.6 | ~0 | 0 | Top | 0 | 0 | 0→3.1 | additive grey, ZOffset 2: soft white crest on the lip |
- `EmissionDirection Back` + Drag 4 + gravity: spray leaves toward the camera, slows, drops. ZOffset ~2 keeps it in front of the sheet.

## Splash pool (FoamPart)
| Emitter | Texture | Rate | Life | Speed | Accel Y | Drag | Orientation | Size | Notes |
|---|---|---|---|---|---|---|---|---|---|
| WaterCircle | <id> | 4 | 1.49 | ~0.003 | 0 | 0 | **VelocityPerpendicular** | 0→13.7 | flat ripple, teal→blue |
| WaterCircle2 | <id> | 6 | 0.86 | ~0.002 | 0 | 0 | VelocityPerpendicular | 2.2→12.2 | RotSpeed ±20 |
| Circle | <id> | 10 | 0.8 | ~0.001 | 0 | 0 | VelocityPerpendicular | 1.5→18.9 ±2.4 | Grid4x4 OneShot white |
| Ring | <id> | 6 | 0.9 | ~0.0006 | 0 | 0 | VelocityPerpendicular | 0.9→11 | white ring |
| Water2 | <id> | 18 | 0.45–1.34 | 3.5–11.6 | -27.9 | 3.5 | FacingCamera | 0→10 | **LightEmission -1, Brightness 15** (dense, not glowing) |
| Water1 | <id> | 27.9 | 0.36–1.08 | 8.7–15.6 | -52.3 | 3.5 | FacingCameraWorldUp | 0→10 | spread 3°, RotSpeed ±84, Grid4x4 loop |
| ParticleParticle ×2 | <id> | 30 / 14.5 | 0.25–0.8 | 2.6–15.3 | 0 / -4.8 | 4 | **VelocityParallel** | 0.7→0 | droplet streaks, white→dark, ZOffset ~1 |
| Foam | <id> | 20 | 0.9–1.2 | 4–22 | **-60** | **8** | FacingCamera | 0→11.3 | big puffs that burst up and stop |
- **Flat ground decals from particles:** `VelocityPerpendicular` + a near-zero Speed (0.001–0.003) with EmissionDirection Top = the sprite lies flat on the ground and only grows. That's how the ripples work.

## Mist (Around part, 12×18×7)
| Emitter | Texture | Rate | Life | Speed | Shape | Size | Squash | Transparency |
|---|---|---|---|---|---|---|---|---|
| Translucent (G/B) / TGrayScale (D: <id>) | <id> | 9 | 1–2 | 5–25 | **Disc, Surface, Inward, ShapePartial -0.25**, dir Bottom | 7.1→5.5 | 0.4→1.8 | min ~0.74 (very faint), additive |
| Edges | <id> | 50 | 0.5–1 | 10 | Disc, Surface, Inward, ShapePartial -0.3 | 3.75→2.9 | 0.4→0.95 | ~0.96 (barely there) |
- Squash rising over life = streaks stretch as they fall. They wrap the whole sheet so its edges look soft.

## Colour variants (only colours change; one emitter swap)
| Variant | Overlay | OverlayColor | Chroma | GradientLinear | Mist |
|---|---|---|---|---|---|
| **G** (x -21.6) | `#81F9FF`→`#5477B0` | `#58FFBF` mint | `#1A8D80` | `#17382D`→`#25449A` | `#B9FFC9` green |
| **B** (x -47.7) | `#5AC6FF`→`#3943B0` | `#31FFEE` cyan | `#04738D` | `#0E3837`→`#120D9A` | `#86E5FF` blue |
| **D** (x 4.4) | as B, greener | — | — | — | grey (TGrayScale) + hot `waterg` |
Swap-palette rule: change the **ColorSequences only**; widths, speeds and curves stay.

## Lighting in the place
`Technology ShadowMap`, `LightingStyle Soft`, PrioritizeLightingQuality on · Ambient/OutdoorAmbient `#464646` · Brightness 3 · Atmosphere density 0.4, haze 10, glare 0.12, colour `#424242`, decay `#367D65` · **Bloom 1 / 24 / threshold 2** · DepthOfField · SunRays 0.01 · Sky "Sunless Blue Sky" (<id> set, celestial bodies off) · Terrain water `#0C545C`, transparency 0.3, wave 0.15. Bloom + unlit beams = the glow.

## Cost (per waterfall)
12 beams (mostly 28 segments) + ~300 particles/s alive at once (~150 visible). Heavy for phones; the trimmed 5-beam version is in community Water Layer Study.

## Asset IDs
Beams: <id> (Overlay ×2) · <id> (Chroma) · <id> (WaterFoam) · <id> (WaterEFoam) · <id> (Texturizing) · <id> (OverlayWhite) · <id> (OverlayColor) · <id> (overlayblack) · <id> (WaterElement) · <id> (GradientLinear) · <id> (WavyGradient)
Particles: <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id> (Foam + singlefoam) · <id> · <id> · <id> · <id> · <id> · <id>
Sky: <id>/<id>/<id>/<id>/<id>/<id> · sun <id> · moon <id>

## How it was studied
`lune run dump.luau` (tree, counts) · `props.luau` (lighting) · `python -I attrs.py` (texture per instance) · **new `fx_full.luau`** in `<tools>\`: `lune run fx_full.luau <file> <out.txt> [rootName]` prints every Beam/ParticleEmitter/Attachment/Part property with colours as hex and sequences as `time:value±envelope`. Not seen in motion (not opened in Studio); the values are read from the file.
