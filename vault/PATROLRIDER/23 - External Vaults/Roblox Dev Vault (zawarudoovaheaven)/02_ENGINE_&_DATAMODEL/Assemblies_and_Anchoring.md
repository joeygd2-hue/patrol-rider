---
aliases: [Assemblies, Anchored, Welds, Root Part]
tags:
  - roblox-dev
  - engine/physics
type: concept
last_updated: 2026-12-12
status: complete
---
# Assemblies and Anchoring
> An assembly is a group of parts rigidly joined by welds or Motor6Ds that the physics engine simulates as one body; anchoring removes parts from simulation entirely.

Up: [[MOC_Engine_DataModel]]

## Overview
The unit of simulation and of [[Network_Ownership]] is the assembly, not the part. Parts connected by `WeldConstraint`, `Weld`, `Motor6D`, `Snap`, or older joints form one assembly with a single root part (`AssemblyRootPart`). Parts connected by physical constraints such as hinges ([[Constraints_and_Mechanisms]]) remain separate assemblies that move relative to each other.

## How it works
- **Anchored**: an anchored part does not move from forces, and it makes the *entire* welded assembly immobile. Anchoring one part of a model freezes it all.
- **Root part**: chosen by `RootPriority`, then by size and other heuristics. `part.AssemblyRootPart` and `part:GetRootPart()` return it.
- **Properties**: `AssemblyLinearVelocity`, `AssemblyAngularVelocity`, `AssemblyMass`, `AssemblyCenterOfMass` apply to the whole assembly. Setting `Velocity` on a non-root part is legacy.
- **Joins**: `part:GetConnectedParts(recursive)`, `part:GetJoints()`.
- **Moving**: use `Model:PivotTo()` or `BasePart.PivotTo` for the entire model; they respect welds. Assigning `CFrame` on a welded child while others are anchored fights the weld.
- **Unions and MeshParts**: collision shape depends on `CollisionFidelity` ([[Meshes_and_Assets]]).

## Example
```lua
local function weldModel(model: Model, root: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
			d.Anchored = false
		end
	end
	model.PrimaryPart = root
end

weldModel(workspace.Cart, workspace.Cart.Base)
print(workspace.Cart.Base.AssemblyMass)
```

## Gotchas and best practices
- Anchor static map geometry. It removes it from the solver and from network ownership overhead ([[Physics_Performance]]).
- Create welds after positioning parts; a `WeldConstraint` records the current relative offset when enabled.
- Setting `Anchored = false` on every part but one still leaves the assembly anchored if any member is anchored.
- Welding a part to a character child gives it the character's owner; see [[Humanoid_and_Characters]].
- Mass distribution matters for constraint stability; extreme ratios cause jitter ([[Physics_Engine]]).
- `AssemblyLinearVelocity` set in one frame can be overridden by a Humanoid; see states.
- Server-owned assemblies (`SetNetworkOwner(nil)`) are safer against exploit ([[Exploit_Taxonomy]]).
- Parts mid-weld can be destroyed unexpectedly; see [[Instance_Lifecycle_and_Destroy]].

## Related
- [[Physics_Engine]] — the solver that simulates assemblies.
- [[Network_Ownership]] — ownership is per assembly.
- [[Constraints_and_Mechanisms]] — joints between assemblies.
- [[Physics_Performance]] — anchoring for performance.
- [[CFrame_Math]] — PivotTo and offsets.
- [[Meshes_and_Assets]] — collision shapes.
- [[Exploit_Taxonomy]] — why ownership of assemblies matters.
