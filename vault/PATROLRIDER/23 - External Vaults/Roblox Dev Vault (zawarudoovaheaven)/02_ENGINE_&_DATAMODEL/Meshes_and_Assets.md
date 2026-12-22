---
aliases: [MeshPart, EditableMesh, Asset Import, CollisionFidelity]
tags:
  - roblox-dev
  - engine/assets
type: concept
last_updated: 2026-12-12
status: complete
---
# Meshes and Assets
> `MeshPart`s render imported 3D models, with separate settings for collision and render fidelity, and runtime APIs (`EditableMesh`, `EditableImage`) allow generating geometry and textures in code.

Up: [[MOC_Engine_DataModel]]

## Overview
Meshes come from FBX, OBJ or glTF/GLB imports via the Asset Manager or Studio's 3D Importer. The importer produces a `MeshPart` (and `SurfaceAppearance`, see [[Materials_and_SurfaceAppearance]]), uploaded as an asset id. Mesh cost shows up in memory ([[Memory_Categories]]), draw calls ([[Instancing_and_Draw_Calls]]), and physics ([[Physics_Performance]]).

## How it works
- **MeshPart properties**: `MeshId`, `TextureID`, `Size`, `MeshSize`, `RenderFidelity` (Automatic, Precise, Performance), `CollisionFidelity` (Default, Box, Hull, PreciseConvexDecomposition).
- **Collision fidelity**: `Box` is the cheapest; `Hull` is a convex hull; `PreciseConvexDecomposition` follows the shape and is the most expensive. Use `Box` or `Hull` unless exact concavity matters.
- **Render fidelity**: lets the engine use lower-poly LODs at distance ([[Level_of_Detail]]).
- **Import budgets**: triangle count, texture size and number of unique meshes vary by experience and platform; check current docs for limits.
- **Models and pivots**: set the pivot at the asset origin so `PivotTo` works as expected ([[CFrame_Math]]).
- **EditableMesh and EditableImage**: runtime-created geometry and pixel data via `AssetService` (`CreateEditableMesh`, `CreateEditableImage`). These have been gated by permissions and availability; check current docs for release state, restrictions, and memory limits before relying on them.
- **Insertion**: `InsertService:LoadAsset` loads assets at runtime, subject to ownership and distribution rules (check current docs for which Creator Store assets are allowed). Always inspect free models ([[Backdoors_and_Malicious_Models]]).

## Example
```lua
local part = Instance.new("MeshPart")
part.MeshId = "rbxassetid://0" -- replace
part.Size = Vector3.new(4, 4, 4)
part.Anchored = true
part.CollisionFidelity = Enum.CollisionFidelity.Box
part.RenderFidelity = Enum.RenderFidelity.Automatic
part.CastShadow = false
part.Parent = workspace

local sa = Instance.new("SurfaceAppearance")
sa.ColorMap = "rbxassetid://0"
sa.Parent = part
```

## Gotchas and best practices
- Reuse the same `MeshId` across many instances; identical meshes batch and share memory. Duplicating slightly different imports multiplies cost.
- Use `Box` collision for props that don't need exact collision, and disable `CanCollide` or `CanTouch` for pure decoration ([[Collision_Groups]]).
- High-poly hero models are fine in small numbers; crowds need low-poly and LODs ([[Rendering_and_Mobile_Performance]]).
- Huge textures dominate memory. Compress mentally: small tiles, shared atlases.
- Scripts inside free models can contain backdoors; delete unknown scripts ([[Backdoors_and_Malicious_Models]]).
- Skinned meshes and bones are used for characters; test layered clothing and rigs in the avatar pipeline ([[UGC_and_Avatar_Marketplace]]).
- Assets must be owned or licensed; moderation can remove them at any time.

## Related
- [[Materials_and_SurfaceAppearance]] — textures on meshes.
- [[Instancing_and_Draw_Calls]] — mesh reuse and batching.
- [[Level_of_Detail]] — render fidelity.
- [[Physics_Performance]] — collision fidelity cost.
- [[Memory_Categories]] — measuring mesh memory.
- [[Backdoors_and_Malicious_Models]] — vetting imported assets.
- [[UGC_and_Avatar_Marketplace]] — avatar items.
- [[Rendering_Pipeline]] — how meshes are drawn.
