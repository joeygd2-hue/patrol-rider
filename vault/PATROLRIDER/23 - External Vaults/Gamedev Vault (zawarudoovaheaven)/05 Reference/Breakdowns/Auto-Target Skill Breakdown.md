---
tags: [reference, roblox, vfx, scripting]
created: 2026-11-14
updated: 2026-11-14
---
# Auto-Target Auto-Target Skill Breakdown
> [!info] Source: a community auto-target skill file. Client-only: `StarterPlayerScripts.AutoTarget` + modules Config, BottleUI, ElementVFX, Projectile, Utility (+ Randomizer, ParticleEmitter helpers). Assets in `ReplicatedStorage.Auto-Target`.

## How it plays
- A floating **energy bottle** sways beside you (amplitude 0.5, 1.2 s). **C** starts the ability; **V** cycles element Hydro `#1170FF` → Pyro `#FF6315` → Cryo `#70C6FF` → Electro `#9A35FF` (bottle colour + element VFX + a change burst).
- Every 1.5 s it fires one shot at the next Humanoid in a 60-stud radius (round-robin over targets), up to **8 charges** or 15 s. The bottle squishes (scale 0.5, in 0.1 s / out 0.15 s) and its fill drops.
- Empty → wait 1.5 s → refill over 2 s.

## Homing projectile (copy this)
- Cubic Bezier from bottle to target: P1 at 33 % and P2 at 66 % of the distance, each pushed sideways by a random ±sway and up by 0..sway, **sway = min(12, distance × 0.25)**.
- Each Heartbeat: `traveled += 90 * dt`, `t = traveled / startDistance`, position = `bezier(smoothstep(t), P0, P1, P2, target.Position)` (P3 follows the moving target), face along the motion.
- Hit at t ≥ 1 or within 3 studs: emit the FX attachment, spawn an **inverted sphere** (10→23 studs) and **inverted ground plane** (10→26 wide) shockwave, grow 0.1 s, fade 0.15 s.

## Config pattern
All numbers live in `Config` tables (Projectile, Shockwave, Charge, Squish, Sway, Elements, ElementColors). 164 of 206 emitters have Rate 0 and are fired by `EmitCount`/`EmitDelay` attributes.

## Watch out
- Targets found with `workspace:GetDescendants()` every 1.5 s: slow in a big map. Use CollectionService tags or a folder of enemies.
- No server damage at all: VFX demo only.

## Use for us
Curved homing shots with the min(12, d/4) sway look good and cost little; fits a support/summon move. See also [[Card Skill Techniques]] (curved card flight).
