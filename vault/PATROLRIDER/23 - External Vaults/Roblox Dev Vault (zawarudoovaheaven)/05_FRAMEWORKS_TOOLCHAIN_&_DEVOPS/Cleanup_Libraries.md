---
aliases: [Maid, Janitor, Trove, cleanup libraries]
tags:
  - roblox-dev
  - framework/lifecycle
type: framework
last_updated: 2026-12-12
status: complete
---
# Cleanup Libraries
> Maid, Janitor and Trove collect connections, instances, threads and callbacks in one object so a single call tears them all down deterministically.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Every `:Connect`, spawned thread, tween and cloned instance needs a matching teardown, or you leak memory and run ghost callbacks ([[Memory_Leaks]]). Doing this by hand scatters `:Disconnect()` calls. A cleanup object holds tasks and releases them all with `:Clean()` or `:Destroy()`. Three lineages: **Maid** (Quenty / Nevermore), **Janitor** (howmanysmall, with `Add(obj, method, index)` and linked instances), and **Trove** (sleitnick, a Janitor-like successor to his Maid). All are similar; pick one per codebase.

## How it works
- `trove:Add(task)` accepts RBXScriptConnections, Instances, functions, threads, tables with `Destroy`/`Disconnect`, and (in some libs) promises ([[Promise_Library]]).
- `trove:Connect(signal, fn)` is sugar for connect and add; `trove:Clone(instance)` clones and tracks.
- `trove:Clean()` disconnects and destroys everything in reverse or insertion order (library-defined) and empties the trove, so it can be reused. Destroy-style variants render the object unusable.
- `Janitor:LinkToInstance(inst)` cleans automatically when the instance is destroyed, which suits per-character or per-model objects ([[Instance_Lifecycle_and_Destroy]]).
- Construct one per object (a class instance, a player session, a UI component) and clean it in the object's `Destroy` method ([[OOP_with_Metatables]]).
- Installable through [[Wally]]; compatible with [[Signal_Libraries]] connections.

## Example
```lua
--!strict
local Trove = require(game.ReplicatedStorage.Packages.Trove)
local RunService = game:GetService("RunService")

local Pickup = {}
Pickup.__index = Pickup

function Pickup.new(part: BasePart)
	local self = setmetatable({}, Pickup)
	self._trove = Trove.new()
	self._part = self._trove:Add(part:Clone())
	self._trove:Connect(RunService.Heartbeat, function(dt)
		self._part.CFrame *= CFrame.Angles(0, dt, 0)
	end)
	self._trove:Connect(self._part.Touched, function() self:Destroy() end)
	return self
end

function Pickup:Destroy()
	self._trove:Clean()
end

return Pickup
```

## Gotchas and best practices
- Cleaning twice is harmless in good libraries, but cleaning during iteration of its own callback can reorder; keep teardown simple.
- Remove destroyed objects from external tables; the trove does not know about your registries.
- `Instance:Destroy()` already disconnects connections on that instance, but not connections from other signals to your closures. Those still need explicit cleanup.
- Libraries differ in return values from `Add`; check the version you pin.
- Do not store a trove inside the objects it holds; reference cycles hinder reasoning, though Luau's GC handles them ([[Garbage_Collection]]).
- Pair with typed wrappers ([[Luau_Type_System]]) so cleanup tasks are obvious in signatures.

## Related
- [[Memory_Leaks]] — the problem being solved.
- [[Signal_Libraries]] — connections stored in troves.
- [[Instance_Lifecycle_and_Destroy]] — engine semantics.
- [[Promise_Library]] — cancellable async held in a trove.
- [[Garbage_Collection]] — why cycles do not leak but connections do.
