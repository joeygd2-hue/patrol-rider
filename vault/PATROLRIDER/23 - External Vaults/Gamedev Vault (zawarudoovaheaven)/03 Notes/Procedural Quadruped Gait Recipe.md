---
tags: [note, animation, roblox, procedural, technique]
created: 2026-11-14
updated: 2026-11-14
---
# Procedural Quadruped Gait Recipe
> [!info] From the animation controller of a community ridable-horse system. Animates a skinned 4-legged mesh with no keyframes, only `Bone.Transform` math each frame. Works for any mount or pet with a Rigify-style skeleton. Compare the keyframed approach in [[Cat Animation Craft]].

## Inputs
Only `ForwardSpeed`, `YawRate`, `VerticalSpeed`, `Grounded` (from `AssemblyLinearVelocity` and a down-ray). So every client can animate every horse with no remotes.

## 1. Gait table
Each gait = `Stride` (studs per leg cycle), `Duty` (share of the cycle a hoof is down), per-leg phase `Offsets` {LF, RF, LH, RH}, `Swing`/`Flex`/`HindFlex` degrees, `Bob`, `Rock`, `Nod`.

| Gait | Speed anchor | Stride | Duty | Offsets LF RF LH RH | Swing | Flex |
|---|---|---|---|---|---|---|
| Walk (4-beat) | 16 | 10 | 0.64 | .25 .75 0 .5 | 18 | 55 |
| Trot (diagonal) | 40 | 17 | 0.50 | 0 .5 .5 0 | 22 | 75 |
| Run/canter (3-beat) | 80 | 28 | 0.42 | .62 .38 0 .12 | 30 | 85 |
| Sprint/gallop | 140 | 46 | 0.34 | .58 .48 0 .10 | 36 | 95 |

## 2. Blend by speed
- Speed → continuous index (0 idle … 4 sprint) between anchors; a 3.5 Hz spring smooths it. Each gait weight = `max(0, 1 − |g − i|)`; blend every parameter by weight.
- **Phase advances by distance, not time:** `phase += speed / Stride · dt`. Hooves don't skate at any speed, and reversing runs the cycle backwards for free.
- Pivoting on the spot borrows the walk cycle: `phase += |yawRate| · 0.55 · turnStep`.
- Airborne: phase × 0.35 and legs tuck (front forearm −95°, hind hock +35°).
- Below walk speed, step size scales down (min 25 %) so creeping looks like small steps.

## 3. One leg
`legCycle(phase, duty)`: stance (phase < duty) sweeps swing +1 → −1 linearly with almost no flex; swing phase returns −1 → +1 with smoothstep and `flex = sin(πt)`. Spread over 4 bones: front = upper arm 75 % swing, forearm 25 % + 22 % flex, forefoot −flex, toe −45 % flex. **Hind leg folds the other way at the hock** (a comment notes it first bent backwards): thigh +, gaskin −55 % flex, hind foot +95 % flex, toe −45 %.

## 4. Body (on the root Motor6D, so a welded rider moves with it)
- Bob `cos(2π·phase·BobPerCycle)`, rock (pitch) `sin` once per cycle for run/gallop, twice for walk/trot.
- Pitch from smoothed acceleration × 0.32°, faded out near standstill (`|speed|/10`) so it settles when stopped; rump drops 2.5° when reversing; air pitch from vertical speed.
- Roll into turns: `deg(yawRate) × speed × 0.006`, max 11°, spring 2.2 Hz **damping 0.65** (slight overshoot = weight).
- Pivot for the tilt is **low in the barrel** under the body centre: pivoting at the ground swung the saddle 2 studs per stride.
- Landing: impulse on the bob and pitch springs.

## 5. Secondary layers
- Spine bends into the turn and with the rock; idle breathing 0.24 Hz.
- Neck: yaw = yaw rate × 0.32 (max 28°), spread over 4 neck bones 15/25/30/30 %; head drops 9° at speed; idle random glances every 3.5–8 s.
- Tail: travelling wave `sin(phase − i·0.55)`, amplitude grows toward the tip, **phase accumulated** (using `clock × freq` made it shake whenever speed changed); lifts with speed; random swish impulses every 4–10 s on an underdamped spring (0.25).
- Ears: random flick impulses every 1.5–5 s (spring 4 Hz, 0.4), pinned back 22° at full speed.

## 6. Plumbing
- Collect each bone's **rest CFrame in mesh space** once, and express rotation axes (Right/Up/Forward of the horse) in each bone's local space; then `CFrame.fromAxisAngle(info.R, deg)` always means "pitch in horse space". Accumulate per bone, write all at the end.
- `BindToRenderStep` at Character+1; skip and reset horses beyond 260 studs; also re-apply the root motor transform in `PreSimulation`.
- The same animator runs inside a ViewportFrame (`motor = nil`) for the skins-menu preview.

## Use for us
Mounts or big pets without authoring clips. Needs a Rigify-like rig with named leg chains.
