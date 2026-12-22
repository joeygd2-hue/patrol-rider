---
tags: [note, roblox, physics, scripting, technique]
created: 2026-11-14
updated: 2026-11-14
---
# Hover Body Mount Physics Recipe
> [!info] From the physics and service modules of a community ridable-horse system. A ridden creature or vehicle that never trips on its own legs: an invisible box hovers at ride height and constraints drive it.

## Body
- Invisible `Part` (CanCollide, RootPriority 127, density 0.6, friction 0) = the physics root. Visual skinned mesh is **massless, non-colliding**, joined by a Motor6D (its `Transform` carries lean/bob).
- `LinearVelocity` (World, Vector mode, `MaxForce = mass × 900`) on a root attachment sets the whole velocity every step. `AlignOrientation` (OneAttachment, Responsiveness 45, no rigidity) sets yaw + slope pitch.

## Each physics step (rider's client, or server when free)
1. **Ground:** 3 down-rays (centre, ±3.2 studs along facing), length RideHeight + 3.5. Grounded if within RideHeight + 0.9 and not just jumped.
2. **Speed:** target from throttle × gear speed (sprint overrides); `approach()` at accel 60 / sprint 90 / decel 70 / brake 130 (× 0.25 in air); then a 4 Hz critically damped spring for smoothness.
   - Brake from > 20 st/s → stop and **hold 0.35 s** before reversing.
   - Wall check: if actual forward speed < 40 % of commanded for 0.25 s, bleed the command toward reality at 30 st/s² (no stored-up launch when the wall ends).
3. **Turn:** turn rate falls with speed (130 → 115 → 75 → 50°/s) through a 4 Hz spring. Reverse inverts steering only once actually rolling back.
4. **Vertical:** grounded = spring `a = ω²·err − 2ζω·vy` (3.2 Hz, ζ 0.85) toward RideHeight; jump = 0.12 s crouch (target −0.7, spring ×2.5) then `vy = 46 + 8 % of speed`; air = gravity × 0.6 rising, × 1.15 falling; coyote 0.12 s, cooldown 0.85 s, fall cap 160.
5. **Slope:** pitch = `atan2(frontY − backY, 6.4)`, clamped ±24°, 3 Hz spring.
6. Apply: velocity = facing × speed (+ air-control lerp in the air) + vy; align = `Angles(0, yaw, 0) * Angles(pitch, 0, 0)`.
- Clamp `dt` to 1/20 so hitches don't explode.

## Ownership and anti-cheat
- Mount: `SetNetworkOwner(rider)`; client steps physics in `PreSimulation`, re-syncs state if the root jumps more than 8 studs.
- Dismount at speed: the ex-rider's client keeps stepping with no input for up to 3 s; the server waits, then takes ownership (avoids a snap-back).
- Server check: **movement budget** refills at 300 st/s, capped at 150 studs; violation if over budget + 6 or horizontal speed > 1.3 × max. 0.75 s of violation → server takes over, snaps to last good CFrame (saved every 0.5 s), simulates 1 s, gives it back.
- Missing: a vertical / hover-height check (see breakdown problem 3).

## Rider
Weld mesh → HumanoidRootPart (so the rider inherits lean), `Humanoid.Sit = true`, collision groups so rider and horse never collide, pose by overriding Motor6D `Transform` in `PreSimulation`. Camera subject = the root part (smooth, no bob).

## Use for us
Boats, mounts, carts, hoverboards. Swap the gear table and drop the jump for boats.
