---
aliases: [Level of Detail, LOD, RenderFidelity]
tags:
  - roblox-dev
  - performance/rendering
type: concept
last_updated: 2026-12-12
status: complete
---
# Level of Detail
> LOD swaps or hides geometry as it gets farther from the camera, trading distant detail for GPU and memory savings.

Up: [[MOC_Performance]]

## Overview
Distant objects rarely need full triangle counts. Roblox provides engine-level LOD for meshes and models, and you can add your own distance logic for effects and UI. Combined with [[StreamingEnabled]], it keeps large worlds affordable on phones. Behavior and defaults evolve; check current docs for exact property names.

## How it works
- **MeshPart RenderFidelity**: `Automatic`, `Precise`, `Performance`. Automatic lets the engine pick lower-detail versions with distance; Precise forces the full mesh; Performance prefers lower fidelity. Collision is separate: see CollisionFidelity in [[Meshes_and_Assets]] and [[Physics_Performance]].
- **Model.LevelOfDetail** (Automatic, StreamingMesh, Disabled): with streaming enabled, far models can be shown as a low-detail merged representation instead of the full parts.
- **Custom LOD**: swap a detailed model for a simple one by distance, or disable expensive children (particles, lights, [[BillboardGui_and_SurfaceGui|BillboardGuis]]) beyond a radius.
- **Impostors**: replace far geometry with flat billboard-like stand-ins; useful for forests or crowds, but must be authored.
- Fewer far triangles reduces vertex work, while [[Instancing_and_Draw_Calls|draw calls]] are reduced by shared assets, not LOD alone.

## Example
Distance-based toggling of expensive effects, throttled to be cheap:
```lua
--!strict
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera

local effects: {ParticleEmitter} = {}
for _, e in workspace.Props:GetDescendants() do
	if e:IsA("ParticleEmitter") then table.insert(effects, e) end
end

local MAX_DIST = 120
local accum = 0
RunService.PreRender:Connect(function(dt: number)
	accum += dt
	if accum < 0.25 then return end -- 4 Hz is plenty
	accum = 0
	local camPos = camera.CFrame.Position
	for _, e in effects do
		local part = e.Parent
		if part and part:IsA("BasePart") then
			e.Enabled = (part.Position - camPos).Magnitude < MAX_DIST
		end
	end
end)
```

## Gotchas and best practices
- Pop-in is the cost: tune thresholds so switches happen where the player cannot notice, or fade.
- Do not run LOD checks every frame over thousands of objects; see [[Frame_Budgeting]].
- Zero-detail far meshes still occupy [[Memory_Categories|memory]] until streamed out.
- Author meshes with LOD in mind: clean topology reduces badly.
- Beware over-aggressive `Performance` fidelity on hero assets; check on desktop and mobile.
- Test with the camera zoomed out, which exposes LOD far more than first person.

## Related
- [[StreamingEnabled]] — removes content entirely at distance
- [[Meshes_and_Assets]] — fidelity properties
- [[Rendering_and_Mobile_Performance]] — why LOD matters on phones
- [[Rendering_Pipeline]] — what LOD saves
