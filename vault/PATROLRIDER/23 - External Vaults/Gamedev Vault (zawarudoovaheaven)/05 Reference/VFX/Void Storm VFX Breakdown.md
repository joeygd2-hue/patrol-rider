---
tags: [reference, vfx, roblox, particles, beam, storm, vortex]
created: 2026-11-14
updated: 2026-11-14
---
# Void Storm VFX Breakdown
> [!info] What this is
> A community storm file is an **always-on purple/black storm vortex**: a ring of 16 invisible parts, each with the same 12 cloud/spark emitters, all firing **sideways along the ring** so the clouds swirl round a glowing eye. A small beam rig (6 scrolling cloud-sheet Beams) and a strong **Bloom + ColorCorrection** pair ship with it. No scripts, no meshes, no sounds. Techniques and rebuild plan: [[Void Storm Vortex Recipe]]. Related: community Water VFX Breakdown (same "stacked cheap layers" idea), [[Roblox VFX Emitter Conventions]], [[VFX Guide]].

> [!tip] The one-line lesson
> A vortex = **many emitters on a ring, each launching tangentially** (EmissionDirection Left + negative Speed) with **lift + inward pull** in Acceleration, `LockedToPart` on, `VelocityParallel` streaks, and dark (negative LightEmission) clouds mixed with very bright (Brightness 100+) purple glints that Bloom blows out.

## Root contents (240 instances)
| Class | Count | Notes |
|---|---|---|
| Model `VoidStorm` | 1 | no PrimaryPart, no pivot data read |
| Part | 18 | `MainDebris3` (4.12 cube, centre) + 17 `Debris*` (3.29×0.99×1.65) parented **inside** MainDebris3 |
| ParticleEmitter | 206 | 2 on the centre + 12 × 17 on the ring |
| Attachment | 7 | 1 on the centre part, 6 in the beam rig |
| Beam | 6 | beam rig only |
| BloomEffect, ColorCorrectionEffect | 1 each | **siblings of the model** (meant for Lighting) |

All parts: `Transparency 1`, Plastic, grey, **`Anchored false`**, `CanCollide/CanTouch/CanQuery false`, no welds. Dropped into Workspace as-is they would fall: anchor them (or weld to an anchored root) before use.

## Layout
- **Eye:** `MainDebris3` at world (-152.1, 4.6, 933.3).
- **Ring:** 17 Debris parts at radius ≈ **17.4 studs**, y ≈ 2.3–3.1 (ring tilted ~1°), one every **22.5°** (16 slots). Names step 5..90 with **Debris60 missing**; **Debris90 sits exactly on Debris65** (double-stacked slot).
- Every ring part's **LookVector points at the eye**; RightVector is the tangent. So "Left" (= −Right) with a negative Speed shoots particles **along +Right = round the ring, all the same way**.

## The eye (MainDebris3.Attachment, 2 emitters)
`glow2` and `glwo1`, texture `<id>`:
- Size **0.002 → 59.9** over Lifetime **0.5 s**, Transparency 0 → 1, Rate 8 each, Speed 10 (Top), Acceleration (3.25, 3.25, 3.25), `LockedToPart false`.
- Colour lilac→plum→indigo: `#DB9CFF → #492850 → #32009F` (glow2, Brightness 0.2, Squash −0.2) and `#8C64A3 → #492850 → #0E002A` (glwo1, Brightness 0.5, Squash −0.5).
- LightEmission 1, LightInfluence 0, **ZOffset −3** (drawn behind the clouds).
- = a constant **expanding pulse** (16 rings/s) that lights the storm from inside.
- Attributes `EmitCount 255, EmitDelay 0` (only matter if a module calls `:Emit`).

## The ring emitters (12 per Debris part)
Shared on all 12: Shape **Disc**, Volume, **EmissionDirection Left**, **Orientation VelocityParallel**, **LockedToPart true**, LightInfluence 0, Drag 0, constant Size (no grow), Speed and Lifetime fixed (no ranges), tag **`AuraInstance`**, attribute `EmitCount 1`. Most use Acceleration **(0, 4.77, −11.6)** and SpreadAngle 15.

