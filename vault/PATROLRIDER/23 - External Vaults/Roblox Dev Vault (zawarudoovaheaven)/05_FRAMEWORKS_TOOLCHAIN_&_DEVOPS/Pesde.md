---
aliases: [Pesde, pesde package manager]
tags:
  - roblox-dev
  - toolchain/packages
type: framework
last_updated: 2026-12-12
status: complete
---
# Pesde
> Pesde is a newer package manager for Luau that targets Roblox, Lune and plain Luau from one manifest, positioned as a more capable alternative to [[Wally]].

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Pesde keeps a `pesde.toml` manifest and installs dependencies with a `pesde install`. Unlike Wally, a package declares a **target environment** (Roblox, Roblox server, Lune, or Luau), so the same ecosystem can serve in-engine game code and standalone scripts run under [[Lune]]. It can also install packages that originate from other registries (including Wally and GitHub) and supports scripts, bin packages and an index with a configurable registry. Treat the ecosystem as younger than Wally's: package coverage and tool integration are growing, so check current docs and the package index before committing a project to it.

## How it works
- The manifest names the package, its target, and dependencies split between normal, peer and dev groups.
- `pesde install` writes dependencies into a packages directory and a lockfile. For the Roblox target, the layout is designed to be mapped with [[Rojo]] just like Wally output.
- Realm separation is handled through the target and dependency kind rather than Wally's three realm folders, so server-only code stays server-side.
- Pesde can install CLI tools declared as dependencies, overlapping with [[Toolchain_Managers]] such as Rokit.
- Because a package targeting Lune can use filesystem and process APIs, keep Roblox and Lune targets clearly separated; a Roblox build must never `require` a Lune-only module.

## Example
```toml
name = "myscope/mygame"
version = "0.1.0"
target.environment = "roblox"
target.lib = "src/init.luau"

[indices]
default = "https://github.com/pesde-pkg/index"

[wally_indices]
default = "https://github.com/UpliftGames/wally-index"

[dependencies]
promise = { wally = "evaera/promise", version = "^4.0.0" }
```
Field names change between releases; verify against the current manifest reference before copying.

## Gotchas and best practices
- Choose one package manager per project. Mixing [[Wally]] and Pesde folders in the same tree gets confusing, although Pesde can wrap Wally packages.
- Commit the lockfile; do not commit installed package directories.
- Run it in [[GitHub_Actions_CI_CD]] through a pinned binary so builds are reproducible.
- Libraries you publish should declare the narrowest target they actually support; a pure-Luau library with no engine APIs can target plain Luau and be reused in [[Lune]] tests.
- Typed exports and sourcemaps still need to reach [[Luau_LSP]]; confirm editor support for your layout.
- Migration from Wally is mostly a dependency-translation job plus updating `$path` entries in the Rojo project.

## Related
- [[Wally]] — the established registry-based alternative.
- [[Rojo]] — syncs installed packages into Studio.
- [[Lune]] — a runtime target for Pesde packages.
- [[Toolchain_Managers]] — overlapping tool installation.
- [[Luau_Language_Overview]] — the language all targets share.
