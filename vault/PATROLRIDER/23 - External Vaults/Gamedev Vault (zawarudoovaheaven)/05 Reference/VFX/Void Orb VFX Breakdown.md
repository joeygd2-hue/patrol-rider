---
tags: [reference, vfx, roblox, particles, orb, void, aura]
created: 2026-11-14
updated: 2026-11-14
---
# Mise Orb VFX Breakdown
> [!info] What this is
> A community orb file is an **always-on, standing void orb**: a black core inside a glassy blue-violet sphere with a crackling rim, rays, a dark swirl, glitter and rings. Everything is **17 camera-facing emitters stacked on one Attachment** that never move (Speed ≈ 0). No scripts, meshes, sounds, beams or post effects. How to reuse the ideas: [[Layered Orb Recipe]]. Related: [[Void Storm VFX Breakdown]] (same purple palette, but moving), [[Roblox VFX Emitter Conventions]], [[VFX Guide]].

> [!tip] The one-line lesson
> A steady glowing orb needs no script: put **flat 2D "sphere" sprites** on top of each other at one point, give each **Rate × Lifetime = 2** with a **bell fade (1 → 0 → 1)** so two copies always cross-fade, use **black, non-glowing layers** for depth and the core, and set **ZOffset** to fix the draw order.

Clip: 20 s Studio screen recording (2560×1440, 60 fps), fixed camera, dark scene **with Bloom on**. Frames: !mise_orb_live.jpg
- **Read:** a glass sphere full of lavender storm cloud and thin lightning veins, a **dark indigo pupil** with a white "sun corona" round it, a ragged white-hot rim, a flat bright cap on top, and faint rainbow glitter (red/teal/blue shards) floating just outside.
- **The heartbeat is 4×/s (every 0.25 s)**, and two layers beat **in sync** because both use Rate ≈ 4: !mise_orb_core_beat.jpg (one tile = 1/30 s; 8 tiles = one beat)
  1. A **bright white cloud band sweeps up** through the middle of the sphere (`inner texture`, the horizontal-wisp 8×8 flipbook, Rate 4.01). As it passes, it washes over and blurs the pupil.
  2. Right after, the **pupil swells** and the corona flares (`inner circle pulse`, Rate 4, Life 0.5: a new disc every 0.25 s).
  Rate 4.01 vs 4 drifts only 0.0025 s per second, so they stay locked for minutes.
- **Whole-orb brightness wobbles ~10 % on a 0.5 s cycle** (measured: average luma 75 → 83 → 75 over ~30 frames). That comes from the Life 0.5 layers (shell, fresnel rim, pulse) whose two copies don't sum to a perfectly flat fade. It reads as a living glow, not a flicker.
- Full 1 s at 0.05 s steps: !mise_orb_1s_sequence.jpg

