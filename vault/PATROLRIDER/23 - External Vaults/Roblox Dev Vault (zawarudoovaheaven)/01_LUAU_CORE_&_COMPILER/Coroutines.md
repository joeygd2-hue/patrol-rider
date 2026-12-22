---
aliases: [coroutine library, Threads, Yielding]
tags:
  - roblox-dev
  - luau/concurrency
type: api
last_updated: 2026-12-12
status: complete
---
# Coroutines
> Coroutines are cooperative threads with their own stack that you suspend with `coroutine.yield` and continue with `coroutine.resume`; Roblox schedules most of them via the task scheduler.

Up: [[MOC_Luau_Core]]

## Overview
A Luau "thread" is a coroutine: a separate call stack that runs until it yields or finishes. There is no preemption and no true parallelism ([[Parallel_Luau]] uses Actors for that). In Roblox, every script entry point, event handler and `task.spawn` runs in a coroutine, and engine yields such as `Wait()`, `WaitForChild` and `RemoteFunction:InvokeServer` suspend the thread and are resumed by the [[Task_Scheduler]].

## Key API
- `coroutine.create(f)` returns a suspended thread; `coroutine.wrap(f)` returns a function that resumes it and propagates errors.
- `coroutine.resume(co, ...)` returns `true, ...` or `false, err`. Resumed values become the return of the pending `yield`.
- `coroutine.yield(...)` suspends and returns its arguments to `resume`.
- `coroutine.status(co)`: `"suspended"`, `"running"`, `"normal"`, or `"dead"`.
- `coroutine.running()`, `coroutine.isyieldable()`, `coroutine.close(co)`.
- Yielding across `pcall`/metamethods is allowed in Luau (unlike Lua 5.1), but yielding inside C-function boundaries or some engine callbacks is not; you get "attempt to yield across a C-call boundary". Check current docs for specifics.

## Example
```lua
local function producer()
	for i = 1, 3 do
		coroutine.yield(i)
	end
	return "done"
end

local co = coroutine.create(producer)
while coroutine.status(co) ~= "dead" do
	local ok, v = coroutine.resume(co)
	print(ok, v) -- true 1, true 2, true 3, true done
end

-- Roblox: prefer task.spawn for fire-and-forget; capture the thread to cancel it
local thread = task.spawn(function()
	task.wait(5)
	print("never prints if cancelled")
end)
task.cancel(thread)
```

## Gotchas and best practices
- In Roblox use the [[Task_Library]] (`task.spawn`, `task.defer`, `task.cancel`) instead of raw `coroutine.resume` for scheduled work; `coroutine.wrap` swallows tracebacks poorly.
- An error inside a thread started with `task.spawn` prints and ends only that thread; wrap with `pcall`/`xpcall` for handling ([[Error_Handling_pcall_xpcall]]).
- A thread yielded forever (e.g. waiting on a signal that never fires) leaks the stack and everything it captured ([[Closures_and_Upvalues]], [[Memory_Leaks]]).
- Signal handlers run in new threads; yielding in one does not block others ([[Signals_and_Events]]).
- Do not call `coroutine.resume` on a thread the engine is yielding (e.g. one in `task.wait`); it can resume too early and cause bugs. Use `task.cancel` to stop it.
- Promise libraries and generators build on coroutines ([[Promise_Library]]).

## Related
- [[Task_Library]] — the scheduled wrapper
- [[Task_Scheduler]] — when yielded threads resume
- [[Error_Handling_pcall_xpcall]] — errors across threads
- [[Generalized_Iteration]] — iterators as coroutines
- [[Signals_and_Events]] — event handler threads
