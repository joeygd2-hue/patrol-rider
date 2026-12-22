---
aliases: [BillboardGui, SurfaceGui, World-space UI]
tags:
  - roblox-dev
  - ui/world-space
type: api
last_updated: 2026-12-12
status: complete
---
# BillboardGui and SurfaceGui
> BillboardGui draws a camera-facing UI at a 3D position; SurfaceGui paints UI onto a part's face; both are world-space UIs with their own sizing and cost rules.

Up: [[MOC_UI_UX]]

## Overview
Use BillboardGui for nameplates, health bars, quest markers and damage numbers. Use SurfaceGui for in-world screens, signs, scoreboards and shop panels. Both can contain the same GuiObjects as a ScreenGui ([[GUI_Fundamentals]]), but they are rendered through the world pipeline and are limited by distance and part visibility.

## How it works
- **BillboardGui**: set `Adornee` (a part or attachment) or parent it to one. `Size` is a UDim2 where offset means screen pixels and scale means studs (check current docs for the exact sizing rules), and `StudsOffset` / `ExtentsOffsetWorldSpace` shift it in world. `AlwaysOnTop` draws over geometry. `MaxDistance` hides it beyond a range, essential for crowds. `LightInfluence` toggles lighting effect.
- **SurfaceGui**: `Face`, `SizingMode` (`PixelsPerStud` or `FixedSize`), `PixelsPerStud` and `CanvasSize`. `Adornee` or parent part. Buttons work on the client when the player can see and click the face; for custom hit tests use [[Raycasting_and_Spatial_Queries]].
- Parent them under `PlayerGui` with `Adornee` for client-only UI so each client controls its own copy; under the part they replicate to all, which suits shared signs.
- Overhead tags often attach to a character head via `Humanoid.DisplayDistanceType` rules or a custom billboard ([[Humanoid_and_Characters]]).

## Example
```lua
local Players = game:GetService("Players")

local function addNameplate(character: Model)
	local head = character:WaitForChild("Head") :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 40)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 80
	gui.AlwaysOnTop = false
	gui.Adornee = head
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = character.Name
	label.Parent = gui
end
```

## Gotchas and best practices
- Always set `MaxDistance`; hundreds of visible billboards are a common mobile frame killer ([[Rendering_and_Mobile_Performance]]).
- Billboards for every NPC should be created on the client and streamed with [[StreamingEnabled]] in mind: instances only exist when nearby.
- Billboard text scale changes with distance only when sized by studs; verify with your `Size` choice and test on the [[Responsive_and_Mobile_UI]] range.
- SurfaceGui buttons are clickable only when the part is within range and unobstructed; prefer [[ProximityPrompts]] for primary interactions.
- Use [[CollectionService_and_Tags]] to attach UI to many parts uniformly.

## Related
- [[GUI_Fundamentals]] — shared object model
- [[ProximityPrompts]] — preferred world interaction
- [[Humanoid_and_Characters]] — overhead name tags
- [[StreamingEnabled]] — world UI visibility with streaming
- [[CollectionService_and_Tags]] — tagging UI hosts
