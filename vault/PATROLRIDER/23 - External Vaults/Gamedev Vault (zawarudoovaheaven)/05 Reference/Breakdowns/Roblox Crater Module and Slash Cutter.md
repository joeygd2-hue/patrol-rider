---
tags: [reference, roblox, scripting, vfx]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox Crater Module and Slash Cutter
> [!info] What this is
> Two reusable systems from a community pack: a client rock-debris module (craters, trails, explosions) and a mouse-drag part slicer. Related: [[Roblox VFX Script Patterns]] (craters section) · [[Roblox Move Script Recipes]]

## Crater module (`ReplicatedStorage.Modules.Crater_Module`)
Needs `workspace.Map` (rays only hit it), `workspace.Thrown` (effects folder, falls back to workspace) and a `Debris` collision group. Optional `Trail` child of the module is cloned onto flying rocks.

**Every rock:** a plain Part, `Massless`, `CastShadow` off, `CanQuery`/`CanTouch` off, collision group `Debris`. It raycasts down and **copies Material, Color and Transparency of the hit part**, so rocks match any floor. Each call makes its own Folder that destroys itself after despawn + 2–3 s.

| Function | What it makes | Test values (from the Tools) |
|---|---|---|
| `Crater:Spawn{Position, Amount, AmountPerUnit, Radius={min,max}, Angle={min,max}, Size={min,max}, DespawnTime}` | Ring of rocks around a point, each tilted outward, popping up (size 0 → full in 0.1 s) | Amount 12, PerUnit 2, Radius 3–6, Angle 10–30°, Size 2.5–3, despawn 5 s |
| `Crater:ExplosionRocks{Position, Amount, Radius={X,Y,Z}, Force={X={a,b},Y=…,Z=…}, Size={v1,v2}, Trail, DespawnTime}` | Loose rocks thrown up by a BodyVelocity (MaxForce 125k, P 820) that is removed after 0.15 s | Amount 5, radius 8/2/8, force X ±40, Y 40–80, Z ±40, size 1–3, trail on, despawn 4 s |
| `Crater:Trail(origin, direction, {AmountPerUnit, Distance, Spacing, Size, Increment, Spread, ReachTime={every,wait}, Offset, DespawnTime})` | A line of rocks rising out of the ground along a direction; rocks grow by `Increment` per stud | From 5 ahead of the root, PerUnit 2, Distance 40, Spacing 3, Size 0.8–1.2, Increment 0.05, Spread (1,2,1), ReachTime {3, 0.001}, despawn 5 s |
| `Crater:ParallelLines{Position, Direction, Length, Spacing, AmountPerUnit, LineOffset, Size, Spread, DespawnTime}` | Two rock lines either side of a path (a dash or ground slash) | Length 30, Spacing 2, LineOffset 3, Size 0.6–1.1, despawn 5 s |

**Despawn:** rocks sink (0.6–1 s, Cubic Out), fade and shrink to 0 with a small stagger by index (`idx / count × 0.2–0.3 s`). This stagger is what makes it look hand-made.

**Notes for reuse:**
- It is client-side and spawns many Parts; fire it from the ClientFX remote only for players in range (see [[Roblox VFX Script Patterns]]).
- `CFrame.Angles(math.random(0,360), …)` feeds degrees as radians: still random, just not what it says.
- Replace BodyVelocity with `ApplyImpulse` on the part (one line, not deprecated).

## Slash cutter (SlashSystemByWol, by WolTheMan, free to use, not to resell)
- **Client** (`StarterPlayerScripts`): **B** toggles slash mode. Hold left mouse and drag: a ScreenGui line (`RotationFrame.SlashImage`) is drawn from the press point to the mouse, rotated with `atan2`, and its UIGradient offset grows with length; two arrow images sit at the ends. Each frame it raycasts the mouse into `workspace.Slashable` and tells the server the start point and every new hit.
- **Server:** keeps per-player lists. On release it builds a cutting plane from the drag start, the drag end and the camera position: `X = end − start`, `Z = (camera − centre).Unit`, `Y = Z × X`, `Z = X × Y`, `CFrame.fromMatrix(centre, X, Y, Z)`. A 500-stud cube is placed on one side of the plane and `part:SubtractAsync({cube})` makes one half, then on the other side for the second half. Both halves are unanchored so they fall apart.
- **Problems before reuse:** the server trusts every client position (anyone can cut anything in the folder from anywhere), there is no rate limit, and `SubtractAsync` is slow: add a range check, a cooldown and a size cap. Works only on plain parts.
- Fun use: a breakable-props mini-game or a katana "cut the bamboo" test.
