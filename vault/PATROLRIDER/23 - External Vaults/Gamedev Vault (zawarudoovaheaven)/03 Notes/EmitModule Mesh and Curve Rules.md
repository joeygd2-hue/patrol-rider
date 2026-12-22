---
tags: [note, vfx, roblox, emitmodule]
created: 2026-11-13
updated: 2026-11-13
---
# EmitModule Mesh and Curve Rules
> [!info] How VFX Forge's **EmitModule** (zilibobi) reads attributes, learned from its public source while studying [[Energy Charge and Beam Pack Breakdown|Energy Charge VFX Breakdown]]. API overview: [[Katana Cutscene VFX Breakdown#EmitModule (zilibobi, "VFX Forge")]].

## What gets emitted, by type
| Instance | Becomes |
|---|---|
| ParticleEmitter | `EmitDelay` wait → `Emit(EmitCount)`; if `EmitDuration > 0` it's Enabled for that long. Outside workspace it's cloned (with ancestors) into `workspace.Terrain`. |
| **Model with `Start` + `End` BaseParts** | **Mesh effect**: a clone of Start tweens to End (CFrame, Size, Transparency) |
| Model without Start/End | Spin effect (only if `SpinRotation` ≠ 0 or `Scale_Start/End` ≠ 1; otherwise skipped, and its own `EmitDelay` is ignored) |
| RayValue tagged `CameraShake` | Camera shake |
| RayValue (untagged) | Tween property on its parent |
| Part with Attachment tagged `Shockwave` under `Rings` / `Lines` / `Debris` | Shockwave effects |
| BasePart with `Enabled=true` attribute | Screen effect (stuck to the camera, `PartScale`, `PartDistance`) |
| Sound, ColorCorrection, Blur, Bloom | **Ignored.** Script them yourself. |

## Mesh effect attributes (on the Model)
- `EmitDelay` (s), `EmitCount`, `EffectDuration` (NumberRange, tween length; legacy `Duration`, default **1**).
- `Part_Transparency_Start/End` (default **0** for meshes without a Decal; End part's own Transparency is not used).
- Size tweens from `Start.Size` → `End.Size`; CFrame from Start to End (offset includes **rotation**, so rotate End to make it twist).
- `MinInitRot/MaxInitRot` (degrees, random start rotation), `Part_RotSpeed_Start/End`, `RotAroundOrigin`, `SpreadAngle`, `Speed_Start/End`, `SyncPosition` (follow the parent attachment).
- Curves: `Part_Size_Curve`, `Part_Transparency_Curve`, `Part_CFrame_Curve`, `Part_RotSpeed_Curve`.
- The clone keeps Start's children, so emitters/sounds inside Start fire when the mesh spawns.
- Only Start's MeshId is used. End's mesh can be different and it won't matter.

## Constant (looping) meshes
- Tag the Model **`ConstantVFX`** and give it an `Enabled` attribute (false). On emit it sets `Enabled=true` for `EmitDuration`, and a RenderStepped loop spawns `EmitCount` meshes every `1/Rate` s (`Rate` default 5).
- **Only works when the Model is inside `workspace`** (or its parent is tagged `AllowEmitting`). In ReplicatedStorage nothing spawns, silently.

## Camera shake attributes
`Amplitude` 2.5 · `Frequency` 0.2 · `FadeInTime` 0.3 · `SustainTime` 1 · `FadeOutTime` 2 · `PositionInfluence` (1,1,1) · `RotationInfluence` (0.2,0.2,0.2) · `EmitDelay` · `Falloff` 30 (defaults shown). Falloff needs an ancestor Part/Attachment: strength = `1 − distance/Falloff`.

## Curve blobs (`*_Curve` string attributes)
- Little-endian float32 cubic Bézier, 24 bytes per point: `x, y, handleOut.x, handleOut.y, nextHandleIn.x, nextHandleIn.y`; the last point stores only `x, y` (rest is zero padding).
- **x = time 0..1, y = 1 − progress.** Start is `(0, 1)`, end is `(1, 0)`. y below 0 = **overshoot**.
- Default (no attribute) = out-cubic: handles `(0.215, 0.39)` / `(0.355, 0)`. Linear = straight line.
- On particles, `Size_Curve` / `Transparency_Curve` are **editor-only**: the editor bakes them into the NumberSequence. Only mesh/spin/speed curves are read at runtime.
- Decode: a small Python script can print each curve's floats.

## Curves seen in First OS
| Curve | Points | Feel |
|---|---|---|
| Pillar `Part_Size_Curve` | (0,1) → h(0,−0.13) h(0.46,−0.03) → (0.46,−0.03) → h(0.46,−0.03) h(0.95,−0.16) → (1,1) | snap open + overshoot, hold, overshoot again, collapse to start size |
| Extend2 `Part_Size_Curve` | (0,1) → h(0,−0.08) h(0.27,0.28) → (1,0) | fast open with a small overshoot (back-out) |
| Rain `Transparency_Curve` | (0,1) h(0.42,1) h(0.58,0) (1,0) | ease-in-out |
| Star3 `Size_Curve` | (0,1) h(0.25,0.9) h(0.25,0) (1,0) | sharp ease-out |
