---
tags: [reference, vfx, roblox, skill, cutscene]
created: 2026-11-14
updated: 2026-11-14
---
# Card Skill VFX Breakdown
> [!info] What this is
> A study of a community card-skill file: a complete, **script-driven** card-magic skill (3 small cards thrown, a big card built from ~340 pieces, a swipe, a "domain" finish, then the card shatters). Unlike most packs, it needs **no EmitModule**: the whole thing is ~1,100 lines of clean Luau. Reusable tricks: [[Card Skill Techniques]]. Related: [[Roblox VFX Emitter Conventions]] · [[Roblox VFX Script Patterns]] · [[Katana Cutscene VFX Breakdown]] · [[Lightning Strike VFX Breakdown]] (same day)

## What is in the place
| Where | Contents |
|---|---|
| `Workspace.CardFX.CardFX_Demo` | `Caster` (R6 at 60,11,-80) with `AnimSaves` (4 KeyframeSequences) and `Target` (R6 at 90,11,-80). Both HRPs anchored. |
| `ReplicatedStorage.CardFX.VFX` | `SmallCard.Card_Small`, `BigCard.Card_Big` (with a `Charge` part), `Swipe` (`Slash` model, `Impact` part, `Mesh` part), `FinalHit` (`Impact`, `GlowingTrails`, `Domain`) |
| `ReplicatedStorage.CardFX.Card_Big_Fractured` | The big card built from loose bricks: Back 80 Tri wedges, Pattern 135 Diamonds, Frame (30 Outer, 26 InnerLine, 4 corners × 4 CornerArc + CornerStar), Star folder (~16 parts + 32 wedges), `Root` 3 × 4.5 × 0.03 |
| `ReplicatedStorage.CardSkill` (Module) | The skill. Children: `Utility` (+ `Randomizer`, `ParticleEmitter` merged into it), `BigCard` (class) |
| `StarterPlayerScripts.CardDemo` | Demo loop + cinematic camera |
| `Lighting` | ShadowMap, Ambient #464646, Brightness 0.29 (dark so glow reads), Atmosphere density 0.3, **Bloom 0.35 / Size 56 / Threshold 0.8** |

- Counts: 120 ParticleEmitters, 27 Beams, 9 Trails, 2 PointLights, 10 MeshParts, 4 KeyframeSequences, 5 ModuleScripts + 1 LocalScript.
- **Client-only.** No RemoteEvents, no damage, no server script. Everything runs in the `CardDemo` LocalScript. To ship it you need a server trigger and replicate the VFX to all clients.
- Animations play through `KeyframeSequenceProvider:RegisterKeyframeSequence`, so they **only work in Studio** (see [[Roblox File and Studio Tricks]]). Publish the 4 sequences for a live game.

