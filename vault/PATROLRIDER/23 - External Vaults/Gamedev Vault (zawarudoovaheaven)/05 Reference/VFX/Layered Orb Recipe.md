---
tags: [reference, vfx, roblox, particles, orb, recipe]
created: 2026-11-14
updated: 2026-11-14
---
# Layered Orb Recipe
> [!info] What this is
> Reusable rules taken from [[Void Orb VFX Breakdown|Mise Orb VFX Breakdown]]: how to make a **standing glowing orb** (void core, energy ball, portal eye, charge-up, pickup glow) out of particle layers on one Attachment, with no script. For a moving swirl use [[Void Storm Vortex Recipe]] instead.

## The 10 rules
1. **One point, many sprites.** All emitters on one Attachment, `FacingCamera`, Speed 0 (or ~0.0005), `LockedToPart true`, Acceleration 0. The orb is a stack of flat pictures of spheres, not 3D.
2. **Seamless steady layer = Rate × Lifetime = 2 + bell fade.** Transparency `1 → 0 at 0.5 → 1`. Two copies half a life apart cross-fade, so the layer never pops. (Rate 2 / Life 1, or Rate 4 / Life 0.5 for faster flicker.)
3. **Opaque layers need ≥ 2 alive** (Rate × Life ≥ 2–3) so the swap is hidden under the other copy.
4. **Pulse = Size curve, not a script.** Core: Size `0.6 → 2.1 (0.6) → 0.6`, Life 0.5, Rate 4 = a heartbeat 2×/s. Halo: Size `8.6 → 14.6` ease-out, Life 1 = slow breathing outward.
5. **Black for depth.** Black + LightEmission 0 darkens: a big black blur behind everything (ZOffset lowest) makes the orb read on bright skies; a black disc is the core; black swirls give the spiral. Use LightEmission 0.5 for a half-dark soft edge, −0.2 for a dark ripple.
6. **Glow from Brightness.** Thin ring/rim textures at Brightness 25–150 go past white and bloom. Keep the big haze layers at Brightness ≤ 1 so they do not wash out.
7. **ZOffset is the layer order.** Backdrop −1.1 → haze −1 → body 0 → core 0.1 → rim/shell 0.33–0.4. Same ZOffset = sorting can flicker; give layers that overlap a clear gap.
8. **Hide the loop.** Random Rotation −360..360 on rings, sparkles and rays; RotSpeed ±10–20 on rays; mirror one swirl with a second copy at Rotation 180.

10. **Bloom finishes it.** The white-hot rim only happens with Bloom on; test with and without.

## Layer checklist (copy this order)
| Layer | Texture type | Blend | ZOffset |
|---|---|---|---|
| Dark backdrop (~2× orb size) | soft blob, black | LightEm 0.5 | −1.1 |
| Coloured haze (~1.7×) | soft blob | additive (LightEm 1), Bright 0.3 | −1.05 |
| Breathing sparkle halo | 4×4 glitter flipbook | additive, Size grows | −1 |
| Sphere body | glassy ball 8×8, faint (≤ 30%) | additive | 0 |
| Bubble edge | sphere with thin rim, black | LightEm 0 | 0 |
| Glowing rings | ring-outline 8×8, Bright 150 | LightEm 0 | 0 |
| Rays | radial streak ring, small | additive, spin ±10 | 0 |
| Core | hard white disc tinted black, pulsing | LightEm 0 | 0.1 |
| Fresnel rim | dark sphere with soft bright edge, Bright 25 | LightEm 0.1 | 0.33 |
| Energy shell | cracked sphere 4×4, random rotation | additive | 0.4 |
| Dark spiral ×2 | swirl 8×8, Rotation 0 and 180 | LightEm 0 | 0.4 |

Colours: one hue family plus black. The Mise orb uses periwinkle `#6A6CFF` with violet `#6E3DFF`, lilac `#9673FF`, deep blue `#4E57FF`. Swap the hue, keep the black layers.

## Before shipping
- Anchor the part, turn CanCollide/CanTouch/CanQuery off.
- Check every texture ID loads (`tex_thumbs.sh` in [[Roblox File and Studio Tricks]] shows Blocked ones).
- OneShot flipbooks play once per particle life: 64 frames over 1 s ≈ 64 fps. Pick Lifetime for the speed you want; FlipbookFramerate is ignored.
- Phone: ~17 big overlapping sprites is an overdraw cost, not a particle-count cost. Cut faint layers first.
