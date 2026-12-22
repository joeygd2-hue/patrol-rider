---
aliases: [Studio workflow vs Git workflow, Team Create vs Rojo, Script Sync]
tags:
  - roblox-dev
  - toolchain/workflow
type: architecture
last_updated: 2026-12-12
status: complete
---
# Studio vs Filesystem Workflow
> You can develop entirely in Studio with Team Create, entirely from files with Rojo and Git, or in a hybrid; each trades convenience against code review, automation and merge safety.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Roblox places are binary files authored by Studio, and Team Create syncs edits live between collaborators through Roblox's servers. That is excellent for building maps and UI together but gives no pull requests, no meaningful diffs, and limited rollback beyond version history. Moving code to the filesystem with [[Rojo]] brings Git, code review, linting ([[Selene]], [[StyLua]]) and [[GitHub_Actions_CI_CD]], at the cost of setup and a split between code and visually authored content.

## How it works
**Studio-only (Team Create)**
- Fast onboarding, live co-editing, built-in script editor with Studio's analysis, Script Sync-style local editing available in newer Studio features (check current docs for external editor integration and its limits).
- Weak for merge conflicts, review and automation; version history is place-level.

**Filesystem (Rojo + Git)**
- Source of truth for scripts is the repository; [[Wally]] manages packages; [[Luau_LSP]] gives editor intelligence; CI publishes through [[Open_Cloud]].
- Non-script content is exported as `.rbxm` files or stored in a base place file that the Rojo project merges with.

**Hybrid (most common in teams)**
- Code in Git and synced one-way into Studio; builders work in Team Create on maps, lighting and UI; models are exported and committed, or imported into the place file at release.
- Define ownership: scripts belong to the repo, content belongs to the place. Never let both edit the same instance.

## Example
```json
{
  "name": "Hybrid",
  "tree": {
    "$path": "base.rbxl",
    "ServerScriptService": { "Server": { "$path": "src/server" } },
    "ReplicatedStorage": { "Shared": { "$path": "src/shared" } }
  }
}
```
Here `base.rbxl` holds map and UI authored in Studio, while code folders overlay it. Exact project-file semantics for a `$path` to a place file should be confirmed in current Rojo docs.

## Gotchas and best practices
- Decide the source of truth per asset type early; migrating later is painful. `rojo syncback` helps import an existing place.
- Do not edit synced scripts in Studio unless your sync mode supports it; edits get overwritten.
- UI built visually ([[GUI_Fundamentals]]) is hard to diff; consider a code-driven UI approach ([[React_Lua]], [[Fusion]]) when UI is large.
- Models and terrain stay binary, so use separate rbxm files per area to limit merge conflicts.
- Plugins can bridge gaps, for instance exporting selected content ([[Studio_Plugins_Development]]).
- Keep a staging place for CI deploys so Team Create sessions are not disturbed.
- Test in Studio Play modes regardless of workflow; filesystem checks do not replace in-engine verification ([[Engine_Quirks_and_Gotchas]]).

## Related
- [[Rojo]] — the enabling tool.
- [[GitHub_Actions_CI_CD]] — automation unlocked by files.
- [[Studio_Plugins_Development]] — extend Studio for the workflow.
- [[Luau_LSP]] — editor support off-Studio.
- [[Toolchain_Managers]] — keeps team tools aligned.
