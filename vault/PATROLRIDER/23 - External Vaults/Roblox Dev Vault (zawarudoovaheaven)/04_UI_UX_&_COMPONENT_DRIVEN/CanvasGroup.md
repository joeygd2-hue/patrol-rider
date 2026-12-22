---
aliases: [CanvasGroup, Group Transparency]
tags:
  - roblox-dev
  - ui/rendering
type: api
last_updated: 2026-12-12
status: complete
---
# CanvasGroup
> CanvasGroup renders all its descendants into one texture so transparency, tint and clipping apply to the group as a single image, at the cost of an offscreen render pass.

Up: [[MOC_UI_UX]]

## Overview
A normal `Frame` applies `BackgroundTransparency` only to itself; children keep their own. A `CanvasGroup` adds `GroupTransparency` and `GroupColor3`, which affect everything inside as if it were a flattened image. That makes clean fade-in/out of a whole menu possible without overlapping translucent children showing through each other. It also gives soft clipping of descendants to a `UICorner`, which a plain Frame cannot do.

## How it works
- Children are rendered to an offscreen canvas at the group's resolution, then composited with group properties.
- Properties: `GroupTransparency`, `GroupColor3`, plus the usual Frame properties.
- Anything that animates inside re-renders the canvas, so cost scales with the group's pixel area, not just child count.
- Use [[TweenService]] or springs ([[UI_Animation_and_Springs]]) on `GroupTransparency` for menu transitions.
- Rounded corners: parent a `UICorner` ([[UI_Styling_Objects]]) to the group and child art is clipped to it.

## Example
```lua
local TweenService = game:GetService("TweenService")

local function fadeMenu(group: CanvasGroup, visible: boolean)
	group.Visible = true
	local tween = TweenService:Create(
		group,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ GroupTransparency = if visible then 0 else 1 }
	)
	tween:Play()
	if not visible then
		tween.Completed:Once(function()
			group.Visible = false
		end)
	end
end
```

## Gotchas and best practices
- Cost grows with area: a full-screen CanvasGroup on a phone is one of the most expensive UI choices ([[Rendering_and_Mobile_Performance]]). Prefer small groups, and set `Visible = false` (not just transparency 1) when hidden.
- Text and thin strokes can look slightly blurry because they pass through a texture; check on high-DPI and low-resolution devices ([[Responsive_and_Mobile_UI]]).
- Do not nest CanvasGroups without need; each adds a pass.
- `ClipsDescendants` on a Frame is cheaper for simple rectangular clipping.
- Interaction (clicks, hover) still works normally; only rendering is flattened.
- Not meant for per-frame changing content such as a minimap; use a [[ViewportFrames]] or dedicated drawing instead.
- Profile with the [[MicroProfiler]] before and after adding groups.

## Related
- [[UI_Styling_Objects]] — corners and strokes for groups
- [[UI_Animation_and_Springs]] — animating GroupTransparency
- [[TweenService]] — the simplest animation driver
- [[MicroProfiler]] — measure render cost of groups
- [[GUI_Fundamentals]] — the base GuiObject model
