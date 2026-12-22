# Brief: engine feedback round 2 (the owner-recording targets)

Lead: cloud session. Date: 2026-12-22. Three work streams run at the same time in separate worktrees:
**V** (vehicle lights, camera, seat), **L** (world night lighting, roads, trees, boot hitch) and
**S** (world structures). Read your own section and the shared rules.

## Why

The game has now run in Roblox Studio for the first time (local session, owner's computer). It boots and
drives at 60 fps, but it looks and feels far from the reference the owner has in mind. Read these first,
in this order:

1. `docs/studio/2026-12-22-main-first-boot.md`: problems on current main, with screenshots in the folder
   beside it (open the `.jpg` files: you can view images).
2. `docs/studio/2026-12-21-owner-recording/notes.md`: the owner's recording of the reference game,
   measured (colours, camera numbers, HUD). **Its "Ten targets" section is the acceptance list.**
3. `docs/studio/2026-12-21-first-run.md`, section 6: the worst ten visual problems of the first build,
   with the parts the plan did not cover marked **Gap**.
4. `docs/VISUAL_UPGRADE_PLAN.md` and `vault/PATROLRIDER/22 - Graphics Library/` (30 notes with sources):
   the techniques. Cite the note you used in a code comment where it matters.

Take the recipe (dark sky, sodium-washed road, strong car light on the road, density, camera behaviour),
never the reference game's names, models, map layout, UI art or sounds.

## Shared rules

- Work only in your worktree and commit small steps on your branch. Never push, never merge.
- `tools/check.sh` must stay green (build, strict analysis, the capability lint, all offline tests).
  Add tests for every rule you can check offline (counts, ranges, budgets, tags, distances).
- Nothing here can be seen offline: no renderer. So every look value goes into config with a comment that
  maps the symptom the local session might report to the value to change ("road still dark between lamps →
  raise `X`"). The local session tunes by eye in Studio.
- Original assets only. No uploads, no marketplace models, no new asset ids. Built-in materials,
  parts, lights, beams, particles, SurfaceGuis, Terrain.
- Engine capabilities: some properties cannot be written by game scripts (`Terrain.Decoration`,
  `Lighting.LightingStyle`, ...). The lint catches the known ones; if you need such a value, write it in
  your report for the lead to put in `default.project.json`.
- Budgets (`docs/ARCHITECTURE.md` §9): car ≤ 220 instances; world ≤ 30,000 server parts (now 28,947,
  so new world geometry must mostly be client-built near the camera, like `DecorController`); lights:
  think of phones (cap active lights near the camera, never one light per lamp across the map).
- Files over ~500 lines: split by responsibility instead of growing them.
- Ownership: edit only your files. A small additive change elsewhere is fine if you list it in your report.
  `src/shared/Config/WorldConfig.luau` is shared by L and S: each edits only its own sections (named
  below) and adds new sections at the end of the file.
- `Co-Authored-By` line in commits: `Co-Authored-By: Claude <model name you are running as> <noreply@anthropic.com>`.
- Final report (your last message): what changed per target or problem, measured numbers from specs,
  files touched outside your list, what the local session should look at in Studio (a numbered checklist
  with the config value to tune for each item), open risks.

## V: vehicle lights, camera, seat

Files: `src/shared/Vehicle/**` (Parts, Styles, Lightbar, VehicleBuilder), `src/client/Controllers/
CameraController.luau`, `VehicleController.luau` (camera hooks only), `EmergencyLightsController.luau`,
`WetRoadController.luau`, the `StarterPlayer` block of `default.project.json`.

1. **Headlights (target 2, problem 3):** a clearly visible white cone on the road ahead of the player's
   car at night, readable over the sodium wash; low and high beam if cheap. Today there is no visible cone.
2. **Tail and brake light on the road (target 2, problem 7):** a red glow on the road about two car
   lengths behind the car, the strongest colour on screen; brighter when braking. With Code 3 on, the red
   currently tints the whole road and its lane lines well to each side: find which light does that
   (lightbar, tail lamps, wet-road streaks) and limit its reach. Emergency lights should flash on nearby
   surfaces, not flood the road.
3. **Driver's head through the roof (problem 4):** with a default R15 character the head sticks out of the
   Sentinel's roof. Fix seat height and/or roof height for every body style; add a spec that checks a
   standard seated R15 head box (state the dimensions you assume) fits under each roof.
4. **Chase camera (target 7, problem 6):** the car fills about 35 % of the view width at a standstill,
   14 % at 55 mph and 9–10 % at top speed; looks down about 15–20°, horizon about a third from the top;
   FOV widens with speed. Today the car is about a fifth of the view at 71 mph. Express it as config
   (distance, height, pitch, FOV per speed) and add a spec that computes the car's share of the view width
   from those numbers at 0, 55 and 150 mph.
5. **Camera on foot:** `CameraMaxZoomDistance` is 400 (the first view is far away). Propose a value in
   `StarterPlayer`.
6. Car lights cost: count the lights on one car and keep remote cars cheaper than the player's own.

## L: world night lighting, roads, trees, boot hitch

Files: `src/client/Controllers/EnvironmentController.luau` (split it, it is 638 lines),
`DecorController.luau`, `src/shared/World/Environment.luau`, `World/Build/Roads.luau`, `Decor.luau`,
`Vegetation.luau`, `Props/StreetFurniture.luau`, `src/server/Services/WorldService.luau`,
`World/WorldData.luau`, and in `WorldConfig` the sections for time, lighting, weather, street lights,
roads/markings, vegetation and water.

1. **Road readable everywhere at night (targets 1 and 3, problem 3):** a continuous sodium-lit carriageway
   with no black gaps between lamps, as seen from the chase camera, without one light per lamp across the
   map. Ground off the road must not be pure black. Keep the night sky dark navy (no bright horizon band).
   Decide the technique (more nearby lights with more range, ambient/fill per night keyframe, light-coloured
   road surface at night, ...) from the graphics notes and explain the choice.
2. **Asphalt grain visible from the chase camera (target 6).** Built-in materials or client-built detail.
3. **Roadside rhythm (target 5):** a tree, post, barrier panel or structure passes the camera at least
   every second at highway speed along the Beltway.
4. **Trees near the camera (problem 8):** today they are flat black blobs with hard edges, and one filled a
   third of the screen when the car stopped beside it. Make them read as trees at night (shape, colour,
   lit by street lights) and keep them out of the road verge where they block the view.
5. **Rain (first-run problem 8):** check the reworked rain is visible at driving speed and the road looks
   wet; numbers in config.
6. **Boot hitch (B-013 in `docs/BUGS.md`):** server worst frame 1.7 s about 2.4 s after boot. Measure
   in the harness what runs in one frame at boot (plan generation, first build step, ...) and spread it
   out so no server frame does more than ~50 ms of world work. Report before/after numbers.

## S: world structures

Files: `src/shared/World/Build/Buildings.luau`, `Sites.luau`, `Skyline.luau`, `Structures.luau`, the
spawn data in `src/shared/World/Plan/` (or wherever spawns are defined), and in `WorldConfig` the sections
for buildings, sites, skyline, tunnels and bridges.

1. **Headquarters hub (target 9, first-run gap, problem 9):** the player deploys in the car inside a lit,
   dressed hub (glass fronts with lit interiors, canopy, floor lines, flags or boards, other parked patrol
   cars as props) facing the exit to the highway, seconds from the on-ramp. Today the headquarters reads as
   a 700-stud blank wall and the spawn faces away from the building.
2. **Facades (target 4, first-run problem 3):** most of each downtown tower face shows a regular grid of
   lit window cells at night; dark faces between; varied heights and some slanted crowns. Within the server
   part budget: SurfaceGui/texture grids or client-built cells, not thousands of parts.
3. **Houses:** pitched roofs instead of flat boxes.
4. **Sign bands:** store sign bands must not glow by day. If day/night switching lives in
   `EnvironmentController` (L's file), use the tag or attribute it already switches and say so.
5. **Tunnels (first-run problem 6, gap):** an earth mass or hill over each tunnel so it is not a slab
   floating over flat ground; portals with a face.
6. **Map edge (first-run problem 1, gap):** no visible hard edge or blue void past the land: a terrain or
   part skirt, distant hills, or both.
