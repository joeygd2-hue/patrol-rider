---
tags: [reference, roblox, vfx, scripting, cutscene]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox VFX Script Patterns
> [!info] What this is
> Reusable code ideas found in open-source community packs, described generically. Settings side: [[Roblox VFX Emitter Conventions]]. Related: [[Katana Cutscene VFX Breakdown]] · [[Action Game VFX and Cutscene Research|Game VFX and cutscenes]]

## Helper libraries in the pack (worth copying ideas from)
| Library | File | What it gives |
|---|---|---|
| **ZonitoVFX** (494 lines) | a community file | EmitAll, ToggleAll, PlaySFX, CameraShake (range-gated), FovBlur, FovDepth, Distortion, BlurFrame, ColorFrame, ImpactFrame, HighlightFrame, Vignette, SpiralTrail, CreateCircle, Crater, BoatTween (extra easings + bezier) |
| **VFXHelp + BaseEffects + Flipbook + MeshFlipbook** | a community file | EmitAndRemove (auto-cleanup after max lifetime), EmitFromModel, Enable/DisableVFX, Scale particles/beams, RotateSlashParticles, FlashScreen sequences; GroundExpandV2 rock ring, CreateRockLine, GroundScorch, GroundCrack decals; texture-swap flipbooks on Decals and meshes |
| **EmitModule / ForgeVFX** (VFX Forge) | Artemis, spacething, los lobos | full attribute-driven engine: bezier, beam, mesh, shockwave ring/line/debris, lightning, camera shake, sound. See [[Katana Cutscene VFX Breakdown]] |
| **Replicator modules** | a community file | ImpactFrame, CamShake, ColorFade, Highlight, Effects; plus FastCastRedux, PartCache, RaycastHitboxV4, Zone+, CraterEffects (Styles/Presets), LightningBolt (+Sparks, Explosion), R6/R15 ragdoll |
| **LightningBolt** | a community file | beam-segment lightning with sparks and explosion |
| **MeshCreator runtime** | a community file | ReplicatedFirst Actor that rebuilds **EditableMesh** shapes from Zlib+JSON stored in a `MeshSaveFile` Configuration's attributes (custom meshes without uploading) |
| **SmartBone, WindShake, WindLines, DestroyEnvironment, SpriteSheet, AnimateFlipbook** | a community file | bone physics for hair/capes, foliage sway, ambient wind streaks, breakable map, sprite sheets in GUIs |
| Cmdr, ProfileService, Promise, Trove, GoodSignal, Janitor, ReplicaController | various | standard community libs |

## Triggering effects
- **EmitAll(parent, descendants):** for each ParticleEmitter: if `EmitCount` → `task.delay(EmitDelay, Emit(EmitCount))`; if `EmitDuration` → Enabled=true, off after the duration. (ZonitoVFX.) This is the minimum every VFX folder should support.
- **EmitAndRemove(part, cf):** clone, place, emit, then destroy after `max(Lifetime.Max + EmitDelay / TimeScale)` so nothing is cut off and nothing leaks (VFXHelp).
- **Named emit groups:** MysticSlash keeps attachments named `AttachmentLeftHorizontal1…` and emits only the group the current hit needs. Lets one model hold several slash directions.
- **Enable for a window:** Moon Slash, I-am-atomic: `Enabled=true` then `task.delay(t, false)`; then tween beam widths to 0. Simple but fine for loops (auras, charge-ups).

## Timing the move to the animation
- **Markers drive everything** (a flame-arrow move): `track.KeyframeReached` with names `Start` (flash + charge VFX + SFX), `Sound`, `Arrow` (weld arrow, ground rocks, shake, blur), `Shot` (fire projectile). Solo Showdown uses `GetMarkerReachedSignal("Hit")` to open the hitbox. Retiming the animation retimes the VFX for free.
- `task.delay` chains (one showcase: 0.17 / 0.5 / 1.0 / 1.4 / 2.06 s) work for a showcase but drift from the animation; avoid in a real game.
- Lock the player during a move: `root.Anchored = true` (showcase A) or `Humanoid.AutoRotate = false` (showcase B). Re-enable at the end and on death.

