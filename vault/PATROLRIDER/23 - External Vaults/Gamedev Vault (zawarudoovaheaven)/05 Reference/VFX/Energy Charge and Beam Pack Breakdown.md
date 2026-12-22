---
tags: [reference, vfx, roblox, emitmodule]
created: 2026-11-13
updated: 2026-11-13
---
# First OS VFX Breakdown
> [!info] What this is
> The studied community pack is a **VFX-only pack for one move**: a ~4.3 s pink energy **charge**, a ring **shockwave** at 2.15 s, then a giant **yellow-white beam pillar** (1000 studs tall, ~80 wide) with a rainbow burst at 4.3 s. No scripts, no animation, no rig. Every effect is set up for **VFX Forge's EmitModule** (same engine as [[Katana Cutscene VFX Breakdown]], confirmed by reading its source). Shot-by-shot timing + rebuild recipe: First OS Beat Study. Engine rules learned here: [[EmitModule Mesh and Curve Rules]]. Related: [[Katana Slash VFX Breakdown]] · [[VFX Guide]]

> [!warning] Not wired up
> Nothing in the file plays it. You need `ReplicatedStorage.EmitModule` (copy it from VFX Forge itself), a client script that calls `Emit.emit(...)`, and your own code for the **sounds** and the **Lighting effects** (EmitModule ignores Sound and ColorCorrection instances).

## Tree (what's in the box)
| Path | Class | Count | Job |
|---|---|---|---|
| `First Os/Beam` | Model | 19 effects | **Lighting kit**: 1 grade, 6 BeamImpact + 7 ChargeImpact flash frames, warm CC, ColorGrading, 2 Blur, Bloom. All `Enabled=false`. |
| `Skill/Charge` | Model | 3 mesh models, 2 attachments, 1 part, 1 sound | The 0–4.3 s charge-up |
| `Skill/Effect/Shock 2` | Model | 6 mesh models | Shockwave rings (2.15 s) + dust dome and stretch shells (4.3 s) |
| `Skill/Effect/Ring` | mesh model | 1 | Rings flying **up** the beam column |
| `Skill/Effect/Black·Blue·Pink·WhiteInside·WhiteOutside` | mesh models | 5 | The **beam pillar**: 5 nested cylinders |
| `Skill/Effect/WhiteOutside/Start` | MeshPart | 14 emitters, 3 sounds | The release burst (rides on the outer pillar) |
| `Skill/Effect/Ground` | Attachment | 2 emitters | Top-down crack decal + lightning flipbook |
| `First Os/CameraShake` ×2 | RayValue, tag `CameraShake` | 2 | Charge rumble + beam shake |

Class counts: 30 MeshPart · 24 ParticleEmitter · 20 Model · 15 ColorCorrection · 4 Sound · 3 Attachment · 2 Blur · 2 RayValue · 1 Bloom · 1 ColorGrading · 1 Part.

**Centre of the move:** world `(20.54, y, -139.22)`. Ground ≈ y 0. Energy ball at **y 26**. Pillar centre y 182 (spans −318 → 682).

## The beam pillar (the money shot)
Five mesh models, all `EmitDelay 4.3`, `EffectDuration 2`, `EmitCount 1`, Neon, anchored false, centred y 182. Start size `0.001 × 1000 × 0.001` → End width below. Same **overshoot-hold-collapse** size curve on all five (see curves).

| Model (name ≠ colour!) | Colour | End width | Mesh (Start) |
|---|---|---|---|
| WhiteOutside | `#FCFAFF` | 81.4 | <id> |
| Black | `#FCFAFF` (white) | 75.9 | <id> |
| Pink | `#838300` (olive) | 66.2 | <id> |
| Blue | `#FFFF00` (yellow) | 48.5 | <id> (End uses <id>, ignored) |
| WhiteInside | `#FFFFFF` | 37.8 | <id> |

- Read from outside in: **white rim → olive band → yellow body → white-hot core.** The names are leftovers from an older colour scheme. The olive `#838300` band is what makes the yellow look "deep" instead of flat.
- No `Part_Transparency_*` set → clones stay **Transparency 0** the whole time (EmitModule default for a mesh without a decal). The End parts' Transparency 1 doesn't matter.
- Start parts carry leftover screen-effect attributes (`Enabled=false`, `PartScale=1,1,0`). Harmless; `Enabled=false` means the screen effect is off.

## The charge (0 → 4.3 s)
| Layer | Setup | Looks like |
|---|---|---|
| Implode shells | Mesh <id>, tag `ConstantVFX`, **Rate 20** for 4.3 s, Start 211 → End 1.18, Transparency 1 → 0.8, `MaxInitRot 360,360,360` | ~86 random-rotated shells **sucking in** to the ball |
| Spiral shells ×2 | Mesh <id>, ConstantVFX, Rate 5, 83.6 → 5.07, Tp 0.8 → 1. End rotated **180° on Z** (one copy turned 90° Y, End flipped 180° X) | Shells that **twist** while shrinking |
| Wind sphere | Attachment y 9.83, `particle_windsphere` <id>, Size 174 → 0, VelocityPerpendicular, Tp 1 → 0 (fades **in**) | Ground-level air pulled inward |
| Ball flares | Attachment y 26: `20250414_121706` <id> (Size 120→0), `Flash` 4×4 flipbook <id> (Size 30), `windthing` 8×8 flipbook <id> (140→0), `therealfogone` <id> (fog, LightEmission 0) | Pink-white crackling ball. All share the gradient `#FF009D → #FF007B → #FF0073 → #FFFFFF(0.57) → #FF0088 → #FF009D` |
| Ground sparkles | Invisible Part 220×1×220 at y 3.83, star 8×8 flipbook <id>, Rate 50, Speed 10 up, Lifetime 1–10, Brightness **50**, colour pink → red → blue | Stars drifting up off the whole floor |
| Sound | `Beam Charge` <id>, Vol 0.5, RollOff 200 | (play from your script) |

