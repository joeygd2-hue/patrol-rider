---
aliases: [Instance, Instance API, BaseInstance]
tags:
  - roblox-dev
  - engine/instances
type: api
last_updated: 2026-12-12
status: complete
---
# Instance Class
> `Instance` is the base class of every object in the DataModel and defines naming, parenting, searching, cloning, destruction and change signals.

Up: [[MOC_Engine_DataModel]]

## Overview
Every object you can see in Explorer inherits from `Instance`. It provides the tree structure of the [[DataModel_Hierarchy]] and the common event surface used by [[Signals_and_Events]]. Create instances with `Instance.new(className)` or by cloning existing ones.

## Key API
- **Identity**: `Name`, `ClassName`, `Parent`, `Archivable`, `GetFullName()`.
- **Search**: `FindFirstChild(name, recursive?)`, `FindFirstChildOfClass`, `FindFirstChildWhichIsA`, `FindFirstAncestor*`, `WaitForChild(name, timeout?)`, `GetChildren()`, `GetDescendants()`.
- **Type tests**: `IsA("BasePart")` respects inheritance, `ClassName ==` does not.
- **Lifecycle**: `Clone()` (returns `nil` if `Archivable` is false), `Destroy()`, `ClearAllChildren()`.
- **Signals**: `ChildAdded`, `ChildRemoved`, `DescendantAdded`, `DescendantRemoving`, `AncestryChanged`, `Destroying`, `Changed`, and `GetPropertyChangedSignal(prop)`.
- **Metadata**: `SetAttribute` / `GetAttribute` ([[Attributes]]), `AddTag` / `HasTag` / `GetTags` ([[CollectionService_and_Tags]]).

## Example
```lua
local part = Instance.new("Part")
part.Name = "Marker"
part.Anchored = true
part.Size = Vector3.new(2, 2, 2)
part.Position = Vector3.new(0, 10, 0)
part:SetAttribute("Owner", 1234)
part:AddTag("Checkpoint")
part.Parent = workspace -- parent last

local conn = part:GetPropertyChangedSignal("Position"):Connect(function()
	print("moved to", part.Position)
end)

part.Destroying:Once(function()
	conn:Disconnect()
end)

local copy = part:Clone()
copy.Parent = workspace
```

## Gotchas and best practices
- Set properties first and `Parent` last. Parenting early fires replication and change signals for each later property write; see [[Instance_Lifecycle_and_Destroy]].
- `Changed` fires for every property and is rarely what you want; use `GetPropertyChangedSignal`.
- `FindFirstChild(name, true)` is a recursive scan and costly in hot paths; cache results.
- `GetChildren()` returns a fresh array copy; iterating while destroying children is safe, but `ChildAdded` handlers must expect later additions.
- Never use `Instance.new(className, parent)` with the second argument; it parents before properties are set and is slower. Check current docs for the official guidance.
- Instance references stored in tables keep them alive; see [[Weak_Tables]] and [[Garbage_Collection]].
- `Archivable = false` prevents `Clone()` and saving, which silently breaks character or model copies.

## Related
- [[DataModel_Hierarchy]] — the tree these objects form.
- [[Instance_Lifecycle_and_Destroy]] — creation order and destruction rules.
- [[Signals_and_Events]] — how the signals behave.
- [[Attributes]] — lightweight per-instance data.
- [[CollectionService_and_Tags]] — grouping instances by tag.
- [[Workspace]] — the main container for 3D instances.
- [[Memory_Leaks]] — what happens when instances are retained.
- [[Weak_Tables]] — caching instances without keeping them alive.
