---
aliases: [Workspace Service, Workspace Properties]
tags:
  - roblox-dev
  - engine/workspace
type: api
last_updated: 2026-12-12
status: complete
---
# Workspace
> `Workspace` is the container for the 3D world and the home of the physics world, the current camera, terrain, and the global raycast and spatial-query methods.

Up: [[MOC_Engine_DataModel]]

## Overview
Anything that should exist physically in the world (parts, models, characters, terrain) must be a descendant of Workspace. It is also available as the global `workspace`. Players' characters are parented here, and cameras render the Workspace to the screen. Replication of its contents is governed by the [[Replication_Engine]] and, if enabled, [[StreamingEnabled]].

## Key API
- **Physics**: `Gravity` (default 196.2 studs/s^2), `FallenPartsDestroyHeight`, `PhysicsSteppingMethod` ([[Physics_Engine]]).
- **Camera and terrain**: `CurrentCamera`, `Terrain` ([[Camera_System]], [[Terrain]]).
- **Streaming**: `StreamingEnabled`, `StreamingMinRadius`, `StreamingTargetRadius`, `StreamingIntegrityMode`. These are set at edit time and cannot be toggled by scripts at runtime.
- **Signals**: `SignalBehavior` (Immediate or Deferred, see [[Signals_and_Events]]).
- **Queries**: `Raycast`, `Blockcast`, `Spherecast`, `GetPartBoundsInBox`, `GetPartBoundsInRadius`, `GetPartsInPart` ([[Raycasting_and_Spatial_Queries]]).
- **Time**: `GetServerTimeNow()` is a synchronized clock useful across client and server.
- **Bulk movement**: `workspace:BulkMoveTo(parts, cframes, mode)` moves many parts cheaply.

## Example
```lua
local camera = workspace.CurrentCamera
print("Gravity:", workspace.Gravity)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { game.Players.LocalPlayer.Character }

local result = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 200, params)
if result then
	print("hit", result.Instance:GetFullName(), result.Position)
end
```

## Gotchas and best practices
- `workspace.CurrentCamera` can be `nil` or replaced during respawn on the client; re-read it rather than caching forever.
- Parts that fall below `FallenPartsDestroyHeight` are destroyed; raise or lower it for deep or tall maps.
- Do not dump scripts into Workspace; use [[Storage_Containers]] and mind [[Script_RunContext]].
- Large unanchored part counts dominate cost; see [[Physics_Performance]].
- With streaming on, `workspace:WaitForChild` and `PersistentLoaded`/`Persistent` models matter; do not assume far parts exist.
- `Workspace` is a Model-like container ([[Instance_Class]]); keep it organized with folders so `GetChildren` scans stay small.

## Related
- [[DataModel_Hierarchy]] — where Workspace sits.
- [[Physics_Engine]] — simulation settings live here.
- [[Raycasting_and_Spatial_Queries]] — queries are Workspace methods.
- [[Terrain]] — child of Workspace.
- [[Camera_System]] — `CurrentCamera`.
- [[StreamingEnabled]] — world streaming flag and radii.
- [[Level_of_Detail]] — render distance and fidelity.
