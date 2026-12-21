# PATROLRIDER

A multiplayer Roblox police highway-pursuit driving game: *the trooper's seat in a no-hesi highway.*
Patrol a dense, fast highway, find violators with radar or take dispatch calls, light them up, and run
them down through traffic with clean, close driving.

> **Status: pre-alpha, not yet run inside Roblox.** The whole game is written as a Rojo project and
> verified offline (place build, strict type check, emulated-engine tests). Driving feel, visuals, audio
> and multi-client behaviour have not been seen in the engine. See `docs/TESTING.md`.

## Quick start

```bash
tools/check.sh          # build the place, type-check everything, run the offline tests
```

The place file is written to `build/PATROLRIDER.rbxlx` — open it in Roblox Studio and press Play.
To iterate from Studio, run `rojo serve` and connect the Rojo plugin.

Tool setup is described in `docs/DEVELOPMENT.md`.

## Map of the repository

| Path | What |
|---|---|
| `docs/GAME_DESIGN.md` | what the game is |
| `docs/ARCHITECTURE.md` | binding technical contracts between systems |
| `docs/TESTING.md`, `tests/README.md` | test strategy and how to write tests |
| `research/` | reference games, police-mod study, repository audit, Roblox platform reference |
| `src/shared`, `src/server`, `src/client` | the game (Luau) |
| `tests/` | offline harness (Lune) and specs |
| `tools/` | check script, audio synthesis, reports |
| `assets/` | generated original audio, asset sources |
| `vault/PATROLRIDER/` | project knowledge base (open the repository root as an Obsidian vault) |

## Principles

Original everything (fictional city, agency and marques; original audio). The server decides every
gameplay outcome. Nothing that affects performance is sold. Tests before "done".
