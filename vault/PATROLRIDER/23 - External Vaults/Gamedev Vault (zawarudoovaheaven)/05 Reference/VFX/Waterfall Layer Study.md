---
tags: [reference, vfx, roblox, beam, water]
created: 2026-11-14
updated: 2026-11-14
---
# community Water Layer Study
> [!info] Layer order, tricks, the Roblox rebuild recipe, for a community waterfall pack. It's a looping effect with no timeline, so instead of a beat sheet this note has a **layer sheet** (what each layer adds, back to front). All values: community Water VFX Breakdown.

## Layer sheet (back → front, how the look is built up)
| # | Layer | ZOffset | Job | Remove it and… |
|---|---|---|---|---|
| 1 | GradientLinear | 0 | dark blue-green base, Brightness 14 | the sheet goes see-through and grey |
| 2 | WaterEFoam | 0.05 | wide (16→22) white veil, only opaque mid-fall | no "body" in the middle third |
| 3 | WavyGradient | 0.1 | slow wavy colour (speed 0.45) | colour looks flat and printed |
| 4 | WaterFoam + Texturizing | 0.15 | additive white foam at the top, fine streak texture | no white crest at the lip |
| 5 | WaterElement | 0.18 | main water texture, Brightness 4 | the stack has no recognisable "water" |
| 6 | Overlay ×2 | 0.3 | same texture at **2 scroll speeds** (2 and 6) | motion looks like one conveyor belt |
| 7 | OverlayWhite / OverlayColor | 0.31 | additive white + mint tint | no sparkle |
| 8 | overlayblack | 0.32 | black streaks, LightEmission 0.5 | no contrast, reads as a glow not water |
| 9 | Chroma | 0.4 | teal wash on top, bell transparency | colours split into layers instead of one fall |
| + | Lip spray (StartPart) | ~2 | chunks leaving the edge toward camera | top edge looks cut out |
| + | Pool (FoamPart) | 0–1 | flat ripples + splash up + droplet streaks + foam puffs | fall "ends" in mid-air |
| + | Mist (Around) | -0.5 | faint inward-falling streaks around the sheet | hard edges on the sides |

## Tricks worth stealing
1. **Stack, don't paint:** 9–12 unlit Beams on the **same two attachments**, each its own texture/speed/ZOffset. ZOffset (0 → 0.4) controls draw order, so you choose which layer wins without moving parts.
2. **Two speeds, one texture** (Overlay: TextureLength 0.5 / speed 2 and 4 / 6) = parallax. Any scrolling effect looks deeper with this.
3. **Bell transparency** (opaque in the middle, 1 at both ends) hides where a beam starts and stops. Use on every beam that isn't the base.
4. **Black layer at LightEmission 0.5** adds dark streaks inside an additive stack. Bright VFX needs a dark layer to read.
5. **Width0 < Width1** + **tilted Top attachment with CurveSize0 3–5** = the sheet bends over an edge then falls. Same trick bends any beam into an arc.
6. **Flat ground decals from emitters:** `Orientation VelocityPerpendicular`, Speed ~0.002, EmissionDirection Top → particles lie flat and only grow (ripples, shock rings).
7. **Burst then stop:** high Speed (4–22) + high Drag (8) + gravity (-60) = puffs that pop out and hang. Same for smoke.
8. **`LightEmission -1` + Brightness 15** makes a dense, dark, non-glowing body (Water2) next to glowing layers.
9. **Disc / Surface / Inward + negative ShapePartial** on a big box = particles that wrap around a volume and fall inward (the side mist).
10. **Squash rising over life** (0.4 → 1.8) stretches particles as they fall.
11. **Variants by ColorSequence only:** one rig, recolour = new element. Keep a "Variants" folder.
12. **Unlit + Bloom threshold 2:** LightInfluence 0 everywhere keeps colours exact at any time of day; Bloom only catches the additive whites.

## Roblox rebuild recipe (from scratch, any "falling sheet" effect)
| Step | Build |
|---|---|
| Rig | Invisible anchored Part (CanCollide/CanQuery/CanTouch off, CastShadow off). Top attachment at +Y/2 rot (-74,0,-90); Bottom at -Y/2, +0.8 Z, rot (0,0,-90). |
| Base | 1 Beam: dark 3-stop gradient, Brightness 14, transparency 0→1, ZOffset 0, Width 6→10, CurveSize0 3. |
| Body | 2 Beams: main texture (bell transparency, Brightness 4) + wide veil (opaque only at 0.3–0.6). |
| Motion | Same texture twice, speeds 2 and 6, TextureLength 0.5 and 4. |
| Sparkle + shadow | additive white (LightEmission 1, Brightness 0.4) + black (LightEmission 0.5), ZOffset 0.31–0.32. |
| Top wash | tint beam with bell transparency, ZOffset 0.4. |
| Ends | emitter at the start edge (spray, Dir Back, Drag 4, gravity -7..-26), emitter set at the end (flat rings + up-splash + streaks + foam puffs), mist box around. |
| Light | Bloom 1/24/2; Lighting Soft; everything LightInfluence 0. |
Budget for a move: 5 beams × 20 segments + ~100 particles/s.

## Open
- Not seen in motion: Studio wasn't opened. A screen capture of the three variants would confirm the look.
