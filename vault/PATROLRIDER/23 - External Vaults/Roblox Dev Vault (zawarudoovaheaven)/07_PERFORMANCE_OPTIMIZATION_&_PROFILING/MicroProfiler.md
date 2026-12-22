---
aliases: [MicroProfiler, Micro Profiler, Ctrl+F6]
tags:
  - roblox-dev
  - performance/profiling
type: concept
last_updated: 2026-12-12
status: complete
---
# MicroProfiler
> The MicroProfiler is Roblox's per-frame timeline profiler, showing exactly which tasks ran on which thread and for how long.

Up: [[MOC_Performance]]

## Overview
Press Ctrl+F6 (Cmd+F6 on Mac) in Studio or a live client to toggle the overlay. It shows recent frames as stacked, color-coded bars: each bar is a labeled scope, wide means slow. It answers "what is the frame spending time on?" at engine level (rendering, physics, scripts, network, animation), which the [[Script_Profiler]] cannot. Use it whenever frame time, not just script time, is the question.

## How it works
- The top graph is a frame history; pause it (Ctrl+P) to freeze and inspect a frame. Click or hover a scope to see its duration. Pause is the key step: a live graph is unreadable.
- The timeline lanes are threads (main, render, worker pool). The main thread's frame follows the [[Task_Scheduler]] job order: input, script resumes, [[Physics_Engine|physics]] step, network, render prep.
- Look for scopes whose width is out of proportion: a long "Physics" lane points to [[Physics_Performance]]; long script lanes to your Luau; long render submit to [[Instancing_and_Draw_Calls]].
- Custom scopes: `debug.profilebegin("Label")` and `debug.profileend()` wrap code so it appears as its own labeled bar. They must be balanced on the same thread and are only visible when the profiler is active.
- Dumps: the profiler can capture frames to a file for sharing or later analysis, and Studio's script profiler and microprofiler tools have recording modes. Check current docs for the exact capture workflow.
- Server MicroProfiler is available through the Developer Console for live servers (with appropriate permissions), useful for diagnosing server heartbeat drops.

## Example
```lua
--!strict
local RunService = game:GetService("RunService")

RunService.Heartbeat:Connect(function(dt: number)
	debug.profilebegin("EnemyAI.Tick")
	for _, enemy in enemies do
		debug.profilebegin("EnemyAI.Pathing")
		updatePath(enemy)
		debug.profileend()
	end
	debug.profileend()
end)
```

## Gotchas and best practices
- Always match every `profilebegin` with a `profileend`, including on early returns; an unbalanced label corrupts the timeline.
- Do not leave dense labels in release hot paths; they cost a little even when idle. Gate them behind a debug flag.
- Profile on target hardware: a desktop timeline hides mobile bottlenecks. See [[Rendering_and_Mobile_Performance]].
- Use [[Memory_Categories]] for memory questions; the MicroProfiler is a time tool.
- Reproduce the stutter, pause on the spike frame, then read from widest scope downwards; do not guess.
- Combine with [[Benchmarking_Methodology]] to confirm a fix improved the same scenario.

## Related
- [[Script_Profiler]] — sampling profiler for Luau call stacks
- [[Task_Scheduler]] — explains the lanes and their order
- [[RunService_and_Frame_Events]] — when your labeled code runs in the frame
- [[Frame_Budgeting]] — the usual fix once a scope is too wide
- [[Network_Performance]] — network lanes and replication cost
