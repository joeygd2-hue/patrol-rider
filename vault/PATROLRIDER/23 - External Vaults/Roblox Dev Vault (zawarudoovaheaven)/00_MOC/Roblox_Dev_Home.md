---
aliases: [Home, Roblox Dev Vault, Start Here]
tags:
  - roblox-dev
  - meta/home
type: architecture
last_updated: 2026-12-12
status: complete
---
# Roblox Dev Home
> Entry point to a linked knowledge graph of Roblox game development: the Luau language, the engine, networking, UI, tooling, game systems, performance, monetization and the community around them.

## Maps of Content
| Area | Hub | What lives there |
|---|---|---|
| 01 | [[MOC_Luau_Core]] | Language, types, VM, compiler, GC |
| 02 | [[MOC_Engine_DataModel]] | Instance tree, scheduler, replication, physics, rendering |
| 03 | [[MOC_Networking_Security]] | Remotes, buffers, bandwidth, prediction, anti-cheat |
| 04 | [[MOC_UI_UX]] | GUI objects, Fusion / React-Lua, input, HUDs |
| 05 | [[MOC_Frameworks_Toolchain]] | Rojo, Wally, linters, frameworks, CI/CD, Open Cloud |
| 06 | [[MOC_Game_Systems]] | DataStores, combat, AI, procedural generation |
| 07 | [[MOC_Performance]] | Profilers, Parallel Luau, streaming, memory |
| 08 | [[MOC_Monetization_Compliance]] | Products, passes, ads, analytics, policy |
| 09 | [[MOC_Resource_Hub]] | Community modules, quirks, deprecations, RFCs |

## Ways in
- New to Roblox scripting? Follow [[Learning_Path_Beginner_to_Senior]].
- Lost on a word? [[Glossary]].
- Building a feature today? Jump straight to the system: [[DataStoreService]], [[Combat_Framework_Design]], [[Remote_Architecture_Patterns]], [[Custom_HUD_Design]].
- Something is slow? Start with [[MicroProfiler]].

## The five ideas everything else hangs on
1. **The server is the truth.** Clients are input devices and renderers. See [[Server_Authority]] and [[Server_Validation]].
2. **Every frame is a budget.** Script, physics, render and network all share it. See [[Task_Scheduler]] and [[Frame_Budgeting]].
3. **Bytes cost money and frames.** Send less, send smaller. See [[Network_Bandwidth_Budget]] and [[Buffer_Library]].
4. **Player data is sacred.** One lost save loses a player. See [[Session_Locking]] and [[Data_Loss_Prevention]].
5. **Clean up what you create.** Leaks are the slow death of long sessions. See [[Cleanup_Libraries]] and [[Memory_Leaks]].

## How this vault is built
- One topic per note; every note links 8-15 others and its folder hub.
- Note list and rules: `_meta/manifest.tsv`, `_meta/NOTE_SPEC.md`. Hubs rebuild with `_meta/build_mocs.py`; `_meta/check_vault.py` reports broken links, orphans and frontmatter problems.
- Graph view colours each folder differently (set in `.obsidian/graph.json`).
- Facts are current to late 2026 where known; anything marked "check current docs" changes often.
