---
aliases: [UI, UX and Component-Driven Interfaces]
tags:
  - roblox-dev
  - ui/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# UI, UX and Component-Driven Interfaces
> Building interfaces players understand at a glance: GUI objects, layout, declarative libraries, input, and HUD design.

Up: [[Roblox_Dev_Home]]

## GUI building blocks
- [[GUI_Fundamentals]] — ScreenGui, PlayerGui, ZIndex, ResetOnSpawn, IgnoreGuiInset, GuiObjects
- [[UDim2_and_Positioning]] — Scale vs offset, AnchorPoint, AbsoluteSize, AutomaticSize
- [[UI_Layouts_and_Constraints]] — UIListLayout, UIGridLayout, UIFlexItem, UIAspectRatioConstraint, UIScale, UIPadding
- [[UI_Styling_Objects]] — UICorner, UIStroke, UIGradient, 9-slice, StyleSheets/StyleRules
- [[Rich_Text_and_Fonts]] — RichText tags, Font objects, TextScaled caveats, TextBounds
- [[CanvasGroup]] — Group transparency/tint, render-to-texture cost, resolution issues
- [[ViewportFrames]] — 3D in UI, WorldModel, camera setup, performance and lighting limits
- [[BillboardGui_and_SurfaceGui]] — World-space UI, AlwaysOnTop, MaxDistance, interactivity, cost

## Declarative UI libraries
- [[Fusion]] — State objects, Computed, Observers, scopes (0.3), Spring/Tween animation
- [[React_Lua]] — Roblox's React port: components, hooks, ReactRoblox, bindings
- [[Roact_Legacy]] — Original Roact, why deprecated, migration to React-Lua
- [[Vide]] — Fine-grained reactive UI library, sources/effects, comparison to Fusion
- [[UI_State_Management]] — Rodux, Reflex, Charm: global stores, selectors, syncing server state
- [[UI_Labs_and_Storybooks]] — UI Labs, Hoarcekat, flipbook: isolated component previews

## Design and feel
- [[Custom_HUD_Design]] — Health/ammo/minimap HUDs, information hierarchy, update cost
- [[UI_Animation_and_Springs]] — Tweens vs springs, hover/press feedback, motion budget
- [[Responsive_and_Mobile_UI]] — Safe areas, GuiInset, touch target sizes, aspect ratios, console
- [[Accessibility_and_Localization]] — LocalizationService, text scaling, color contrast, reduced motion

## Input
- [[Input_Handling]] — UserInputService, ContextActionService, new Input Action System, gamepad
- [[ProximityPrompts]] — ProximityPrompt config, custom styles, hold duration, server events

## Bridges to other areas
- [[TweenService]] — TweenInfo, easing, tween cleanup, TweenService:GetValue for custom lerp
- [[Rendering_and_Mobile_Performance]] — Low-end device targets, particles, shadows, transparency, texture memory
- [[Cleanup_Libraries]] — Maid, Janitor, Trove: deterministic cleanup of connections/instances
- [[Inventory_Systems]] — Item data model, stacking, server authority, UI sync

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "04_UI_UX_&_COMPONENT_DRIVEN" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