## Shockwave (2.15 s) and blast (4.3 s)
| Model | Timing | Start → End | Mesh |
|---|---|---|---|
| Spin | ConstantVFX, delay 2.15, 1.5 s at Rate 5, `RotAroundOrigin` | flat disc 1.69 → 300 wide, rises 9 studs | <id> |
| Spin2 / Spin3 | ConstantVFX, delay 2.15, 1.5 s, EffectDuration 1 | 1.48 → 320 / 400 wide, rises 11 studs, drifts (−4, −4) | <id> |
| Ring | ConstantVFX, delay 2.15, 1 s at Rate 5, Tp 0.8 → 1 | y **−248 → +510**, 127 → 90 wide | <id> |
| SpinOutward | one-shot, delay 4.3, 1 s, Tp 0 → 1, colour `#584F43` (dust brown) | 2.5 → 205×178×211, rises 88 | <id> |
| Extend2 ×2 | one-shot, delay 4.3, EffectDuration 2, Tp 0 → 1, rotated 180° Z | height 121 → 200 (y 77) and 42 → 82 (y 35) | <id> |
| Ground (attachment at **0, 328, 0**) | delay 4.3: crack <id> (Size 200, Lifetime 4, 3 s) + lightning 4×4 <id> (1.8 s) | VelocityPerpendicular = flat decals | — |

> [!bug] Ground attachment is off-centre
> It sits at world `(0, 328, 0)` while everything else is at `(20.5, y, -139)`. Re-centre it on the move (or on the pillar top, y ~330, if the lightning is meant to be in the sky) before using it.

## Release burst (on WhiteOutside/Start, 4.3 s)
All emitters use `Shape=Disc`, `EmissionDirection=Top`, `LockedToPart=true`, so they **shoot up the pillar** and the disc **grows with the pillar** as it widens.
| Emitter | Key values | Texture |
|---|---|---|
| RainTest2 ×6 (3 white, 3 rainbow) | Speed 2500 + Accel 2500 up, Drag 5, Squash 5, Size 100, rainbow ones LightEmission **−1** | <id> |
| Ns | **Speed 8000**, Accel 8000, Drag 20, Lifetime 0.15–0.3, Size 74 → 160, pastel rainbow | <id> |
| Star1 / Spec | Size 22 → 0.8, Speed 2500, Drag 8, Squash 0 → ±3 | <id> / <id> |
| Star2 | Size flickers **60 ↔ 25 every 0.1**, full-spectrum colour | <id> |
| Star3 | Size 0 → 15, Brightness 35, S-curve fade | <id> |
| PARTICE Light shine / Sparks | Rate 250, Speed 250, Brightness 25, rainbow `#FF0000 → #FFC414 → #00FF95 → #8783FF → #FF4343` | <id> / <id> |
| Confetti ×3 | EmitCount 25, Speed 295–864, 4×4 PingPong flipbook | <id> |
| sparkle ×3 | Vol 1 / 4 / 4; two start at **TimePosition 0.35** (skip the attack) | <id> · <id> · <id> |

## Lighting kit (`First Os/Beam`)
| Effect | Values | Use |
|---|---|---|
| Beam (CC) | Bright 0.3, Contrast 1.5, Sat 0.5, Tint `#715371` | Purple grade while the beam is up |
| ColorCorrection | Bright 0.1, Contrast 1, Sat 0, Tint `#A2907A` | Warm sepia base grade |
| BeamImpact ×6 | alternate **white** (Bright 0.8, Contrast 25, Sat −1) and **negative** (Contrast −5, Sat −1) | Black-and-white **impact frames**, one per frame |
| ChargeImpact ×7 | white · negative · white · **blue** `#330FFF` (Bright 3) · **green** `#00FF51` (Bright 3) · **red** `#FF1100` · white | Colour-strobe impact frames |
| Blur ×2 | Size 5 | Smear on the flashes |
| Bloom | Intensity 1, Size 32, Threshold **2.85** | Only the Neon + Brightness 25–50 particles bloom |
| ColorGrading | Tonemapper Default | — |

## Camera shakes (RayValue, tag `CameraShake`)
- #1: Amplitude 2, Frequency 0.1, EmitDuration 3.8, SustainTime 3, rotation-only (0.1, 0.1, 0.1). Charge rumble.
- #2: EmitDelay 4, Amplitude 5, same frequency, EmitDuration 2. Beam hit.
- `Falloff 10` does nothing here: falloff only applies when the RayValue sits under a Part/Attachment. At the folder root the shake is full strength everywhere.

## Palette
Charge pink `#FF009D` / `#FF0073` with a white middle · beam yellow `#FFFF00` + olive `#838300` + white `#FCFAFF` · dust `#584F43` · grade purple `#715371`, warm `#A2907A` · rainbow burst `#FF0000 #FFC414 #00FF95 #8783FF`.

## Asset IDs
- **Meshes (12):** <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id> · <id>
- **Textures (17):** see tables above.
- **Sounds (4):** <id> (charge) · <id> · <id> · <id> (sparkles)
- Someone else's uploads: they load in your game only if they're public. Check each in Studio before shipping.

## How it was studied
`dump_any.luau` (tree + props) → new `<tools>\attrs.py` (per-instance MeshId/Texture/SoundId + decodes `_Curve` blobs) → `cframes.luau` (world positions, rotations, sound settings) → read EmitModule source from the VFX Forge module to confirm every attribute. See [[Roblox File and Studio Tricks]].
