---
aliases: [Performance, Optimization and Profiling]
tags:
  - roblox-dev
  - performance/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Performance, Optimization and Profiling
> Measure first, then fix: profilers, memory, multithreading, streaming, and the render, physics and network costs that drop frames on phones.

Up: [[Roblox_Dev_Home]]

## Measure
- [[MicroProfiler]] — Ctrl+F6, frame labels, debug.profilebegin, reading scopes, dumps
- [[Script_Profiler]] — Studio/Dev Console script profiler, flame graphs, sampling
- [[Memory_Categories]] — Developer Console memory tags, LuaHeap, PlaceMemory, budgets
- [[Benchmarking_Methodology]] — os.clock benchmarks, warmup, variance, Benchmarker plugin

## CPU and Luau
- [[Parallel_Luau]] — Actors, desync/sync phases, thread safety levels, what parallelizes
- [[Actors_and_SharedTable]] — Actor messaging, SharedTable, BindToMessageParallel, data sharing
- [[Frame_Budgeting]] — Spreading work across frames, time-sliced loops, throttled updates
- [[Luau_Micro_Optimizations]] — Locals, table.create, avoiding closures in hot loops, what no longer matters
- [[Object_Pooling]] — Reusing parts/effects, CFrame offscreen, BulkMoveTo

## Memory
- [[Memory_Leaks]] — Leaking connections, tables keyed by players, debugging leaks
- [[StreamingEnabled]] — Streaming radius, ModelStreamingMode, Persistent, client code patterns

## Rendering, physics, network
- [[Instancing_and_Draw_Calls]] — GPU instancing, shared meshes/materials, batching rules
- [[Level_of_Detail]] — Model LOD, RenderFidelity, impostors, distance culling
- [[Rendering_and_Mobile_Performance]] — Low-end device targets, particles, shadows, transparency, texture memory
- [[Physics_Performance]] — Part counts, collision fidelity, sleeping, anchoring, CanTouch costs
- [[Network_Performance]] — Replication cost, property changes, remote frequency, physics traffic

## Bridges to other areas
- [[Native_Code_Generation]] — --!native and @native, when native codegen helps, type annotations and limits
- [[Garbage_Collection]] — Incremental mark-sweep GC, pacing, write barriers, what keeps objects alive
- [[Rendering_Pipeline]] — Frame render stages, draw calls, shadows, transparency sorting, quality levels
- [[Network_Bandwidth_Budget]] — Send/receive budgets, per-player KB/s, measuring with Network stats

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "07_PERFORMANCE_OPTIMIZATION_&_PROFILING" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
