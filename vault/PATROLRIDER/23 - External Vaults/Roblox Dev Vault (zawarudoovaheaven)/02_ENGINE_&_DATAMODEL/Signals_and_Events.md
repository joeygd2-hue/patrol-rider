---
aliases: [RBXScriptSignal, Events, BindableEvent, Connect]
tags:
  - roblox-dev
  - engine/events
type: api
last_updated: 2026-12-12
status: complete
---
# Signals and Events
> Engine events are `RBXScriptSignal` objects you connect callbacks to; `BindableEvent` and `BindableFunction` offer the same pattern for your own same-environment code.

Up: [[MOC_Engine_DataModel]]

## Overview
Every `Instance` event (`Touched`, `ChildAdded`, `Heartbeat`, ...) is an `RBXScriptSignal`. Connecting returns an `RBXScriptConnection`. How and when callbacks run depends on `Workspace.SignalBehavior` ([[Task_Scheduler]]).

## Key API
- `signal:Connect(fn)` returns a connection; call `conn:Disconnect()` when done. `conn.Connected` tells you if it is live.
- `signal:Once(fn)` auto-disconnects after the first fire.
- `signal:Wait()` yields and returns the event arguments.
- `ConnectParallel` for Parallel Luau ([[Parallel_Luau]]).
- `BindableEvent:Fire(...)` / `.Event`, and `BindableFunction:Invoke(...)` / `.OnInvoke`. These stay inside one environment (server to server, client to client). Crossing the network requires [[RemoteEvents]].

## Example
```lua
local part = workspace:WaitForChild("Door")

local conn = part.Touched:Connect(function(other: BasePart)
	local model = other:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		print(model.Name, "touched")
	end
end)

part.Destroying:Once(function()
	conn:Disconnect()
end)

-- custom event
local bind = Instance.new("BindableEvent")
bind.Event:Connect(function(value) print("got", value) end)
bind:Fire({ a = 1 }) -- table is copied, not shared
```

## Gotchas and best practices
- **Deferred vs Immediate**: in Deferred mode, handlers run later in the frame, so state read in the handler may differ from state at fire time. Immediate runs inline. Check the setting before relying on order ([[Historical_Engine_Changes]]).
- A handler that yields does not block the firing code; each invocation runs in its own thread ([[Coroutines]]).
- Errors inside a handler do not disconnect it. They print and the connection stays.
- Bindable arguments are copied: tables lose metatables and identity, and mixed or non-string keys can be altered. Use pure-Luau signals ([[Signal_Libraries]]) to pass references cheaply.
- Leaked connections are a leading memory problem ([[Memory_Leaks]]); track them with [[Cleanup_Libraries]].
- Prefer `GetPropertyChangedSignal` over `Changed` ([[Instance_Class]]).
- `Touched` fires noisily and unreliably for gameplay logic; see [[Hitbox_Systems]].
- Avoid `signal:Wait()` in hot loops; each call registers a one-shot listener and yields, and fires between waits are missed. Prefer a persistent connection.

## Related
- [[Instance_Class]] — the events on every Instance.
- [[Task_Scheduler]] — when handlers resume.
- [[Signal_Libraries]] — GoodSignal and LemonSignal.
- [[Cleanup_Libraries]] — disconnecting reliably.
- [[RemoteEvents]] — cross-boundary events.
- [[Hitbox_Systems]] — alternatives to Touched.
- [[Memory_Leaks]] — connection leaks.
- [[Historical_Engine_Changes]] — the deferred events switch.