## The card models
- **Card_Small / Card_Big:** a Neon `Back` part (#2C5CC4, Transparency 0.1; small 1.6 × 2.4, big 3 × 4.5) + 5 MeshParts: `Frame` (mesh <id>), `PatternFront/PatternBack` (<id>), `Emblem/EmblemBack` (<id>).
- On `Back`: `Center` attachment (PointLight #3A93FF, Brightness 2, Range 5 / 8, plus a looping `glow` emitter), `Trail1`/`Trail2` attachments 1.84 studs left/right (4 trails: base, thinline, thinline1, dots), looping `gold` + `blue` sparkles. Small card also has `Spawn` and `Hit` burst attachments.
- **Fractured card:** all pieces anchored, CanCollide off, CastShadow off. Colours: Tri #2C5CC4 Neon, Diamond #10163E SmoothPlastic, frame #9E9E9E Neon.

## Timeline of one cast (measured from the code)
| Time (s) | Clip | What happens |
|---|---|---|
| 0.00 | **Snap** (0.80 s) | Caster idles into a finger snap |
| 0.47 | | 3 small cards pop in 0.07 s apart, 2.6 studs apart, 4.5 up and 3.2 in front of the root; scale 0.02 → 1 with OutBack over 0.35 s, spin 3π (OutCubic, 0.6 s), bob ±0.15 and sway ±8° while waiting |
| 0.77 | **Shove** (0.75 s) | Torso lunges forward |
| 1.00 | | Cards launch in order slot 3, 1, 2 at +0 / +0.25 / +0.5 s; flight 0.80 / 0.77 / 0.73 s |
| ≈1.8–2.2 | | Each card hits: `Hit` burst + 0.25 s camera shake, card goes invisible, destroyed after 1.5 s |
| 1.49 | **Charge** (1.20 s) | Big card assembles from bricks 4.5 studs in front of the caster (bottom row first), `Charge` emitters loop around it |
| 2.66 | **Swipe** (1.35 s) | |
| 2.76 | | Beam slash sweeps, wind beams + mesh fly back, big card thrown (0.43 s flight) |
| 3.19 | | Big card hits: shake, **6 spiral trails**, **Domain** (beams + moon symbols), final **Impact**. Card rises to 2.5 studs above the target, turns to face the camera, grows ×1.35 |
| 6.19 | | Card **dissolves** (1.69 s): pieces turn Neon, drift up/right, spin, shrink, fade, top row first; star pieces break at 0.6 s |
| ≈7.9 | | Everything cleared |
- The skill function returns after the Swipe clip (≈4 s); the demo then waits 5.5 s and casts again.
- Each clip is started at `previous.Length − 0.03` with fade time 0, and the **last pose of each clip equals the first pose of the next** (checked: Shove end = Charge start, Charge end = Swipe start). That is how four short clips chain without a pop.

## Animations (R6, all Linear keys, Action priority)
| Clip | Length | Keyframes | Key moment |
|---|---|---|---|
| CardSkill_1_Snap | 0.80 | 8 | right arm swings up (Z 73° at 0.167) for the snap |
| CardSkill_2_Shove | 0.75 | 7 | wind-up 0.10–0.13 (torso up, arm high 165°), lunge 0.20–0.30 (torso down −0.48, forward), hold to 0.75 |
| CardSkill_3_Charge | 1.20 | 8 | arm draws back 0.21–0.51, fast arm whip at 1.05–1.20 (keys 0.04 s apart) |
| CardSkill_4_Swipe | 1.35 | 12 | big swipe 0.10–0.30 (arm 99° → 85°, torso twist +47° → −42°), hold to 0.77, recover to 1.13, neutral at 1.35 |
- Keys every 0.033 s around the fast parts: baked from an animation editor, not hand-placed.

## Effect layers and their settings
**Palette:** blue #2382FF / #2067FF / #1D6CFF, violet #5F20FF / #670FFF / #9E3CFF, and an **orange accent** #FF8A2A / #FFA74E (complementary pop on every hit). White `chromatic` and `wind` sheets on top.

### Small card hit (`Card_Small.Back.Hit`, all burst emitters)
- `impact` orange flipbook (Grid4x4, life 0.15, Size to 10.6) + a **black copy** (Brightness 0, ZOffset +0.1, smaller) layered right above it. The black copy gives the "ink" outline look.
- `star` blue flipbook + black copy (same trick), `shockwave`/`shockwave1` blue and violet rings (life 0.15–0.4), `glow` orange (life 0.1, Size 15.9), `glow1` violet, `halftone` violet dot screen (life 0.5, Size 23.9), white `chromatic` (Size 9.45), 10 blue `ember` sparks (Speed 10–20, Drag 7, RotSpeed ±200).
- All ZOffset 2–4 so the hit draws in front of the card.

### Big card charge (`Card_Big.Charge`, a 15-stud invisible part)
- Looping while the card forms: `charge`/`charge1` blue and violet bursts (Rate 2–10, life 0.2–0.3), white `wind`/`wind1` (Size 15.9), `chromatic`, `halftone`, and `blue`/`gold` flipbook sparks with **Brightness 30**.

### Swipe
- **Beam slash** (`Slash.Main.BeamSlash`): 5 beams between `Start` (z +3.7) and `Finish` (z −3.7) with **CurveSize0 −4.97 / CurveSize1 +4.97** (a half-circle arc). Width0 0 → Width1 0.6–2.2 so it tapers. Transparency 1 until 0.52 along the beam, so only the back half shows = a crescent. Layers: Highlight #2A7CFF (LE 1, Z 0.2), Base #AC37FF → #1C64FF (Brightness 10), two Dark #723AFF (Z −0.1 / −0.2), black Overlay. The script **rotates the attachment** from 78.7° to −120° in 0.2 s (Cubic Out), then shrinks the widths to 0 over 0.08 s.
- `ParticleSlash`: 5 VelocityPerpendicular flipbook slashes (fixed Rotation 120–145°, life 0.2–0.25, Grid4x4/8x8) in violet, blue, orange, dark.
- 4 `FX` parts round the caster: blue/violet `debris` (VelocityParallel, Acceleration +5 X) and blue/gold sparks, LockedToPart.
- **Wind:** `Impact` part with 2 left + 2 right grey beams (Width1 20 / 40, CurveSize ±5 / ±10) that fan out 5.1 sideways and 9.1 back. Their TextureSpeed drops 2 → 0.5 and they fade (Cubic In) over 0.4 s. A neon `Mesh` (SpecialMesh <id>, Transparency 0.7) slides 5 studs backward and rolls −100°.
- Burst on the same `Impact`: `shardsimpact` (10 shards, Speed 40–100, Grid2x2), 2 ground `smoke` attachments (Brightness 0.05, so near-black puffs).

### Final hit
- **Impact** (`FinalHit.Impact`): same layer kit as the small hit but bigger (glow 34.6, wind 31.8) and longer: `glow1`, `halftone`, `chromatic1` and `light` beams last **3–3.5 s**, so the hit lingers under the domain. 20 blue + 20 violet `ember` rising (Acceleration +20 Y), pink `flares` #FF4A98, flying blue/violet `card` particles (VelocityParallel). The script adds **ZOffset +4** to every emitter at spawn.
- **Domain:** 4 orange arc beams (#FF8C2E, CurveSize ±7) in a cross, 2 blue `Main` ray beams, 12 light-ray beams (6 pairs, wide + thin, blue → violet, fading upward) from a ring of 6 `Start` attachments to 6 `End` attachments higher up. Ground decals: `Lines` orange (life 4.1), `Moon` + `Moonsymbol` (life 3.9–4.1), `star` (Brightness 15), looping `shine`. Fades out over 0.3 s at (longest lifetime − 0.7).
- **GlowingTrails ×6:** a carrier part with one Trail (#1D6CFF → #9E3CFF, width 3 studs between Start/End attachments) + sparkle emitters, flown on a random rising spiral (radius 5–8 → ×0.45–1.2, height −2.8 → 3.5–8, 1–2 turns, 2–3.4 s, ±18° tilt). Two go clockwise, two anticlockwise, the rest random.

## Emitter conventions in this file
- **Bursts are `Enabled = true` with `Rate = 0`** and an `EmitCount` attribute (97 emitters have Rate 0). Loops have Rate > 0 and get toggled by script (`_setLooping` = every emitter with Rate > 0).
- Only `EmitCount` is used (no `EmitDelay` set anywhere, though the helper reads `EmitDelay` and `EmitDuration`).
- LightInfluence 0 everywhere. Orientation: 80 FacingCamera, 26 VelocityPerpendicular, 12 VelocityParallel. Flipbooks: 43 Grid4x4, 3 Grid8x8, 1 Grid2x2.
- Commonest textures (count): impact <id> (8), debris <id> (8), sparkle <id> (gold/blue/ember, 15), glow <id> (10), star <id> (6), halftone <id> (5), card <id> (4). Trail textures: base <id>, dots <id>, thinline <id> / <id>. Slash beam <id>, light rays <id>.

## Demo camera
- `RenderStep` at `Camera + 1`: Scriptable camera, **FOV 30** (long lens, flat anime look), 3 angles; **V** cycles angles, **C** toggles back to the normal camera. Shake runs at `Camera + 2` so it adds on top.

## Worth reusing
- The whole skill is a good template for a "summon and throw" move: chained clips, one module per complex object, and plain-Luau easing (no tween objects for moving models).
- Hit and impact kits (impact + black copy, glow, halftone, chromatic, rings, embers) can be lifted as-is for any blue/violet hit.
- Full list of the code tricks: [[Card Skill Techniques]].
