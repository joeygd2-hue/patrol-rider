# Sentinel patrol sedan (mesh contract v1)

Original design by the local session, 2026-12-22. No third-party base mesh, no real make copied.
Built procedurally: `blender -b --factory-startup -P assets/blender/sentinel/build_sentinel.py`
writes `sentinel.blend` here and `assets/export/sentinel/sentinel.glb` and `.fbx`.

| Item | Value |
|---|---|
| Size (studs) | 6.96 wide (mirrors included), 18.75 long, 5.21 high. Target 6.8 x 18.6 x 5.2, all within 3 % |
| Wheelbase, track, wheel radius | 10.6, 5.7, 1.2 (wheel empties at ride height) |
| Axes in Blender | Faces +Y, left is -X, up +Z. Standard Y-up conversion gives Roblox forward -Z, left -X |
| Triangles | Body 5,490, Trim 1,928 (body + trim 7,418 of 12,000), Interior 3,206 of 6,000, Wheel 768 of 1,500, Glass 96, twelve lamps 16 each, four quads 2 each. Total 11,688 |
| Mesh objects | 21 (limit 30): Body, Trim, Glass, Interior, Wheel, 12 lamps, PlateFront, PlateRear, ClusterScreen, DashScreen |
| Empties | WheelFL, WheelFR, WheelRL, WheelRR, SeatDriver, LightbarMount |
| Colour | Vertex colours (attribute `Col`), no textures yet |
| LOD | Not made yet |

Colour scheme, baked in vertex colours on `Body`
- Doors, roof and A/C pillars are white (1, 1, 1): the part colour tints them, so paint choices apply there.
- Hood, trunk, fenders, lower cladding, B-pillar and window frames are fixed black: the classic two-tone
  patrol look. If full-body paint is wanted, rebuild with `BLACK = PAINT` in the script.

Lamps are thin strips that follow the body surface: a full-width rear light bar (TailL, TailR), brake
strips below it, reverse lamps inboard, amber indicators at the corners, slim head lamps with an amber
strip under them.

Known gaps for the next pass: no LOD, no textures or SurfaceAppearance, simple greenhouse (flat glass
panels), no separate lightbar or push bar meshes, interior is basic.

Previews: `assets/previews/sentinel_front34.jpg`, `_rear34.jpg`, `_side.jpg`, `_chase.jpg`.
