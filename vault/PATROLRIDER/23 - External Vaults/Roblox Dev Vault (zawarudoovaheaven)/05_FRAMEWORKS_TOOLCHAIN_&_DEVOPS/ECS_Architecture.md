---
aliases: [ECS, Entity Component System, ECS architecture]
tags:
  - roblox-dev
  - framework/ecs
type: architecture
last_updated: 2026-12-12
status: complete
---
# ECS Architecture
> An Entity Component System stores game state as plain data components attached to entity IDs and runs systems that query those components, trading object-oriented convenience for data-oriented speed and decoupling.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
In OOP-style Roblox code, behaviour lives inside objects ([[OOP_with_Metatables]]). In ECS, an **entity** is just an ID, **components** are data (Position, Health, Poisoned), and **systems** are functions that each frame iterate every entity having a given set of components. Behaviour emerges from component combinations rather than class hierarchies, so adding "burning" to an enemy means adding a component, not subclassing. Libraries: [[Jecs]] (archetype-based, fast) and [[Matter]] (earlier, with hot reload and a debugger).

## How it works
- **Archetypes** (in Jecs): entities with identical component sets are stored together in contiguous arrays. Queries iterate matching archetypes, giving cache-friendly loops and cheap component membership checks.
- **Systems** run in a defined order from a scheduler, commonly bound to `Heartbeat` ([[RunService_and_Frame_Events]]); order matters for correctness (input, then AI, then physics reconciliation, then replication).
- **Events as data**: instead of signals, systems often write events into queues or components that later systems consume.
- **Bridging to the engine**: Roblox instances are not ECS entities. You store the `Instance` as a component, and a render/sync system copies simulation state onto parts or models. Tags via [[CollectionService_and_Tags]] spawn entities from placed content.
- **Replication**: to send state to clients you replicate component deltas, aligning with [[Delta_Compression_and_Snapshots]] and [[Network_Bandwidth_Budget]].

## Example
```lua
--!strict
-- Minimal hand-rolled ECS sketch (not a library).
local positions: { [number]: Vector3 } = {}
local velocities: { [number]: Vector3 } = {}

local nextId = 0
local function spawn(pos: Vector3, vel: Vector3): number
	nextId += 1
	positions[nextId] = pos
	velocities[nextId] = vel
	return nextId
end

local function movementSystem(dt: number)
	for id, vel in velocities do
		local pos = positions[id]
		if pos then
			positions[id] = pos + vel * dt
		end
	end
end

game:GetService("RunService").Heartbeat:Connect(movementSystem)
spawn(Vector3.zero, Vector3.new(1, 0, 0))
```

## Gotchas and best practices
- ECS pays off for hundreds to thousands of similar entities (bullets, NPC swarms, projectiles in [[Projectile_Systems]]). For a handful of unique objects it is overhead; plain modules are simpler.
- Components should be data only; resist stuffing methods into them.
- Debuggability suffers without tooling: a debugger like [[Matter]]'s is valuable.
- Mixing with Roblox physics and Humanoids is awkward; decide which side owns each property.
- Measure with [[MicroProfiler]] and [[Benchmarking_Methodology]] before assuming ECS is faster for your case.
- Roblox's own engine uses instance trees; do not try to replace them wholesale.

## Related
- [[Jecs]] — high-performance library.
- [[Matter]] — earlier library with debugger.
- [[Object_Pooling]] — related data-reuse technique.
- [[Projectile_Systems]] — a good fit for ECS.
- [[OOP_with_Metatables]] — the paradigm ECS contrasts with.
