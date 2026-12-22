---
aliases: [Engine and DataModel]
tags:
  - roblox-dev
  - engine/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Engine and DataModel
> How a Roblox place is structured and run: the instance tree, services, the frame scheduler, replication, physics, rendering and media.

Up: [[Roblox_Dev_Home]]

## The instance tree
- [[DataModel_Hierarchy]] — game tree, service containers, parent/child, ancestry, FindFirstChild/WaitForChild
- [[Instance_Class]] — Instance base class: Name, Parent, Clone, Destroy, GetChildren, IsA, events
- [[Instance_Lifecycle_and_Destroy]] — Creation, parenting order, Destroy semantics, locked parent, cleanup
- [[Services_Overview]] — GetService, key services list, client vs server availability
- [[Workspace]] — Workspace properties, Gravity, StreamingEnabled flag, CurrentCamera, Terrain
- [[Storage_Containers]] — ReplicatedStorage, ServerStorage, ServerScriptService, StarterPlayer, ReplicatedFirst
- [[Attributes]] — SetAttribute/GetAttribute, supported types, change signals, replication
- [[CollectionService_and_Tags]] — Tags, GetTagged, InstanceAdded signals, tag-driven systems

## Execution model
- [[Script_RunContext]] — Script vs LocalScript vs ModuleScript, RunContext Server/Client/Legacy
- [[Task_Scheduler]] — Frame pipeline, resumption points, deferred events, job ordering
- [[RunService_and_Frame_Events]] — PreRender/PreAnimation/PreSimulation/PostSimulation/Heartbeat, BindToRenderStep
- [[Signals_and_Events]] — RBXScriptSignal, Connect/Once/Wait, BindableEvent/Function, deferred signal mode

## Players and characters
- [[Players_Service]] — Player objects, PlayerAdded/Removing, characters, UserId, leaderstats
- [[Humanoid_and_Characters]] — Humanoid states, R6 vs R15, HumanoidDescription, character loading
- [[Animation_System]] — Animator, AnimationTrack, priorities, weights, markers, replication of animations
- [[Camera_System]] — CurrentCamera, CameraType, custom camera control, viewport projection

## Replication
- [[Replication_Engine]] — What replicates, property sync, server-to-client trees, FilteringEnabled model
- [[Network_Ownership]] — Physics ownership, SetNetworkOwner, auto ownership, exploit implications

## Physics and space
- [[Physics_Engine]] — Solver, simulation rate, sleeping, adaptive timestepping, determinism limits
- [[Assemblies_and_Anchoring]] — Assemblies, root parts, welds, anchoring, AssemblyLinearVelocity
- [[Constraints_and_Mechanisms]] — Mover constraints (LinearVelocity, AlignPosition...), hinges, springs, ropes
- [[CFrame_Math]] — CFrame composition, lookAt, ToObjectSpace, lerp, rotation orders
- [[Raycasting_and_Spatial_Queries]] — Raycast, Blockcast/Spherecast/Shapecast, GetPartBoundsInBox, RaycastParams/OverlapParams
- [[Collision_Groups]] — PhysicsService collision groups, CanCollide/CanQuery/CanTouch
- [[TweenService]] — TweenInfo, easing, tween cleanup, TweenService:GetValue for custom lerp

## Rendering, world and media
- [[Rendering_Pipeline]] — Frame render stages, draw calls, shadows, transparency sorting, quality levels
- [[Lighting_Technologies]] — Future/ShadowMap/Voxel, Atmosphere, Sky, post-processing effects
- [[Materials_and_SurfaceAppearance]] — Materials, MaterialVariants, MaterialService, SurfaceAppearance PBR
- [[Meshes_and_Assets]] — MeshParts, render/collision fidelity, asset import, EditableMesh/EditableImage
- [[Terrain]] — Voxel terrain, WriteVoxels/ReadVoxels, FillBlock, materials, water
- [[Sound_and_Audio_API]] — Sound objects, SoundGroups, new Audio API (AudioPlayer, wires), spatial audio

## Bridges to other areas
- [[Server_Authority]] — Never trust the client: authority model, client as input device
- [[StreamingEnabled]] — Streaming radius, ModelStreamingMode, Persistent, client code patterns
- [[Hitbox_Systems]] — Touched vs spatial queries vs raycasts, client vs server detection
- [[Physics_Performance]] — Part counts, collision fidelity, sleeping, anchoring, CanTouch costs
- [[Task_Library]] — task.spawn/defer/delay/wait/cancel/synchronize/desynchronize

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "02_ENGINE_&_DATAMODEL" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
