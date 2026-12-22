---
aliases: [Roblox Physics, Physics Solver, Adaptive Timestepping]
tags:
  - roblox-dev
  - engine/physics
type: architecture
last_updated: 2026-12-12
status: complete
---
# Physics Engine
> Roblox simulates rigid bodies, constraints and collisions in a built-in solver that steps each frame, with sleeping, adaptive timesteps and no guarantee of cross-machine determinism.

Up: [[MOC_Engine_DataModel]]

## Overview
Physics acts on [[Assemblies_and_Anchoring|assemblies]] of unanchored parts connected by welds and constraints. The simulation is owned per assembly by the server or one client ([[Network_Ownership]]), and its results replicate to others. Exact internal rates, solver settings and thresholds change between releases; treat numbers below as orientation and check current docs.

## How it works
- **Stepping**: simulation runs between `PreSimulation` and `PostSimulation` ([[RunService_and_Frame_Events]]). `Workspace.PhysicsSteppingMethod` selects Adaptive or Fixed; adaptive timestepping picks smaller or larger internal steps per assembly depending on its complexity and motion, which improves stability for small, fast or tightly constrained mechanisms.
- **Sleeping**: assemblies at rest go to sleep and cost almost nothing until touched or moved. Constantly nudged parts never sleep ([[Physics_Performance]]).
- **Collision**: broadphase culls pairs; narrowphase uses each part's `CollisionFidelity` for meshes. Filters: `CanCollide`, `CanTouch`, `CanQuery`, and [[Collision_Groups]].
- **Forces**: gravity from `Workspace.Gravity`; application through constraints ([[Constraints_and_Mechanisms]]) or `ApplyImpulse`. BodyMovers are deprecated.
- **Velocity API**: `AssemblyLinearVelocity`, `AssemblyAngularVelocity`, `AssemblyMass`, `GetMass`.
- **Material response**: `CustomPhysicalProperties` (density, friction, elasticity) per part; check docs for other world-level physics settings.

## Example
```lua
local RunService = game:GetService("RunService")
local ball: BasePart = workspace.Ball

RunService.PreSimulation:Connect(function(dt)
	-- steer: set desired velocity before the solver runs
	local target = Vector3.new(20, 0, 0)
	local v = ball.AssemblyLinearVelocity
	ball:ApplyImpulse((target - v) * ball.AssemblyMass * math.min(1, 4 * dt))
end)
```

## Gotchas and best practices
- Do not expect determinism. Different machines, frame rates and ownership produce different outcomes, so you cannot replay physics for lockstep multiplayer or anti-cheat. Use state snapshots ([[Delta_Compression_and_Snapshots]]).
- Very thin parts, high speeds and tiny masses cause tunneling; use raycasts ([[Raycasting_and_Spatial_Queries]]) for fast projectiles.
- Mass ratios above roughly 100:1 destabilize constraints; check current docs for guidance.
- Anchor anything that doesn't need to move; fewer simulated parts is the best optimization ([[Physics_Performance]]).
- `CFrame` writes teleport and bypass velocity; mixing them with forces on the same assembly causes jitter.
- Characters use Humanoid-controlled movement rather than raw physics ([[Humanoid_and_Characters]]).
- Large imbalances in client ownership create exploit surface ([[Exploit_Taxonomy]]).

## Related
- [[Assemblies_and_Anchoring]] — what is simulated together.
- [[Constraints_and_Mechanisms]] — forces and joints.
- [[Network_Ownership]] — who simulates.
- [[Collision_Groups]] — filtering interactions.
- [[Physics_Performance]] — cost and tuning.
- [[RunService_and_Frame_Events]] — Pre/PostSimulation.
- [[Delta_Compression_and_Snapshots]] — replicating non-deterministic state.
