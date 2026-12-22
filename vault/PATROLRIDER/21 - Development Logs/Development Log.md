# Development log

## 2026-12-21 — Phase 1 (research) and Phase 2 (foundation)
- Audited the environment: cloud Linux container, no Studio/Blender/Obsidian, no attached computer. Decided to build as a Rojo project verified offline. See [[Environment Audit]].
- Five research passes. The two reference links resolved to Ghost Driver and Night Rider (traffic-cutting games where the player is the runner) → positioning: *the trooper's seat in a no-hesi highway*. Video pass is metadata-only (YouTube refused per-video requests; an attempt to work around it was blocked by the session's permission system and not pursued).
- Toolchain built from source: Rojo, Lune, StyLua, luau-lsp. Selene dropped (cannot fetch its Roblox standard library through the session proxy).
- Lead wrote: core modules (Signal, Trove, Log, Rng, Check, Net, Spring, Units, Loader), shared types, remote declarations, PlanTypes + RoadGraph + fixture plan, the offline test harness, design and architecture documents, and interface stubs so the game boots end to end. 46 offline tests passing.
- Decisions: raycast single-rigid-body chassis with classic network ownership (Server Authority later as an adapter); server-simulated lane-agent traffic rendered client-side; non-contact pursuit (Resolve + Arrest Progress); UserInputService behind an InputController interface (Input Action System swappable later); ProfileStore to be vendored for persistence; 16-player servers.
- Launched six engineers in isolated worktrees: vehicle, world, traffic & radar, dispatch & pursuit, art & audio, backend.

## 2026-12-21 — First run in Roblox Studio (local session)
- Verified in the engine, code level `f6645ac` (prebuilt place, scripts checksum-identical to `src/`): clean boot with 0 errors and 0 warnings in two runs; world ready in 4.1 to 4.6 s with 16,117 parts; the player spawns at 2.5 s and does not fall; traffic-light cycle 18 / 3.5 / 1.5 with no conflicting greens (one client); day/night light switch; Terrain water river; overpass clearance 19.0 studs; road seams (54,000 raycast samples, no holes, largest step 0.052 studs on the bridge ramps); 60 fps at 102 to 126 draw calls on an RTX 2060.
- Not verified: anything that needs a car, two clients or a settings UI; everything merged after `f6645ac`.
- Failed visually: rain cannot be seen; the overall look (ten problems listed in the report).
- Report: `docs/studio/2026-12-21-first-run.md`.

## 2026-12-21 (evening) — Phases 3 to 5 in code: first complete patrol loop
- The owner opened the first build (city only) and called it "horrible"; a graphics library (30 notes, 54 licensed Roblox sources, verified asset sources) and a visual upgrade plan followed, and track A (code-only visuals) was implemented.
- Work split into a cloud session (code) and a local session on the owner's computer (Studio, Blender, assets), talking through `coordination/`. The local session has not reported yet.
- Merged on main, each offline-tested only: vehicle chassis + 14 cars + cameras + motion validation; dispatch, incidents and pursuit; backend (data, economy, garage, monetization, leaderboards, QA docs); traffic AI and radar; part-built car bodies, emergency lights, 138 customization items, 64 original sounds; the world visual upgrade; UI (HUD, dispatch, pursuit, radar, minimap, menus, garage, settings, touch) and runtime audio.
- Lead decisions: `Config/Economy` is the single source of payout size; per-car instance budget 220; world server-part budget 30k with client-only decor; the menu's Patrol button deploys the car (`Debug.SkipMenu` restores auto-deploy).
- 905 offline tests pass. Nothing has run in Roblox Studio yet. Usage limits interrupted the build twice; agents resumed from their last commits.

## 2026-12-22 — Phases 8–9 in code: game modes, squads, tutorial
- Merged: guided first shift (server-validated steps, skip remembered, pays once), Highway Enforcement, Time Attack (four road-graph routes), Pursuit Challenge, Elite Pursuit (rank 9+), weekly boards, Squads with a squad bonus.
- Lead decision: a mode pays at most 1.5× Free Patrol's typical hour for the player's band; Free Patrol stays the main earning loop.
- Lead fix B-009: `Net` now makes one connection per client remote and runs every listener on one rate-limit token (only two of six `ClientReady` listeners ran before).
- 946 offline tests pass. Still nothing verified in Roblox Studio; the local session has not reported yet.

## 2026-12-22 — Round 2: the owner's recordings as the target
- The owner's second recording was broken down (`docs/studio/2026-12-22-owner-recording-2/notes.md`) and split into six streams, all merged and tested offline only (85 spec files, 1,070 tests). **None of the new look or sound has been checked in the engine yet**; the checklist is `docs/reports/round2-look-checklist.md`.
- Vehicle: headlights and a red tail pool on the road, limited emergency-light spill, speed-based chase camera, seat fitted under the roof. Values in `VehicleLooks`.
- Night and roads: warm wash instead of one light per lamp, navy haze, asphalt grain, rain where light falls, boot work spread over frames.
- City: headquarters hub on Meridian Avenue, window-grid towers, street fronts, tunnels under earth, map edge, eight landmarks, billboards, roadside life.
- UI: loading screen, menu over the live scene, HUD measured from the recording, garage with 3D cards, full map, daily orders.
- Sound: nine engine profiles with six loops each, a mixer with a limiter, tuned sirens, menu and hub beds.
- Verified in Studio by the local session on the build before this round: Rojo boot, traffic on the client (B-011), 60 fps at headquarters. Studio had been opening builds with Soft lighting (B-014, fixed).
- Found while merging: all players deployed on one spot (B-015, fixed).
- Outside knowledge: 15 redistributable sources in `23 - External Vaults`.

## 2026-12-22 — Suspects that fight back
- A fleeing suspect used to drive one steady line. It now has a driver style (six) and makes announced moves: runs, brake checks, cuts, fakes, rams, exit dives. Beating a move takes Resolve; a beaten suspect makes mistakes that open the way to the arrest. Rules in `Config/SuspectConfig`, decisions in `Pursuit/SuspectDriver`, driving in `Traffic/TrafficManeuver`.
- Suspects overtake with foresight, use the shoulder only when it is free, and brake late. In 50 simulated pursuits (98 minutes): no overlaps with other cars, 19 sudden stops.
- The HUD calls out the move before it happens; tyre smoke and squeal at the suspect's car.
- Difficulty measured with a simulated officer (`tools/pursuit/chase.luau`, 480 pursuits): D1 91 to 100 % caught, D5 62 to 87 %. Table in `docs/reports/pursuit.md`. Offline only; how it feels to drive is unknown until someone plays it.
- The profile's top speed is now the speed held for one second on the server, not a spike.
