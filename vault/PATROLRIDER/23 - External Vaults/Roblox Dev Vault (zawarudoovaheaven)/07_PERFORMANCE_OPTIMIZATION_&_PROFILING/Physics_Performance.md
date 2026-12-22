---
aliases: [Physics Performance, Physics Cost]
tags:
  - roblox-dev
  - performance/physics
type: concept
last_updated: 2026-12-12
status: complete
---
# Physics Performance
> Physics cost scales with simulated assemblies, contacts and constraints, not with the total part count, so anchoring and collision settings are the biggest levers.

Up: [[MOC_Performance]]

## Overview
The [[Physics_Engine]] steps every unanchored, awake assembly and tests contacts between colliding parts. Static anchored geometry is cheap because it is not simulated, but still takes space in the spatial structure. When the MicroProfiler shows a fat physics lane, reduce the number of moving things, the number of contact pairs, and the complexity of shapes.

## How it works
- **Anchoring**: anchored parts do not simulate. Anchor everything that does not need to move; for decorative moving parts consider setting position by script or tween rather than physics. See [[Assemblies_and_Anchoring]].
- **Sleeping**: assemblies at rest go to sleep and cost almost nothing. Constant tiny forces, jittering constraints or overlapping parts can keep them awake.
- **Collision fidelity**: MeshPart `CollisionFidelity` options (Default, Hull, Box, PreciseConvexDecomposition) trade accuracy for cost; Box and Hull are cheap. Details in [[Meshes_and_Assets]].
- **Collision filtering**: `CanCollide`, `CanTouch`, `CanQuery` and [[Collision_Groups]] remove pairs from consideration. Turn off CanQuery on parts you never raycast, and CanCollide on decorations.
- **Touched events**: `CanTouch = true` plus connected `Touched` signals generate events for every contact change, which can be heavy for many parts. Disable CanTouch where unused or switch to [[Raycasting_and_Spatial_Queries|spatial queries]].
- **Constraints and mechanisms**: complex joint chains (ropes, long hinge chains) are expensive; see [[Constraints_and_Mechanisms]].
- **Network ownership** moves simulation to clients but replicates state; see [[Network_Ownership]] and [[Network_Performance]].

## Example
Cull physics features from decoration at load:
```lua
--!strict
for _, d in workspace.Decor:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = true
		d.CanCollide = false
		d.CanTouch = false
		d.CanQuery = false
		d.CastShadow = false
	end
end
```

## Gotchas and best practices
- Debris, ragdolls and many loose unanchored parts are the usual cause of spikes; clean them up with a time limit.
- Do not weld hundreds of parts into one huge assembly that wakes at the slightest touch; split where sensible.
- Massless, very small or very fast parts cause instability; prefer raycast projectiles per [[Projectile_Systems]].
- Server and client both simulate; profile each in [[MicroProfiler]].
- Mobile devices have far less physics headroom; see [[Rendering_and_Mobile_Performance]].

## Related
- [[Physics_Engine]] — the solver this cost comes from
- [[Collision_Groups]] — filtering contact pairs
- [[Assemblies_and_Anchoring]] — static versus simulated
- [[Hitbox_Systems]] — alternatives to Touched
