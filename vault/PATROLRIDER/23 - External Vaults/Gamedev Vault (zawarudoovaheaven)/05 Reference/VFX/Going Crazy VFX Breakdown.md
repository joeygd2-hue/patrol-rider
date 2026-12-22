---
tags: [reference, roblox, vfx, cutscene, breakdown]
created: 2026-11-13
updated: 2026-11-13
---
# Going Crazy VFX Breakdown

## What's in the file
| Where | What |
|---|---|
| `Workspace.Baseplate` | Default template floor: 2048×16×2048 at Y -8, Plastic, colour (91,91,91), `Texture` <id> (black, 8×8 studs, 0.8 transparency). |
| `Workspace.R6` | Plain R6 rig with Eclipse attributes. Effect emitters are parented into its parts (see below). |
| `Workspace.first` | Invisible, unanchored 6×4×5 part at (-1.6, 2.2, -5). Holds the first-hit "WHAT" burst. |
| `Workspace.Chargeup` | Invisible 26×24×28 part at (-1.5, 9.3, -5). Holds the big charge/explosion burst. |
| `Workspace.Eclipse Cameras` | 4 camera rigs (`CamPart` + `FovPart`). FovPart pose Y stores FOV − 70. Can be deleted; Eclipse rebuilds them. |
| `ReplicatedStorage.Part_Icles` | The runtime emitter engine (69 modules, ~20k lines). Readable source. |
| `ReplicatedStorage.VFXForge.Effects.SDK` | Generated typings for VFX Forge custom effects (knobs, curves, mods). |
| `ServerStorage.Part_IclesV2` (+ `_OLD_v40.2`) | The **editor plugin** copy. Its scripts are **obfuscated** (`loadstring` packed) and early-return when the game is running. **Never import or run these.** |
| `ServerStorage.Eclipse Animator Saves` | 5 projects + backups + recovery, 65 KeyframeSequences, camera bakes, event docs. Keyframe data is zstd/base64 in StringValue chunks (`json-chunks-v1`). |
| `ServerStorage.LunarSoundSaves` | Empty (no sound was authored). |

## Lighting (the "map")
- TimeOfDay 14:30, latitude 0, Brightness 3, Ambient/OutdoorAmbient 70 grey, **LightingStyle Soft**, PrioritizeLightingQuality on, ShadowSoftness 0.2, no fog.
- Sky: default Roblox sky (Bk/Ft/Lf/Rt <id>, Dn <id>, Up <id>, sun <id>, moon <id>), StarCount 3000, sun/moon size 11.
- Atmosphere Density 0.3, Offset 0.25, Color 199 grey, Decay (106,112,125). Bloom 1 / 24 / 2. SunRays 0.01 / 0.1. DepthOfField present but **off**.
- Terrain is empty. Water set to 12,84,92 / 0.3 transparency.

## Timeline (Eclipse Project, 60 FPS)
Events are Eclipse event folders whose `CodeBegin` runs `Part_Icles:Activate()` then `Part_Icles:AbsoluteEmit(target)`.
| Frame | Time | Fires | Looks like (video) |
|---|---|---|---|
| 0 | 0.00 s | `R6.Head.BEAMS` | Red glowing eyes + small red streaks off the face. |
| 27 | 0.45 s | `workspace.first` | Speed lines, red "WHAT" / laughing-text sprites, pixel circle shockwave. |
| 107 | 1.78 s | `workspace.R6` (every body emitter) | Body flashes black with red rim; big impact sprites, lightning, red glow. |
| 108 | 1.80 s | `workspace.Chargeup` | Huge red explosion: star glitches, ground rings, fire sparks, point light. |
- Projects run 270 frames (4.5 s); Project (5) runs 390 (6.5 s). Eclipse **effect objects**: a black `Screen Cover` and a black `Vignette` (AlwaysOnTop). These cause the full-black cut frames in the video between beats.

## Emitter recipe (the look)
- **Two-tone layering:** almost every emitter exists twice: a **red** copy (≈255,45-75,45-75) at ZOffset 0 and a **black** copy at ZOffset -0.1 to -0.2. The black copy sits behind and reads as an ink outline/shadow. This is the core of the style.
- **Very short lives:** impacts 0.1-0.4 s, sprites 0.05-0.1 s, glows 1 s. Everything is a one-frame-to-a-few-frames smear; no lingering smoke.
- **Brightness 10-25** with LightEmission 0, or **negative LightEmission** (-2 to -25) on speed lines and text, which keeps them solid instead of washing out additively.
- **Orientation:** VelocityPerpendicular for flat ground rings and shockwaves; VelocityParallel for streaks, speed lines and stars; FacingCamera for text and flashes.
- **Flipbooks:** mostly Custom/OneShot at 16 FPS (some 25, 32, 64), a few Grid4x4. Squash goes negative over life on text and speed lines (-0.11 to -3) to stretch them.
- **Sizes:** body impacts grow fast to 20-55 studs with an ease-out curve; ground rings up to 66.
- Part_Icles attributes on each emitter: `EmitCount=1`, `EmitDelay` (0 or 0.05), `EmitDuration` 1-2, `TimeScale_Duration` 0.1, plus `Size_Curve` / `Transparency_Curve` blobs.
- Body emitter `bllblblbasd` sits in every limb (red at Brightness 125 + a black copy) to make the whole rig flash.

## Part_Icles API (ReplicatedStorage.Part_Icles)
- `:Activate()` once (connects Heartbeat). Emits before this do nothing and warn.
- `:Emit(item)` one item; `:AbsoluteEmit(item)` item + all descendants, returns total duration (use with `Part_Icles.await(n)`).
- `:AbsoluteEmitAt(item, originCF, opts)` spawns from a CFrame; returns a per-play handle (`:Disable`, `:SoftDisable`, `:SetTimescale`, `:IsAlive`).
- `:Enable/:Disable/:SoftDisable`, `:AbsoluteEnable/:AbsoluteDisable`, `:SetTimescale(item, scale, dur)`, `:Preload(root)` to pin textures before a cast.
- Cap: 1000 live particles. Has sub-modules for lightning, rocks, rope, camera shake, screen/image emits, highlights, point lights, trails.
- Compare with VFX Forge's `EmitModule` in [[Katana Cutscene VFX Breakdown]]: same idea (attribute-driven bursts), different engine.

## How to reuse it
1. Copy `ReplicatedStorage.Part_Icles` and the three effect holders (`first`, `Chargeup`, the emitters inside `R6`) into a place.
2. On the client: `local P = require(RS.Part_Icles) P:Activate()`, then fire `AbsoluteEmit` at the frame times above (or on animation markers).
3. Weld `first`/`Chargeup` to the caster's root part (they're unanchored in the file), or use `AbsoluteEmitAt(holder, hrp.CFrame)`.
4. The R6 animation is only in the Eclipse saves (no published ID). Export it from Eclipse, or register a KeyframeSequence for Studio-only tests ([[Roblox File and Studio Tricks]]).

## Takeaways
- Red + black ink pairs, sub-0.4 s lifetimes and black screen-cover cuts are what make it feel "crazy". Copy this two-layer trick for any anime impact.
- Eclipse Animator stores everything (keyframes, camera, events) as attribute-tagged folders in ServerStorage; event code is just a string run at a frame.
- Treat obfuscated plugin copies found in place files as untrusted.
