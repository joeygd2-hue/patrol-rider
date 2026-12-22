---
aliases: [Instancing and Draw Calls, GPU Instancing, Batching]
tags:
  - roblox-dev
  - performance/rendering
type: concept
last_updated: 2026-12-12
status: complete
---
# Instancing and Draw Calls
> Roblox renders many copies of the same mesh and material cheaply, so reuse assets aggressively and avoid unique-everything scenes.

Up: [[MOC_Performance]]

## Overview
A draw call is a CPU-to-GPU request to render geometry. Too many, especially on mobile CPUs, drives render time up even when triangle counts are low. The engine batches and instances objects that share the same mesh and material, so the number of distinct (mesh, material, texture) combinations matters more than the raw part count. Exact batching internals change; rely on measurement and check current docs.

## How it works
- Identical MeshParts (same MeshId, same TextureID or SurfaceAppearance, same material) can be rendered via instancing with a single call. Unique per-part colors do not necessarily break this since color is per-instance data, but unique textures and meshes do.
- Many small primitive Parts of the same material render efficiently; a thousand different unique meshes do not.
- Transparency, [[Materials_and_SurfaceAppearance|SurfaceAppearance]] variants and certain material features can split batches. Transparent objects sort and render separately, which is costlier.
- Shadows add a second pass: casting from many objects multiplies work. See [[Rendering_Pipeline]] and [[Lighting_Technologies]].
- Modular kits (one wall mesh reused hundreds of times) are the instancing-friendly design; merging into huge unique meshes defeats culling and streaming.
- [[Meshes_and_Assets|RenderFidelity]] and [[Level_of_Detail]] cut triangle cost, a different axis from draw calls.

## Example
Audit how many unique meshes a model uses:
```lua
--!strict
local function countUniqueMeshes(root: Instance): number
	local seen: {[string]: boolean} = {}
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			local key = d.MeshId .. "|" .. d.TextureID .. "|" .. d.Material.Name
			if not seen[key] then
				seen[key] = true
				n += 1
			end
		end
	end
	return n
end

print("unique mesh/material combos:", countUniqueMeshes(workspace.City))
```

## Gotchas and best practices
- Check the Studio stats overlay and the [[MicroProfiler]] render lanes before optimizing; do not assume draw calls are your bottleneck.
- Prefer shared assets to many one-off uploads; they also save [[Memory_Categories|texture memory]].
- Avoid thousands of semi-transparent particles and decals; they cost overdraw. See [[Rendering_and_Mobile_Performance]].
- Anchored static geometry is cheaper to reason about for both [[Physics_Performance]] and rendering.
- Do not weld or union everything blindly: large unions have unique geometry and weaker instancing.
- Use [[StreamingEnabled]] to bound how much is drawn.

## Related
- [[Rendering_Pipeline]] — where draw calls happen
- [[Level_of_Detail]] — reduce triangles at distance
- [[Rendering_and_Mobile_Performance]] — budgets on weak GPUs
- [[ViewportFrames]] — each adds its own render pass
- [[Terrain]] — renders by a different path
