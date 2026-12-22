---
tags: [reference, vfx, weapon, roblox]
created: 2026-11-14
updated: 2026-11-14
---
# Gunshot VFX Breakdown
> [!info] What this is
> A study of a community gun-VFX file (526 KB). It holds a "Gun man" rig and rifles, plus a **`gunshots`** folder: 5 copies of one shot effect, one per musket. Studied with Lune (tree dump) and in Studio (emitted in Edit, frozen captures). Related: [[VFX Guide]] · Gremmy Gun Burst Reference · a cutscene VFX pass

## What's in the file
- **`gunshots`**: parts `1`–`5`. Each is a 0.1-stud anchor placed at one muzzle in the firing pose: shot 1 at Gun5, shot 2 at Gun4, shot 3 at Gun3, shot 4 at Gun2, shot 5 at Gun1. Each part's LookVector points back at the shooter, so the effect runs along **local +Z** (forward, out of the barrel).
- **`Gun man`**: R6 rig, 5 rifles welded to HumanoidRootPart, made in the **Eclipse** animator plugin (FPS 60, timeline end 274).
- 4 KeyframeSequences, all 4.517 s with the same 255 keys: `Rifle shot`, `Rifle Shot`, `Rifle Shot+vfx`, and the raw Eclipse save, which has IK poses. There are **no KeyframeMarkers**, so the VFX timing has to be wired by hand.
- The effect was authored with a particle plugin. You can tell from the attributes: `EmitDelay`/`EmitCount` on emitters, and `Qwinkle`, `IsEmitter`, `PartIcleProperties` configs on beams and mesh-flipbook parts. Those beams, mesh-flipbook decals and the `LIGHT` lightning only play through that plugin's runtime. The plain ParticleEmitters work with `:Emit()`.

## Volley timing (gun recoil spikes, measured per frame)
| Frame (60 fps) | Gun | Shot part |
|---|---|---|
| 0–105 | guns swing out and line up | |
| 105–157 | aim hold | |
| **159** | Gun5 | 1 |
| **166** | Gun4 | 2 |
| **174** | Gun3 | 3 |
| **184** | Gun2 | 4 |
| **194** | Gun1 | 5 |
| 194–240 | settle | |

The gaps grow 7 → 8 → 10 → 10 frames: a fast first pair, then the volley slows, so the last shot lands as the payoff.

## One shot, layer by layer (offsets from the trigger)
The crosshair layers have no delay; everything else waits 0.25–0.33 s. So **fire the effect ~15 frames before the recoil frame**.

| t (s) | Layer | Where | Look |
|---|---|---|---|
| 0 | `Cross Target`, `Crosshair7`, `Star116` | muzzle | **Aim telegraph:** reticle sprites pop to 3.2 and spin at 160°/s, gone by 0.45 s |
| 0.25 | `Impact95` (1.5 s), `Circle Halftone`, `Impact6` ×3, `Circular Smack` ×2 | muzzle | Muzzle shock: flipbook rings up to 9.6, VelocityPerpendicular discs, halftone dots |
| 0.25 | `Wind6`, `Wind39`, `Impact70` | muzzle | Pale wind rings (transparency 0.7–0.9), 0.4–0.7 s |
| 0.27 | `Style Smoke 19` ×6, `Star142` ×6 | muzzle | Pink smoke flipbook + sparks, speed 5–25, drag 4, with a squash wobble at the end of life |
| 0.27–0.33 | `Stylized Smoke34` ×6, `Star102` ×5 | `long` part (6-stud box along the path) | Smoke and stars along the bullet line |
| 0.30 | `Flare134New` | muzzle | **Huge flash: 8.42 studs, 0.06 s**, LightEmission -1 |
| 0.30 | `Chromatic Mirrored Shockwave` | muzzle | Chromatic ring, 0.2 s |
| 0.30 | `Fire19`, `Lightning1` ×2 | 2.5 studs out | VelocityParallel flame and lightning streaks, Brightness 15 |
| 0.30 | `LIGHT` (plugin) | muzzle | 3 lightning bolts, 7 long, 0.18 s, Highlight on the bolt part |
| 0.30 | `decal` ×2 (plugin) | muzzle | 16-frame mesh flipbooks (`27`, `23-2`) on mesh <id> |
| 0.32 | Beams `Slight specs`, `Thin Energy`, `Erased swirl` (0.6 s) | start → end (6 studs) | Bullet trail: width swells 0 → 2 → 0, transparency 1 → 0 → 1 |
| 0.60 | Beam `Full wind 2` (1 s) | start → end | Lingering wind trail |

**Palette:** hot pink (255, 65, 166) fading to violet (189, 82, 255) on almost every layer. The smoke is pink (255, 97, 239), the wind is white, the beams are pink (255, 107, 235) and violet (171, 103, 255). Brightness is ~9.4 on every emitter.

**Key texture ids:** Impact95 <id>, Flare134New <id>, Circle Halftone <id>, Impact6 <id>, Circular Smack <id>, Chromatic Shockwave <id>, Cross Target <id>, Crosshair7 <id>, Style Smoke 19 <id>, Fire19 <id>, Lightning1 <id>. Beams: <id>, <id>, <id>, <id>.

## What reads well
1. **The telegraph comes before the hit.** A spinning reticle at the muzzle 0.25 s before the blast gives every one of the 5 shots its own anticipation beat. Steal this for any ranged move.
2. **One-shot stacking:** every layer is `Emit`-based with a small delay table. There are no loops, so 5 copies cost nothing until fired.
3. **Two-tone palette with a white wind layer.** Pink → violet on everything, and the pale wind rings carry the shape.
4. **Smoke and stars along the path** (the `long` part box) make the bullet line read even without the plugin beams.

## Problems (seen in the frozen captures)
- **Over the shoulder it is a pink wall.** The 8.4-stud flare, the 9.6-stud rings and the 3.2 reticles fill the whole frame from behind the shooter. From the side it reads fine. The fix is the same as the a cutscene VFX pass close-up lesson: cap sprite sizes to the camera, or skip the flare on close cameras.
- **Only one hue.** With no dark layer, five shots in a row turn into one pink haze. Add a navy/violet-black ring or ink to get three tones ([[VFX Guide]]).
- **Plugin lock-in:** without that particle plugin's runtime, the beams, mesh flipbooks and `LIGHT` bolts do nothing. To reuse it, rebuild the trail as a plain Beam between `start` and `end` (as done in the preview) and the bolts with our own `bolt()`.

## Reuse recipe
Per gun, at frame `f` (recoil):
1. At `f - 15`: put the shot anchor at the muzzle with `CFrame.lookAt(muzzle, muzzle - aimDir)` (local +Z = forward). Emit every ParticleEmitter after its `EmitDelay` with its `EmitCount`.
2. At `f - 1`: wire a Beam from `start` to `end`, width 0 → 2 → 0 over 0.6 s.
3. At `f`: hit-stop 2–3 frames on the last shot only, and a small shake after it.
