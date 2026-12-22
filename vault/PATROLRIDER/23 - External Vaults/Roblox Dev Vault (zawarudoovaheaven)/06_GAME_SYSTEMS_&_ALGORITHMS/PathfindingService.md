---
aliases: [PathfindingService, Pathfinding, NPC Navigation]
tags:
  - roblox-dev
  - systems/ai
type: api
last_updated: 2026-12-12
status: complete
---
# PathfindingService
> PathfindingService computes navmesh-based walkable routes between two points for an agent of a given size, returning waypoints your NPC follows and recomputes when blocked.

Up: [[MOC_Game_Systems]]

## Overview
`PathfindingService:CreatePath(agentParams)` returns a `Path`. `path:ComputeAsync(start, goal)` yields while the engine builds a route over the navigation mesh derived from geometry and terrain; afterward `path.Status` is `Success` or `NoPath`. It works best on the server, where NPC movement is authoritative, but it also runs on the client.

## Key API
- **Agent parameters:** `AgentRadius`, `AgentHeight`, `AgentCanJump`, `AgentCanClimb`, `WaypointSpacing`, and a `Costs` table mapping material or modifier names to traversal cost (`math.huge` forbids).
- **`path:GetWaypoints()`** returns `PathWaypoint` entries with `Position` and `Action` (`Walk`, `Jump`, `Custom`). Jump actions need `Humanoid.Jump = true`.
- **`path.Blocked`** fires when an obstruction appears on the remaining route; recompute when it does.
- **`PathfindingModifier`** instances on parts set a `Label` (match it in `Costs`) or `PassThrough` for doors.
- **`PathfindingLink`** connects two points the mesh cannot (ladders, teleporters, gaps) with a custom label so your code performs the traversal.

## Example
```lua
local PathfindingService = game:GetService("PathfindingService")

local function walkTo(npc: Model, goal: Vector3)
	local hum = npc:FindFirstChildOfClass("Humanoid")
	local root = npc.PrimaryPart
	if not (hum and root) then return end

	local path = PathfindingService:CreatePath({
		AgentRadius = 2, AgentHeight = 5, AgentCanJump = true,
		Costs = { Water = 20, Danger = math.huge },
	})
	local ok = pcall(path.ComputeAsync, path, root.Position, goal)
	if not ok or path.Status ~= Enum.PathStatus.Success then return end

	local blocked = path.Blocked:Connect(function() walkTo(npc, goal) end)
	for _, wp in path:GetWaypoints() do
		if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
		hum:MoveTo(wp.Position)
		if not hum.MoveToFinished:Wait() then break end -- 8 s MoveTo timeout
	end
	blocked:Disconnect()
end
```

## Gotchas and best practices
- `MoveToFinished` returns `false` after about 8 seconds; chain waypoints in a loop and check the result.
- Do not recompute every frame; recompute on `Blocked`, on a timer, or when the target moves a meaningful distance. Pathing cost scales with NPC count ([[Frame_Budgeting]], [[Steering_and_Crowds]]).
- Set network ownership of NPCs to the server to avoid player-controlled jitter and exploit abuse ([[Network_Ownership]]).
- Moving, anchored-off, or dynamic obstacles are not baked in; use `CanQuery`/collision settings thoughtfully ([[Collision_Groups]]).
- A path is only geometry; deciding where to go is the job of [[Behavior_Trees]], [[Finite_State_Machines]], or [[Utility_AI]].
- Check line of sight first with a raycast ([[Raycasting_and_Spatial_Queries]]) and walk straight when the route is clear.
- Humanoid-less NPCs can follow waypoints with tweens or constraints instead ([[Humanoid_and_Characters]]).

## Related
- [[Behavior_Trees]] — decides destinations
- [[Steering_and_Crowds]] — local avoidance on top of paths
- [[Raycasting_and_Spatial_Queries]] — line-of-sight shortcut
- [[Network_Ownership]] — server-owned NPCs
- [[Frame_Budgeting]] — spreading path requests
- [[Humanoid_and_Characters]] — MoveTo and jump behaviour
