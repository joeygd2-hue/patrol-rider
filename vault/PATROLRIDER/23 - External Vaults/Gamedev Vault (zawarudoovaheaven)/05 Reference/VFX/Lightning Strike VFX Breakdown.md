---
tags: [reference, vfx, roblox, lightning]
created: 2026-11-14
updated: 2026-11-14
---
# Lightning Strike VFX Breakdown
> [!info] What this is
> A study of a community lightning file: a one-shot blue-purple lightning strike that hits the ground. 19 emitters, no scripts, no beams. Everything fires within 0.1 s. Same-day studies: [[Card Skill VFX Breakdown]] · [[Bomb Burst VFX Breakdown]] · [[Screen Blot VFX Breakdown]]. Conventions: [[Roblox VFX Emitter Conventions]].

## Layout
- `Lightning Strike` Part: 12 × 0 × 12, anchored, CanCollide off, **Transparency 0.75** (a visible grey marker: set it to 1 before use).
- `PointLight` on the part: Brightness 0, Range 0, colour #FF3015. Dead as shipped; a script would have to tween it (a red light on a blue strike looks like a leftover).
- 3 attachments, all at the part centre: `Attachment` (the strike, 12 emitters), `Smoke` (ground dust, 4), `Burst` (sparks + flash, 2), plus `Electric` directly on the part.
- Every emitter: `Enabled = false`, `EmitCount` + `EmitDelay` attributes (fire with any EmitAll helper). `EmitDuration = 0` on three. Some carry `_vfxEditorGraphSize` (JSON size graph from a VFX editor plugin) and `Size_Curve/Squash_Curve/Size_Start/Size_End` (EmitModule-style curves). Both do nothing at runtime without that tool; the real Size is already baked.

## Colour ramp (the main trick)
Most layers use the same ColorSequence: **#FFFFFF (0) → #E3FFEF (0.03) → #4B5DD0 (0.10–0.30) → #322758 (0.59–1)**. The first 3–10 % of life is white-hot, then it cools to blue and ends dark purple. With Brightness 15–25 and LightEmission 1 the white frame blows out through Bloom, then the bolt "cools" on screen.

## Layers (delay → what)
| Delay | Emitter | Count | Key settings | Role |
|---|---|---|---|---|
| 0.03 | `Strike` | 3 | Grid4x4 bolt @32 fps, Size 30.5, **FacingCameraWorldUp**, Speed 305 + **Drag 50**, life 0.2–0.4, Brightness 25, ZOffset 2, LockedToPart | Main bolt, always upright |
| 0.05 | `Strike2` | 3 | Size 13.4, **Squash −1.62 → −0.99** (tall and thin), Rotation −90 | Thin second bolt |
| 0.03 | `Ground` | 3 | Size 11.2, Speed 77.5, Drag 15 | Bolt foot / splash at ground |
| 0.03 | `BGBiG` | 4 | Size 12 → 25, life 0.25, Speed 0–162, Drag 12, #4B5DD0, alpha in by 0.04, peak at 0.2 | Big blue glow behind |
| 0.03 | `ParticleEmitter` | 1 | flat (VelocityPerpendicular), Size 25.7, **life 0.05** | One-frame ground flash |
| 0.03 | `Streaks_Burst` | 3 | Size 28.7 → 0 with big envelope, life 0.15, Rotation ±15, ZOffset 5 | Radial speed streaks |
| 0.03 | `cartoon-ring-dissolve` | 7 | flat, Size 0 → 21.5, life 0.3–0.65, Brightness 15 | Expanding ground rings |
| 0.03 / 0.10 | `shockCircle` / `shockBlack` | 2 + 2 | flat, Size 0 → 13.9, life ~0.12–0.2; shockBlack has **LightEmission 0** | Bright ring, then a darker ring 0.07 s later |
| 0.03 | `Ground2` | 3 | EmissionDirection Right, Speed 7.7–38, Drag 50, Size 17.7, Rotation ±30 | Side splash |
| 0.03 | `GroundTexture` | 3 | flat, Size 26.1, life 1, TimeScale 0.5, Transparency 0.6 → gone by 0.37, blue → grey | Scorch mark |
| 0.03 | `RealisticSmoke` | 3 | Speed 60 + Drag 15, FacingCameraWorldUp, Size → 19.4, Squash 0 → 1.06, TimeScale 0.75, #4C4C4C → #1E1E1E | Dark smoke column |
| 0.02 | `Impact16` / `Impact172` | 5 + 5 | flat, Size → 25.5 / 21.1, Transparency 0.59 → 0.91 at once | Faint ground shock |
| 0.02 | `Edge` | 10 | Speed 0–9, Acceleration +5.4 Y, RotSpeed 150–250, life 0.34–1.35 | Floating debris |
| 0.03 | `5mm Big` | 12 | flat, Size → 38.6, RotSpeed −100..−200, grey #A7A7A7 | Rolling dust ring |
| 0 | `Specs_Last` | 17 | Speed 100–300, **Drag 25**, spread 90°, life 1–2, TimeScale 0.65, white → mint → blue → navy | Sparks that fly out and hang |
| 0.03 | `Flash` | 2 | VelocityParallel, Size → 29.5, life 0.1, #4A8CDB | Vertical flash |
| 0.10 | `Electric` | 3 | Grid4x4 @32, Size 8 ± 3.6, life 0.75–1.25, Brightness 20, LockedToPart | Arcs crawling on the ground after |

## Tricks to reuse
- **Speed + high Drag = "place it up there".** A particle with Speed v and Drag d stops after about v/d studs. Strike (305/50 ≈ 6 studs) and Ground2 (Drag 50) shoot out and freeze: an easy way to offset a sprite from the emitter without another attachment.
- **FacingCameraWorldUp** for anything that must stay vertical (bolts, smoke columns). FacingCamera would roll with the camera.
- **Negative Squash** (−1.6) makes a bolt texture tall and skinny without a new texture.
- **Two rings 0.07 s apart**, the second with LightEmission 0, give a bright-then-dark double shock.
- **TimeScale < 1** on smoke and scorch (0.5–0.75) slows only those layers, so the strike is snappy but the aftermath lingers.
- The whole strike reads in ~0.4 s; only smoke, scorch, sparks and Electric last to 1–2 s.

## Using it
- Put the part flat on the ground where the bolt lands, call EmitAll on it. For a skill: tween a PointLight (blue, not the shipped red) Brightness 10 → 0 over 0.3 s and add a short camera shake.
- Textures (main ones): Strike <id>, Strike2 <id>, Ground <id>, Electric <id>, BGBiG <id>, RealisticSmoke <id>, Specs_Last <id>, rings <id> / <id>.
