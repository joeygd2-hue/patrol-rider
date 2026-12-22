---
aliases: [DataModel, Game Tree, Explorer Hierarchy]
tags:
  - roblox-dev
  - engine/datamodel
type: architecture
last_updated: 2026-12-12
status: complete
---
# DataModel Hierarchy
> Everything in a running experience is an Instance in one tree rooted at `game`, and almost every engine feature is reached by walking or listening to that tree.

Up: [[MOC_Engine_DataModel]]

## Overview
The DataModel (`game`) is the root Instance. Its direct children are services (Workspace, Players, Lighting, ReplicatedStorage, ServerStorage, and so on). Below them is a tree of ordinary Instances linked by `Parent`. Each Instance has exactly one parent (or `nil`), a `Name`, and a class that determines its properties and events. See [[Instance_Class]] for the base API and [[Services_Overview]] for the service list.

The server and each client hold their own copy of the tree. What is shared is decided by the [[Replication_Engine]]; where you put things decides who can see them ([[Storage_Containers]]).

## How it works
- **Ancestry**: `inst:IsDescendantOf(x)`, `inst:FindFirstAncestor(name)`, `inst:FindFirstAncestorOfClass(cls)`, and the `AncestryChanged` signal. An Instance is "in the game" when `inst:IsDescendantOf(game)` is true.
- **Lookup**: `FindFirstChild` returns `nil` when absent; indexing with `.` errors. `WaitForChild(name, timeout)` yields until the child exists, which matters on the client where replication is asynchronous.
- **Names are not unique**. Siblings may share a name, and `FindFirstChild` returns only one of them. Use [[CollectionService_and_Tags]] or [[Attributes]] when identity matters.
- **Identity fields on `game`**: `game.PlaceId`, `game.GameId`, `game.JobId` (unique per server), `game:IsLoaded()`, `game.Loaded`, and `game:BindToClose(fn)` for shutdown work.

## Example
```lua
local Workspace = game:GetService("Workspace")

local function waitForPath(root: Instance, ...: string): Instance?
	local current: Instance? = root
	for _, name in {...} do
		if not current then return nil end
		current = current:WaitForChild(name, 10)
	end
	return current
end

local door = waitForPath(Workspace, "Map", "Building", "Door")
if door and door:IsDescendantOf(game) then
	print(door:GetFullName())
end
```

## Gotchas and best practices
- Reach services with `game:GetService("X")`, not `game.X`; services can be renamed, and GetService creates lazily-loaded ones.
- On the client, never assume a child exists at script start. Use `WaitForChild` with a timeout, or design for [[StreamingEnabled]] where parts come and go.
- `GetDescendants()` on large trees allocates a big table; prefer signals (`DescendantAdded`) or tags for ongoing tracking.
- Instances parented to `nil` still exist and still hold memory until destroyed; see [[Instance_Lifecycle_and_Destroy]].
- Deep hierarchies and many Instances raise memory and load cost; see [[Memory_Categories]].

## Related
- [[Instance_Class]] — the node type of the tree.
- [[Services_Overview]] — the top-level children of `game`.
- [[Storage_Containers]] — which containers are visible to whom.
- [[Replication_Engine]] — how the tree is synchronized.
- [[StreamingEnabled]] — why client trees are partial.
- [[ModuleScripts_and_require]] — modules live in the same tree.
- [[Engine_Quirks_and_Gotchas]] — common traversal traps.
