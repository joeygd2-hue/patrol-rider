---
aliases: [Actors and SharedTable, Actor messaging, SharedTable]
tags:
  - roblox-dev
  - performance/parallel
type: api
last_updated: 2026-12-12
status: complete
---
# Actors and SharedTable
> Actors are the isolation boundary for [[Parallel_Luau]]; they communicate through messages and share data through SharedTable.

Up: [[MOC_Performance]]

## Overview
An `Actor` is an Instance that groups scripts into one parallel execution unit. Scripts under different Actors may run concurrently, so they cannot share Luau tables or upvalues. Two mechanisms bridge them: the message API (`Actor:SendMessage` and `Actor:BindToMessage`/`BindToMessageParallel`) and `SharedTable`, a table-like object accessible from multiple Actors.

## Key API
- `Actor:SendMessage(topic: string, ...)` queues a message to scripts under that Actor. Arguments are copied, so they must be serializable (primitives, Roblox datatypes, SharedTable, frozen tables; check current docs for the exact rules).
- `Actor:BindToMessage(topic, fn)` runs the handler in serial; `Actor:BindToMessageParallel(topic, fn)` runs it in the parallel phase. Both return a connection.
- `SharedTable.new(t?)` creates a shared table; `SharedTable.clone`, `SharedTable.cloneAndFreeze`, `SharedTable.size`, `SharedTable.increment`, `SharedTable.update`, `SharedTable.clear` are the library functions. Indexing works like a normal table, with restrictions on stored value types.
- `SharedTableRegistry:SetSharedTable(name, st)` and `:GetSharedTable(name)` let Actors fetch a table by name, which is the usual way to hand out a common config or work queue.
- `SharedTable.increment` and `SharedTable.update` are atomic; plain read-modify-write is not.

## Example
```lua
--!strict
-- Coordinator script (not under a worker Actor)
local workers: {Actor} = {}
for _, a in workspace.Workers:GetChildren() do
	if a:IsA("Actor") then table.insert(workers, a) end
end

local results = SharedTable.new({ done = 0 })
game:GetService("SharedTableRegistry"):SetSharedTable("Results", results)

for i, actor in workers do
	actor:SendMessage("Job", i, #workers)
end
```
```lua
--!strict
-- Worker script, descendant of an Actor
local actor = script:GetActor() :: Actor
local results = game:GetService("SharedTableRegistry"):GetSharedTable("Results")

actor:BindToMessageParallel("Job", function(index: number, total: number)
	-- heavy pure computation here
	SharedTable.increment(results, "done", 1)
end)
```

## Gotchas and best practices
- Message handlers receive copies. Large payloads cost serialization time; send indices and keep bulk data in a SharedTable or [[Buffer_Library|buffer]]-friendly formats.
- Do not expect ModuleScript state to be shared: each Actor gets its own `require` cache, so a module is loaded once per Actor. See [[ModuleScripts_and_require]].
- Prefer one Actor per unit of work (an NPC, a chunk), not one per script.
- Reading a SharedTable inside a tight loop is slower than a local copy; cache or clone-and-freeze for read-only config.
- Writes to Instances still require `task.synchronize()` via [[Task_Library]].
- Thread-safety rules differ per member; check current docs before parallelizing a new API call.

## Related
- [[Parallel_Luau]] — the phases and safety levels these APIs rely on
- [[Table_Library_and_Freezing]] — freezing gives safe read-only sharing
- [[Signals_and_Events]] — how ConnectParallel differs from normal connections
- [[Script_RunContext]] — Actors and scripts' run contexts
- [[Procedural_Generation]] — chunk generation fits one Actor per chunk
- [[Benchmarking_Methodology]] — verify the speedup is real
