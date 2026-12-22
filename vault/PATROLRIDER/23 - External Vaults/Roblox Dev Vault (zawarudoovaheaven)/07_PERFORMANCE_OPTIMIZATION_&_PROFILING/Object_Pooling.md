---
aliases: [Object Pooling, Part Pooling, Instance Reuse]
tags:
  - roblox-dev
  - performance/patterns
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Object Pooling
> Pooling reuses a fixed set of instances instead of creating and destroying them repeatedly, cutting allocation, GC pressure and replication churn.

Up: [[MOC_Performance]]

## Overview
Cloning, parenting and destroying parts and effects costs CPU and generates garbage; on the server it also generates replication traffic (see [[Network_Performance]]). Projectiles, hit effects, damage numbers and pickups spawn constantly, so recycling them is a standard optimization. Measure first: for rare spawns pooling only adds complexity.

## Pattern
1. Pre-create N objects at load and park them (anchored, hidden, or far from the playfield).
2. `acquire()` pops one, resets state, moves it into play.
3. `release()` resets and returns it. Grow the pool if empty, up to a cap.
4. Park cheaply: for client-only visuals, keep the object parented but move it far offscreen with a CFrame, or set `Parent = nil` for objects you will reparent soon. Setting Parent has a cost, so which is cheaper depends on your case; measure with the [[MicroProfiler]].
5. Move many objects at once with `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)` (or `FireCFrameChanged` omitted for speed) instead of per-part `CFrame` sets.

## Example
```lua
--!strict
local Pool = {}
Pool.__index = Pool

export type Pool = typeof(setmetatable({} :: {
	template: BasePart,
	free: {BasePart},
	parkCFrame: CFrame,
}, Pool))

function Pool.new(template: BasePart, size: number): Pool
	local self = setmetatable({
		template = template,
		free = table.create(size),
		parkCFrame = CFrame.new(0, -5000, 0),
	}, Pool)
	for i = 1, size do
		local p = template:Clone()
		p.Anchored = true
		p.CFrame = self.parkCFrame
		p.Parent = workspace
		self.free[i] = p
	end
	return self
end

function Pool.acquire(self: Pool): BasePart
	local p = table.remove(self.free) or self.template:Clone()
	p.Parent = workspace
	return p
end

function Pool.release(self: Pool, p: BasePart)
	p.CFrame = self.parkCFrame
	table.insert(self.free, p)
end

return Pool
```
See [[OOP_with_Metatables]] for the class idiom.

## Gotchas and best practices
- Reset everything on reuse: transparency, tags, attributes, connections, tween state. Stale state is the classic pooling bug.
- Disconnect and clear per-use connections; see [[Memory_Leaks]] and [[Cleanup_Libraries]].
- Do not pool objects that replicate unless necessary: moving a replicated pooled part still sends property updates. Prefer pooling on the client for visuals, with the server sending a lightweight event.
- Particle emitters: pool the holder and call `:Emit`, rather than creating emitters.
- Cap pool size so a spike does not pin memory forever; see [[Memory_Categories]].
- [[Projectile_Systems]] and hit effects are the best candidates.

## Related
- [[Instance_Lifecycle_and_Destroy]] — the cost you are avoiding
- [[Projectile_Systems]] — highest-churn use case
- [[Frame_Budgeting]] — spread pool warmup across frames
- [[Table_Library_and_Freezing]] — table.create and table.remove used here
