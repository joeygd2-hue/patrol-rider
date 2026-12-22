---
aliases: [Rendering, Draw Calls, Graphics Pipeline, Quality Levels]
tags:
  - roblox-dev
  - engine/rendering
type: architecture
last_updated: 2026-12-12
status: complete
---
# Rendering Pipeline
> The client renders the Workspace each frame through culling, batching, shadow and lighting passes, transparency sorting and post-processing, with cost shaped by draw calls, overdraw and the chosen quality level.

Up: [[MOC_Engine_DataModel]]

## Overview
Rendering is client-only; servers have no renderer. The engine gathers visible parts, meshes, particles, GUIs and terrain, groups them into draw calls, and shades them with the active [[Lighting_Technologies|lighting technology]]. Exact internals are not fully documented and change; this note describes the practical model developers rely on. Check current docs for platform-specific details.

## How it works
- **Culling**: objects outside the camera frustum, or beyond render distance, are skipped. [[StreamingEnabled]] and [[Level_of_Detail]] reduce what is even loaded.
- **Batching and instancing**: parts that share meshes and materials can be drawn together. Unique mesh and texture combos break batches, raising draw calls ([[Instancing_and_Draw_Calls]]).
- **Shadows**: lighting technologies with shadow maps render depth from light sources; they cost GPU time per shadow-casting part. `CastShadow = false` removes small decorative parts from the pass.
- **Transparency**: opaque objects draw first, transparent ones sort back-to-front. Large overlapping transparent surfaces and particles cause overdraw, a leading mobile cost.
- **Materials and PBR**: [[Materials_and_SurfaceAppearance]] determine shading cost and texture memory.
- **Post-processing**: Bloom, DepthOfField, SunRays, ColorCorrection and Blur run on the final image.
- **Quality levels**: `Settings().Rendering.QualityLevel` and the user's graphics setting adjust render distance, shadow quality, and detail; automatic mode adapts to frame time.
- **UI**: GUIs render after the 3D scene; `CanvasGroup` and `ViewportFrame` add extra passes ([[CanvasGroup]]).

## Example
```lua
-- Reduce render work for small, non-essential decoration
for _, d in workspace.Decor:GetDescendants() do
	if d:IsA("BasePart") then
		d.CastShadow = false
		d.CanQuery = false
		d.CanTouch = false
	end
end

local RunService = game:GetService("RunService")
if RunService:IsClient() then
	print("Quality level:", settings().Rendering.QualityLevel)
end
```

## Gotchas and best practices
- GPU and CPU both bottleneck: CPU in draw-call submission and script, GPU in fill rate and shadows. Profile before optimizing ([[MicroProfiler]]).
- Mobile has the tightest limits: texture memory, overdraw, particle count. See [[Rendering_and_Mobile_Performance]].
- Do not rely on high quality settings during testing; test at low quality and on a real mobile device.
- Many small unique meshes hurt more than one big shared mesh; reuse assets ([[Meshes_and_Assets]]).
- `PreRender` script work delays the frame ([[RunService_and_Frame_Events]]).
- Avoid excess transparency and stacked particle emitters; prefer cutouts.
- Terrain has its own cost based on water and detail ([[Terrain]]).

## Related
- [[Lighting_Technologies]] — shading and shadow modes.
- [[Materials_and_SurfaceAppearance]] — surface cost.
- [[Instancing_and_Draw_Calls]] — batching rules.
- [[Level_of_Detail]] — distance-based detail.
- [[Rendering_and_Mobile_Performance]] — low-end tuning.
- [[RunService_and_Frame_Events]] — client frame stages.
- [[Meshes_and_Assets]] — geometry cost.
- [[CanvasGroup]] — UI render passes.