### Corrections from the clip
- The pupil is **dark indigo, not black**: the additive layers in front (shell and rim at ZOffset 0.33–0.4, corona) light it up. So the blocked `inner circle fill` is **barely missed**; the pulse disc does the job. Replacing it is optional.
- The bright ragged rim is mostly `outer fall` (cracked shell) + the Brightness 150 rings **blown out by Bloom**. Without Bloom in the place it will look much flatter: ship a BloomEffect (or check the game's own) with it.
- The flat bright **cap on top** stays still in every frame. Not matched to a layer yet (probably the top edge of a ring flipbook); check in Studio by toggling emitters.
- Lightning veins come from the glassy `mask` ball and the shell cracks; the glitter is `floor circle 1` (its texture is rainbow-coloured, so the `#746AFF` tint still lets red and teal show).

## Contents and setup
| Item | Values |
|---|---|
| Part `Part` | 1×1×1, Transparency 1, Plastic `#A3A2A5`, at (-437.97, 23.63, -488.45), no rotation. **`Anchored false`, `CanCollide true`, CanTouch/CanQuery true**: dropped in as-is it falls and blocks players. Anchor it and turn collisions off before use. |
| `Attachment` | at the part centre, `Visible false` |
| ParticleEmitters | 17, all children of the Attachment |

Shared on **all 17**: Orientation **FacingCamera**, Shape Box / Volume / Outward (on a 0-size attachment = one point), EmissionDirection Top, **LockedToPart true**, LightInfluence 0, Drag 0, Acceleration 0, SpreadAngle 0, VelocityInheritance 0, TimeScale 1, WindAffectsDrag false, **no Size or Transparency envelopes, no random ranges** on Lifetime/Speed, `FlipbookMode OneShot`, FlipbookFramerate 1 (ignored in OneShot), attributes `EmitCount 0, EmitDelay 0` (only used if a module calls `:Emit`), no tags.

Speed is **0.0005–0.3**: the particles stay where they spawn. The two "floor" layers have the most (0.30 and 0.19), so they drift up ~0.2–0.3 stud over their life.

## The 17 layers (draw order: low ZOffset = behind)
Texture sheet: !mise_orb_textures.png (left to right, top to bottom = the order of IDs in the table below, starting with `outer fall`).

| # | Emitter | Texture | Looks like | Colour | Size | Life | Rate | LightEm | Bright | ZOff | Flipbook | Rotation / RotSpeed | Transparency |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `Basic Blurry Spec` (black) | <id> | soft round blob | `#000000` | **19.5** | 1 | 2 | 0.5 | 10 | **−1.1** | – | 0 | bell 1→0→1 |
| 2 | `inner circle fill` | **<id>** | **Blocked by moderation** | `#000000` | 6.0 | 0.75 | 4 | 0 | 10 | −1.1 | 4×4 | 70 / ±20 | 0 solid |
| 3 | `Basic Blurry Spec` (violet) | <id> | soft round blob | `#6E3DFF` | 15.6 | 1 | 2 | 1 | 0.3 | −1.05 | – | 0 | bell 1→0→1 |
| 4 | `outer circle` (big) | <id> | soft glow | `#6A6CFF` | 16.4 | 1 | 2 | 0 | 1 | −1 | – | 0 | bell 1→0→1 |
| 5 | `floor circle 1` | <id> | coloured glitter | `#746AFF` | **8.6 → 14.6** (ease-out) | 1 | 4 | 1 | 4.13 | −1 | 4×4 | ±360 random | bell 1→0.013→1 |
| 6 | `inner ray` | <id> | radial streak ring | `#9673FF` | 4.4 | 1 | 2 | 1 | 10 | 0 | – | ±360 / ±10 | bell |
| 7 | `blur black` | <id> | sphere with thin bright rim (bubble) | `#000000` | 8.8 | 1 | 2 | 0 | 10 | 0 | – | 0 | bell 1→0→1 |
| 8 | `mask` | <id> | glassy cloudy ball | `#6A6CFF` | 8.2 | 1 | 2 | 1 | 10 | 0 | 8×8 | 0 | bell 1→**0.74**→1 (faint) |
| 9 | `inner texture` | <id> | horizontal wispy streak | `#6A6CFF` | 9.2 | 0.748 | 4.01 | 1 | 5 | 0 | 8×8 | 0 | 0 solid; Squash −0.1 |
| 10 | `outer circle` (rings) | <id> | thin ring outlines | `#6A6CFF` | 9.2 | 1 | 2 | 0 | **150** | 0 | 8×8 | 0 | bell 1→0→1 |
| 11 | `floor ripple` | <id> | broken shockwave ring | `#4E57FF` | 10.7 | 1 | 2 | **−0.2** | 0.04 | 0 | 8×8 | ±360 random | bell |
| 12 | `inner circle purple` | <id> | glow with bright centre | `#9673FF` | 4.4 | 1 | 2 | 1 | 4.68 | 0 | – | 170 | bell |
| 13 | `inner circle pulse` | <id> | hard white disc | `#000000` | **0.59 → 2.08 → 0.61** | 0.5 | 4 | 0 | 9.69 | 0.1 | – | 170 | 0 solid |
| 14 | `outer circle` (fresnel) | <id> | dark sphere, soft bright edge | `#6A6CFF` | 8.6 | 0.5 | 4 | 0.1 | **25** | 0.33 | – | 0 | bell 1→0→1 |
| 15 | `outer fall` | <id> | cracked energy sphere ring | `#6A6CFF` | 10.9 | 0.5 | 4 | 1 | 1.09 | 0.4 | 4×4 | ±360 random | bell |
| 16 | `spiral texture` | <id> | dark curved swirl (half dome) | `#000000` | 9.6 | 1 | 2 | 0 | 10 | 0.4 | 8×8 | 0 | bell |
| 17 | `spiral bottom` | <id> | same swirl | `#000000` | 9.6 | 1 | 2 | 0 | 10 | 0.4 | 8×8 | **180** | bell |

"bell" = Transparency `1 → 0 (or 0.0127) at 0.5 → 1`. Several share the exact value 0.0127, so they were copied from one preset emitter.

## How the layers build the orb (back to front)
1. **Dark backdrop** (#1, ZOffset −1.1): a 19.5-stud black blur behind everything. It darkens whatever is behind the orb, so the orb reads on bright skies too.
2. **Violet haze** (#3, #4, ZOffset −1.05, −1): big soft glows, one additive violet, one normal-blend periwinkle.
3. **Glitter halo** (#5): sparkles that grow from 8.6 to 14.6 studs, so the halo slowly **breathes outward**, random rotation per particle.
4. **Body of the sphere** (#7–#12, ZOffset 0): bubble rim (black-tinted, so it shades the edge darker), glassy cloud ball (faint), horizontal wisps, glowing ring outlines (Brightness 150), a dark ripple (negative LightEmission), and a small purple centre glow.
5. **The core** (#13, ZOffset 0.1): a **black disc that pulses 0.6 → 2.1 → 0.6 studs every 0.5 s**. This is the "pupil" of the void and the only thing that visibly beats.
6. **Rim and front** (#14–#17, ZOffset 0.33–0.4): a fresnel sphere (Brightness 25), the crackling energy shell (4×4 flipbook, random spin), and two **black swirls rotated 0° and 180°** so the dark spiral wraps both sides of the core.

Palette: periwinkle `#6A6CFF` (7 layers), violet `#6E3DFF`, lilac `#9673FF`, `#746AFF`, deep blue `#4E57FF`, and **black on 6 layers**. Only flat colours (no colour sequences).

## Why it looks steady (timing maths)
- **Rate × Lifetime = 2** on 14 emitters (2/s × 1 s or 4/s × 0.5 s): exactly two particles alive, half a life apart. With the bell fade, one fades in while the other fades out, so the layer never blinks.
- `inner circle fill` and `inner texture`: Rate 4 × 0.75 s = **3 alive** and fully opaque (Transparency 0), so there is no fade; overlapping copies hide the swap.
- `inner circle pulse`: Rate 4 × 0.5 s = 2 alive, opaque, so two black discs at different sizes are always on screen = a pulsing core with a constant minimum.
- **OneShot flipbooks** play the whole sheet once per particle life: 8×8 over 1 s ≈ **64 fps**, 8×8 over 0.748 s ≈ 86 fps, 4×4 over 0.5 s = 32 fps, 4×4 over 1 s = 16 fps, 4×4 over 0.75 s ≈ 21 fps. FlipbookFramerate (1) does nothing here.
- Random Rotation (±360) on the glitter, ripple, rays and shell hides the loop: each copy faces a new angle.

## Blending tricks used
- **Black + LightEmission 0** darkens (normal alpha blend): backdrop, bubble rim, core, swirls. Black with LightEmission 1 would be invisible.
- `Basic Blurry Spec` black uses **LightEmission 0.5** = half-dark, softer edge.
- `floor ripple` uses **LightEmission −0.2** with Brightness 0.04: a dark, almost-invisible ripple (negative LightEmission subtracts light; see [[Roblox VFX Emitter Conventions]]).
- **Brightness 150 / 25 on LightEmission 0–0.1 layers**: Brightness still multiplies the colour on normal-blend sprites, so the thin ring outlines and fresnel rim go far above white and will bloom if the place has a BloomEffect.
- `mask` peaks at only 26% opacity: a glass sheen, not a solid ball.

## Problems in the file
- **Texture <id> is Blocked** (moderated). `inner circle fill` (the solid black 6-stud core fill) shows nothing in game. The clip shows the orb still reads fine without it; if a darker pupil is wanted, give it the hard disc <id> (used by the pulse) or any white circle.
- Part is **unanchored and collidable** (see table).
- Every emitter carries Studio's cached `FlipbookIncompatible = "Particle texture must be 1024 by 1024 to use flipbooks."`, even ones without flipbooks: a stale warning saved before textures loaded (same as in [[Void Storm VFX Breakdown]]). Check in Studio that the 8×8 sheets animate.
- Names are reused (`outer circle` ×3, `Basic Blurry Spec` ×2) and "floor"/"bottom" names do not match their use (everything faces the camera). Rename before scripting against them.
- Texture IDs come from three periods (13.7–14.2 billion, 17.0–17.8 billion, and 77/99/138 trillion-range new IDs), so the orb was probably made around 2023–24 and re-textured later (the "2yr old" in the name fits).

## Load
- **46 particles/s, about 36 alive** at once, 17 sprites up to 19.5 studs wide stacked at one point. Particle count is tiny; the real cost is **overdraw** (17 big overlapping transparent quads) when the camera is close.
- Phone trim: drop `mask` (26% max), `inner circle purple` and one of the two black spirals first; they add the least.

## How it was read
`dump_any.luau` (tree + props), `attrs.py` (texture IDs), new `pe_curves.luau` (every keypoint of Size/Transparency/Squash with envelopes, flipbook settings, attachment CFrame/Visible) and new `tex_thumbs.sh` (thumbnail sheet; it also shows **Blocked** images). See [[Roblox File and Studio Tricks]].
