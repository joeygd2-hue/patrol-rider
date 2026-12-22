# Sentinel patrol sedan (mesh, contract v1.1)

Original design, full-size sedan class. Built by code: `assets/blender/meshbuilder.py` (generic car
generator) + `assets/blender/sentinel/build_sentinel.py` (the Sentinel's curves and details).

    blender -b --factory-startup -P assets/blender/sentinel/build_sentinel.py

Outputs: `sentinel.blend` here, `assets/export/sentinel/sentinel.glb` and `.fbx`.
Previews: `assets/previews/sentinel_*.jpg` (front, front34, side, rear34, rear, chase). The previews
paint doors and roof white and the rest black; the exported panels are all plain white.

## State (2026-12-22, v3)

| Item | Value |
|---|---|
| Size (x, y, z) | 6.95 x 18.49 x 5.16 studs (target 6.8 x 18.6 x 5.2, all within 3 %) |
| Paint panels | `Body`, `Body_door`, `Body_roof`, `Body_hood`, `Body_trunk`, `Body_front`, `Body_rear`, `Body_mirror`: 5,026 triangles, white vertex colours |
| `Trim` | 4,564 triangles (cladding, shut lines, window surround, grille, lamp housings, liners, push bar, exhausts, handles, wipers, antennas, spotlight) |
| Body + trim | 9,590 (budget 12,000) |
| `Glass` | 468, recessed 0.03 studs with a black reveal |
| `Interior` | 4,082 (budget 6,000) |
| `Wheel` | 892 (budget 1,500) |
| Lamps | 12 thin lens strips, 12 triangles each, inside recessed housings |
| Visual parts | 27 (limit 30) |
| Roof underside above the driver | 5.03 studs (asked: 5.0) |

## What changed from v2 (the cloud session's list)

1. Body lines: a shoulder ledge from head lamp to tail lamp, a tucked-under lower door crease,
   bumpers that step out in the side view, flared wheel arches with a lip.
2. Rear: recessed full-width lamp housing, trunk shut lines, plate recess, dark diffuser with fins,
   two exhaust tips set into it, a lip on the trunk edge.
3. Greenhouse: curved roof line, slimmer A-pillars, raked glass, black window surround and B-pillar.
4. Normals come from the surface itself, so the roof no longer smudges.
5. Mirrors with stalks and glass, wipers, recessed door handles, two antennas, push bar, spotlight.

## Not done

- Not imported into Studio yet: model upload waits on the owner switching on asset permissions.
- No UVs and no textures. Paint is vertex colour x part colour.
- No lower LOD mesh; Roblox's automatic level of detail is the plan unless it looks bad.
- The mirrors make the width 6.95. A wider mirror would fail the 3 % size check.
