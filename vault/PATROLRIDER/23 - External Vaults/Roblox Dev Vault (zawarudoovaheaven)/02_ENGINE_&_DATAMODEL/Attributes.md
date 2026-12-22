---
aliases: [Instance Attributes, SetAttribute, GetAttribute]
tags:
  - roblox-dev
  - engine/instances
type: api
last_updated: 2026-12-12
status: complete
---
# Attributes
> Attributes are named, typed values stored on any Instance that replicate automatically and can be edited in the Properties window and observed with signals.

Up: [[MOC_Engine_DataModel]]

## Overview
Attributes are a lightweight way to attach configuration or small state to an [[Instance_Class|Instance]] without creating Value objects. They are ideal for designer-tunable data (damage, speed, price) read by scripts, usually paired with [[CollectionService_and_Tags]] to find the objects.

## Key API
- `inst:SetAttribute(name, value)`, `inst:GetAttribute(name)` (returns `nil` if unset), `inst:GetAttributes()`.
- `inst:GetAttributeChangedSignal(name)` and the `AttributeChanged` event (passes the name).
- Setting a value to `nil` removes the attribute.
- Supported types include string, boolean, number, `UDim`, `UDim2`, `BrickColor`, `Color3`, `Vector2`, `Vector3`, `CFrame`, `NumberSequence`, `ColorSequence`, `NumberRange`, `Rect`, and `Font`. Tables, Instances and functions are not supported. Check current docs for the list and size limits.
- Names must follow the naming rules (alphanumeric and underscore, not starting with `RBX`); check docs for exact constraints.

## Example
```lua
local CollectionService = game:GetService("CollectionService")

local function setupTurret(turret: Instance)
	local damage = turret:GetAttribute("Damage") or 10
	local range = turret:GetAttribute("Range") or 60

	turret:GetAttributeChangedSignal("Damage"):Connect(function()
		damage = turret:GetAttribute("Damage")
	end)
	print(turret.Name, damage, range)
end

for _, t in CollectionService:GetTagged("Turret") do
	setupTurret(t)
end

-- server toggles a state that clients can display
workspace.Boss:SetAttribute("Enraged", true)
```

## Gotchas and best practices
- **Replication**: attributes set by the server replicate to clients. Attributes set by a client stay on that client only and do not reach the server ([[Replication_Engine]]). Never treat a client-writable attribute as trusted input ([[Server_Authority]]).
- Attributes replicate with each change, so frequently updating one (like an animated value every frame) costs bandwidth ([[Network_Performance]]). For high-frequency state use remotes with batching.
- Always provide defaults when reading: `GetAttribute` returns `nil` if the designer forgot.
- Use `GetAttributeChangedSignal` for a specific key; the generic `AttributeChanged` fires for all.
- Attributes are for primitive data. For structured config, use a ModuleScript or JSON string, or [[Custom_Serialization]] when sending data over the network.
- Do not store secrets or authoritative economy values only in attributes; persist in [[DataStoreService]].
- Attributes can be edited by exploiters on their client copy; the server's copy remains authoritative.

## Related
- [[CollectionService_and_Tags]] — find the objects, configure with attributes.
- [[Instance_Class]] — where attribute methods live.
- [[Replication_Engine]] — server-to-client only.
- [[Server_Authority]] — don't trust client attribute edits.
- [[Network_Performance]] — change frequency cost.
- [[DataStoreService]] — persistence for real state.
- [[Custom_Serialization]] — structured payloads.
