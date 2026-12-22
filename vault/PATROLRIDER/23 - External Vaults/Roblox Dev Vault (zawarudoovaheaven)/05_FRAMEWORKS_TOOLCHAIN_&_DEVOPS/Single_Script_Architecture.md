---
aliases: [Single Script Architecture, SSA, one script bootstrap]
tags:
  - roblox-dev
  - framework/architecture
type: architecture
last_updated: 2026-12-12
status: complete
---
# Single Script Architecture
> Put one Script on the server and one LocalScript on the client that require every other module in a controlled order, so startup is explicit and everything else is a ModuleScript.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Scattering many independent Scripts around the DataModel makes load order unpredictable and logic hard to test. In the single-script pattern, a lone bootstrap script per side walks a folder of modules, `require`s each (see [[ModuleScripts_and_require]]), then calls their lifecycle methods. This gives deterministic initialization, simple dependency graphs, and code that is easy to sync from disk with [[Rojo]]. With `RunContext` ([[Script_RunContext]]) you can even use a single bootstrap Script in a shared location, but the classic server/client split remains the norm.

## How it works
- **Discovery**: the loader iterates `Modules:GetChildren()` (or descendants) and requires each ModuleScript, collecting returned tables.
- **Phases**: call `init()` on all modules first, so each can create state and register itself, then `start()` on all, so modules may rely on every other module being initialized. Add a `stop()` for tests.
- **Ordering**: use an explicit list when order matters, or declare dependencies and topologically sort; alphabetical order is fragile.
- **Isolation**: a module that errors in `init` should not silently kill the rest. Wrap in `pcall`, log with module name, and fail loudly in Studio ([[Error_Handling_pcall_xpcall]]).
- **Async start**: use [[Task_Library]] `task.spawn` for modules whose `start` yields (loops, waiting for data), so one module does not block the others.

## Example
```lua
--!strict
local ServerScriptService = game:GetService("ServerScriptService")

type Module = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local modules: { [string]: Module } = {}

for _, child in ServerScriptService.Modules:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, result = pcall(require, child)
		if ok then
			modules[child.Name] = result
		else
			warn(`Failed to load {child.Name}: {result}`)
		end
	end
end

for name, mod in modules do
	if mod.init then
		local ok, err = pcall(mod.init)
		if not ok then warn(`{name}.init failed: {err}`) end
	end
end

for name, mod in modules do
	if mod.start then
		task.spawn(mod.start)
	end
end
```

## Gotchas and best practices
- Cyclic requires between modules yield or error; break cycles by passing dependencies in `init`.
- Keep the bootstrap tiny. Frameworks like [[Knit]] and [[Flamework]] are elaborations of this idea.
- Anything that must be ready before a player joins (data loading hooks such as [[ProfileStore]] setup) goes in an early phase.
- Client scripts in `StarterPlayerScripts` run once per character-independent lifetime; scripts in StarterCharacterScripts re-run each respawn, so keep the single LocalScript out of those.
- Module-level state is shared per environment (server or client), which is a feature for services but a hazard in tests.

## Related
- [[Knit]] — a framework based on the same init/start phases.
- [[Flamework]] — DI-driven version.
- [[ModuleScripts_and_require]] — the underlying mechanism.
- [[Script_RunContext]] — alternatives to server/client script split.
- [[Rojo]] — maps `.server`/`.client` bootstrap files.
