---
aliases: [UI Layouts, UIListLayout, UIGridLayout, UI Constraints]
tags:
  - roblox-dev
  - ui/layout
type: api
last_updated: 2026-12-12
status: complete
---
# UI Layouts and Constraints
> Layout and constraint objects (UIListLayout, UIGridLayout, UIFlexItem, UIAspectRatioConstraint, UIScale, UIPadding) let the engine position and size children so you stop hand-computing UDim2 values.

Up: [[MOC_UI_UX]]

## Overview
Add a layout object as a child of a container and it controls the `Position` of that container's GuiObject children. Constraints modify size or scaling of the element they are parented to. Together with [[UDim2_and_Positioning]] they are the foundation of responsive UI ([[Responsive_and_Mobile_UI]]) and of any component library ([[React_Lua]], [[Fusion]]).

## Key API
- **UIListLayout**: stacks children vertically or horizontally. `FillDirection`, `Padding`, `SortOrder` (use `LayoutOrder` on children), `HorizontalAlignment`, `VerticalAlignment`, `Wraps`.
- **UIGridLayout**: fixed `CellSize` and `CellPadding`; good for inventory slots ([[Inventory_Systems]]).
- **UITableLayout**: table-like rows and columns; rarely needed.
- **UIPageLayout**: paged carousels with built-in transitions.
- **UIFlexItem**: per-child flex behavior inside a list layout (`FlexMode`, grow/shrink); lets one child fill leftover space.
- **UIAspectRatioConstraint**: forces a width:height ratio; set `AspectType` and `DominantAxis`.
- **UISizeConstraint / UITextSizeConstraint**: min and max pixel sizes for the element or its text.
- **UIScale**: multiplies the whole subtree; a single `Scale` property drives device-appropriate sizing.
- **UIPadding**: inner padding for a container.

## Example
```lua
local function buildList(parent: GuiObject, entries: {string})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = parent

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = parent

	for i, text in entries do
		local row = Instance.new("TextLabel")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Text = text
		row.Parent = parent
	end
end
```

## Gotchas and best practices
- Set `SortOrder = LayoutOrder` explicitly and order by `LayoutOrder`; a `Name` sort (the old default; check what new instances use) puts "10" before "2".
- A layout inside an `AutomaticSize` container can loop if child size depends on parent scale; give children a fixed or offset axis.
- Resizing every frame via `UIScale` forces re-layout of the subtree; set it on viewport-size changes only ([[Responsive_and_Mobile_UI]]).
- Large grids in a `ScrollingFrame` cost layout time per child; consider virtualizing or pooling ([[Object_Pooling]]).
- Constraints inside [[CanvasGroup]] still apply, but the group renders to a texture.
- Theme with [[UI_Styling_Objects]] rather than per-object properties.
- Order of properties matters little, but parent last ([[GUI_Fundamentals]]).

## Related
- [[UDim2_and_Positioning]] — manual placement the layouts replace
- [[UI_Styling_Objects]] — visual treatment layered on top
- [[Responsive_and_Mobile_UI]] — constraints per device
- [[Inventory_Systems]] — grid layouts for slots
- [[Object_Pooling]] — reuse rows in long lists
