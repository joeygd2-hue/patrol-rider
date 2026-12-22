---
aliases: [Community Modules Index, Popular Roblox Modules, Community Libraries]
tags:
  - roblox-dev
  - community/modules
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Community Modules Index
> A category-by-category index of widely used community libraries, with pointers to the notes that explain each.

Up: [[MOC_Resource_Hub]]

Synthesized community knowledge, not quotes. Popularity and maintenance status change; verify each project's repository before adopting it.

## Overview
The Roblox ecosystem favors small, focused modules distributed through [[Wally]] or [[Pesde]]. This index lists projects that many developers have used, with honest status notes. Prefer actively maintained, typed libraries with tests, and read the source before depending on it.

## How it works
Grouped by job:
- **Data**: [[ProfileStore]] (successor) and [[ProfileService]] (legacy), both by loleris/MadStudioRoblox; session locking and reconcile. Background in [[Session_Locking]].
- **Signals and cleanup**: GoodSignal (by stravant) and LemonSignal; Maid (from Quenty's Nevermore), Janitor (by howmanysmall) and Trove (in Sleitnick's RbxUtil). See [[Signal_Libraries]] and [[Cleanup_Libraries]].
- **Async**: Promise by evaera; see [[Promise_Library]].
- **UI**: [[React_Lua]] (replacing legacy [[Roact_Legacy]]), [[Fusion]], Vide; state stores Rodux (legacy), Reflex and Charm; see UI State Management. TopbarPlus (by 1ForeverHD) for the top bar.
- **Networking**: ByteNet, Zap, Blink, BridgeNet2, Red, Warp; compared in Networking Libraries, with codegen in Zap and Blink IDL.
- **Combat**: FastCast (several forks exist) for projectiles; see Projectile Systems.
- **ECS**: Jecs and Matter; see ECS Architecture.
- **Frameworks**: Knit (archived), Flamework; see Single Script Architecture for the framework-free route.
- **Testing**: TestEZ and Jest-Lua; see Testing Frameworks.
- **Utilities**: RbxUtil by Sleitnick (TableUtil, Timer, Streamable and more) and Nevermore by Quenty are large collections worth browsing.

## Example
Pulling dependencies with Wally (a manifest fragment; verify package names and versions on the registry before use):
```toml
[package]
name = "yourname/yourgame"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dependencies]
# Signal = "scope/name@version"
```
Require them through the generated Packages folder, then wrap in your own thin interface so a library swap is cheap.

## Gotchas and best practices
- Check the repository's last commit, open issues and whether the type annotations are `--!strict` clean.
- Avoid pulling Toolbox modules by asset id; see Backdoors and Malicious Models.
- A library that duplicates an engine feature may be obsolete: for example the Task Library replaced old scheduler libraries.
- Pin versions and review upgrades; see GitHub Actions CI CD.
- Wrap third-party APIs behind your own modules to limit lock-in.

## Related
- [[Open_Source_Projects_to_Study]] — full codebases rather than libraries
- [[Deprecated_APIs_and_Migrations]] — which popular modules are legacy
- [[Essential_Resources]] — where to find new ones
