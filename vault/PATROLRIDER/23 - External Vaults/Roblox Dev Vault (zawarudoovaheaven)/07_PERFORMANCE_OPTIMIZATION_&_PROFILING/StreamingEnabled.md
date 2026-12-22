---
aliases: [StreamingEnabled, Instance Streaming, Content Streaming]
tags:
  - roblox-dev
  - performance/streaming
type: concept
last_updated: 2026-12-12
status: complete
---
# StreamingEnabled
> StreamingEnabled loads only the parts of the world near each player, cutting client memory and join time at the price of code that must tolerate missing instances.

Up: [[MOC_Performance]]

## Overview
With `Workspace.StreamingEnabled` on, the server sends a client only instances within a streaming radius of the player, and may stream them out when the player moves away (governed by `Workspace.StreamOutBehavior`; by default stream-out happens mainly under memory pressure). This is the main tool for large maps on low-end devices. It changes a core assumption: on the client, any workspace descendant may not exist yet, or may disappear.

## How it works
- Key `Workspace` properties: `StreamingMinRadius`, `StreamingTargetRadius`, and the streaming integrity setting; defaults and ranges change, so check current docs.
- `Model.ModelStreamingMode` controls per-model behavior: Default (engine-chosen; currently behaves like Nonatomic, check current docs), Atomic (the whole model streams as a unit), Persistent (always present on clients, loaded at join), PersistentPerPlayer (persistent for chosen players), Nonatomic (parts stream individually).
- Terrain, large parts and many small parts stream differently; heavy Persistent models defeat the purpose.
- Server code is unaffected: the server always has everything. Only clients see partial worlds.
- `Player:RequestStreamAroundAsync(position)` asks the server to stream a region before teleporting or a cutscene.
- Anything the player must always reach (spawn, core scripts' references) should be Persistent or fetched with waiting.

## Example
```lua
--!strict
-- Client: tolerate streamed-out instances
local door = workspace:WaitForChild("Door", 5)
if door then
	-- ready
end

-- React to streaming events instead of assuming presence
workspace.DescendantAdded:Connect(function(inst: Instance)
	if inst:HasTag("Interactable") then
		setupInteractable(inst)
	end
end)
```
Prefer [[CollectionService_and_Tags]] with `GetInstanceAddedSignal` over one-time `GetTagged`, because instances arrive late and leave early. Clean up on `GetInstanceRemovedSignal`.

## Gotchas and best practices
- Never `workspace.Part.Child` chains on the client; use `WaitForChild` with timeouts or event-driven setup. See [[DataModel_Hierarchy]].
- LocalScripts, [[ProximityPrompts]] and UI tied to world objects must handle objects being removed mid-use.
- Raycasts and spatial queries on the client only see streamed content; use the server for authoritative checks per [[Server_Authority]].
- Persistent models count against memory; reserve them for essentials.
- Combine with [[Level_of_Detail]] for far-away visuals and watch [[Memory_Categories]] to confirm gains.
- Test join and teleport on mobile; streaming pop-in is a UX issue as well as a code one.

## Related
- [[Workspace]] — where the properties live
- [[Level_of_Detail]] — distant rendering cost
- [[Memory_Categories]] — measuring the payoff
- [[Instance_Lifecycle_and_Destroy]] — instances leaving mid-session
- [[Rendering_and_Mobile_Performance]] — the main motivation
