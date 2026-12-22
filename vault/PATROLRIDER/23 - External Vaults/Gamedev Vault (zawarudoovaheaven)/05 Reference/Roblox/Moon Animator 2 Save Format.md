---
tags: [reference, roblox, animation, moon-animator, file-format]
created: 2026-11-14
updated: 2026-11-14
---
# Moon Animator 2 Save Format
> [!info] What this is
> How Moon Animator 2 stores a project inside a place. Useful for pulling timings (trail on/off, FOV keys, markers) out of a Moon project without opening Moon.

## Layout
```
ServerStorage.MoonAnimator2Saves
  Autosaves/<project>/<dd-mm-yyyy hh:mm:ss> (StringValue)   -- same structure as below
  <project> (StringValue)  = JSON header
  <project> (Folder)       = one numbered Folder per item in the header's Items list
```
- **Header JSON:** `Information` {Created, Modified (unix), Length (frames), Looped, ExportPriority} and `Items` = list of `{Path: {InstanceTypes, InstanceNames}, ItemType}`. ItemType is `Rig`, `Camera` or a property item such as `Trail`.
- **Rig item** (`1/`, `2/`, `3/`): `Rig/_joint/_keyframes/0/Values/<frame> (CFrameValue)` per joint, one value per baked frame (Moon bakes every frame, which is why saves are huge: 68k CFrameValues for 3 rigs × 689 frames). `MarkerTrack` folder holds markers. `_RigContainer_collapsed` is UI state.
- **Camera item:** `FieldOfView/default` plus `<frame>/Values/0 (NumberValue)` keys.
- **Property item** (e.g. a Trail): one Folder per property (`Color`, `Transparency`, `Enabled`), each with a `default` value and `<frame>` folders holding `Values/<n>` + `Eases/<n>/Type` (`Constant`, ...). Example: Enabled false at 0, false at 86, true at 87.
- **Exports:** Moon writes a `KeyframeSequence` per rig into `<rig>.AnimSaves` (ObjectValue). Camera exports go to a `Cam` rig model with `CamPart` and `FovPart` (FOV = `-FovPart.Position.Y`).

## Reading it
- `dump_any.luau` prints the whole tree; grep `(Folder)$` at shallow indent to see items, and read property tracks directly (they are small).
- Property tracks (trails, FOV) are **not** in the exported KeyframeSequences. A runtime player has to re-create them (see a cutscene VFX pass).
