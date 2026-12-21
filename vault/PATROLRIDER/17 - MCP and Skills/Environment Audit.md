# Development environment audit (2026-12-21)

The build session runs in a **cloud Linux container**, not on the owner's computer.

| Item | Found |
|---|---|
| Claude Code | 2.1.353 |
| Roblox Studio | **not available** (Windows/macOS only) |
| Roblox Studio MCP | not available here. Studio now ships a built-in MCP server (run code, edit scripts, playtest, console, screenshots) — usable once a Windows/macOS machine with Studio is attached. See [[04-repository-audit]] §3 |
| Blender / Blender MCP | not installed |
| Obsidian vault / Obsidian MCP | none found on this machine; this folder is the vault |
| Git | 2.43 (local repository; no remote yet) |
| Node / Python | 22 / 3.13 |
| Rojo, Lune, StyLua | built from source here (7.8.1, 0.11.2, 2.7.0) |
| luau-lsp | 1.71.0 built from source, with current Roblox type definitions |
| Attached computers | none |

## Consequences
- Everything is built as a Rojo project and verified offline: place build, strict type check, and an emulated-Roblox test harness ([[ARCHITECTURE]] §0, `tests/README.md`).
- Nothing has run in the engine. Driving feel, visuals, audio and multi-client behaviour are unverified.

## Smallest manual actions that unlock in-engine work
1. **Open the built place** (`build/PATROLRIDER.rbxlx`) in Studio, press Play, and send back the Output log — fastest first signal.
2. **Attach a computer with Studio** to the session (Claude desktop app → Settings → Claude Code → Remote Control) so the Studio MCP server can be driven directly.
3. **Open Cloud API key** for a test universe: allows publishing the place and running headless Luau / test servers from here, and uploading the generated audio. See [[05-roblox-platform-docs]] §16.
