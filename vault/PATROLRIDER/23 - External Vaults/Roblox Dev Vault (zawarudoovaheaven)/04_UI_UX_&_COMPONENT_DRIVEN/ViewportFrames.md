---
aliases: [ViewportFrame, 3D in UI, WorldModel]
tags:
  - roblox-dev
  - ui/rendering
type: api
last_updated: 2026-12-12
status: complete
---
# ViewportFrames
> A ViewportFrame renders a small 3D scene inside a GUI, using its own camera and optionally a WorldModel for physics and animation.

Up: [[MOC_UI_UX]]

## Overview
ViewportFrames power inventory previews, character portraits, item shops and 3D icons. Anything parented to the frame (parts, models, meshes) is drawn by the frame's `CurrentCamera`, independent of the main world. It is a separate render of that scene, so cost grows with the number of frames and the complexity of what they show ([[Rendering_Pipeline]]).

## How it works
- Set `ViewportFrame.CurrentCamera` to a `Camera` you create and parent to the frame. Without it nothing renders.
- Parent a clone of the model to the viewport. Use `Model:PivotTo` and `GetBoundingBox` to compute camera distance from the bounding size and `FieldOfView`.
- A `WorldModel` inside the viewport enables `Raycast`, physics and `Humanoid`/`Animator` playback ([[Animation_System]]); without it, models are static visuals.
- Lighting: `LightColor`, `LightDirection`, `Ambient` on the frame control its simplified lighting; world [[Lighting_Technologies]] does not apply directly.
- Textures and meshes must be loaded; use `ContentProvider:PreloadAsync` to avoid pop-in.
- Cloning a character with `Archivable = true` is the easy portrait path; strip scripts and sounds first.

## Example
```lua
local function showModel(viewport: ViewportFrame, source: Model)
	viewport:ClearAllChildren()
	local model = source:Clone()
	model.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	viewport.CurrentCamera = camera
	camera.Parent = viewport

	local cf, size = model:GetBoundingBox()
	local dist = size.Magnitude / (2 * math.tan(math.rad(camera.FieldOfView / 2)))
	camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y * 0.2, dist), cf.Position)
end
```

## Gotchas and best practices
- Cache and reuse viewports in grids (shop, inventory); rendering 60 live 3D previews tanks mobile FPS ([[Rendering_and_Mobile_Performance]]). Render once to a static view when possible, or pool ([[Object_Pooling]]).
- Transparency, particles and many post effects do not render the same as in the world.
- Camera math uses [[CFrame_Math]]; keep `Camera.CFrame` set after parenting.
- Keep models small and use low `RenderFidelity` ([[Level_of_Detail]]).
- Destroy viewport content when UI closes ([[Instance_Lifecycle_and_Destroy]]).
- Interacting via mouse requires overlaying a button; the viewport is for display.

## Related
- [[BillboardGui_and_SurfaceGui]] — alternative for 3D-attached UI
- [[Rendering_Pipeline]] — cost model
- [[Animation_System]] — playing animations in previews
- [[CFrame_Math]] — framing the camera
- [[Object_Pooling]] — reuse previews
- [[Level_of_Detail]] — cheaper meshes for icons
