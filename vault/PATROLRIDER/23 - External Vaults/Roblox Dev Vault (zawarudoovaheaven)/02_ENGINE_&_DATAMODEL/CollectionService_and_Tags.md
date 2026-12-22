---
aliases: [CollectionService, Tags, Tagging]
tags:
  - roblox-dev
  - engine/tags
type: api
last_updated: 2026-12-12
status: complete
---
# CollectionService and Tags
> Tags are string labels on Instances that let you attach behavior to groups of objects declaratively, with signals when tagged instances appear or disappear.

Up: [[MOC_Engine_DataModel]]

## Overview
Instead of hardcoding paths or searching the tree, mark objects with tags in Studio (Tag Editor) or in code and write a system that reacts to every instance carrying that tag. This decouples design from code, works with [[StreamingEnabled]] (instances arriving later still trigger the signal), and is the basis of component-style frameworks ([[ECS_Architecture]]).

## Key API
- `CollectionService:AddTag(inst, tag)`, `RemoveTag`, `HasTag`, `GetTags`; the same exist as `Instance:AddTag`, `RemoveTag`, `HasTag`, `GetTags` ([[Instance_Class]]).
- `CollectionService:GetTagged(tag)` returns the current list.
- `GetInstanceAddedSignal(tag)` and `GetInstanceRemovedSignal(tag)`.
- Tags replicate with the instance, so server-added tags are visible to clients.

## Example
```lua
local CollectionService = game:GetService("CollectionService")

local TAG = "KillBrick"
local connections: { [Instance]: RBXScriptConnection } = {}

local function onAdded(inst: Instance)
	if not inst:IsA("BasePart") then return end
	connections[inst] = inst.Touched:Connect(function(hit)
		local hum = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
		if hum then hum.Health = 0 end
	end)
end

local function onRemoved(inst: Instance)
	local c = connections[inst]
	if c then c:Disconnect() connections[inst] = nil end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(onAdded)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(onRemoved)
for _, inst in CollectionService:GetTagged(TAG) do
	task.spawn(onAdded, inst)
end
```

## Gotchas and best practices
- Always process existing tagged instances with `GetTagged` as well as connecting the added signal; otherwise you miss ones already in the tree.
- The removed signal fires when a tag is removed *or* the instance leaves the DataModel. Clean per-instance state there, or you leak ([[Memory_Leaks]], [[Cleanup_Libraries]]).
- Tags must be treated as data, not secrets; a client can add tags locally but this does not replicate to the server ([[Replication_Engine]]).
- For key-value data on an instance use [[Attributes]]; tags are boolean membership.
- One tag, one system. Prefer a clear naming scheme (`Interactable`, `Checkpoint`) and document it for designers.
- Heavy per-instance connections can accumulate; prefer central loops over per-instance `Heartbeat` handlers ([[Frame_Budgeting]]).
- Instances inside the Workspace with [[StreamingEnabled]] may be removed and re-added; your handler must be idempotent.

## Related
- [[Attributes]] — per-instance configuration paired with tags.
- [[Instance_Class]] — tag methods on instances.
- [[StreamingEnabled]] — tagged instances stream in and out.
- [[ECS_Architecture]] — tags as components.
- [[Cleanup_Libraries]] — managing per-instance cleanup.
- [[Replication_Engine]] — how tags replicate.
- [[Signals_and_Events]] — the added and removed signals.
- [[Memory_Leaks]] — what skipped cleanup costs.
