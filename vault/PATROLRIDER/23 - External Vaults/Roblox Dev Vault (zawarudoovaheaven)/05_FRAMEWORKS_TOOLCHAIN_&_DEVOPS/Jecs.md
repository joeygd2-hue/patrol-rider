---
aliases: [Jecs, Jecs ECS, jecs library]
tags:
  - roblox-dev
  - framework/ecs
type: framework
last_updated: 2026-12-12
status: complete
---
# Jecs
> Jecs is a fast, archetype-based Entity Component System library for Luau, with queries, tags and entity relationships inspired by Flecs.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Jecs targets games with many entities where iteration speed matters. It implements the concepts in [[ECS_Architecture]] with archetype storage, so entities sharing a component set live in tightly packed arrays. Beyond plain components it supports **tags** (components without data), **pairs/relationships** (such as `ChildOf` or "Likes, Apples"), cached queries, and observers that fire on component add, change or remove. It is a data library only: you provide the scheduler, usually on `Heartbeat` ([[RunService_and_Frame_Events]]). [[Matter]] is the older alternative with a built-in loop and debugger.

## How it works
- `jecs.world()` creates a world (older releases used `jecs.World.new()`). `world:entity()` returns an ID; `world:component()` registers a component ID; `world:set(e, Comp, value)` writes data; `world:get(e, Comp)` reads it.
- Queries: `world:query(A, B):with(C):without(D)` yields entities with A and B and C but not D, returning component values. Iterate with a generic `for`; see [[Generalized_Iteration]]. Cache queries (`:cached()`) when reused each frame.
- Relationships: pairs let you model hierarchies and ownership with queries over targets.
- Deletion during iteration is hazardous in any ECS; defer structural changes (add/remove component) to the end of the system or use a command buffer.
- Typed usage: components can be created with a type argument so `get` returns a typed value under the Luau type checker ([[Luau_Type_System]]).
- Install through [[Wally]] or [[Pesde]], then require it like any package.

## Example
```lua
--!strict
local jecs = require(game.ReplicatedStorage.Packages.jecs)

local world = jecs.world()
local Position = world:component() :: jecs.Entity<Vector3>
local Velocity = world:component() :: jecs.Entity<Vector3>
local Frozen = world:component() -- tag

local e = world:entity()
world:set(e, Position, Vector3.zero)
world:set(e, Velocity, Vector3.new(0, 5, 0))

local movers = world:query(Position, Velocity):without(Frozen):cached()

game:GetService("RunService").Heartbeat:Connect(function(dt)
	for id, pos, vel in movers do
		world:set(id, Position, pos + vel * dt)
	end
end)
```
API shapes change between releases; confirm against the current Jecs docs.

## Gotchas and best practices
- Components are IDs, not names; keep them in one shared module so client and server agree.
- Keep component values immutable-ish and replace them via `set`; mutating a table stored in a component bypasses change observers.
- Use [[Object_Pooling]] for entity-backed instances rather than creating Parts per entity.
- Profile with [[MicroProfiler]] and compare against a plain-table version using [[Benchmarking_Methodology]] before committing to ECS.
- Replicate components selectively; sending whole archetypes wastes [[Network_Bandwidth_Budget]].
- Docs and ecosystem are younger than the Roblox standard libraries; pin versions.

## Related
- [[ECS_Architecture]] — concepts behind the library.
- [[Matter]] — earlier ECS with debugger.
- [[Wally]] — installation route.
- [[Generalized_Iteration]] — how query results are consumed.
- [[Projectile_Systems]] — typical high-count use case.
