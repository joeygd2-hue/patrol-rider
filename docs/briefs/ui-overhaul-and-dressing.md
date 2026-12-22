# Brief: UI overhaul (U) and world dressing and landmarks (D)

Lead: cloud session. Date: 2026-12-22. Owner's words: "make the UI look a thousand X better, more like the
videos I sent you in terms of graphics. Also the maps look like dogshit. 1000x cooler."

These two streams run beside the round-2 streams of `docs/briefs/engine-round2.md` (V: vehicle lights,
camera, seat; L: world night lighting, roads, trees; S: buildings, headquarters hub, tunnels, map edge).
**Read the shared rules of that brief: they apply here too** (worktree only, small commits, never push or
merge, `tools/check.sh` green, no renderer so every look value goes in config with a symptom → value
comment, original assets only, no uploads, capability lint, budgets, ~500-line files, final report format).

## References (look at them before designing)

- Measured notes on the owner's recording of the reference game:
  `docs/studio/2026-12-21-owner-recording/notes.md` (HUD positions as shares of the screen, menu,
  garage, settings, loading screen, quests, colours, the ten targets).
- Frames from the two reference games and others (not in your worktree; open them with the Read tool at
  these absolute paths): `/home/user/PATROLRIDER/research/media/ghostdriver/` and
  `/home/user/PATROLRIDER/research/media/nightrider/` (`trailer_sheet1.jpg` … `trailer_sheet4.jpg`,
  `thumb1.jpg` … `thumb3.jpg`, `gamepage.jpg`), plus `drivingempire/`, `patrolsim/`, `drivehighway/`,
  `midnightchasers/`, `highwaypatrol/` beside them.
- Our current state in the engine: `docs/studio/2026-12-22-main-first-boot/*.jpg` (menu, HUD at 71 mph).
- `vault/PATROLRIDER/22 - Graphics Library/` (UI and lighting notes with sources).

Take the quality bar, the layout ideas and the structure. Never take their names, logos, icons, UI art,
fonts that are not Roblox's own, car designs, building models or map layout. PATROLRIDER is an original
police game: Meridian Highway Patrol, its own colours and type.

## U: UI overhaul

Files: `src/client/UI/**`, every `*UiController.luau`, `HudController`, `MenuController`,
`MinimapController`, `RadarUiController`, `NotificationController`, `TouchControlsController`,
`DispatchUiController`, `PursuitUiController`, `ActivityUiController`, `TutorialUiController`,
`SquadUiController`, and a new `ReplicatedFirst` loading script (tell the lead the `default.project.json`
entry it needs; do not edit that file). Not yours: `CameraController` (V). If you need the camera for the
menu scene, add the smallest possible hook to `CameraController` (for example `suspend(reason)` /
`resume(reason)`) and list it in your report; the lead merges it with V's work.

Goal: a premium, coherent interface on the level of the reference games, in PATROLRIDER's own identity.

1. **Visual language first:** rework `Theme` (palette, type scale, spacing, corner radii, strokes,
   gradients, glass panels, shadows, one accent colour per meaning: go/confirm, money, progress, warning,
   police blue/red). Then apply it everywhere. Motion: short, consistent transitions (`Motion.luau`).
2. **Loading screen:** logo treatment, a tip, a thin progress bar, a status line that changes. Never a
   blank wait. Target 8: Play to driving under 30 s.
3. **Main menu over a live, lit 3D scene** of the player's car at the headquarters hub (S is building the
   hub), four primary choices at most, the rest secondary. The current menu has too many equal buttons.
4. **HUD while driving (targets 2 and 10):** small, on the edges, readable at a glance. Speedometer bottom
   right with a horizontal rev bar, gear and a big speed number; a patrol status readout always visible
   while moving (duty status, shift score or Resolve and pursuit level when in pursuit); action buttons in
   a column on the right with the key printed under each (lights, siren, radar, camera, menu); money
   bottom left. Keep every existing function working (radar head, dispatch card, pursuit HUD, minimap).
5. **Minimap and map:** the minimap must look great at night (dark base, glowing roads by class, the
   route, icons for incidents, squadmates, HQ), plus a full-screen map view with district names if there
   is none. "The maps look like dogshit" may mean this too.
6. **Garage:** car cards with live thumbnails (ViewportFrame), brand and tier, five stat bars that make
   cars comparable at a glance (power, acceleration, top speed, weight, handling, from the vehicle
   catalog), one clear primary action.
7. **Settings:** a plain list; hovering or selecting a row explains it in a side panel.
8. **Daily challenges** already exist (`Config/DailyChallenges`): give them a panel one click from the menu,
   with the reset timer and rewards.
9. Phones and gamepad: every screen must work with touch and gamepad; check the safe areas.

Tests: keep the existing UI specs green; add specs for layout rules you can check offline (elements
inside the safe area at 16:9 and 19.5:9 phone, nothing overlapping the minimap, touch targets ≥ 44 px,
instance counts per screen within a budget you state).

## D: world dressing and landmarks (new files only)

Files: new modules only, for example `src/shared/World/Dressing/*.luau`,
`src/client/Controllers/DressingController.luau`, and your own config file
`src/shared/Config/DressingConfig.luau` (not `WorldConfig`, which L and S share). Read the plan with
`WorldData.get().plan` and the road graph; do not edit L's or S's files. Everything you add is built on
the client near the camera and streamed by distance (the server part budget is full), non-colliding
unless it truly blocks the player, and never inside a lane (reuse the lane-clearance idea of the
WorldBuilder spec).

Goal: make the city feel alive, specific and worth driving through, so a landmark or a striking piece of
dressing is always in view.

1. **Landmarks visible from the Beltway:** five or more original set pieces with strong silhouettes and
   night lighting, each in a fitting district (for example a stadium bowl, a broadcast tower, a port with
   container cranes, a water tower, a ferris wheel by the river, a refinery with flare stacks). Your
   choice; original designs.
2. **District identity:** each district gets its own dressing kit and light colour (downtown neon and
   billboards, industrial yards, suburbs with driveways and fences, waterfront).
3. **Billboards and signs:** original brands (made-up names, no real companies), lit at night, along the
   highway and downtown. SurfaceGui text and shapes only, no uploaded images.
4. **Parked cars:** downtown streets, lots and the headquarters (reuse `CivilianBuilder` bodies,
   anchored, client only, very cheap per car).
5. **Roadside life:** construction zones with cones and arrow boards, broken-down cars on the shoulder
   with hazards, emergency phones, toll or weigh-station details. Respect the lanes.
6. Performance: state a budget (instances and lights within the build radius) and hold it with a spec;
   build in slices across frames; reuse templates.

Coordinate with S on the headquarters: S may leave attachment points or a tag for props; if not, keep
dressing outside S's hub footprint and say so in your report.
