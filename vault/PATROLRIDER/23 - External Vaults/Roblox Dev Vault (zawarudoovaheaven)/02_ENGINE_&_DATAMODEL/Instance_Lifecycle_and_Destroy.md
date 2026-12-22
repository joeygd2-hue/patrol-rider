---
aliases: [Destroy Semantics, Instance Cleanup, Parenting Order]
tags:
  - roblox-dev
  - engine/instances
  - engine/lifecycle
type: concept
last_updated: 2026-12-12
status: complete
---
# Instance Lifecycle and Destroy
> Instances are created, configured, parented, and finally destroyed; getting the order and the cleanup right prevents replication spam, locked-parent errors and memory leaks.

Up: [[MOC_Engine_DataModel]]

## Overview
An [[Instance_Class|Instance]] has a simple life: `Instance.new` or `Clone`, property setup, parenting, use, then `Destroy`. The engine does not garbage-collect connections you made to a still-living instance, and setting `Parent = nil` does not free anything. Correct lifecycle handling is the main defence against [[Memory_Leaks]].

## How it works
1. **Create** with `Instance.new` (parent is `nil`).
2. **Configure** all properties, children and attributes while unparented. Nothing replicates and few signals fire.
3. **Parent** last. Only now does the instance enter the [[DataModel_Hierarchy]] and, if under a replicated container, the [[Replication_Engine]] sends it as one unit.
4. **Destroy** with `inst:Destroy()`. This sets `Parent` to `nil`, locks `Parent`, disconnects every connection made *on that instance's own signals*, and destroys all descendants recursively. `Destroying` fires first.

After `Destroy()`, assigning `Parent` raises "The Parent property is locked". Calling `Destroy` twice is harmless.

## Example
```lua
local Debris = game:GetService("Debris")

local function spawnPickup(position: Vector3): Part
	local pickup = Instance.new("Part")
	pickup.Anchored = true
	pickup.Position = position
	pickup.Size = Vector3.one * 2
	pickup:AddTag("Pickup")
	pickup.Parent = workspace -- last

	local touchedConn
	touchedConn = pickup.Touched:Connect(function() end)
	pickup.Destroying:Once(function()
		touchedConn:Disconnect() -- harmless; destroy already disconnects
	end)

	Debris:AddItem(pickup, 30) -- timed cleanup
	return pickup
end
```

## Gotchas and best practices
- Disconnect connections to *other* objects yourself (e.g. a `RunService` event or a signal on a long-lived service). `Destroy` only cleans signals on the destroyed instance. Use [[Cleanup_Libraries]] to track them.
- References you hold (tables, upvalues) keep the Lua wrapper alive after destruction. Clear them or use [[Weak_Tables]].
- Prefer `Destroy()` over `Parent = nil` for anything you will not reuse. For frequently spawned things, reuse via [[Object_Pooling]].
- Player characters and many descendants are destroyed on respawn; reconnect listeners in `CharacterAdded` ([[Humanoid_and_Characters]]).
- Server `Destroy` replicates to clients; client-only instances never reach the server.
- `Debris:AddItem` is simple but the engine documentation has discouraged heavy use in favour of `task.delay` plus `Destroy`; check current docs.
- Use `Destroying` rather than `AncestryChanged` to detect real destruction.

## Related
- [[Instance_Class]] — the methods and signals involved.
- [[Memory_Leaks]] — what incomplete cleanup costs.
- [[Cleanup_Libraries]] — Maid, Janitor, Trove.
- [[Object_Pooling]] — avoiding create/destroy churn.
- [[Task_Library]] — `task.delay` for timed destroy.
- [[Garbage_Collection]] — what the GC can and cannot free.
- [[Signals_and_Events]] — connection lifetime.
