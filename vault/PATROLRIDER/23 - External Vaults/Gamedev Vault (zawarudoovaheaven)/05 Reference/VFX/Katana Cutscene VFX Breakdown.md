---
tags: [reference, vfx, cutscene, roblox]
created: 2026-11-13
updated: 2026-11-13
---
# Katana Cutscene VFX Breakdown

## How the original works
- **Trigger:** a LocalScript in StarterCharacterScripts (`cutscene`), key **E**. It plays the `player` animation and clones `ReplicatedStorage.Cam` (a camera rig) to the HRP × `CFrame.new(0,-2.5,0)`. The camera is set to Scriptable, and every RenderStepped it copies `Cam.CamPart.CFrame`. Then it plays the `cam` animation on the rig's AnimationController.
- **Camera rig:** anchored `RootPart`, with Motor6Ds to `CamPart` and `FovPart`. Animate CamPart in the Animation Editor = a camera move. FovPart/FieldOfView exist but aren't used.
- **The shared file is stripped:** both Animation objects have **empty AnimationIds**, there are **no KeyframeMarkers**, and the script `require`s EmitModule but never calls it. The creator most likely fired the effects by hand while recording.
- **Animations:** KeyframeSequences in `AnimSaves`. Cam `dafadsf` is 3.77s. Character (`Chewy_Good`) `dafadsf` is 5.0s and **R6** (poses: Torso, Left/Right Arm/Leg, Head).
- **Katana:** the `Katana_Of_Deflection` model, joined by a Motor6D `Main` in the Right Arm. It is not animated, so it moves with the arm.

## EmitModule (zilibobi, "VFX Forge")
- API: `Emit.init()` once, then `Emit.emit(instance)`. Works on a Part/Model with ParticleEmitters, Beams, Trails or mesh-flipbook children.
- Effects: particle, beam, bezier, mesh, shockwave_ring, shockwave_line, shockwave_debris, spin, tween_property, screen, camera_shake.
- Each effect is configured by attributes on the part, e.g. `Scale_Start`, `Scale_End`, `SpeedOverride`, `SpinRotation`, `Enabled`.
- Helpers: Oklab colour lerp, ObjectCache, Promise, Shake.
- **License VFX-DL:** OK in your own Roblox games, including paid ones. Derivative versions must keep the same license. Not allowed inside plugins or tools.

## The effect parts (ReplicatedStorage.VFX)
| Part | Contents | On screen |
|---|---|---|
| Boost | 10 emitters, 2 beams | yellow-orange pillar burst on the jump |
| ground | 19 emitters, glow meshes | ring of red rectangles plus cubes on landing |
| ground0 | 14 emitters | glowing floor tiles |
| step | 6 emitters | small step burst |
| slash | 24 emitters | red crescent swirl |
| impact | 27 emitters | 4-point star flash |
| mfb1 / mfb2 | mesh flipbooks (decal + SpecialMesh) | red spiral cylinder / hexagon tunnel |
| cube2 | 2 MeshParts | wireframe cube shapes |

227 emitters in total, 12 beams, about 50 custom textures. The glow mostly comes from Lighting: Bloom, Blur, ColorCorrection, DepthOfField, SunRays and Atmosphere.

## Video timeline (10.1s, 60fps = the same move twice)
0.5 Boost → 1.5 ground burst → 2.5 tiles, swing → 3.5 star flash plus swirl → 5.0 the sky changes from **purple day to night** → the same beats repeat with the spiral cylinder and hexagon tunnel → 8.5 flash → fade.

## Rebuild
- `StarterCharacterScripts.RedCubeCutscene`. Its `TIMELINE`: 0.45 Boost and mfb1 · 1.05 ground · 1.60 step · 2.20 ground0 · 2.75 mfb2 · 3.05 impact · 3.25 slash.
- Each VFX part has an **`Offset` attribute** (CFrame relative to the original character's HRP), so clones spawn where the creator placed them.
- Animations are registered at runtime with `KeyframeSequenceProvider` (Studio only). The `PLAYER_ANIM_ID` / `CAM_ANIM_ID` constants are there for published IDs.
- `ServerScriptService.R6AvatarLoader` gives each player an R6 version of their own avatar, with the katana. Fallback rig: `ServerStorage.RedCubeFallbackRig`.
- The creator's leftovers are in `ServerStorage.RedCubeLeftovers` (Meshflipbooks, bblablabla). Nothing references them.

## Lessons for our own VFX
- **VFX parts must be non-physical:** CanCollide, CanTouch and CanQuery all off, Massless, and the root anchored. The creator's 10×10 slabs threw the player.
- **Freeze the player during a cutscene:** anchor the HRP and save its CFrame. At the end: `track:Stop(0)` → wait one Heartbeat → restore the CFrame → zero the velocity → unanchor. Otherwise physics shoves the posed rig.
- **Body length is not camera length:** hand the camera back when the cam track ends, but keep the body anchored until its own track ends.
- **Camera rig pattern:** a Model with an anchored root and Motor6D to CamPart, animated in the Animation Editor, with RenderStepped copying it to the camera. Simple, and editable by eye.
