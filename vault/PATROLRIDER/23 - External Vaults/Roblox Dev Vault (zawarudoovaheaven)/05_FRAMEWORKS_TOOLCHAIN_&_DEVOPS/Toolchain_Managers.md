---
aliases: [Aftman, Rokit, Foreman, toolchain managers]
tags:
  - roblox-dev
  - toolchain/cli
type: framework
last_updated: 2026-12-12
status: complete
---
# Toolchain Managers
> Aftman, Rokit and Foreman pin the exact versions of CLI tools (Rojo, Wally, Selene, StyLua, Lune) per project so every contributor and CI run uses the same binaries.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Roblox tooling is a set of standalone executables, most hosted on GitHub releases. Without pinning, one developer's [[Rojo]] drifts from another's and CI breaks mysteriously. A toolchain manager reads a manifest checked into the repo and installs matching versions. The lineage: **Foreman** (original, now unmaintained), **Aftman** (successor, also largely superseded), and **Rokit** (the currently recommended fast successor; verify current status in its repository).

## How it works
- A manifest (`rokit.toml` or `aftman.toml`) lists `name = "owner/repo@version"` entries under `[tools]`; `foreman.toml` uses `name = { source = "owner/repo", version = "..." }` instead.
- `rokit install` (or `aftman install`) downloads each release asset for your platform and exposes it through shims on your `PATH`. Running `rojo` inside the project resolves to the pinned version; outside it, to your global default.
- Trust: the first install of a new tool asks you to trust the source repository, because you are downloading executables. Only trust repos you recognise.
- Typical tools to pin: [[Rojo]], [[Wally]], [[Selene]], [[StyLua]], [[Lune]], [[Darklua]], Luau-LSP binaries and `run-in-roblox` for [[Testing_Frameworks]].
- Private or rate-limited GitHub downloads need a token; CI should supply `GITHUB_TOKEN` to avoid anonymous rate limits.

## Example
```toml
# rokit.toml
[tools]
rojo = "rojo-rbx/rojo@7.4.4"
wally = "UpliftGames/wally@0.3.2"
selene = "Kampfkarren/selene@0.27.1"
stylua = "JohnnyMorganz/StyLua@0.20.0"
lune = "lune-org/lune@0.8.9"
```
Versions are illustrative; use the latest stable releases.

## Gotchas and best practices
- Commit the manifest, never the downloaded binaries.
- In [[GitHub_Actions_CI_CD]], install the manager itself with a maintained setup action, then run `install` and cache its tool directory.
- Do not mix managers in one repo; pick Rokit for new projects.
- Update tools deliberately: bump a version in a dedicated commit so a formatter change from [[StyLua]] does not pollute feature diffs.
- Antivirus software on Windows sometimes quarantines freshly downloaded unsigned CLIs; this is a local environment issue, not a pinning bug.
- [[Pesde]] can also manage tools, so avoid declaring the same tool twice.
- Document the bootstrap command in the README so new contributors reach a working environment in two steps. See [[Studio_vs_Filesystem_Workflow]] for the wider onboarding picture.

## Related
- [[Rojo]] — the most commonly pinned tool.
- [[Selene]] — linter pinned alongside.
- [[StyLua]] — formatter pinned alongside.
- [[GitHub_Actions_CI_CD]] — uses the manifest for reproducible builds.
- [[Roblox_Lua_Style_Guide]] — conventions the pinned linters enforce.
