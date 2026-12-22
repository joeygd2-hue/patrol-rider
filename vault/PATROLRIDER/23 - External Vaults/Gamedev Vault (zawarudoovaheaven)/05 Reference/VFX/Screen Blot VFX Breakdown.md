---
tags: [reference, vfx, roblox, screen-effect]
created: 2026-11-14
updated: 2026-11-14
---
# Screen Blot VFX Breakdown
> [!info] What this is
> A study of a community screen-effect part: a single **EmitModule screen effect**, one emitter that splats a dark-red blot on the camera. Rules for screen parts: [[EmitModule Mesh and Curve Rules]] (BasePart with `Enabled = true` attribute = stuck to the camera). Same-day studies: [[Card Skill VFX Breakdown]] · [[Lightning Strike VFX Breakdown]] · [[Bomb Burst VFX Breakdown]].

## Contents
- `Screen ecran part` Part: 1.84 × 0.95 × 0, Transparency 1, colour #C81010, anchored, CanCollide off, CollisionGroup **ForgeMouseIgnore** (VFX Forge's group, so the part never blocks mouse rays).
- Part attributes (EmitModule screen settings): `Enabled = true`, `PartDistance = 1.5` (studs in front of the camera), `PartScale = (1,1,1)`, `OffsetPosition = (0,0,0)`, `OffsetRotation = (0,0,0)`.
- `Imp` attachment, turned 90° on Y, holding one emitter.
- `PestoId` attributes (GUIDs) on every instance: left by a plugin that tracks instances. Harmless; ignore them.

## The emitter
| Setting | Value |
|---|---|
| Texture | <id> (name says `cfx_nightfae_paladin_castbase_autumn`, a cast-circle texture) |
| Burst | `EmitCount 1`, `EmitDelay 0`, `EmitDuration 0`, `DisableEffectReenable = true`, TimeScale_* 1 (Duration 0.144) |
| Lifetime | 0.288 s |
| Size | 0 → 0.63 (0.1) → 1.5 (0.4) → 2 (1.0): fast ease-out grow |
| Transparency | 0 → 0.45 (0.16) → 0.93 (0.43) → 1: gone by half its life |
| Colour | #C81010 dark red, **Brightness 0**, LightEmission 0 |
| Other | FacingCamera, Speed ≈ 0, ZOffset 1, LightInfluence 0 |
- **Brightness 0** makes the particle render as a dark silhouette, so this is a dark blood-red splat, not a glow. It reads as a hit or curse flash on the player's own screen.

## Using it
- Needs EmitModule (VFX Forge) to follow the camera. Without it, rebuild: each RenderStepped set `part.CFrame = camera.CFrame * CFrame.new(0, 0, -1.5)`, then `:Emit(1)`.
- Good for "you got hit" feedback in a battlegrounds move: 0.3 s, one particle, almost free.
