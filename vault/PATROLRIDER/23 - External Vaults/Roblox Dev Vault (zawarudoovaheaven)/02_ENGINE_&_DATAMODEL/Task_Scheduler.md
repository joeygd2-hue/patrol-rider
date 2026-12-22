---
aliases: [Task Scheduler, Frame Pipeline, Resumption Points]
tags:
  - roblox-dev
  - engine/scheduling
type: architecture
last_updated: 2026-12-12
status: complete
---
# Task Scheduler
> The task scheduler is the engine component that runs every frame's jobs (input, scripts, physics, animation, rendering, networking) and decides when yielded threads and signal handlers resume.

Up: [[MOC_Engine_DataModel]]

## Overview
Roblox is a frame-driven engine; it uses many worker threads internally, but ordinary Luau runs serially on the main thread. Each frame the scheduler runs an ordered list of jobs. Your Luau code runs inside some of those jobs, at *resumption points* where waiting threads (`task.wait`, `task.delay`, yielded remotes) are resumed and queued signal handlers are invoked. Understanding the order explains why a value is "one frame late" and why heavy scripts drop FPS. The user-facing hooks are in [[RunService_and_Frame_Events]]; the thread primitives are in [[Task_Library]] and [[Coroutines]].

## How it works
- **Frame shape** (simplified, details change between releases; check current docs): input and network receive, then script resumption, animation, physics simulation, then render (client). The server runs the same loop without rendering.
- **Resumption points**: a script runs from a resumption point until it yields or finishes. Everything it does in that stretch is synchronous.
- **`task.spawn`** runs the function immediately, in the current stretch. **`task.defer`** queues it to run at the end of the current resumption point. **`task.wait`** and **`task.delay`** resume on a later frame.
- **Deferred signals**: with `Workspace.SignalBehavior = Deferred` (the default for new experiences; verify in docs), handlers run at the next resumption point instead of at `Fire` time ([[Signals_and_Events]]). With Immediate they run inside the firing call.
- **Throttling**: if a frame exceeds budget, the engine does not skip your code; it lowers frame rate. Long synchronous loops block everything, including physics and replication.

## Example
```lua
print("1")
task.defer(print, "3 (end of this resumption point)")
task.spawn(print, "2 (immediate)")
task.delay(0, print, "4 (a later frame)")
-- order: 1, 2, 3, 4
```

## Gotchas and best practices
- There is no preemption. A `while true do end` loop without a yield freezes the whole server or client until the script timeout; always yield.
- Do not assume `task.wait()` equals one frame at a fixed rate; it resumes on the next scheduler pass and returns elapsed seconds.
- Use [[Frame_Budgeting]] to time-slice long work, and [[Parallel_Luau]] to run safe computation on other threads.
- Order of simultaneous Heartbeat handlers is not guaranteed; do not depend on it.
- Profile job time with [[MicroProfiler]] and [[Script_Profiler]].
- Legacy `wait` and `spawn` throttled and ran at different points; replaced by the task library ([[Deprecated_APIs_and_Migrations]], [[Historical_Engine_Changes]]).

## Related
- [[RunService_and_Frame_Events]] — frame events in order.
- [[Task_Library]] — spawn, defer, delay, wait.
- [[Coroutines]] — the underlying threads.
- [[Signals_and_Events]] — deferred versus immediate handlers.
- [[Frame_Budgeting]] — staying inside the frame.
- [[Parallel_Luau]] — escaping the single thread.
- [[MicroProfiler]] — viewing scheduler jobs.
- [[Historical_Engine_Changes]] — deferred events rollout.
