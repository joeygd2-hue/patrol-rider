---
aliases: [Camera, CurrentCamera, CameraType, Scriptable Camera]
tags:
  - roblox-dev
  - engine/camera
type: api
last_updated: 2026-12-12
status: complete
---
# Camera System
> `Workspace.CurrentCamera` renders the client's view; you can use the default controller, adjust it, or take over with a scriptable camera and projection helpers.

Up: [[MOC_Engine_DataModel]]

## Overview
Cameras are client-only. Each client has one `CurrentCamera` in [[Workspace]]. The default `PlayerModule` camera follows `CameraSubject` (the Humanoid) in `Custom` mode. For cutscenes, top-down and custom shoulder cameras, set `CameraType = Scriptable` and write `CFrame` each frame in a pre-render step ([[RunService_and_Frame_Events]]).

## Key API
- `CFrame`, `Focus`, `FieldOfView`, `CameraSubject`, `CameraType` (`Custom`, `Scriptable`, `Fixed`, `Follow`, `Track`, `Attach`, `Watch`).
- Projection: `WorldToViewportPoint(worldPos)` and `WorldToScreenPoint` return a Vector3 (x, y, depth) plus an on-screen flag; `ViewportPointToRay` and `ScreenPointToRay` convert 2D points into world rays for [[Raycasting_and_Spatial_Queries]].
- `GetPartsObscuringTarget(targets, ignore)` for line-of-sight.
- `CameraMode` and `DevCameraOcclusionMode` on `StarterPlayer` configure default behavior.

## Example
```lua
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local target: BasePart = workspace.Stage

camera.CameraType = Enum.CameraType.Scriptable
local angle = 0
RunService:BindToRenderStep("Orbit", Enum.RenderPriority.Camera.Value + 1, function(dt)
	angle += dt * 0.5
	local pos = target.Position + Vector3.new(math.cos(angle), 0.4, math.sin(angle)) * 30
	camera.CFrame = CFrame.lookAt(pos, target.Position)
end)

-- restore later
-- RunService:UnbindFromRenderStep("Orbit")
-- camera.CameraType = Enum.CameraType.Custom
```

## Gotchas and best practices
- Bind to `RenderPriority.Camera.Value + 1` to run after the default camera, or switch to Scriptable. Otherwise the default controller overwrites your CFrame.
- The camera object can be replaced (for example on respawn); do not cache it permanently. Re-read `workspace.CurrentCamera` or listen to `GetPropertyChangedSignal("CurrentCamera")`.
- `WorldToViewportPoint` ignores the GUI inset; `WorldToScreenPoint` includes it. Match the coordinate system of the GUI you place ([[GUI_Fundamentals]]).
- Camera code must be framerate independent: use `1 - math.exp(-k * dt)` smoothing instead of fixed lerp alphas ([[CFrame_Math]]).
- Touch and gamepad aiming need their own handling ([[Input_Handling]]).
- Screen shake and effects: add offsets after your base camera step, and cap amplitude.
- Cutscene cameras should respect [[Accessibility_and_Localization]] (reduced motion) and use tweens ([[TweenService]]).
- Cameras are not available to the server; send intent through [[RemoteEvents]] only when needed.

## Related
- [[Workspace]] — owner of `CurrentCamera`.
- [[RunService_and_Frame_Events]] — render-step ordering.
- [[Raycasting_and_Spatial_Queries]] — screen rays and occlusion.
- [[CFrame_Math]] — camera transforms.
- [[TweenService]] — cutscene motion.
- [[Input_Handling]] — mouse, touch, gamepad aim.
- [[Humanoid_and_Characters]] — default camera subject.
- [[Accessibility_and_Localization]] — motion comfort.
