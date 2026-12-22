---
tags: [reference, roblox, vfx, scripting]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox VFX Module Conventions
> [!info] VFX scripting facts from a batch of community files. Base standard: [[Roblox VFX Emitter Conventions]].

## ForgeVFX (VFX Forge emit module, by zilibobi)
- Found as a full package in a community combat kit. API: `api.init()`, `api.deinit()`, `api.emit(vfxOrScale, ...)`, `api.emitWithDepth(...)`, `cacheAttributes` / `restoreAttributes`, `enable` / `disable`.
- Effect handlers (one module each): lightning, bezier, camera_shake, shockwave_ring, shockwave_line, shockwave_debris, sound, beam, mesh, spin, tweener, randomizer, screen.
- Licence **VFX-DL 1.1**: OK in games (also paid ones), **not** in plugins/tools, changes must stay under the same licence.

## Beam tween attributes (a beam example)
Beams carry their own end values; the emit module tweens to them:
- `Width0_End`, `Width1_End`, `CurveSize0_End`, `CurveSize1_End`
- `EffectDuration` = NumberRange (min..max seconds)
- Big beams use **200 Segments**, TextureSpeed 5, CurveSize ±9..15 for a flowing spiral.

## Other attributes seen
- `SMOOTHSEQUENCE_Size` (binary attribute, SlalashingAuras): an extra-detailed size curve the module samples instead of the 20-key NumberSequence limit.
- `Size_Curve` on every emitter in Glaive Combo; `BaseEmitCount` in Cloud_VFX.
- Standard `EmitCount` / `EmitDelay` / `EmitDuration` + `TimeScale_*` everywhere else (CursedEnergyAlisor, frozen spark, Auto-Target).

## Emit-on-keyframe script (TOJI OS)
Plays the clip, and on each marker (`Startup`, `Slash1`, `Slash2`, `Start` ×7 at 0.1 s) emits the matching folder, then loops.
> [!bug] For an emitter with EmitDelay 0 and EmitDuration 0, all three branches (delay / duration / plain emit) run, so it emits twice and toggles `Enabled`. Use `if / elseif / else`.

## Star Trail module (@SonarHEXAGON)
`Star_Trail(target, ..., ColorSequence, ...)` returns a stop function. Good model for a **budgeted** effect:
- Distance LOD with hysteresis: full < 60 studs, reduced < 140, paused > 260 (±8), reviewed every 0.7 s.
- 3 tiers: update 1/60, 1/30, 1/12 s; beam segments 8, 2, 1.
- Hard caps: 64 stars per trail, 384 allocated, 12 spawns per frame; pool trimmed after 2 s idle, 2 kept while paused.
- Gradient cache (24 steps, 96 entries); teleport > 40 studs resets the trail instead of drawing a long streak.

## Spin Motor6D script (Abyssal Hunter)
Rotates the motor's C0/C1 on RenderStepped at −9°/s for orbiting fish/orbs.
> [!bug] It checks `Part0 == script.Parent`, but the parent is the motor, so it always edits C1. Compare against the part instead.

## Cheap tricks worth reusing
- **Ring of emitters** (dspVFXOP): 37 parts in a circle, each with the same sideways spec emitter = Doctor Strange spark portal for no code.
- **Negative LightEmission** (two community kits used 49 and 19) for dark smoke that shows on bright skies.
- **Flipbook auras** (SSJ2: Grid8x8, 9 emitters total) beat 100-emitter auras on phones.
- **Black-fill Highlight** silhouettes for cutscene beats (seen in two community files).
