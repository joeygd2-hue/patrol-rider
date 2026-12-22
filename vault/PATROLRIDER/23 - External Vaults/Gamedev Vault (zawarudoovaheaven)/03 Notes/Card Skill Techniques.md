---
tags: [note, roblox, vfx, code]
created: 2026-11-14
updated: 2026-11-14
---
# Card Skill Techniques
> [!info] What this is
> The code tricks from a community card-skill file worth copying into your own moves. All plain Luau, no plugin needed. Full file study: [[Card Skill VFX Breakdown]]. Other code patterns: [[Roblox VFX Script Patterns]] · [[Roblox Move Script Recipes]].

## 1. Chain short clips with no pop
- Split a move into clips (Snap, Shove, Charge, Swipe). Author each clip so its **last pose = the next clip's first pose**.
- Play: `next:Play(0)`, `prev:Stop(0)`, then `task.wait(next.Length - 0.03)`. Starting 0.03 s early hides the one-frame gap.
- Fire effects with `task.delay(t, ...)` from the clip start (cards at 0.467, launch at 0.233, swipe at 0.1). Easier to tune than KeyframeMarkers.
- Wait for `track.Length > 0` after `LoadAnimation` before using lengths.

## 2. Emit helper (one function for the whole kit)
- `Emit(instance)`: for every child emitter, if `EmitDuration > 0` → after `EmitDelay` turn it on, off after the duration; else if `EmitCount` → after `EmitDelay` call `:Emit(count)`. Recurse into Attachments, Folders, Models and BaseParts.
- `GetLongestLifetime(instance)` = max of `EmitDelay + Lifetime.Max` over burst emitters. Use it for `Debris`-style cleanup: `task.delay(longest, destroy)`.
- Bursts are kept `Enabled = true, Rate = 0`; loops have `Rate > 0` and are switched on/off by script. One rule tells you which is which.
- Same attribute names as the community standard in [[Roblox VFX Emitter Conventions]], so other packs' effects drop in.

## 3. Spawn VFX on a moving body
- `WeldTo(part, root)`: unanchor, no collide/touch/query, Massless, `WeldConstraint` to the root. Effects follow the character.
- `Anchor(part)`: anchored + no collide/touch/query, for world-fixed effects.
- Place a cloned effect with a template offset: `root.CFrame * Template.PrimaryPart.CFrame:ToObjectSpace(piece.CFrame)` keeps the author's layout relative to the caster.

## 4. Curved card flight at an even speed
- Path: `origin + forward·(p·dist) + right·(swing·side·dist) + up·((goalY−originY)·p + swing·rise)`, with `swing = SmoothStep(p/0.22)·(1−p)`: a sideways hook early that straightens into the target.
- Sample 80 points, build cumulative arc length, then move by **distance** `(t/duration)^2.4 · total`, not by p. The card accelerates evenly into the hit instead of bunching on the curve.
- Orientation: velocity from two samples ±1/60 s, smoothed with `dir:Lerp(vel.Unit, 0.35)`; build `CFrame.fromMatrix(pos, dir:Cross(up), dir, up)`; add a 4π roll and a ±22° sine wobble; blend from the start rotation with `SmoothStep(t/0.3)`.
- Scale with `Model:ScaleTo()` only when the value changes by more than 0.001 (ScaleTo is costly).
- On arrival: emit the `Hit` attachment, shake, hide parts, switch off looping emitters/lights, destroy after 1.5 s so trails and particles finish.

## 5. Build-up and shatter from hundreds of bricks (BigCard)
- Keep a pre-fractured model (loose wedges and parts). Store per piece: offset from Root (`Root.CFrame:ToObjectSpace`), size, colour, material, transparency, `Edge = offset.Y/height + 0.5` (0 bottom, 1 top).
- **Form:** each piece starts at `0.12 + clamp(Edge ± 0.09)·0.5` s, takes 0.48 s: flies in from a random point 2.5–6 studs away with a random spin, size 25% → 100%, fades in, flashes a bright colour (light blue / white / pink) then settles to its real colour. Result: the card builds bottom to top with a sparkle.
- **Move every piece in one call:** `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)` each RenderStepped. Much cheaper than setting 340 CFrames.
- Once formed, hide the pieces and **swap in the real card model** (meshes, trails, lights). Only use bricks for the transitions.
- **Dissolve:** scale offsets ×1.35 (to match the grown card), go Neon, colour toward a bright or blue goal (30% bright), drift up 3–7 and right 1.5–4, spin, shrink to 25%, fade. Start order is `(1 − Edge)·0.6`, so it peels away top first. Star pieces get their own timing (break at 0.6 s).
- Phases (`Form → Fly → Domain → Dissolve`) live in one RenderStepped update with an `_elapsed` timer. Simple state machine, easy to tune.

## 6. Card faces the camera after the hit
- Position: lerp from the hit spot to 2.5 studs above the target (OutCubic, 0.7 s), plus a slow bob, then move 3 studs toward the camera.
- Rotation: `CFrame.Angles(0, yaw, 0) * CFrame.lookAt(pos, cameraPos).Rotation` with `yaw = 5π·(1 − OutCubic(t/0.7))`: it spins in fast and stops square to the screen. Grows ×1.35 with OutBack over 0.4 s.

## 7. Rotating-arc beam slash
- 5 beams between two attachments 7.4 studs apart with CurveSize0/1 = ∓5 (half circle), Width0 0 → Width1 up to 2.2, Transparency hidden on the first half → a crescent.
- Rotate the **parent attachment** about Y from +78.7° to −120° in 0.2 s (Cubic Out), then shrink widths to 0 over 0.08 s and disable. Cheap, smooth, no flipbook needed. Colour layers: highlight on top (ZOffset +0.2), base, two darker layers below (−0.1, −0.2).

## 8. Small helpers
- **Camera shake:** a RenderStep at `Camera + 2` adds `CFrame.new(rx, ry, rz)` with strength `0.5 · remaining/0.25`. Calling shake just resets `remaining = 0.25`, so hits never stack into chaos.
- **Fade a beam with its shape intact:** `FadeSequence(keypoints, a)` moves each keypoint toward 1 by `a`, keeping the authored falloff.
- **Spiral trails:** angle `start + dir·2π·turns·ease`, radius and height eased (`1 − (1−a)^2`), sine wobble ±0.35, random tilt ±18°. Enable trails one frame after placing the carrier so no streak is drawn from the origin.
- Ease functions in Utility: SmoothStep, OutCubic, OutBack (c = 1.70158), Clamp01. `Random.new(tick())` for one shared RNG.
- Effects go in a `workspace.Effects` folder (created if missing).
