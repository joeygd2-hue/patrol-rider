---
aliases: [task.spawn, task.wait, task.defer]
tags:
  - roblox-dev
  - luau/concurrency
type: api
last_updated: 2026-12-12
status: complete
---
# Task Library
> The `task` library schedules functions and threads on Roblox's [[Task_Scheduler]], replacing the deprecated `wait`, `spawn` and `delay`.

Up: [[MOC_Luau_Core]]

## Overview
`task` is the supported way to run code later, in a new thread, or after a frame, and to cancel it. It is tied to the engine's frame pipeline, so `task.wait()` yields until the next resumption point rather than polling a throttled timer. The legacy `wait()`, `spawn()` and `delay()` are deprecated: they throttle to a fixed step and can delay your code ([[Deprecated_APIs_and_Migrations]]).

## Key API
- `task.spawn(fnOrThread, ...)`: runs immediately in a new thread (until its first yield) and returns the thread. Errors are reported with a traceback.
- `task.defer(fnOrThread, ...)`: schedules to run at the next resumption point in the current frame cycle, after current work finishes.
- `task.delay(seconds, fnOrThread, ...)`: runs after a delay; returns a thread for cancelling.
- `task.wait(seconds?)`: yields the current thread; returns the actual elapsed time. Resolution is frame-based; no seconds means one frame.
- `task.cancel(thread)`: cancels a scheduled or suspended thread so it never resumes; works on threads from `task.*` and on suspended coroutines.
- `task.synchronize()` and `task.desynchronize()`: switch an Actor's code between serial and parallel phases ([[Parallel_Luau]], [[Actors_and_SharedTable]]).

## Example
```lua
local RunService = game:GetService("RunService")

local worker = task.spawn(function()
	while true do
		print("tick")
		task.wait(1)
	end
end)

task.delay(5, function()
	task.cancel(worker)
	print("stopped")
end)

-- defer: run after the current event handlers, avoiding re-entrancy surprises
task.defer(function()
	print("deferred")
end)

-- per-frame work belongs to RunService, not a task.wait() loop
RunService.Heartbeat:Connect(function(dt: number) end)
```

## Gotchas and best practices
- `task.spawn` runs synchronously until the first yield; `task.defer` does not run until later. Pick based on ordering needs ([[Signals_and_Events]] deferred mode).
- Always keep the thread handle if you may need `task.cancel`; cancelling a suspended or waiting thread from another thread is safe, but do not try to cancel the currently running thread from inside itself (behavior there is an error or unreliable; check current docs) - return or break instead.
- For per-frame logic use [[RunService_and_Frame_Events]] instead of `while true do task.wait() end`; it gives precise `dt` and phase.
- `task.wait()` returns the real delta, so use it for timers instead of counting iterations.
- Do not mix `coroutine.resume` with task-managed threads ([[Coroutines]]).
- Long loops with no yield block the frame; time-slice them ([[Frame_Budgeting]]).

## Related
- [[Task_Scheduler]] — resumption points and ordering
- [[Coroutines]] — underlying thread objects
- [[Parallel_Luau]] — synchronize/desynchronize
- [[Error_Handling_pcall_xpcall]] — errors in spawned threads
- [[Frame_Budgeting]] — splitting heavy work
