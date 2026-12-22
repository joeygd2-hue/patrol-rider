---
aliases: [UI Styling, UICorner, UIStroke, StyleSheets]
tags:
  - roblox-dev
  - ui/styling
type: api
last_updated: 2026-12-12
status: complete
---
# UI Styling Objects
> UICorner, UIStroke, UIGradient, slice-scaled images and the newer StyleSheet/StyleRule system give GUIs rounded corners, borders, gradients and centrally managed themes.

Up: [[MOC_UI_UX]]

## Overview
Styling in Roblox UI is mostly done by decorator instances parented to a GuiObject. For reusable themes, a CSS-like style system (`StyleSheet`, `StyleRule`, selectors and design tokens) was introduced; it is relatively new, so check current docs for its exact capabilities and release state before building on it.

## Key API
- **UICorner**: `CornerRadius` as UDim (scale or offset). Rounds the element's own background; it does not round-clip children (`ClipsDescendants` clips to the rectangle), so use a [[CanvasGroup]] when children must follow the rounded shape.
- **UIStroke**: border or text outline. `Thickness`, `Color`, `ApplyStrokeMode` (Contextual for text vs Border for frames), `LineJoinMode`.
- **UIGradient**: `Color` as ColorSequence, `Transparency` as NumberSequence, `Rotation`, `Offset`. Animatable for shimmer.
- **9-slice**: set `ScaleType = Slice` and `SliceCenter` on an `ImageLabel` so rounded panels and buttons scale without distorting corners; tune `SliceScale` for resolution.
- **StyleSheet / StyleRule**: define rules that match instances by class, tag or attribute, with tokens for colors and spacing. Attach a sheet through a `StyleLink`/ScreenGui. Tags use [[CollectionService_and_Tags]]; attribute selectors use [[Attributes]]. Verify syntax in the docs.
- **UIDragDetector** and other behavior objects are separate from styling.

## Example
```lua
local function styleButton(button: TextButton)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(20, 20, 20)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(90, 160, 255), Color3.fromRGB(40, 90, 200))
	grad.Rotation = 90
	grad.Parent = button
end
```

## Gotchas and best practices
- Every decorator adds render work; hundreds of UIStrokes on mobile cost real frame time ([[Rendering_and_Mobile_Performance]]).
- A UIGradient on a TextLabel multiplies the text color, so start from white.
- UICorner with offset radius larger than half the shorter side just becomes a pill; scale 0.5 is a fully round shape.
- Set `BackgroundTransparency` and gradients together carefully: gradient transparency blends with the element's own.
- Centralize palette values in a module ([[ModuleScripts_and_require]]) even if you do not use StyleSheets; frameworks like [[Fusion]] and [[React_Lua]] can consume the same table.
- Check contrast when theming ([[Accessibility_and_Localization]]).
- Stroke on a [[CanvasGroup]] is captured into the group's texture.

## Related
- [[UI_Layouts_and_Constraints]] — structure; this note covers appearance
- [[CanvasGroup]] — group effects that interact with stroke and gradient
- [[Accessibility_and_Localization]] — contrast and theming
- [[CollectionService_and_Tags]] — tag-driven style selectors
- [[ModuleScripts_and_require]] — shared theme tables
