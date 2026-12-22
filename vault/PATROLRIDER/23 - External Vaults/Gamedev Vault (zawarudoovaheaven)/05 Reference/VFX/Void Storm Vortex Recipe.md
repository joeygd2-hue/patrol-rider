---
tags: [reference, vfx, roblox, particles, recipe, storm, vortex]
created: 2026-11-14
updated: 2026-11-14
---
# Void Storm Vortex Recipe
Reusable lessons from [[Void Storm VFX Breakdown]]: how a swirling storm is built from plain ParticleEmitters, and how to rebuild or trim it.

## Tricks worth stealing
1. **Ring + tangent launch.** Put N invisible parts on a circle, each **looking at the centre**. EmissionDirection `Left` with a **negative Speed** sends particles along the part's +Right = round the ring. 16 parts every 22.5° is enough.
2. **Inward pull + lift.** Acceleration (0, ~4.8, ~−11.6) on parts that look inward: −Z pulls toward the eye, +Y lifts. Pick Speed/Life so `½·a·t² ≈ radius` and puffs die as they reach the centre (17.4-stud ring: Speed 9.5, Life 1.85).
3. **`LockedToPart` on**, so the whole storm can be moved, rotated or spun as one object.
4. **`VelocityParallel` orientation** turns round cloud textures into streaks that follow the swirl. Squash (−0.2 to −0.7) widens them.
5. **Dark and light layers.** Clouds use **negative LightEmission** (−0.25 to −0.9) with low Brightness (2.5–6.7) so they darken; glints use LightEmission 1–2 with **Brightness 95–120** so Bloom flares them. LightInfluence 0 everywhere, so map lighting never changes the look.
6. **ZOffset stack** 3.5 → 6: dark back puffs, then cloud bodies, then glow, then lightning and sparks in front. The eye pulse sits at −3, behind all.
7. **Transparency above 1** (`1.5 → 0.5 → 1.5`) shortens the visible window to the middle of life without changing Lifetime.
8. **Black stops inside the colour ramp** (purple → black → purple) make additive layers flicker like lightning.
9. **Eye pulse:** one emitter growing 0 → 60 studs in 0.5 s, fading out, 8/s, = a cheap breathing glow.
10. **Beam cloud sheets:** huge `TextureLength` (600) on a short beam shows a soft slice of the texture; two textures at TextureSpeed 0.1 and 0.15 give parallax; opposite CurveSize (+3.6 / −3.6) bends the sheet into an S.
11. **Break symmetry a little:** one part with tilted acceleration, one doubled slot with faster lightning. Hard to spot, but it stops the ring looking stamped.
12. **Strong Bloom** (8 / 65 / 0.45) is half the look. Without it the glints are just pale dots.

## Rebuild checklist
1. Anchor every part (they ship unanchored), or weld to one anchored root.
2. Move `Bloom` and `ColorCorrection` into Lighting, or better, tween them in only while the storm is on screen (they affect the whole game).
3. Reparent `beamart` under an anchored part near the eye and flatten its nested attachments, or the 6 beams never render.
4. Confirm the vortex swirls in (see the warning in the breakdown). If acceleration turns out world-space, set each part's Acceleration from its own LookVector in a script.
5. Check the flipbook emitters actually animate (Studio saved a 1024×1024 warning on them).

## Phone trim
Full version: ~1,870 particles/s, ~3,370 alive.
- **8 ring parts** instead of 17 (every 45°), raise spread a little: halves everything.
- Drop `bg-clouds` (35/s each, ≤1.4% opacity, almost invisible): −595/s on the full ring.
- Keep 6 layers: big Cloud, realistic_clouds, Smoll, download_29, lightning, image (57). Rates ×0.6.
- Target ≈ 300–400 particles/s, ≈ 600 alive. Bloom Intensity ~2–3 so it is not blinding on small screens.
- Turn emitters off when the camera is far (distance check, like the community Water Layer Study plan).

## Good fits
- Boss arena sky or portal, a "void" ultimate (pairs with a camera cutscene as in [[Katana Cutscene VFX Breakdown]]), an egg or rebirth reveal background. For a short burst, switch Rate to 0 and drive it with `:Emit(EmitCount)` (the attributes are already set: 1 per ring emitter, 255 on the eye pulse).
