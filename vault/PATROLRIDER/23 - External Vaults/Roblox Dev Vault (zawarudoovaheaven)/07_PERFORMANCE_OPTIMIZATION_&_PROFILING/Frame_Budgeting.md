---
aliases: [Frame Budgeting, Time Slicing, Throttled Updates]
tags:
  - roblox-dev
  - performance/patterns
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Frame Budgeting
> Frame budgeting caps how much work you do per frame so big jobs finish over many frames without hitching.

Up: [[MOC_Performance]]

## Overview
A 60 FPS frame has about 16.6 ms; mobile devices and servers have less headroom than a dev PC. One system doing 10 ms of work in a single frame produces a visible hitch even if its average cost is low. Budgeting turns spikes into a smooth, bounded cost: process N items or M milliseconds per frame, and carry the rest to the next.

## Pattern
- **Time-sliced loops**: work through a queue until `os.clock()` passes a per-frame deadline, then yield to the next frame.
- **Round-robin updates**: update 1/k of entities each frame, so each entity ticks every k frames. Good for AI, LOD checks and UI refresh.
- **Throttling by rate**: low-importance updates at 4 to 10 Hz instead of every frame. Accumulate `dt` and skip.
- **Distance or priority tiers**: near or visible entities tick often, distant ones rarely.
- **Spread startup work**: pool creation, map generation and cache building across frames after join rather than before the loading screen ends. See [[Object_Pooling]] and [[Procedural_Generation]].

## Example
```lua
--!strict
local RunService = game:GetService("RunService")

local queue: {() -> ()} = {}
local BUDGET_SECONDS = 0.004 -- 4 ms per frame

local function enqueue(job: () -> ())
	table.insert(queue, job)
end

RunService.Heartbeat:Connect(function()
	debug.profilebegin("JobQueue")
	local deadline = os.clock() + BUDGET_SECONDS
	local head = 1
	while head <= #queue and os.clock() < deadline do
		queue[head]()
		head += 1
	end
	if head > 1 then
		-- compact consumed jobs
		table.move(queue, head, #queue + head, 1)
		for i = #queue - head + 2, #queue do queue[i] = nil end
	end
	debug.profileend()
end)
```
Simplify compaction by using a ring buffer or index pointer if the queue is large.

## Gotchas and best practices
- Pick the right event: `Heartbeat` for simulation, `PreRender` for visuals tied to camera. See [[RunService_and_Frame_Events]].
- Always keep a minimum of one item per frame so the queue cannot starve.
- A long `task.wait()` loop is not a budget; yielding gives no control over how much runs per resume.
- Verify the improvement in the [[MicroProfiler]] by labeling the budgeted scope with `debug.profilebegin`.
- Stagger first runs (random offset per entity) so round-robin groups do not all align and spike together.
- Heavy pure computation may be better in [[Parallel_Luau]] than sliced serially.
- Tune budgets per platform; use less on mobile. See [[Rendering_and_Mobile_Performance]].

## Related
- [[Task_Library]] — task.defer and wait for yielding between slices
- [[Steering_and_Crowds]] — round-robin AI updates
- [[Level_of_Detail]] — throttled distance checks
- [[Luau_Micro_Optimizations]] — make each slice cheaper too
- [[Task_Scheduler]] — where Heartbeat jobs run in the frame
