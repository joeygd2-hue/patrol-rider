---
aliases: [Raycast, Shapecast, GetPartBoundsInBox, RaycastParams, OverlapParams]
tags:
  - roblox-dev
  - engine/spatial-queries
type: api
last_updated: 2026-12-12
status: complete
---
# Raycasting and Spatial Queries
> `Workspace:Raycast`, the shape casts and the part-bounds queries answer "what is along this line or inside this volume" without relying on `Touched`.

Up: [[MOC_Engine_DataModel]]

## Overview
Spatial queries are methods on [[Workspace]]. They read the physics world synchronously and are the basis for hitscan, line of sight, ground checks, projectiles ([[Projectile_Systems]]) and area damage ([[Hitbox_Systems]]).

## Key API
- `workspace:Raycast(origin, direction, params?)` returns a `RaycastResult` (`Instance`, `Position`, `Normal`, `Material`, `Distance`) or `nil`. `direction` is a vector whose length is the max distance.
- `workspace:Blockcast(cframe, size, direction, params?)`, `Spherecast(position, radius, direction, params?)`, `Shapecast(part, direction, params?)` sweep a volume.
- `GetPartBoundsInBox(cframe, size, params?)`, `GetPartBoundsInRadius(position, radius, params?)`, `GetPartsInPart(part, params?)` return arrays of parts.
- `RaycastParams`: `FilterType` (Include or Exclude), `FilterDescendantsInstances`, `IgnoreWater`, `CollisionGroup`, `RespectCanCollide`, `BruteForceAllSlow`.
- `OverlapParams`: `FilterType`, `FilterDescendantsInstances`, `MaxParts`, `CollisionGroup`, `RespectCanCollide`.

## Example
```lua
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { character }
params.RespectCanCollide = true

local function groundBelow(pos: Vector3): RaycastResult?
	return workspace:Raycast(pos, Vector3.new(0, -50, 0), params)
end

local overlap = OverlapParams.new()
overlap.MaxParts = 32
local hits = workspace:GetPartBoundsInRadius(explosionPos, 12, overlap)
for _, part in hits do
	local model = part:FindFirstAncestorOfClass("Model")
	-- deduplicate by model before applying damage
end
```

## Gotchas and best practices
- The direction vector is **not normalized**; `lookVector * range` is the usual pattern. A unit direction only casts one stud.
- Queries consider `CanQuery`. Parts with `CanQuery = false` are ignored, but `CanQuery` only takes effect when `CanCollide` is false (a collidable part is always queryable). Use [[Collision_Groups]] to filter by group.
- Create `RaycastParams` once and reuse them; update `FilterDescendantsInstances` by reassigning the whole table, because in-place edits are not applied.
- Terrain, invisible parts and accessories all count. Exclude characters, and tag decorative parts as non-queryable.
- Part-bounds queries return parts, not models; dedupe per model to avoid multi-hit bugs.
- Fast projectiles should cast each step from last to current position to avoid tunneling ([[Physics_Engine]]).
- Server-side validation of client-claimed hits should re-cast on the server ([[Server_Validation]], [[Lag_Compensation]]).
- Many queries per frame add up; budget them ([[Frame_Budgeting]]).

## Related
- [[Workspace]] — owner of the query methods.
- [[Collision_Groups]] — filtering by group.
- [[Hitbox_Systems]] — using queries for combat.
- [[Projectile_Systems]] — stepped raycasts.
- [[CFrame_Math]] — constructing origins and directions.
- [[Server_Validation]] — re-checking client hit claims.
- [[Lag_Compensation]] — rewinding before casting.
- [[Camera_System]] — screen-to-world rays.
