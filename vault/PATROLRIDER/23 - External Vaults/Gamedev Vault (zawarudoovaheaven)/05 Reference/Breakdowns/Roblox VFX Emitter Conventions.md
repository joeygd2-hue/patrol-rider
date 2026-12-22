---
tags: [reference, roblox, vfx]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox VFX Emitter Conventions
> [!info] What this is
> What the community VFX in an open-source pack have in common, measured across the whole pack. Use these as defaults when building our VFX so they look "right" and work with the usual EmitAll helpers. Code side: [[Roblox VFX Script Patterns]]. Engine-specific rules: [[Katana Cutscene VFX Breakdown]] (EmitModule) · [[EmitModule Mesh and Curve Rules]].

## 1. Attribute standard (put these on every one-shot emitter)
| Attribute | Meaning | Files using it |
|---|---|---|
| `EmitCount` (number) | particles per `:Emit()` | 104 |
| `EmitDelay` (seconds) | wait before emitting | 79 |
| `EmitDuration` (seconds) | instead of a burst: `Enabled=true`, then off after this | 64 |
- Readers in the pack: `ZonitoVFX.EmitAll`, `VFXHelp.EmitFromModel` (also accepts `Amount`), MysticSlash `EmitAllParticles`, IchigoAfterImage, VFX_MASTERSTUDY. All do `task.delay(EmitDelay or 0, Emit(EmitCount or 1))`.
- **EmitModule / VFX Forge** files (seen in 11 community VFX files) add `TimeScale_Start/_End/_Duration` on emitters, and on beams `Speed_Start/_End`, `CurveSize0_Start/_End`, `Width0`, `Length_Scale_*`, `Transparency_Scale_Curve`, `EffectDuration`. On parts/meshes: `Part_Size_Curve`, `Part_Transparency_End`, `Part_RotSpeed_*`, `Mesh_Scale_Curve`. These need EmitModule (`ReplicatedStorage.Packages.EmitModule` or `ForgeVFX`) to do anything.
- Some packs mark the emit mode with `EmitType = "attribute"` (83 emitters).

## 2. Measured emitter defaults (most common values)
- **LightInfluence = 0** (7,275 of 7,670). VFX should ignore scene light.
- **LightEmission:** 1 (2,585) or 0 (2,179). **Negative values are a real technique:** −2 (974), −1 (474), −5 (112). With dark/red colours this *subtracts* light, so black slashes and cursed energy stay black under Bloom. Seen in ~70 files (dark-energy energy, Dismantle, Black hole, Bankai…).
- **Brightness:** 5, 1, 10 are typical; **200** (769 emitters) and 15–25 are used for white-hot cores that need to blow out through Bloom.
- **Orientation:** FacingCamera 3,065 · **VelocityPerpendicular 2,965** (flat slashes, shockwave rings, ground decals) · VelocityParallel 1,539 (streaks, sparks, speed lines).
- **Flipbooks:** Grid4x4 2,918 · Grid8x8 1,162 · Grid2x2 145. Mode OneShot 5,385 / Loop 2,234.
- **Squash** used on 1/3 of emitters (stretch sparks and speed lines without a new texture).
- **Shape:** Box 6,333 (with a tiny or flat part), Sphere 860, Disc 471. ShapeInOut Outward; InAndOut 688 for implode/charge.
- **LockedToPart = true** on 44 %: slashes and auras that must follow the hand or body.
- **ZOffset 1–3** to sit a core in front of its glow; negative to push smoke behind.
- **Drag 3–10** on bursts that should "pop then hang" (impacts, sparks); 0 otherwise.
- **Rate 1000 + `EmitCount`** is the burst idiom (Rate is ignored when emitting by script). Rate 15–25 for auras.
- **VelocityInheritance** is almost always 0. Spread is usually set via SpreadAngle on a Front/Top direction, not Sphere shape.