Values from a typical part (sizes in studs, ZOffset = draw order, higher = in front):
| Emitter | Texture ID | Size | Life | Rate | Speed | LightEm | Bright | ZOff | Flipbook | Role |
|---|---|---|---|---|---|---|---|---|---|---|
| `Images/Cloud` (small) | <id> | 4.42 | 1.35 | 15 | −9.59 | −0.5 | 3 | 3.5 | – | dark back puffs |
| `realistic_clouds (1)` | <id> | 7.48 | 1.85 | 4.41 | −9.47 | −0.25 | 6.67 | 3.6 | 4×4 OneShot | big cloud body |
| `Images/Cloud` (big) | <id> | 6.14 | 1.95 | 2 | −9.47 | −0.9 | 5 | 3.7 | – | darkest masses, Squash −0.7 |
| `download_29` | <id> | 6.42 | 1.85 | 5 | −9.47 | **2** | 95.3 | 3.7 | – | glowing cloud edge |
| `bg-clouds` | <id> | 4.91 | 1.95 | **35** | −7.16 | −0.8 | 5 | 3.7 | – | haze, spread 25 |
| `Smoll` | <id> | 8.6 | 1.85 | 5 | −9.47 | 1.11 | **120** | 3.8 | – | violet glow puff |
| `Debrisflock` | <id> | 1.4 | 1.45 | 3.75 | −9.47 | 1.11 | 120 | 3.8 | – | small bright debris |
| `uhh_original_fog_flipbook` | <id> | 5.53 | 1.74 | 7 | −9.59 | −0.7 | 2.5 | 3.83 | 4×4 OneShot | blue-grey fog, spread 10 |
| `<id>` | <id> | 4.46 | 1.6 | 2.4 | −12.7 | 0.5 | 25 | 3.9 | 4×4 **Loop 10 fps** | animated wisp, Rotation −5, RotSpeed −3, accel (0,6.42,−15.7) |
| `New Project (2) (1)` | <id> | 2.8 | 1.85 | 3.6 | −11.2 | 0.11 | 120 | 4.0 | – | lilac glints |
| `lightning spark sprite sheet` | <id> | 3.64 | 1.85 | 13.4 | −9.47 | 0.32 | 16.9 | 5 | 4×4 OneShot | lightning, Rotation 80, TimeScale 0.85 |
| `image (57)` | <id> | 2.8 | 2.03 | 13.4 | −9.47 | 1.11 | 15.3 | **6** | **8×8** OneShot | front sparks, Rotation 80, Squash 0.9 |

Colour sequences (all hand-made, often 4–6 keys):
- Dark clouds: `#2B1E35 → #352C4A → #43395D`; fog `#231E35 → #323554 → #393C5D` (slightly blue).
- Glow layers start **black** and go purple: e.g. Smoll `#000000 → #110E13 (.27) → #9F89F1 (.52) → #000000 (.78) → #C699FF`; wisp `… #AF82D0 (.57) → #000000 (.81) → #765F92`. The black dip then late purple = a **flicker** near end of life.

Transparency sequences:
- Bell: `1 → ~0.42–0.48 at 0.5 → 1` (clouds, fog).
- **Over-1 window:** `1.5 → 1.5 (.25) → 0.5 (.5) → 1.5`. Values above 1 count as fully clear, so the particle is only visible from ~37% to ~75% of its life, and fades faster.
- `bg-clouds`: `1.03 → 0.986 → 1.03` = at most ~1.4% opaque. 35/s × 17 parts of nearly invisible particles.

Per-part variation (checked with `emitter_variance.py`): almost none. Exceptions:
- **Debris25** has every emitter's Acceleration tilted (e.g. (2.07, 6.84, −9.57)) and Speed ~3% faster.
- **Debris90** (the doubled slot) has a faster lightning: Speed −17.4, accel (0, 8.78, −21.4), Size 6.7.
- Lightning on 3 parts is Size 4.9 / Rate 9.67 / plainer colour; small Cloud on 4 parts is Size 3.93 / LightEm −0.7.
- `Debris5/10/35` total 106/s instead of 110/s (the plainer lightning).

