---
aliases: [RunService, Heartbeat, PreRender, BindToRenderStep]
tags:
  - roblox-dev
  - engine/scheduling
type: api
last_updated: 2026-12-12
status: complete
---
# RunService and Frame Events
> `RunService` exposes the per-frame signals that let code run at defined points of the frame (before render, before physics, after physics) and tells you which environment the code is in.

Up: [[MOC_Engine_DataModel]]

## Overview
Frame code must run at the right point relative to rendering, animation and physics. The current events replace the older `RenderStepped` and `Stepped`. The sequence within a frame is described in [[Task_Scheduler]].

## Key API
Events (each passes the frame delta `dt`; `PreRender` is client-only, the others fire on both server and client - check current docs for `PreAnimation` specifics):
- `PreRender` — before the frame renders; use for camera and visual updates (replaces `RenderStepped`).
- `PreAnimation` — before animations are evaluated.
- `PreSimulation` — before physics steps (replaces `Stepped`); apply forces and velocities here.
- `PostSimulation` — after physics; read results here.
- `Heartbeat` — after simulation each frame; general periodic logic (`PostSimulation` is its newer-named counterpart; `Heartbeat` is not deprecated).

Other members: `IsServer()`, `IsClient()`, `IsStudio()`, `IsRunning()`, and `BindToRenderStep(name, priority, fn)` / `UnbindFromRenderStep(name)` for priority-ordered client updates (use `Enum.RenderPriority`, e.g. `Camera.Value`).

## Example
```lua
local RunService = game:GetService("RunService")

local conn = RunService.Heartbeat:Connect(function(dt: number)
	-- frame-rate independent movement
	part.CFrame += Vector3.new(10 * dt, 0, 0)
end)

RunService:BindToRenderStep("FollowCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	cam.CFrame = cam.CFrame:Lerp(targetCFrame, 1 - math.exp(-12 * dt))
end)

-- cleanup
conn:Disconnect()
RunService:UnbindFromRenderStep("FollowCam")
```

## Gotchas and best practices
- Always scale by `dt`. Frame rates vary by device, and server frame time also varies.
- Pick the correct event: write forces in `PreSimulation`, read results in `PostSimulation`, move cameras in `PreRender`. Writing a CFrame in `Heartbeat` is one frame late for physics.
- `PreRender` code blocks the render thread; keep it tiny and profile with [[MicroProfiler]]. Spread heavy work with [[Frame_Budgeting]].
- Many connected per-frame callbacks add up. Prefer one loop that iterates a list over N connections.
- For non-frame-critical delays use [[Task_Library]] (`task.wait`, `task.delay`), not a Heartbeat counter.
- Disconnect or unbind on cleanup ([[Cleanup_Libraries]]); a forgotten Heartbeat connection runs forever.
- `RenderStepped` and `Stepped` still work but are legacy ([[Deprecated_APIs_and_Migrations]]).
- Parallel code can use `ConnectParallel` ([[Parallel_Luau]]).

## Related
- [[Task_Scheduler]] — where each event sits in the frame.
- [[Task_Library]] — `task.wait` resumes in the scheduler.
- [[Signals_and_Events]] — how these signals behave.
- [[Frame_Budgeting]] — time-slicing per frame work.
- [[MicroProfiler]] — seeing these labels in a frame.
- [[Camera_System]] — render-step camera control.
- [[Physics_Engine]] — what Pre/PostSimulation bracket.
- [[Parallel_Luau]] — `ConnectParallel`.
