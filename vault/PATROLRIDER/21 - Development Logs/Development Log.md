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
