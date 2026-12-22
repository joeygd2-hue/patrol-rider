---
tags: [reference, animation, craft, practice]
created: 2026-11-13
updated: 2026-11-13
---
# Cat Animation Craft
> [!info] Why this exists

## The big finding: it's waves, not poses
- **CatIdle: every animated channel is one pure sine per loop (fit 100%).** No second harmonic at all. The whole clip is:
  `value(t) = mean + amp · cos(2π · (t/T − phase))`, with T = 2.667 s.
- **CatRun: still ~85-100% sine**, but the body uses **two** frequencies:
  - **Side-to-side at 1× per loop** (torso roll, head roll, tail swing, leg swing).
  - **Up-down at 2× per loop** (torso bob, torso pitch, head nod, tail lift, ear flop): one bounce per footfall.
- So the craft is in **choosing mean, amplitude and phase per joint**, not in drawing key poses. This is easy to author in code, and it's the cheapest way for the assistant to produce good-looking motion.

## The numbers that make it look alive
### 1. Offset everything (no two parts peak together)
Idle peak times as % of the loop: torso height 12% → torso forward 24% → torso roll 26% → torso pitch 48% → head turn 63% → head roll 75% → head nod 93%. The body moves first and the head finishes last: **head overlaps the body by ~⅓–½ cycle**.

### 2. Follow-through down a chain = fixed lag + growing amplitude
| Clip | Lag per tail link | Amplitude base → tip |
|---|---|---|
| Idle (rx and rz) | ~4% of loop (≈0.1 s) | 4° → 13° (keeps growing) |
| Run (sideways) | ~4-8% of loop (≈0.03-0.05 s) | 25° → 30° at the middle → 16° at the tip |
- Idle tail rx and rz have the same size and are **¼ cycle apart**, so the tail tip draws a **slow circle (a lazy swirl)**, not a flat wag. Cheap trick, looks very organic.
- In the run, amplitude peaks mid-tail and falls toward the tip, and the tip gets less sine-like (80% fit): more whip and drag at the end.
- Run tail lift (2× bounce) lags the torso bob too: torso 27% → TailRoot 36% → Tail2 45% …

### 3. Counter-motion keeps the head stable
Run: torso roll ±27° at 50%, head roll ±22° at 99%, so the **head is exactly opposite the torso** and the eyes stay roughly level. The head also pitches down ~24° on average to look forward from a body pitched 43° forward.

### 4. Small sizes for idle, big for run
| | Idle | Run |
|---|---|---|
| Torso bob | 0.17 studs | 0.14 studs, but 2× per loop |
| Torso roll | ±7° | ±27° |
| Head | ±9-15° | ±22° roll, ±9° nod |
| Legs | ±8-12°, one leg lifts 0.3 | ±70° swing, 0.7-0.9 studs travel |
| Ears | ±16°, both together | ±16° flop at 2×, ±15° sideways at 1× |
| Loop | 2.667 s | 0.667 s |

### 5. Run structure
- Legs: left and right lifts are **half a loop apart** (46% vs 96%).
- Second half of the run is the mirror of the first (left↔right, signs flipped): key half the stride only.
- Arms act as front legs: pitched +45° and only small sway (±10° yaw): the hind legs do the work.
- Base pose carries the character: torso pitched 43°, head -24°. The waves ride on top of a strong, held pose.

### 6. Loop hygiene
- Last frame == first frame. Baked at 45 fps (idle) and 60 fps (run), Linear easing between frames (the smoothness comes from the dense sine samples, not from easing styles).
- HumanoidRootPart is never animated; Tail15 (tip) is never animated.

## Recipe for the assistant: author a clip from waves
1. **Pick the base pose** (mean values). Make it readable alone: a held silhouette with a clear line of action.
2. **Pick the loop length**: idle 2-3 s, walk ~1 s, run 0.6-0.7 s.
3. For each joint list `{channel, amp, phase, harmonic}`: body 1×, bounce 2× for gaits.
4. **Order the phases**: hips/torso → chest → head → ears/tail tip. Stagger 5-15% between body parts, 4% per chain link.
5. **Ramp chain amplitude** toward the tip (idle) or peak mid-chain (fast motion).
6. Add **one asymmetric accent** (idle: right leg lifts 0.3 studs and head turns 18° once per loop) so it doesn't look mechanical.
7. Bake to a KeyframeSequence at 30-60 fps, Linear, first = last. Preview with `RegisterKeyframeSequence` in Studio ([[Roblox File and Studio Tricks]]).
8. Check: is anything peaking at the same time as something else? Does the head stay readable? Is the loop seam invisible?

## Practice drills (in order)
1. **Rebuild CatIdle from the table above** (only means, amps, phases) and compare against the original frame by frame. Target: looks the same in Studio side by side.
2. **CatWalk** for the same rig: 1.0 s loop, quadruped, between idle and run sizes.
3. **CatJump / pounce**: not a loop: anticipation squash, launch, airborne tail trail, landing settle. Needs easing, not just sines.
4. **R15 version** of the idle swirl tail for a non-cat rig (for example tentacles or a long cape).
5. Score each attempt and log what went wrong here, so the next attempt starts higher.

## Practice log
- (none yet)