## Screen and camera effects
- **Impact frame (inverted flash):** clone a ColorCorrection with Brightness −1, Saturation −1 and flip `Contrast` between −100 and +100 every `Timing` for `Amount` cycles; add a white `Highlight` to the hit characters for the same time (ZonitoVFX.ImpactFrame). StarProjectiles does it by moving every Lighting child into a folder, enabling `IMPACT1` (0.02 s) then `IMPACT2` (0.04 s), then putting them back. MysticSlash settings: duration 0.23 s, Contrast −50, Saturation −1.
- **Range gate:** every screen effect first checks `(Camera.Position − origin).Magnitude > Range → return`, so a far-away move doesn't flash your screen.
- **FOV punch:** set FOV to e.g. 80 then tween back to 60–70 with Quad, optionally with a BlurEffect tweened to 0 (FovBlur) or DepthOfField FocusDistance 0 → 45 (FovDepth).
- **Distortion bubble:** a Glass MeshPart sphere with **Transparency 15** (a known Glass trick: above 1 it shows only the refraction; not tested by us yet), size 0.001 tweened up while Transparency tweens to 1. Cheap heat-haze / shockwave refraction.
- **Camera shake:** the classic `CameraShaker` (RenderPriority.Camera, presets) appears in 6+ files. One showcase's `ShakeScreen(pos, magnitude, roughness, tweenInfo, range)` fades by distance.
- **Vignette / colour frame / flash sequences:** ImageLabel vignette tinted and faded in/out; ColorCorrection TintColor tween; VFXHelp.FlashScreen takes a list of `{settings, stayTime}` steps (e.g. "orange" 0.05 s, "LightFlash" 0.02 s, "Dark 50%" 0.05 s).

## Cutscene camera
- **Camera part on the character:** a part (`CameraTest`) joined to the HRP with a Motor6D whose `C1` comes from a stored CFrameValue; the animation moves it; `RenderStepped` copies its CFrame to a Scriptable camera; restore Custom + Humanoid subject after (I-am-atomic). Same idea as the RedCube rig.
- Separate camera clip: one community cutscene file has `Camerea` + `CutscenePlayer1/2` (all 7.08 s, 426 keyframes) so the camera and both actors stay in sync; another has a `cutscenecamera` (4.47 s).

## Ground and world effects
- **Crater ring:** raycast down (Include = map), place N rocks on a circle (`cos/sin * radius`), copy the floor's colour/material, tween them up from inside the ground, then sink and destroy (ZonitoVFX.Crater, BaseEffects.GroundExpandV2 with baseHeight/baseLength/expandTime/destroyTime).
- **Rock line:** rocks along a path for ground-travel attacks (CreateRockLine).
- **Scorch/crack decals:** a SurfaceGui/decal on a thin part placed via surface raycast, colour tweened from hot to dark (GroundScorch, GroundCrack).
- **Spiral trail:** clone a trail part and move it on Heartbeat at `radius·sin(a), height, radius·cos(a)` with rising height (ZonitoVFX.SpiralTrail).

## Character effects
- **After-images (Ichigo flash steps):** hide the real character (all parts/decals Transparency 1), and every 0.05 s for 20 s spawn a clone made with `Players:CreateHumanoidModelFromDescriptionAsync(GetAppliedDescription(), R6)` at a random spot within 16 studs, play one of 3 short poses (0.5 s each), fade in 0.2 s, hold 0.3 s, fade out 0.2 s, emit a "voosh" puff at spawn and despawn. WalkSpeed 35 during it.
- **Highlight flash:** add a Highlight (FillTransparency 1 → 0 → 1) to show a hit or a power-up (HighlightFrame).
- **Hand props:** weld a VFX part to `Right Arm` at `CFrame.new(0,-1,0)` (a sword handle, or hand parts with a Beam between At0 and At1).
- **Sword toggle:** show the sword (Transparency 0) only during the move and emit a sheath burst when hiding it (showcase A).

## Projectiles
- Showcase style: raycast forward (range 500), `TravelTime = distance / speed`, tween the projectile linearly, then explode on `Tween.Completed` (Flame Arrow).
- Game style: **FastCastRedux + PartCache** for many bullets (projectile showcases). Hitboxes via **RaycastHitboxV4** or `GetPartBoundsInBox`.

## Networking pattern for a real game
- Client sends intent (`Combat:FireServer("Combat", "M1", info)`); server validates cooldowns/states and decides hits; server fires `ClientFX:FireClient` / all clients with `{Position, Distance}`; each client runs `ClientFX.RenderSkill(renderDistance, type, skill, ...)` only if in range, else skips. (Solo Showdown.)
- Showcase files skip this and run everything (even `TakeDamage`) on the client. **Never copy that part.**
