---
aliases: [GUI Fundamentals, ScreenGui basics, Roblox GUI]
tags:
  - roblox-dev
  - ui/gui-basics
type: concept
last_updated: 2026-12-12
status: complete
---
# GUI Fundamentals
> Roblox UI is a tree of GuiObjects under a ScreenGui in each player's PlayerGui, owned and rendered entirely on the client.

Up: [[MOC_UI_UX]]

## Overview
Every 2D interface lives in a `ScreenGui` (or a `BillboardGui`/`SurfaceGui`, see [[BillboardGui_and_SurfaceGui]]) parented to `Player.PlayerGui`. Templates placed in `StarterGui` are cloned into PlayerGui each time the character spawns, because [[Players_Service]] resets the PlayerGui contents when `ResetOnSpawn` is true. UI is client state: the server cannot see a player's PlayerGui edits, and the server should never rely on them ([[Server_Authority]]).

## How it works
- **Containers**: `ScreenGui` is the root. `Frame`, `ScrollingFrame`, `CanvasGroup` ([[CanvasGroup]]) group children; `TextLabel`, `TextButton`, `TextBox`, `ImageLabel`, `ImageButton`, `ViewportFrame` ([[ViewportFrames]]) draw content.
- **Ordering**: with `ZIndexBehavior = Sibling` (use this), `ZIndex` only compares siblings, and children always draw above their parent. Across ScreenGuis use `DisplayOrder`.
- **ResetOnSpawn**: set false for persistent HUDs and menus, otherwise state is destroyed on every respawn.
- **IgnoreGuiInset / ScreenInsets**: by default the top bar inset is reserved; see [[Responsive_and_Mobile_UI]] for safe-area handling.
- **Sizing and placement** are covered in [[UDim2_and_Positioning]] and [[UI_Layouts_and_Constraints]].
- **Replication**: nothing in PlayerGui replicates up; send intent through remotes ([[RemoteEvents]]).

## Example
```lua
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(0.2, 0.05)
label.Position = UDim2.fromScale(0.02, 0.02)
label.BackgroundTransparency = 1
label.Text = "Coins: 0"
label.Parent = gui
```

## Gotchas and best practices
- Set `Parent` last when building from code, so the tree is configured before it renders.
- Prefer building UI in Studio and cloning from `ReplicatedStorage` ([[Storage_Containers]]); build by code only for dynamic lists.
- `Enabled = false` on a ScreenGui skips its layout and render work, cheaper than moving it offscreen.
- Disconnect connections when destroying UI ([[Instance_Lifecycle_and_Destroy]], [[Cleanup_Libraries]]) to avoid leaks.
- Large hierarchies with constantly changing layout are expensive; see [[Rendering_and_Mobile_Performance]].
- Handle input via [[Input_Handling]], not by polling.

## Related
- [[UDim2_and_Positioning]] — scale/offset math for every GuiObject
- [[UI_Layouts_and_Constraints]] — layout objects that replace manual positioning
- [[Responsive_and_Mobile_UI]] — insets and device adaptation
- [[Players_Service]] — where PlayerGui comes from
- [[Storage_Containers]] — where UI templates live
- [[Cleanup_Libraries]] — tearing down UI connections