## Motion maths (why it swirls into the eye)
Per puff (Speed 9.47, accel 11.6 inward + 4.77 up, Life 1.85):
- Along the ring: 9.47 × 1.85 ≈ **17.5 studs** (≈ 2.6 slots, so puffs from neighbours overlap into one band).
- Inward: ½ × 11.6 × 1.85² ≈ **19.8 studs** ≈ the 17.4 radius, so puffs **spiral in and reach the eye as they die**.
- Up: ½ × 4.77 × 1.85² ≈ **8.2 studs**.
> [!warning] Check in Studio
> The same Acceleration vector on 16 rotated parts only makes a symmetric vortex if it is applied in the part's frame (−Z = LookVector = toward the eye) when `LockedToPart` is on. The data fits that reading; confirm by watching it before relying on it. If it is world-space, all puffs drift −Z instead.

## Beam rig (`beamart`)
- `beamart` is an **Attachment parented straight to the Model** with 5 child Attachments (nested). An Attachment needs a BasePart parent to render, so **the beams do not show as saved**. Its position (-69.6, -2.1, -7.8) is nowhere near the eye: it was probably pulled out of a part. Reparent it to an anchored part (flatten the nested ones: `CFrame = parent.CFrame * child.CFrame`, as in [[Katana Slash VFX Breakdown]]).
- Links (child order 1..5 = 2a, 2b, 2b, 2a, 2b): beams 58+59: #1→#2 (~22 studs); 60+61: #4→#3 (~27) and #4→#5 (~22). Each pair = two textures stacked.
- Textures: `<id>` (58, 60) and `<id>` (59, 61).
- Colour flat `#3D2751` (61: `#301F40`), LightEmission 1, LightInfluence 0, Brightness 1 (58/59) or 2 (60/61).
- Width0 21.5 → Width1 30.5 / 29.1; CurveSize0 **+3.58**, CurveSize1 **−3.58** (gentle S-bend); Segments 150 (61: 110); FaceCamera false.
- **TextureLength 600, Wrap** on a ~25-stud beam = only ~4% of the image shows, so it reads as a soft sheet. **TextureSpeed 0.15 vs 0.1** on the two layers = slow parallax drift.
- Transparency: 58/59 hard-edged `1 → (0.15) 0 … 0 (0.90) → 1`; 60/61 bell `1 → 0 (.5) → 1`. ZOffset 6 (58/59) and 4 (60/61).

## Post effects (siblings, put in Lighting)
- **Bloom:** Intensity **8**, Size **65**, Threshold **0.45**. Very strong: this is what turns the Brightness 95–120 glints into glowing lightning. It will bloom the whole game, not just the storm.
- **ColorCorrection:** Brightness 0.02, Contrast 0.2, Saturation 0.1, Tint white.

## Load
- **1,874 particles/s, ~3,370 alive** at once (17 parts × ~110/s × ~1.8 s). `bg-clouds` alone is 595/s.
- Heavy for phones. Trim plan in [[Void Storm Vortex Recipe#Phone trim]].

## Flipbook warning saved in the file
Every ring emitter carries Studio's cached `FlipbookIncompatible = "Particle texture must be 1024 by 1024 to use flipbooks."`, even ones with no flipbook. Probably saved before textures loaded; check in Studio whether the 4×4 / 8×8 ones actually animate.

## How it was read
`fx_full.luau` writes nothing without a root name for an .rbxm (it printed only `Workspace`); used `dump_any.luau` (tree + props), `attrs.py` (textures), `cframes.luau`, and two new tools: `fx_links.luau` (beam A0/A1, part Look/Right vectors, attributes) and `emitter_variance.py` (which props differ between same-named emitters). See [[Roblox File and Studio Tricks]].