## 3. Slash recipe seen again and again (seen in several community showcases)
- One anchored invisible part, size about 5×1.3×2.6, rotated to the swing plane (`CFrame.Angles(tilt, 180°, 0)` off the root's yaw).
- **Slash sheet:** one emitter, VelocityPerpendicular, Speed ≈ 0.001 (so it doesn't move but has a direction), Size 6–7 constant, Lifetime 0.3, Transparency 0 → 1 only at the end, Brightness 6. A crescent flipbook or slash texture.
- **Blurry spec layer:** same texture, Size grows 6.6 → 9.2, Transparency 1 → 0.85 → 1, Lifetime 0.55. Gives the soft afterglow.
- **Sparks along the arc:** 4–5 small child parts placed along the crescent, each with "Blob" (FacingCamera, Size 0.2 → 0, Speed 1.3–10, Rotation ±360) and a "Glowing Bezier Line" (VelocityParallel, Rotation −90, Size 0.53 → 0).
- A **PointLight** (Range 7, Brightness 1) tweened to 0 in 0.3 s.
- Layered colours: same texture three times, dark/black bottom layer (negative LightEmission), coloured mid, white core (high Brightness, ZOffset +1).

## 4. Beam tricks
- **Huge CurveSize + hair-thin width** (Width 0.04, CurveSize0 77, CurveSize1 −66) draws long arcing energy lines (MysticSlash).
- Opening/closing a beam: tween `Width0/Width1 → 0` and `CurveSize` at the same time (dash and moon-slash showcases).
- Segments 100 is the norm; 1000 for long curved beams. TextureMode Stretch (937 of 1,030). FaceCamera false for ground/planar beams.
- Kamehameha / cero / atomic beams stack 25–70 beams for a column; domain-expansion effects use 12–290 MeshParts instead.

## 5. Shared textures (IDs used by the most files)
Same IDs turn up across many creators, so they are safe "standard" textures. Top by file count: `<id>` (18 files), `<id>` (10), `<id>` (10), `<id>` (8), `<id>` (8), `<id>` (7), `<id>` (7), `<id>` (7), `<id>` (5 files, 76 refs; MysticSlash). Full ranked list: run `tex_survey.py`.
- Meshes reused: `<id>` (4 files, 69 refs), `<id>` (a domain shell, 62 refs).
- **Texture packs credited** in one community animation file: Boety's VFX Texture pack (@The_Toxicdog), Bingus Particle Pack (@black_tounder), particle flipbook (@IM_Stupibu), Big VFX pack (@Conception_World). Good search terms in the Toolbox.

## 6. Lighting presets the showcases ship with
- Most common post stack: **Bloom Intensity 1, Size 24, Threshold 2** (10 files); for glowier VFX **Size 56, Threshold 0.8** (7 files).
- ColorCorrection "SL" preset: Contrast 0.1, Saturation 0.2, Tint #FFEEEE (5 files).
- Lighting Technology is mostly Voxel/Compatibility with Ambient #808080 and GlobalShadows off: flat light that makes VFX pop. Two files use Future with Ambient #8794C1.

## 7. More conventions seen in a community pack (2026-11-14)
- **Beams emit too:** 406 beams in 6 files carry `EmitDelay`, `Duration`, `Width0`, `Width1` attributes. The trigger sets width 0, waits the delay, tweens to the saved widths, and shrinks after `Duration`. Make our EmitAll do this for beams.
- **Recolour configs:** a `⚙️ VFX Settings` Configuration tagged `ZonitoConfigurator` with `VFX_Colour` (ColorSequence), `Light_Colour`, `Colour_Shift_Toggle/Sequence/Length`. A plugin recolours every emitter from it; no runtime script reads it.
- Other plugin leftovers: `EmitType`, `BaseRate`, `BaseEmitCount`, `cakeColor`, `SMOOTHSEQUENCE_Size`, `_vfxEditorGraphTransparency`, `Sound.Delay`. Ignore them, but don't strip `EmitCount/EmitDelay/EmitDuration`.
- Across 3,700 emitters the same shape as before: LightInfluence 0 (93%), Box shape, flipbooks Grid4x4 (1,650) mostly OneShot, negative LightEmission on 370+ dark emitters. Per-file numbers in a community pack Catalog.

## 8. More conventions from single-file studies
- **Burst = `Enabled true` + `Rate 0` + `EmitCount`** (Card Skill, 97 emitters). Loops keep Rate > 0 and get toggled by script. The rule "Rate > 0 means loop" lets one helper start/stop every loop. See [[Card Skill Techniques]].
- **White-hot start of the Color sequence:** white at 0, a pale tint at 0.03, the real colour by 0.10, a dark shade from ~0.6. The first frames blow out through Bloom and the effect "cools". [[Lightning Strike VFX Breakdown]].
- **Black copy over a bright flipbook** (same texture, Brightness 0, ZOffset +0.1, smaller): gives an inked outline on impacts and stars. [[Card Skill VFX Breakdown]].
- **Speed + high Drag places a sprite** about Speed/Drag studs from the emitter, then it freezes there.
- **Twinkle via Size curve** (0 → 1 → 0 → 1 → 0) and **random-facing rings** (VelocityPerpendicular + spread ±360). Tinted near-black smoke matching the effect's hues. [[Bomb Burst VFX Breakdown]].
- Ship a looping preview copy (Rate 5, Enabled) next to the burst copy (bomss does this).
