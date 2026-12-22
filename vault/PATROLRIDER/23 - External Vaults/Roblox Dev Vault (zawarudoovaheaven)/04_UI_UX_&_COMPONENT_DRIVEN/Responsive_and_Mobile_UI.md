---
aliases: [Responsive UI, Mobile UI, Safe Areas]
tags:
  - roblox-dev
  - ui/responsive
type: concept
last_updated: 2026-12-12
status: complete
---
# Responsive and Mobile UI
> Design UI to survive every screen shape: scale-based layout, safe-area and inset awareness, touch-sized targets, and per-platform adjustments for phone, tablet, desktop and console.

Up: [[MOC_UI_UX]]

## Overview
A large share of Roblox players are on phones, so mobile is the default case, not an afterthought. The same experience also runs on desktop monitors, tablets and TVs with a gamepad. UI must adapt to size, aspect ratio, cutouts and input method. Build with [[UDim2_and_Positioning]] scale, layout objects ([[UI_Layouts_and_Constraints]]) and test in Studio's device emulator.

## How it works
- **Insets**: `GuiService:GetGuiInset()` returns the top-bar inset; `ScreenGui.ScreenInsets` (e.g. `DeviceSafeInsets`, `CoreUISafeInsets`) controls how the GUI avoids notches, rounded corners and Roblox's own buttons. Check current docs for the available modes.
- **Aspect ratio**: wide vs tall screens differ; use `UIAspectRatioConstraint` for art, `UIScale` for global scale, and `UISizeConstraint` for min/max.
- **Touch targets**: keep interactive elements big enough for a thumb (roughly 44-48 px at 1x as a rule of thumb) and spaced apart; avoid hover-only affordances.
- **Detecting platform**: `UserInputService.TouchEnabled`, `GamepadEnabled`, `KeyboardEnabled`; and `UserInputService.LastInputTypeChanged` to switch prompts dynamically ([[Input_Handling]]).
- **Console/TV**: support gamepad focus navigation with `GuiService.SelectedObject` and `Selectable`.
- **Thumb zones**: place primary actions in lower corners; keep the center clear on phones where the player's camera and jump button live.

## Example
```lua
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local scale = script.Parent:FindFirstChildOfClass("UIScale") :: UIScale

local function update()
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	-- design baseline 1080 tall
	scale.Scale = math.clamp(viewport.Y / 1080, 0.6, 1.5)
end

update()
Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
print("top inset", GuiService:GetGuiInset())
```

## Gotchas and best practices
- Test the smallest and the widest devices in the Studio emulator and on a real low-end phone ([[Rendering_and_Mobile_Performance]]).
- Do not rely on `AbsoluteSize` at load time; wait for layout ([[GUI_Fundamentals]]).
- Do not cover the default mobile jump thumbstick; use ContextActionService buttons placed deliberately ([[Input_Handling]]).
- Disable heavy effects (large [[CanvasGroup]], many [[ViewportFrames]]) on phones.
- Keep text legible at small sizes ([[Rich_Text_and_Fonts]], [[Accessibility_and_Localization]]).
- Verify console safe zones; TVs may crop edges.

## Related
- [[UDim2_and_Positioning]] — the scale/offset basics
- [[UI_Layouts_and_Constraints]] — constraints doing the work
- [[Input_Handling]] — per-input prompts
- [[Rendering_and_Mobile_Performance]] — cost on low-end devices
- [[Custom_HUD_Design]] — placing HUD elements
- [[Camera_System]] — viewport size source
