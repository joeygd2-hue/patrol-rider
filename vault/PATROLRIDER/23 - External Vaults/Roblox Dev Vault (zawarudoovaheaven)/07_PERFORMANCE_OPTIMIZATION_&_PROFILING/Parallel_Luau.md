---
aliases: [Parallel Luau, Multithreading, Actors parallelism]
tags:
  - roblox-dev
  - performance/parallel
type: concept
last_updated: 2026-12-12
status: complete
---
# Parallel Luau
> Parallel Luau lets scripts under Actors run on separate worker threads, but only code that avoids shared mutable engine state benefits.

Up: [[MOC_Performance]]

## Overview
Roblox normally runs all Luau on one main thread inside the [[Task_Scheduler]]. Parallel Luau splits the DataModel into isolated units called Actors (see [[Actors_and_SharedTable]]); scripts parented under different Actors can execute at the same time on multiple cores. It pays off for CPU-bound, data-parallel work: many NPCs doing raycasts and pathing math, procedural generation, bulk simulation. It does nothing for rendering, physics or network cost, and it adds complexity, so profile first with the [[Script_Profiler]].

## How it works
- A frame is divided into serial and parallel phases. Code runs serial by default.
- `task.desynchronize()` moves the current thread into the parallel phase; `task.synchronize()` returns it to serial. Event handlers can be connected with `:ConnectParallel`.
- Each Actor is its own execution unit. Scripts in one Actor run serially relative to each other, while different Actors can overlap. More Actors than cores is fine; the engine schedules them.
- Engine APIs carry a thread-safety level (documented per member): "Unsafe" members error in parallel, "Read Parallel" members can be read but not written, "Safe" members work freely, and "Local Safe" members are safe only for objects within the same Actor. Check current docs for each member you rely on.
- Writes to the DataModel (setting Position, Parent, most properties) must happen after `task.synchronize()`. Typical shape: compute in parallel, collect results, synchronize, apply.
- Data crosses Actors by messaging or `SharedTable`, not by sharing plain tables. Plain Luau tables are not shared between Actors.

## Example
```lua
--!strict
-- Script is a descendant of an Actor
local RunService = game:GetService("RunService")
local npcs: {Model} = {}
for _, child in script.Parent:GetChildren() do
	if child:IsA("Model") then table.insert(npcs, child) end -- skip this Script itself
end

RunService.Heartbeat:ConnectParallel(function(dt: number)
	local targets = table.create(#npcs)
	for i, npc in npcs do
		local root = npc.PrimaryPart
		if root then
			local hit = workspace:Raycast(root.Position, root.CFrame.LookVector * 20)
			targets[i] = if hit then hit.Position else root.Position + root.CFrame.LookVector * 20
		end
	end
	task.synchronize() -- required before writes
	for i, npc in npcs do
		local pos = targets[i]
		if pos and npc.PrimaryPart then
			npc.PrimaryPart.AssemblyLinearVelocity = (pos - npc.PrimaryPart.Position).Unit * 8
		end
	end
end)
```

## Gotchas and best practices
- Switching phases has a cost; batch work so each frame does one desync and one sync, not many.
- Parallel code that does almost nothing is slower than serial. Measure with [[MicroProfiler]] labels.
- Do not parent the same hot scripts under one Actor and expect speedup; spread work across many Actors (a pool sized near core count is common).
- Yielding inside a parallel phase can resume the thread in a different phase than you expect; check current docs and call `task.desynchronize()` again after a yield if needed.
- Pair with [[Native_Code_Generation]] for pure-math kernels and [[Vector_Type_and_Library]] for cheap vector math.
- Deterministic ordering is not guaranteed across Actors; do not depend on it.

## Related
- [[Actors_and_SharedTable]] — messaging and shared data between Actors
- [[Task_Library]] — desynchronize and synchronize live here
- [[Task_Scheduler]] — where parallel phases sit in the frame
- [[Frame_Budgeting]] — the single-threaded alternative for spreading work
- [[Raycasting_and_Spatial_Queries]] — a classic parallel-friendly workload
- [[Steering_and_Crowds]] — crowd simulation is a good candidate
