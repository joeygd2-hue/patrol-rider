---
aliases: [Matter, Matter ECS, matter library]
tags:
  - roblox-dev
  - framework/ecs
type: framework
last_updated: 2026-12-12
status: complete
---
# Matter
> Matter is an earlier Roblox ECS library built around systems that run each frame, hooks for per-system state, hot reloading and an in-game debugger.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Matter (by evaera and contributors) popularised ECS in Roblox. Its worldview: entities and components live in a `World`; **systems** are plain functions that receive the world and optional state; a `Loop` schedules systems against events like `Heartbeat`. Its unusual feature is **hooks** (`useEvent`, `useThrottle`, `useDeltaTime`, `useHookState`), which give systems React-like local state that survives across frames and is tied to the call site. Check current docs and repository activity before adopting it for new work; [[Jecs]] is the more performance-focused modern option.

## How it works
- **World**: `world:spawn(Comp1(...), Comp2(...))` creates an entity; `world:insert`, `world:remove`, `world:get` change and read components; `world:query(Position, Velocity)` iterates.
- **Components** are created with `Matter.component("Name")`; the result is a constructor producing immutable-style component values.
- **Loop**: `loop:scheduleSystems(systems)` and `loop:begin({ default = RunService.Heartbeat })` runs systems in order each tick, with priorities.
- **Hot reload**: a `Matter.Hot` helper reloads modified system modules while the game runs in Studio, preserving world state, which makes iteration fast.
- **Debugger**: a built-in debugger UI lists systems, timings and entities, a major advantage when reasoning about [[ECS_Architecture]] state.
- **Hooks** rely on call order and location; do not call them in conditional branches.

## Example
```lua
local Matter = require(game.ReplicatedStorage.Packages.Matter)
local RunService = game:GetService("RunService")

local Health = Matter.component("Health")
local Poison = Matter.component("Poison")

local world = Matter.World.new()
world:spawn(Health({ value = 100 }), Poison({ dps = 5 }))

local function poisonSystem(world)
	for id, health, poison in world:query(Health, Poison) do
		local dt = Matter.useDeltaTime()
		world:insert(id, health:patch({ value = health.value - poison.dps * dt }))
	end
end

local loop = Matter.Loop.new(world)
loop:scheduleSystem(poisonSystem)
loop:begin({ default = RunService.Heartbeat })
```

## Gotchas and best practices
- Components are immutable values; update with `patch` and `insert`, never by mutating fields in place.
- Dependence on hook call order means systems must be deterministic in structure.
- Query iteration is not archetype-optimised like Jecs; benchmark heavy cases with [[Benchmarking_Methodology]].
- Gameplay problems like [[Status_Effects]] map nicely onto components such as Poison, and a system that ticks them.
- Replication is DIY; combine with [[Delta_Compression_and_Snapshots]] ideas and tight [[Network_Bandwidth_Budget]] control.
- Verify compatibility with the current Luau type checker before committing to strict typing ([[Type_Checking_Modes]]).

## Related
- [[ECS_Architecture]] — concepts.
- [[Jecs]] — faster archetype-based alternative.
- [[Status_Effects]] — natural component-driven feature.
- [[RunService_and_Frame_Events]] — event sources for the loop.
- [[Wally]] — install path.
