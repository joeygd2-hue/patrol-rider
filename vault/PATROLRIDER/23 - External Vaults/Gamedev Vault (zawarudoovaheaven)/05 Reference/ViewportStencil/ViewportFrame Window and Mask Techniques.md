---
tags: [reference, roblox, viewportframe, recipe, math, rendering]
created: 2026-11-14
updated: 2026-11-14
---
# ViewportFrame Window and Mask Techniques
Reusable lessons learned from reading the [[ViewportStencil Breakdown]] source. Useful for any "window into another space" effect (holes, portals, fake interiors, mirrors-ish screens), with or without the library.

## Gotchas (each cost the author time)
1. **A ViewportFrame inside a SurfaceGui parented to a Workspace part does not render.** Put the SurfaceGui in **PlayerGui** and point it at the part with `Adornee`. Set `ResetOnSpawn = false`.
2. **Erased vertex alpha = invisible but still occludes** inside a ViewportFrame. That is the whole mask trick. Mask and body must be **separate objects in Blender** (vertex colours are per vertex).
3. **Disabling the SurfaceGui** stops the ViewportFrame from rendering; changing visibility on the frame alone does not save the GPU cost.
4. **Update right after the camera:** `BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, fn)`. Earlier = uses last frame's camera = lag + jitter while moving.
5. Use `SurfaceGuiSizingMode.FixedSize` with `CanvasSize = (H * w/h, H)` where H = screen ViewportSize.Y, so the canvas resolution matches the screen.
6. `SurfaceGui.MaxDistance = 0` and do distance culling yourself.
7. **Lift the surface ~0.075 studs** off the real one to stop z-fighting; give each new overlay a slightly different lift (0.002 steps, cycling 8 layers) so overlays don't z-fight each other.
8. Make the surface **~90% of the mask's footprint**; at exactly the mask size a thin line of light appears on the edges.
9. Behind the surface (camera under the floor) the projection breaks: hide it when the distance to the plane ≤ 0.
10. ViewportFrame: no shadows, no post-FX, no Neon glow, no AA, Lighting service ignored (only `Ambient`, `LightColor`, `LightDirection`). The SurfaceGui image is then lit again by the world × `LightInfluence`.

## Off-axis projection
Goal: the viewport camera stands where the real camera is, but its image is cropped/skewed to exactly cover the surface rectangle.
- `relative = surfaceCFrame:PointToObjectSpace(cameraPos)` (surface CFrame = centre of the part's Top face, LookVector out of it).
- `offsetX = relative.X / surfaceW`, `offsetY = relative.Y / surfaceH`, `distance = -relative.Z`.
- Viewport is centred under the camera, so it must reach |offset| + 0.5 each side: `scale = 1 + 2*max(|offX|, |offY|)` (author's fix: EgoMoose used `sqrt(x²+y²)`, wasting ~half the pixels).
- `fov = 2*atan2(surfaceH/2, distance)`, clamped to 1–120°. Past 120°, keep 120 and shrink the image: `factor = distance*tan(60°)/(H/2)/scale`, else `factor = 1/scale`.
- ViewportFrame: `Position = (0.5-offX, 0.5-offY)` scale, `Size = (scale, scale)`, AnchorPoint 0.5.
- Camera CFrame: `(viewRotation + camPos) * CFrame.new(0,0,0, f,0,0, 0,f,0, 0,0,1)`. **The non-orthonormal CFrame (X/Y scaled by f) is what skews the projection.** `viewRotation = surfaceCFrame.Rotation * CFrame.Angles(0, π, 0)`.

## Cheap frustum culling (bounding sphere)
Per frame cache `tanY = tan(FOV/2)`, `tanX = tanY * aspect`, `secX = sqrt(1+tanX²)`, `secY` the same. For centre `c` in camera space, radius r, `depth = -c.Z`:
visible if `|c| - r <= maxDist` and `depth > -r` and `|c.X| <= depth*tanX + r*secX` and `|c.Y| <= depth*tanY + r*secY`. (sec turns "r away from the side plane" into an X/Y offset.)

## Engineering patterns worth copying
- **Dirty flag + camera-changed flag:** skip all work when neither the camera (CFrame, ViewportSize, FOV) nor the object changed.
- **Bind the render step only while something exists**, unbind at zero.
- **Pool rigs** (Part + SurfaceGui + ViewportFrame + Camera, cap 32); reset every per-use property on acquire; `pcall` the release in case outside code destroyed it.
- **Idempotent destroy** (a double release would put one rig in the pool twice → two objects share it). Alias `Destroy = destroy` for Maid/Janitor/Trove.
- **Lifetime via `task.delay`**, keep the thread, `task.cancel` it on early destroy.
- **Normal → CFrame:** `up = n.Unit; ref = |up.Z| < 0.999 ? Z : X; right = up:Cross(ref).Unit; back = right:Cross(up); CFrame.fromMatrix(pos, right, up, back) * CFrame.Angles(0, angle, 0)`.
- **Model flush with a surface:** offset = `(top of PrimaryPart):ToObjectSpace(model:GetPivot())`, then `model:PivotTo(surfaceCF * offset)`.
