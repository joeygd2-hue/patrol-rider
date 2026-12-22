---
aliases: [Script Profiler, Script Performance, Flame graph]
tags:
  - roblox-dev
  - performance/profiling
type: concept
last_updated: 2026-12-12
status: complete
---
# Script Profiler
> The Script Profiler samples Luau call stacks over a recording and shows where script time goes as a flame graph or function table.

Up: [[MOC_Performance]]

## Overview
Where the [[MicroProfiler]] shows a frame timeline, the Script Profiler aggregates time per function across seconds of play. It lives in Studio (View > Script Profiler) and, for live experiences, in the Developer Console's server and client script performance tabs. Use it when the question is "which of my functions is expensive?" rather than "what is the frame doing?".

## How it works
- You start a recording, exercise the game, stop, and inspect. The tool samples stacks at intervals, so very short functions called rarely may not appear, but anything hot will.
- Views typically include a call-tree/flame graph (width is time, nesting is call depth) and a flat list with self time versus total time. Self time is the function's own cost; total includes callees. Sort by self time to find real culprits.
- Entries are keyed by script and line. If you use bundlers or codegen (see [[Darklua]] or [[roblox-ts]]), names can be less readable, so keep source maps and readable function names.
- Anonymous functions show as the script and line, which is why naming hot callbacks helps.
- Studio recording measures your machine and an editor session; always confirm with a live-server capture before concluding.
- Native code (see [[Native_Code_Generation]]) is included in sampling, but inlined functions merge into their caller.

## Example
Name hot callbacks so they are identifiable in the graph:
```lua
--!strict
local RunService = game:GetService("RunService")

local function updateProjectiles(dt: number)
	for _, p in projectiles do
		p:Step(dt)
	end
end

-- Named function shows up as updateProjectiles, not "Script:42"
RunService.Heartbeat:Connect(updateProjectiles)
```

## Gotchas and best practices
- Profile a realistic scenario with many players or entities; empty-place profiles lie.
- High self time in a connection handler usually means work per frame that should be [[Frame_Budgeting|budgeted]] or cached.
- Lots of time in `Instance` property access or `FindFirstChild` suggests caching references; see [[Luau_Micro_Optimizations]].
- Garbage-heavy code shows up as GC cost elsewhere; correlate with [[Garbage_Collection]] behavior and [[Memory_Leaks]].
- A script that is cheap but frequent (thousands of Heartbeat connections) is better as one connection looping over entities.
- Re-profile after each change; keep before and after captures.

## Related
- [[MicroProfiler]] — frame-level view, complements this
- [[Parallel_Luau]] — the next step for CPU-bound scripts
- [[Benchmarking_Methodology]] — isolating a single function's speed
- [[Signals_and_Events]] — connection count is a common hot-path cost
- [[Luau_Compiler_Optimizations]] — what the compiler already does for you
