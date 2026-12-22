---
tags: [reference, vfx, roblox, katana]
created: 2026-11-13
updated: 2026-11-13
---
# Katana Slash VFX Breakdown

## What the file contains
- An R6 `Rig` (ClassicTORSOWoman meshes), a `Katana` model (WeaponHold Motor6D to Right Arm) and a `Sheathe`.
- **There is no animation and no script.** `AnimSaves` is an empty ObjectValue, so the file is VFX only.
- Every emitter is `Enabled=false` and has **EmitModule attributes**: `EmitCount`, `EmitDelay`, `EmitDuration`, `TimeScale_*`. They are made to be fired with `Emit.emit()` (VFX Forge, see [[Katana Cutscene VFX Breakdown]]).

## Effect layout (104 instances)
| Where | Contents |
|---|---|
| `HRP.Slash` attachment, at (0,-1,0) and roll 75° | 16 emitters: black, grad, Big, glow, ss, instant, Stylized Fire Slash, Slash, specs. This is the tilted crescent around the waist. |
| `Slash.Floor` attachment (**nested in Slash**, roll -75°, so it ends up level at the feet, about y -3.55) | Ground dust: Dust2-4, 2, 3, DUUUST1 |
| `Floor.Extra` Part, 1×1×25, anchored, invisible | dust spec, rocks, sparks, smoke, along a 25-stud strip |
| `Extra.Cut` attachment | crater ×3 (2-second ground decal) and `really bright1` flash; `emmitable=true` attribute |

## Rebuild notes
- **Nested attachments get flattened.** I moved Floor onto the anchor part with `CFrame = Slash.CFrame * Floor.CFrame`, the same world spot as before.
- **The creator's Extra offset was odd:** about 7 studs right and 3 behind the rig, rotated -150°. I put it 8 studs **in front** of the player along their facing (`Offset` attribute = `CFrame.new(0,-3.25,-8)`). Change that attribute if you want the old spot.
- The kit is `ReplicatedStorage.SlashKit`. It holds `Anchor` (a non-physical part with the Slash and Floor attachments), `Extra`, and `SwingR6`, a hand-made 0.95s diagonal cut (v2):
  - 0.18 wind-up: body twisted right, blade cocked over the right shoulder.
  - 0.27 contact: blade flat through the middle, right foot steps in, VFX fires.
  - 0.36 follow-through: blade low by the left hip.
  - Hold until 0.60, then recover to 0.95.

## R6 pose axes (measured, Pose.CFrame = Motor6D.Transform)
| Joint | X+ | Z+ |
|---|---|---|
| Torso (RootJoint) | lean forward | **twist left** (so a right wind-up is Z−) |
| Right/Left Arm (shoulder) | swing across the body (X− raises out sideways) | raise forward/up |
| Right/Left Leg (hip) | n/a | leg forward |
| Head (Neck) | n/a | turn left |
- The katana grip points the blade along the arm's −Z. With the arm hanging the blade points forward; with the arm raised forward it points up.
- `PoseEasingStyle` only has Linear, Constant, Elastic, Cubic, Bounce and CubicV2 (no Quad/Sine). A key's easing controls the segment **leaving** that key.
- **Pose-check loop:** in Play, register a client-built KeyframeSequence, `Play`, `AdjustSpeed(0)`, set `TimePosition`, then point a Scriptable camera at the character and screen-capture. No restart is needed per tweak.
- The script is `StarterCharacterScripts.SlashKit`. On R it plays the swing, slows walking to 30%, fires VFX at **0.27s**, has a **1s cooldown**, and is blocked while the E cutscene has the HRP anchored.
- The raw import stays in `ServerStorage.SlashKitImport`.

## Lessons
- **An emitter file with no script still tells you the toolchain:** `EmitCount` / `TimeScale_*` attributes mean EmitModule. `emmitable` / `_vfxEditorScale` are editor leftovers.
- **Check offsets in HRP space** (`hrp.CFrame:ToObjectSpace(part.CFrame)`) before trusting a creator's placement. Rigs are often moved after the effect was built.
- **The screen capture lags.** To catch a 0.2s effect, press the key and wait 200 ms, then capture.
- **Pasting a model when localhost HTTP is blocked:** send the base64 in chunks of 22k characters to `_G`, verify each chunk with a checksum, then decode into a `buffer` and run `SerializationService:DeserializeInstancesAsync`. See [[Roblox File and Studio Tricks]].
