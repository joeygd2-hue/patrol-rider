# PATROLRIDER — notes for Claude sessions

Multiplayer Roblox police highway-pursuit driving game. Luau, built with Rojo.
Read `docs/ARCHITECTURE.md` (binding contracts and coding rules) before changing code, and
`docs/GAME_DESIGN.md` for what the game is. API ground truth: `research/05-roblox-platform-docs.md`.

## Two sessions, one repository

The game is built by a **cloud session** (all Luau code, tests, docs) and a **local session** on the
owner's computer (Roblox Studio, Blender, assets). Which one are you? If you can reach Roblox Studio or
Blender you are the local session: follow `docs/LOCAL_SESSION.md`. Otherwise you are the cloud session.
Both talk only through `coordination/` (read `coordination/README.md`): pull before a step, push after.

## Checks

```bash
tools/check.sh              # Rojo build + strict type check + offline tests (Lune)
tools/check.sh test world   # subset by path
stylua src tests            # format
```

Tool setup: `docs/DEVELOPMENT.md`. Offline tests run the real modules in an emulated Roblox
(`tests/README.md`); they do not cover physics, rendering, audio or real networking.

## State of the project

Everything so far was written and tested **without Roblox Studio**. Nothing is verified in the engine
until a note in `vault/PATROLRIDER/21 - Development Logs/Development Log.md` says so. Several services are
still interface stubs (their header says `STUB`); the owning system replaces them.

## If this session can reach Roblox Studio (for example through the Studio MCP server)

This is the most valuable thing a session on the owner's computer can do. In order:

1. Build and open the place: `tools/check.sh build`, then open `build/PATROLRIDER.rbxlx` in Studio
   (or `rojo serve` + the Rojo plugin for live sync).
2. Press Play and capture the full Output. Healthy boot prints `[Server] PATROLRIDER … services booted`
   and `[World] …` progress up to ready. Every error or warning goes into `docs/BUGS.md` with its full text.
3. Walk the in-engine checklists: `docs/reports/world.md` first, then
   `docs/reports/vehicle-dynamics.md` and `docs/TESTING.md` once they exist.
4. Fix problems in `src/` (never only inside Studio), add a regression test under `tests/specs/` whenever
   the problem can be reproduced offline, keep `tools/check.sh` green, commit in small steps.
5. Record what was verified, with date, in the development log.

Do not publish the place, create passes or products, upload assets, or change account or experience
settings without the owner's explicit approval.

## Conventions in one breath

`--!strict`; instance-path `require`s; no yields at require time; simulation in `step(dt)` functions;
poses through `CFrame` / `PivotTo`; the server decides every gameplay outcome; every remote is declared in
`src/shared/Config/RemoteDefs.luau`; original names and assets only; tests with every feature.
