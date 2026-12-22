---
aliases: [PhysicsService Collision Groups, CanCollide, CanQuery, CanTouch]
tags:
  - roblox-dev
  - engine/physics
type: api
last_updated: 2026-12-12
status: complete
---
# Collision Groups
> Collision groups let you decide which categories of parts collide, using `PhysicsService` and the `CollisionGroup` property, alongside the per-part `CanCollide`, `CanQuery` and `CanTouch` flags.

Up: [[MOC_Engine_DataModel]]

## Overview
Each `BasePart` belongs to exactly one collision group (a string name; default is `"Default"`). Rules between groups are configured once, at startup, and apply to simulation and optionally spatial queries ([[Raycasting_and_Spatial_Queries]]). They are the tool for players that pass through each other, ghost enemies, projectiles that ignore their owner, or triggers that only detect certain things.

## Key API
- `PhysicsService:RegisterCollisionGroup(name)` creates a group (there is a limit on the number of groups; check current docs).
- `PhysicsService:CollisionGroupSetCollidable(a, b, collidable)` sets the rule between two groups.
- `PhysicsService:CollisionGroupContainsPart` and `GetRegisteredCollisionGroups` for queries.
- `part.CollisionGroup = "Players"`.
- Flags on every part: `CanCollide` (physical contact), `CanTouch` (fires Touched), `CanQuery` (visible to raycasts and overlap queries).
- Groups can be authored in the Studio Collision Groups editor and saved with the place.

## Example
```lua
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

PhysicsService:RegisterCollisionGroup("Players")
PhysicsService:RegisterCollisionGroup("Ghosts")
PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
PhysicsService:CollisionGroupSetCollidable("Players", "Ghosts", false)

local function setGroup(character: Model, group: string)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function(c)
		setGroup(c, "Players")
		c.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then d.CollisionGroup = "Players" end
		end)
	end)
end)
```

## Gotchas and best practices
- Register and configure groups on the server before assigning parts; unregistered names cause errors.
- Accessories and tools added later keep the default group; hook `DescendantAdded` as above.
- `CanCollide = false` does not remove a part from raycasts; `CanQuery` and the `RaycastParams.CollisionGroup` filter do ([[Hitbox_Systems]]).
- `CanTouch = false` and `CanQuery = false` on decorative parts reduce engine work ([[Physics_Performance]]).
- Collision group state does not replicate retroactively for client-created parts; set groups on both sides if you simulate locally ([[Replication_Engine]]).
- The default group still collides with everything unless you change `("Default", ...)` rules.
- Players through-passing is best done with groups, not by anchoring or removing characters ([[Humanoid_and_Characters]]).

## Related
- [[Physics_Engine]] — the solver these filters feed.
- [[Raycasting_and_Spatial_Queries]] — query filtering via groups.
- [[Hitbox_Systems]] — layered hit detection.
- [[Physics_Performance]] — flags that save cost.
- [[Humanoid_and_Characters]] — assigning groups to characters.
- [[Replication_Engine]] — client versus server group state.
- [[Projectile_Systems]] — owner-ignoring projectiles.
