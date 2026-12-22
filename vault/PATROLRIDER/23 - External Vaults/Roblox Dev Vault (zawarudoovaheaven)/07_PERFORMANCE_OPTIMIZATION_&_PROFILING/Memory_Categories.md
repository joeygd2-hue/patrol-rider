---
aliases: [Memory Categories, Developer Console Memory, LuaHeap]
tags:
  - roblox-dev
  - performance/memory
type: concept
last_updated: 2026-12-12
status: complete
---
# Memory Categories
> The Developer Console breaks memory into tagged categories so you can see whether scripts, meshes, textures or instances are the problem.

Up: [[MOC_Performance]]

## Overview
Open the Developer Console (F9 or `/console`) and use the Memory tab, on the Client or Server view. Total memory is split into tags; knowing what each one means tells you which fix applies. Memory is the main cause of crashes on low-end phones, so budget it deliberately. Exact tag names and counts evolve; check current docs for the live list.

## How it works
Commonly encountered tags:
- **LuaHeap**: memory used by Luau objects (tables, closures, strings). Grows with script data; leaks show here. Governed by [[Garbage_Collection]].
- **PlaceMemory / Instances**: memory for DataModel instances and their properties. Large part counts and [[StreamingEnabled]] affect this.
- **GraphicsTexture / GraphicsMeshParts / GraphicsParticles and similar**: GPU-side resources. Texture memory depends on resolution, not file size; many large unique textures blow the budget.
- **Sounds**, **Animation**, **Terrain**, **CoreMemory**, **Signals**: smaller categories that can still spike when misused (for example thousands of loaded animations or signal connections).
- **Network**: buffers for replication traffic; see [[Network_Performance]].

Compare the client view against the server view: server memory is mostly LuaHeap and PlaceMemory; client adds graphics categories.

## Example
Log a rough Luau heap number over time to spot growth:
```lua
--!strict
local Stats = game:GetService("Stats")

task.spawn(function()
	while true do
		task.wait(10)
		local mb = Stats:GetTotalMemoryUsageMb()
		print(string.format("total memory: %.1f MB, lua: %.1f MB",
			mb, collectgarbage("count") / 1024))
	end
end)
```

## Gotchas and best practices
- Test on the lowest device you support; desktop numbers are not your budget. See [[Rendering_and_Mobile_Performance]].
- A steadily rising LuaHeap after repeated actions means a leak; follow the workflow in [[Memory_Leaks]].
- Reduce texture memory with smaller or shared textures and [[Materials_and_SurfaceAppearance|SurfaceAppearance]] discipline; reused meshes and textures count once. See [[Instancing_and_Draw_Calls]].
- Streaming content out lowers client memory; [[Level_of_Detail]] reduces mesh cost at distance.
- `collectgarbage("count")` reports only the Luau heap, not total engine memory.
- UI images, [[ViewportFrames]] and [[CanvasGroup]] can add hidden graphics memory.

## Related
- [[Memory_Leaks]] — what to do when LuaHeap keeps growing
- [[StreamingEnabled]] — the primary tool for cutting client instance memory
- [[Garbage_Collection]] — how LuaHeap is reclaimed
- [[Meshes_and_Assets]] — mesh fidelity and asset cost
- [[MicroProfiler]] — for time, where this tab is for space
