---
aliases: [Wally, Wally package manager, wally.toml]
tags:
  - roblox-dev
  - toolchain/packages
type: framework
last_updated: 2026-12-12
status: complete
---
# Wally
> Wally is a package manager for Roblox Luau: you declare dependencies in `wally.toml`, run `wally install`, and get a `Packages` folder that [[Rojo]] syncs into the game.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Wally resolves semver dependencies from a registry (the default public one is on GitHub, with `scope/name` package identifiers). Packages are split into **realms**, which control where they may be required: `shared` (client and server), `server`, and `dev`. Each realm gets its own folder (`Packages`, `ServerPackages`, `DevPackages`), so server-only code never replicates to clients. See [[Studio_vs_Filesystem_Workflow]] for the surrounding workflow and [[Pesde]] for the newer alternative.

## How it works
- `wally init` creates `wally.toml`; `wally install` writes `Packages/` plus `wally.lock`. Commit the lockfile, not the folders.
- Each dependency line is `Alias = "scope/name@version"`. The alias becomes the filename you `require`.
- Wally generates small **link modules** at the top of `Packages/` that re-export the real package, so transitive dependencies resolve through `_Index`. Because of that, packages must be mapped as a folder via `$path` in `default.project.json`.
- `wally package` and `wally publish` publish your own library; you need to authenticate with `wally login`.
- Type-only exports for [[Luau_LSP]] require `wally-package-types` run against the sourcemap, otherwise typed packages show as `any` in the editor.

## Example
```toml
[package]
name = "myscope/mygame"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dependencies]
Promise = "evaera/promise@4.0.0"
Signal = "sleitnick/signal@2.0.0"

[server-dependencies]
ProfileStore = "lm-loleris/profilestore@1.0.0"

[dev-dependencies]
TestEZ = "roblox/testez@0.4.1"
```
Version numbers above are illustrative; check the registry for current releases.

## Gotchas and best practices
- Server-only libraries ([[ProfileStore]], secrets handling) belong in `[server-dependencies]` so they stay out of client memory and cannot be read by exploiters.
- Pin exact versions for packages you depend on in production; a floating caret range can pull in a breaking change during CI.
- Wally has no postinstall hooks; code generation or patching goes in your own scripts or in [[Darklua]].
- Many popular libraries ([[Promise_Library]], [[Signal_Libraries]], [[Cleanup_Libraries]]) are available both from Wally and as plain copies; prefer Wally for reproducibility.
- In [[GitHub_Actions_CI_CD]], cache the Wally output keyed on `wally.lock`.
- Install the CLI via [[Toolchain_Managers]] so every contributor shares one version.
- Packages are loaded with [[ModuleScripts_and_require]]; cyclic requires between packages still deadlock or error.

## Related
- [[Rojo]] — maps the generated package folders into the DataModel.
- [[Pesde]] — alternative package manager with multiple targets.
- [[Toolchain_Managers]] — pins the Wally binary.
- [[Testing_Frameworks]] — dev-dependencies for test runners.
- [[ModuleScripts_and_require]] — how packages are consumed at runtime.
