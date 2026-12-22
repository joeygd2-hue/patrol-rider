---
aliases: [Steering Behaviors, Crowd Simulation, Boids]
tags:
  - roblox-dev
  - systems/ai
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Steering and Crowds
> Steering behaviors turn simple per-agent vector rules such as seek, flee, and separation into believable movement, and with spatial bucketing they let you move hundreds of NPCs cheaply.

Up: [[MOC_Game_Systems]]

## Overview
[[PathfindingService]] answers "which route", but it is heavy per agent and ignores neighbours. Steering adds local reactions: each agent computes a desired velocity from weighted forces, then moves. Crowds, flocks, zombies, and swarms use the same rules, and because the agents are plain data you can skip Humanoids and physics entirely.

## How it works
- **Seek:** `desired = (target - pos).Unit * maxSpeed`; steering force is `desired - velocity`.
- **Flee:** seek's negation. **Arrive:** scale speed down inside a slowing radius.
- **Separation:** sum of vectors pointing away from neighbours within a radius, weighted by inverse distance. **Alignment** and **cohesion** complete classic boids.
- **Obstacle avoidance:** cast a short ray or shapecast ahead ([[Raycasting_and_Spatial_Queries]]) and add a lateral push.
- Blend forces with weights, clamp to max force, integrate: `vel += force * dt`, `vel = vel:Max/Clamp`, `pos += vel * dt`.
- **Spatial hash:** bucket agents by `floor(pos / cellSize)` so neighbour queries only visit nearby cells, turning O(n^2) into roughly O(n).

## Server cost
Simulating many humanoid NPCs on the server is expensive: Humanoid state, physics, replication, and animation all multiply. Cheaper tiers: simulate lightweight data on the server and move anchored models with `workspace:BulkMoveTo` ([[Object_Pooling]]); or run crowd visuals purely on the client from a seed plus server events, since background crowds do not need authority. Reserve full pathfinding and Humanoids for the few NPCs near players, using [[Level_of_Detail]] style tiers. Update far agents less often ([[Frame_Budgeting]]), and consider [[Parallel_Luau]] for the force pass.

## Example
```lua
local function separation(agent, neighbours, radius: number): Vector3
	local push = Vector3.zero
	for _, other in neighbours do
		local offset = agent.pos - other.pos
		local d = offset.Magnitude
		if d > 0 and d < radius then
			push += offset.Unit * (1 - d / radius)
		end
	end
	return push
end

local function step(agent, target: Vector3, neighbours, dt: number)
	local toTarget = target - agent.pos
	local seek = (toTarget.Magnitude > 1e-3 and toTarget.Unit or Vector3.zero) * agent.maxSpeed - agent.vel
	local force = seek + separation(agent, neighbours, 4) * 2
	local vel = agent.vel + force * dt
	if vel.Magnitude > agent.maxSpeed then
		vel = vel.Unit * agent.maxSpeed
	end
	agent.vel = vel
	agent.pos += vel * dt
end
```

## Gotchas and best practices
- Zero-length vectors make `.Unit` NaN; guard magnitudes ([[Vector_Type_and_Library]], [[Number_Precision_and_Math]]).
- Ground-snap agents with a downward raycast at a lower rate than movement.
- Cap total agents per server and per player area.

## Related
- [[PathfindingService]] — global routing
- [[Behavior_Trees]] — decision layer above steering
- [[Frame_Budgeting]] — update tiers
- [[Parallel_Luau]] — parallel force computation
- [[Object_Pooling]] — cheap model recycling
- [[Level_of_Detail]] — AI and visual LOD
