---
aliases: [UserInputService, ContextActionService, Input Action System]
tags:
  - roblox-dev
  - ui/input
type: api
last_updated: 2026-12-12
status: complete
---
# Input Handling
> Roblox offers UserInputService for raw input, ContextActionService for bindable, stackable actions with mobile buttons, and a newer Input Action System that maps devices to named actions.

Up: [[MOC_UI_UX]]

## Overview
Input is a client concern; the server learns about it only through remotes ([[RemoteEvents]]), and must validate everything it receives ([[Server_Validation]], [[Rate_Limiting]]). Pick the API by need: raw polling and events, context-sensitive action binding, or data-driven bindings across keyboard, gamepad and touch.

## Key API
- **UserInputService (UIS)**: `InputBegan`, `InputChanged`, `InputEnded` (each gives `InputObject` and `gameProcessedEvent`), `GetMouseLocation`, `IsKeyDown`, `TouchEnabled`, `GamepadEnabled`, `LastInputTypeChanged`. Always check `gameProcessedEvent` so typing in chat does not trigger actions.
- **ContextActionService (CAS)**: `BindAction(name, handler, createTouchButton, ...inputs)` and `BindActionAtPriority`. Handler returns `Enum.ContextActionResult.Sink` or `Pass`; later binds override earlier ones at equal priority, which suits modal UI and vehicles. `SetTitle`/`SetPosition` customize the touch button.
- **Input Action System**: `InputContext`, `InputAction` and `InputBinding` instances that map physical inputs to actions you listen to by name. It is newer; check current docs for release state and features before depending on it.
- **GuiService / Selectable**: gamepad focus navigation for menus ([[Responsive_and_Mobile_UI]]).
- Per-frame polling belongs in `RunService:BindToRenderStep` with an explicit priority ([[RunService_and_Frame_Events]]).

## Example
```lua
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local function onSprint(_name: string, state: Enum.UserInputState, _input: InputObject)
	if state == Enum.UserInputState.Begin then
		print("sprint on")
	elseif state == Enum.UserInputState.End then
		print("sprint off")
	end
	return Enum.ContextActionResult.Pass
end

ContextActionService:BindAction("Sprint", onSprint, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("Sprint", "Run")

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.F then
		print("interact key")
	end
end)
```

## Gotchas and best practices
- Always `UnbindAction` when a mode ends so stale handlers do not eat input ([[Cleanup_Libraries]]).
- Show prompts matching the last input type (keyboard glyph vs gamepad glyph) using `LastInputTypeChanged`.
- Do not hard-code only keyboard; support touch and gamepad from the start ([[Accessibility_and_Localization]]).
- Rate limit client-to-server action remotes; spam is a basic exploit ([[Exploit_Taxonomy]]).
- Mouse delta in first person requires `MouseBehavior = LockCenter`; coordinate with [[Camera_System]].
- For world interactions prefer [[ProximityPrompts]].

## Related
- [[ProximityPrompts]] — world interaction built on input
- [[RemoteEvents]] — sending intent to the server
- [[Rate_Limiting]] — throttling input remotes
- [[Responsive_and_Mobile_UI]] — touch buttons and focus
- [[Camera_System]] — mouse behavior and cameras
