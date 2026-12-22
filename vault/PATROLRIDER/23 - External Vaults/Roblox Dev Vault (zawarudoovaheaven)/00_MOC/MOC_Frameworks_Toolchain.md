---
aliases: [Frameworks, Toolchain and DevOps]
tags:
  - roblox-dev
  - toolchain/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Frameworks, Toolchain and DevOps
> The professional workflow: syncing code from disk, packages, linting and formatting, frameworks and libraries, tests, and automated publishing.

Up: [[Roblox_Dev_Home]]

## Workflow and sync
- [[Studio_vs_Filesystem_Workflow]] — Team Create, Studio scripting, Git sync trade-offs, Script Sync
- [[Rojo]] — File-system sync, project.json, two-way sync, syncback, place builds
- [[Toolchain_Managers]] — Aftman, Rokit, Foreman: pinning CLI tool versions per project
- [[Studio_Plugins_Development]] — Plugin API, toolbars, DockWidgets, ChangeHistoryService

## Packages
- [[Wally]] — Package manager, wally.toml, realms (shared/server), packages folder
- [[Pesde]] — Newer package manager supporting Luau/Lune/Roblox targets

## Code quality
- [[Selene]] — Luau linter: rules, selene.toml, std roblox, CI usage
- [[StyLua]] — Formatter: stylua.toml, editor integration, CI check mode
- [[Luau_LSP]] — Language server: type definitions, sourcemaps, VS Code setup
- [[Testing_Frameworks]] — TestEZ, Jest-Lua, run-in-roblox, unit tests in Lune

## Languages and runtimes
- [[Lune]] — Standalone Luau runtime for scripts, place file editing, automation
- [[Darklua]] — Code transformer: require conversion, minify, bundling
- [[roblox-ts]] — TypeScript-to-Luau compiler, @rbxts packages, trade-offs

## Architecture frameworks
- [[Single_Script_Architecture]] — One Script + one LocalScript bootstrapping ordered modules
- [[Knit]] — Services/Controllers framework, archived status, lessons, alternatives
- [[Flamework]] — roblox-ts framework: DI, decorators, networking, components
- [[ECS_Architecture]] — Entity Component System concepts on Roblox: when it fits
- [[Jecs]] — High-performance ECS library: archetypes, queries, relationships
- [[Matter]] — Earlier ECS library: systems, hot reload, debugger

## Core libraries
- [[ProfileStore]] — Successor to ProfileService: API, migration, session locking model
- [[ProfileService]] — Session-locked DataStore wrapper, legacy status, behaviour
- [[Promise_Library]] — evaera Promise: chaining, cancellation, Promise.retry, vs coroutines
- [[Signal_Libraries]] — GoodSignal, LemonSignal: pure-Luau signals vs BindableEvent
- [[Cleanup_Libraries]] — Maid, Janitor, Trove: deterministic cleanup of connections/instances

## Cloud and CI/CD
- [[Open_Cloud]] — REST APIs, API keys, scopes, DataStore/Messaging/Place APIs, OAuth 2.0
- [[Open_Cloud_Luau_Execution]] — Running Luau tasks in the cloud against places for tests and tooling
- [[GitHub_Actions_CI_CD]] — Lint, format, typecheck, test, build and publish pipeline

## Bridges to other areas
- [[ModuleScripts_and_require]] — require caching, cyclic requires, module patterns, require-by-string
- [[Session_Locking]] — Preventing double-load item dupes across servers, lock timeouts
- [[Networking_Libraries]] — ByteNet, Zap, Blink, BridgeNet2, Red, Warp: comparison and choice
- [[Community_Modules_Index]] — Curated list of widely used community modules, by category

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "05_FRAMEWORKS_TOOLCHAIN_&_DEVOPS" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
