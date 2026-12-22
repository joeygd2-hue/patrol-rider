---
aliases: [UDim2, UI Positioning, Scale vs Offset]
tags:
  - roblox-dev
  - ui/layout
type: concept
last_updated: 2026-12-12
status: complete
---
# UDim2 and Positioning
> UDim2 expresses a GUI size or position as a scale fraction of the parent plus a pixel offset on each axis, and AnchorPoint decides which point of the element that value refers to.

Up: [[MOC_UI_UX]]

## Overview
A `UDim2` is two `UDim`s (X and Y), each `(Scale, Offset)`. Scale is a fraction of the parent's `AbsoluteSize`; Offset is raw pixels. Mixing them gives layouts such as "full width minus 20 px". Because phones, tablets, consoles and desktops vary wildly, the default should be scale for structure and offset for fixed details like padding and borders ([[Responsive_and_Mobile_UI]]).

## How it works
- `Position` places the element's anchor point; `AnchorPoint = Vector2.new(0.5, 0.5)` with `Position = UDim2.fromScale(0.5, 0.5)` centers it regardless of size.
- `AbsoluteSize` and `AbsolutePosition` are read-only computed values in pixels; they update after layout, so read them in `GetPropertyChangedSignal("AbsoluteSize")` rather than right after setting.
- `AutomaticSize` (X, Y, XY) lets a text label or container grow to fit content; combine with [[UI_Layouts_and_Constraints]] (`UIListLayout`, `UIPadding`) for auto-sizing lists. With AutomaticSize, `Size` acts as a minimum.
- `SizeConstraint` and `UIAspectRatioConstraint` keep proportions when only one axis is scale.
- `GuiObject.Rotation` rotates around the anchor point, not the center unless centered.
- Tween positions with [[TweenService]] using `UDim2` values directly; see [[UI_Animation_and_Springs]].

## Example
```lua
local frame = script.Parent :: Frame

-- Centered panel: 60% of parent width, fixed 300px height
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.Size = UDim2.new(0.6, 0, 0, 300)

-- Full width minus 20px margin
local bar = frame:FindFirstChild("Bar") :: Frame
bar.Size = UDim2.new(1, -20, 0, 24)
bar.Position = UDim2.new(0, 10, 0, 10)

frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	print("panel is now", frame.AbsoluteSize)
end)
```

## Gotchas and best practices
- A scale of 1 on a child inside a `ScrollingFrame` is relative to the visible window, not `CanvasSize`; set `CanvasSize` or `AutomaticCanvasSize` explicitly.
- Scale on the Y axis behaves differently on tall phones vs wide monitors; pair with an aspect-ratio constraint or `UIScale` when art must stay square.
- Layout objects override Position of their children; do not fight them.
- Avoid text sized only by scale; use `TextScaled` carefully ([[Rich_Text_and_Fonts]]) or size via `UIScale`.
- Remember the top-bar inset when positioning by `AbsolutePosition` ([[GUI_Fundamentals]]).
- For world-to-screen conversion, use the camera ([[Camera_System]]) and convert viewport points to UDim2 offset.

## Related
- [[GUI_Fundamentals]] — where these objects live
- [[UI_Layouts_and_Constraints]] — automatic positioning
- [[Responsive_and_Mobile_UI]] — scale strategy per device
- [[TweenService]] — animating UDim2 values
- [[Camera_System]] — WorldToViewportPoint for anchoring UI to the world
