---
aliases: [Lune, Lune runtime, Luau scripting runtime]
tags:
  - roblox-dev
  - toolchain/runtime
type: framework
last_updated: 2026-12-12
status: complete
---
# Lune
> Lune is a standalone Luau runtime with filesystem, process, network and Roblox place-file libraries, used for build scripts, automation and tests outside the engine.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Lune runs Luau scripts the way Node or Python would, but with the same language Roblox uses ([[Luau_Language_Overview]]). That means shared logic can be tested off-engine, and tooling can be written in the language your team already knows. It ships standard libraries such as `@lune/fs`, `@lune/process`, `@lune/net`, `@lune/serde`, `@lune/task` and `@lune/roblox`. Roblox-specific code that touches the engine cannot run in Lune, but pure modules can.

## How it works
- `lune run script.luau` executes a script. Scripts in a `.lune` directory can be run by name.
- Requires use string paths with aliases from `.luaurc`, e.g. `require("@lune/fs")` or relative `./helper`.
- `@lune/roblox` can read and write `.rbxl`/`.rbxm` files as a DataModel, create instances, change properties and serialize back. Useful for batch edits, asset audits and generating places in [[GitHub_Actions_CI_CD]].
- `@lune/net` performs HTTP requests, so Lune can call [[Open_Cloud]] endpoints for publishing or data jobs.
- `@lune/serde` encodes JSON, TOML and compression formats.
- Because the [[Task_Library]] equivalent exists as `@lune/task`, async patterns mirror Roblox's ([[Coroutines]] under the hood).
- It can run unit tests for pure Luau modules; see [[Testing_Frameworks]].

## Example
```lua
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local file = fs.readFile("build/game.rbxl")
local game = roblox.deserializePlace(file)

local count = 0
for _, descendant in game:GetDescendants() do
	if descendant:IsA("Script") and descendant.Source:find("wait%(") then
		count += 1
		print("legacy wait() in", descendant:GetFullName())
	end
end
print(`{count} scripts use wait()`)
```

## Gotchas and best practices
- Lune implements only part of the Roblox API surface in `@lune/roblox`; properties of newer classes may be missing. Check current docs.
- Do not assume engine services exist; guard shared modules so they `require` only engine-free code when run in tests.
- Pin the version with [[Toolchain_Managers]]; library APIs have changed between releases.
- Keep secrets such as Open Cloud keys in environment variables and CI secrets, never in the script ([[Secrets_Store]] is the in-game equivalent for runtime).
- Dependencies for Lune scripts can come from [[Pesde]].
- Scripts mutating a place file should write to a new output file, not overwrite the source.

## Related
- [[Testing_Frameworks]] — unit tests that run in Lune.
- [[Open_Cloud]] — HTTP APIs scripts commonly call.
- [[Pesde]] — package manager with a Lune target.
- [[Darklua]] — another build-time transformer.
- [[Luau_Language_Overview]] — the shared language.
