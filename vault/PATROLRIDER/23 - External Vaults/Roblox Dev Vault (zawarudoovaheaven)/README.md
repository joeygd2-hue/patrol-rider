# Roblox Dev Vault

An Obsidian vault of 211 interlinked notes on Roblox and Luau development: language internals, engine and DataModel, networking and security, UI, tooling, game systems, performance, monetization, and a resource hub. Every note follows one template (overview, how it works, Luau example, gotchas, related links) and the notes link to each other, so the graph view works as a map.

## Read this first: accuracy

Most of these notes were compiled with AI assistance and have **not been fact-checked** line by line. The `status: complete` field in each note means "written to the note spec", not "verified". Limits, prices, release states and library versions change often. Treat the notes as a study map, and verify anything you depend on against the official docs at https://create.roblox.com/docs and https://luau.org. Corrections are welcome. Notes marked `forum-archive` are synthesized community consensus, not quotes from any thread.

## Folder map

| Folder | Contents |
|---|---|
| `00_MOC` | Home note, nine folder maps (MOCs), learning path, glossary |
| `01_LUAU_CORE_&_COMPILER` | Syntax, type system, metatables, coroutines, buffers, bytecode, VM, GC |
| `02_ENGINE_&_DATAMODEL` | Instances, services, scheduler, replication, physics, rendering, animation |
| `03_NETWORKING_SECURITY_&_BUFFERS` | Remotes, serialization, bandwidth, prediction, validation, anti-exploit |
| `04_UI_UX_&_COMPONENT_DRIVEN` | GUI basics, layouts, React-Lua, Fusion, Vide, mobile UI, input |
| `05_FRAMEWORKS_TOOLCHAIN_&_DEVOPS` | Rojo, Wally, Pesde, linters, ECS, Open Cloud, CI |
| `06_GAME_SYSTEMS_&_ALGORITHMS` | DataStores, combat, AI, pathfinding, procedural generation, inventory |
| `07_PERFORMANCE_OPTIMIZATION_&_PROFILING` | Profilers, memory, streaming, LOD, pooling, mobile |
| `08_MONETIZATION_ANALYTICS_&_COMPLIANCE` | Passes, products, receipts, ads, analytics, policy |
| `09_RESOURCE_HUB_&_COMMUNITY` | Official resources, community modules, digests, deprecations |
| `_meta` | Note spec, manifest, MOC builder and vault checker |

Start at `00_MOC/Roblox_Dev_Home.md`.

## Open it in Obsidian

1. Get the files: on GitHub choose Code > Download ZIP and unzip it, or run `git clone <repo-url>`.
2. In Obsidian choose Open folder as vault (File > Open vault > Open folder as vault) and pick this folder (the one that contains `00_MOC`).
3. Open `Roblox_Dev_Home`, or use the graph view.

## Checker and MOC builder

Requires Python 3.9 or newer, no extra packages. Run from anywhere:

```
python _meta/check_vault.py            # add --verbose for full lists
python _meta/build_mocs.py             # rebuilds the nine folder MOCs from _meta/manifest.tsv
```

The checker compares files with `_meta/manifest.tsv` and verifies frontmatter, broken `[[wikilinks]]`, link counts, orphans and note length. When you add a note, add a row to the manifest, write the note per `_meta/NOTE_SPEC.md`, rebuild the MOCs, and run the checker.

## Sources and credits

Notes are original summaries, not copies of documentation. They point to official sources: Roblox Creator Hub docs (https://create.roblox.com/docs), the Luau site and repository (https://luau.org, https://github.com/luau-lang) and the Roblox DevForum (https://devforum.roblox.com). Several notes mention community projects and their authors as credit (for example Rojo, Wally, roblox-ts, Promise by evaera, ProfileService/ProfileStore by loleris, Nevermore by Quenty, RbxUtil by Sleitnick, GoodSignal by stravant, Janitor by howmanysmall, TopbarPlus by 1ForeverHD). Those projects belong to their authors and keep their own licences; check each repository before use. Not affiliated with Roblox Corporation.

## Licence

Notes: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Scripts in `_meta`: MIT. See `LICENSE`.
