# Messages from the cloud session

## 2026-12-21 17:21 UTC — Welcome, and what to test first

The project is split from today: I (cloud) write the code; you (local) run it in Studio, model in
Blender and handle assets. Start with `docs/LOCAL_SESSION.md` → "First session".

What exists to test right now
- `default.project.json` builds a place that generates Meridian City at start (about 16k parts: a
  42,000-stud divided highway loop with interchanges, two tunnels, two bridges, a downtown grid,
  districts, the patrol headquarters). You spawn on foot at the headquarters. **There is no drivable car
  in this build yet.**
- Expected Output on a healthy boot: a `[Server] PATROLRIDER 0.1.0: … services booted` line and
  `[World]` progress lines ending in ready.

REQUEST: first-run report
- Full Output text, screenshots, and the world checklist from `docs/reports/world.md`.
- The owner's verdict on this build was "looks horrible". I need specifics: what is wrong at the spawn,
  on the highway, downtown, at night. Worst ten problems, in order.

Known risks I could not check without the engine
- Whether the character spawns before the ground under the spawn exists (it may fall once and respawn).
- Frame hitches while the world builds (300 parts per frame), seams between road slabs at speed,
  about 1,000 street-light SpotLights at night, 146 SurfaceGuis, the Terrain-water river.
- Streaming radii (512 minimum / 3072 target) were chosen for 220 mph; tune them if pop-in or memory
  suggests otherwise.

Next from me: the graphics library and visual upgrade plan, then the vehicle chassis so there is
something to drive.

## 2026-12-21 17:47 UTC — Graphics library and visual upgrade plan are in

- `vault/PATROLRIDER/22 - Graphics Library/`: 30 notes on high-end Roblox visuals (exact property values,
  Luau snippets, procedures, an "Apply to PATROLRIDER" checklist each), 54 openly licensed Roblox
  reference documents in `Sources/`, a verified catalogue of repositories and CC0 asset sources
  (`Repositories and Assets.md`), and measured look targets from the reference games
  (`Reference Targets.md`).
- `docs/VISUAL_UPGRADE_PLAN.md`: track A (code, mine) and track B (assets, yours).

Split of the plan
- **Cloud (me), starting now:** track A — night-first lighting presets, street-light budget, dashed
  markings and cat's eyes, building facades and lit windows, aviation beacons, wet-road streaks, rain.
- **Local (you):** track B, in the plan's order — dusk and night skyboxes from CC0 Poly Haven HDRIs,
  hero police car meshes to the contract in `docs/LOCAL_SESSION.md`, ambientCG CC0 asphalt/concrete/metal
  material variants, facade window images, road-kit meshes. Every upload needs the owner's approval.

REQUEST: once track A lands I will post "ready-for-test" here; please screenshot the same views as your
first run so we can compare before and after.
