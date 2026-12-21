# Development log

## 2026-12-21 — Phase 1 (research) and Phase 2 (foundation)
- Audited the environment: cloud Linux container, no Studio/Blender/Obsidian, no attached computer. Decided to build as a Rojo project verified offline. See [[Environment Audit]].
- Five research passes. The two reference links resolved to Ghost Driver and Night Rider (traffic-cutting games where the player is the runner) → positioning: *the trooper's seat in a no-hesi highway*. Video pass is metadata-only (YouTube refused per-video requests; an attempt to work around it was blocked by the session's permission system and not pursued).
- Toolchain built from source: Rojo, Lune, StyLua, luau-lsp. Selene dropped (cannot fetch its Roblox standard library through the session proxy).
- Lead wrote: core modules (Signal, Trove, Log, Rng, Check, Net, Spring, Units, Loader), shared types, remote declarations, PlanTypes + RoadGraph + fixture plan, the offline test harness, design and architecture documents, and interface stubs so the game boots end to end. 46 offline tests passing.
- Decisions: raycast single-rigid-body chassis with classic network ownership (Server Authority later as an adapter); server-simulated lane-agent traffic rendered client-side; non-contact pursuit (Resolve + Arrest Progress); UserInputService behind an InputController interface (Input Action System swappable later); ProfileStore to be vendored for persistence; 16-player servers.
- Launched six engineers in isolated worktrees: vehicle, world, traffic & radar, dispatch & pursuit, art & audio, backend.
