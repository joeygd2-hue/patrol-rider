---
tags: [reference, vfx, roblox, explosion]
created: 2026-11-14
updated: 2026-11-14
---
# Bomb Burst VFX Breakdown
> [!info] What this is
> A study of a community explosion pack: a small pastel cartoon explosion ("exp1") in **4 colour variants**, each shipped twice. 8 parts × 24 emitters = 192 emitters. No scripts. Same-day studies: [[Lightning Strike VFX Breakdown]] · [[Card Skill VFX Breakdown]] · [[Screen Blot VFX Breakdown]]. Conventions: [[Roblox VFX Emitter Conventions]] · [[EmitModule Mesh and Curve Rules]].

## Layout
- 8 `exp1` parts (1 × 1 × 1, invisible) in a 2 × 4 grid at y 35.88: x 144.5 and x 165, z 83.5 / 97 / 110 / 121.5. Each has one `Attachment` holding the same 24 emitters (in a different child order).
- **x = 165 column: all 24 emitters `Enabled = true`, Rate 5** = a looping preview to look at in Studio. **x = 144.5 column: all disabled** = the copies to fire with `:Emit()`.
- Only Colour (and Enabled, plus 2 small Speed/Size tweaks) differ between parts. Shape, timing and textures are identical.
- Every emitter has the **EmitModule attribute set**: `EmitCount`, `EmitDelay` (all 0), `EmitDuration` (0), `TimeScale_Start/End = 1`, `TimeScale_Duration 0.1`. So it works with EmitModule or any EmitAll that reads `EmitCount`.
- Emitter names are leftover texture file names (`Images/Glow2`, `Images/flameflip1`…), copied from a texture pack.

## Colour variants (main flame gradient → glow → smoke tint)
| Variant | Flame | Glow | Smoke |
|---|---|---|---|
| Lime | #98FFA4 → #F9FF80 | #AFFFBB → #E6FFA0 | #0D150D → #15140C |
| Lilac / sky | #C698FF → #80CEFF | #D5AFFF → #A0C6FF | #100D15 → #0C1315 |
| Coral / pink | #FFA798 → #FF80F4 | #FFBDAF → #FFA0E2 | #150E0D → #140C15 |
| Pink / indigo | #F898FF → #8091FF | #FCAFFF → #A8A0FF | #140D15 → #0C0F15 |
- **Recolour rule:** each variant is a two-hue pastel gradient; the glow is the same two hues lighter; the smoke is almost black but **tinted with the same hues** (RGB around 13–21). Tinted-black smoke keeps the palette together where grey smoke would look dirty.

## The 24 layers (all burst at t = 0)
| Group | Emitters | Settings |
|---|---|---|
| Core flash | `Glow2` (1) | Size 6.6, life 1, FacingCamera, **ZOffset −1** (behind), alpha 0 → 0.5 → 1 |
| | `flares_49` (1), `image (2)` (1) | Size 10–11 → 0 in **0.1 s**, ZOffset 2–2.1 (front). One-frame star pop |
| Flame streaks | `flameflip1`, `<id>` ×2, `Flipbook12`, `51`, `23`, `-_fire_00000` ×2 (3 each) | **VelocityParallel**, Speed 5–40, Drag 4–10, life 0.4–0.8, Size 1 → 2.2 (one at 1.5 → 3.3), Grid4x4 / Grid8x8 one-shot, spread ±360. Flame tongues shooting out in every direction |
| | `firebub` (2) | same but Speed ~0, Size 2.4 → 9.8: a fire ball that swells in place |
| Twinkle sparks | `6`, `Dot`, `IMG_0282`, `Hit Blunt` (5 each) | FacingCamera, Speed 10–35, Drag 4. **Size curve 0 → 1.2 → 0 → 1 → 0 → 1.1 → 0** (blinks 3 times). `Hit Blunt` is VelocityParallel with gravity −5 |
| Smoke | `19`, `50 (1)`, `Flame11 (1)` ×2 (1 each) | Size 1.3–1.7 → 6.9–9, life 0.8, Transparency 0.57 → 1, dark tinted colours, Rotation ±360 |
| | `68` (1) | Size 0 → 3.5 (±3.5), life 0.3, #26362A, smooth fade: dark puff in the middle |
| Air rings | `FinalWindTest`, `GroundWind`, `wind_crescent1` (2 each) | **VelocityPerpendicular** with spread ±360 (so the rings face random ways), Size 0 → 4–5 (±2–2.5) with an ease-out curve, life 0.4–0.7, white, Transparency 0.69 → 1 |
- All: LightEmission 0, LightInfluence 0, Brightness 1–5, LockedToPart false.

## Tricks to reuse
- **Blinking sparkles from the Size curve alone:** keypoints that drop to 0 two or three times make each spark twinkle without a flipbook.
- **Random-facing flat rings:** VelocityPerpendicular + SpreadAngle ±360 + tiny Speed gives rings at random angles = a 3D "air pop" around the blast.
- **Pastel, unlit colours** (LightEmission 0, Brightness 4–5) keep a toy look and don't blow out under Bloom. Good for any cute game.
- **Ship a looping copy** next to the burst copy (Rate 5, Enabled) so the effect can be judged in edit mode.
- Size: about 10 studs across, ~1 s total. Small enough for a pickup pop, a crate open or a pet hatch.

## Textures (one per layer)
Glow2 <id> · flameflip1 <id> · FinalWindTest <id> · 6 <id> · flares_49 <id> · 19 <id> · Flame11 <id> · <id> <id> · firebub <id> · Flipbook12 <id> · Dot <id> · Hit Blunt <id> · -_fire_00000 <id> · GroundWind <id> · image (2) <id> · 51 <id> · wind_crescent1 <id> · IMG_0282 <id> · 50 <id> · 23 <id> · 68 <id>
