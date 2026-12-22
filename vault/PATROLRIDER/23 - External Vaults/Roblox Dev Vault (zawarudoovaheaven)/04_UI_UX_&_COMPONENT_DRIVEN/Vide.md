---
aliases: [Vide UI, Vide reactive]
tags:
  - roblox-dev
  - ui/declarative-frameworks
type: framework
last_updated: 2026-12-12
status: complete
---
# Vide
> Vide is a fine-grained reactive UI library for Luau: sources, derived values and effects update exactly the properties that depend on them, with no virtual tree diffing.

Up: [[MOC_UI_UX]]

## Overview
Vide takes the signals approach (similar in spirit to Solid.js). A component function runs once and builds instances; reactive values (`source`) and derived values (`derive`) are wired into property assignments so only the affected property changes. This avoids the re-render model of [[React_Lua]] and the explicit scopes of [[Fusion]], at the cost of a smaller ecosystem. Details of the API surface change between releases; check the library's own documentation and your pinned version.

## How it works
- **Sources**: `local count = vide.source(0)`; call `count()` to read, `count(5)` to write. Reading inside an effect or derived value tracks the dependency automatically.
- **Derived**: `vide.derive(function() return count() * 2 end)`.
- **Effects**: `vide.effect(function() print(count()) end)`; runs when tracked sources change.
- **Roots**: `vide.mount(function() return create "ScreenGui" { ... } end, parent)` establishes an owner that cleans up effects and instances on destroy.
- **Lists and conditional UI**: helper functions such as `indexes`, `values`, `show` build children from sources without rebuilding everything.
- **Animation**: `spring` and `tween` helpers smooth source values ([[UI_Animation_and_Springs]]).

## Example
```lua
local vide = require(Packages.Vide)
local create = vide.create
local source = vide.source

local function Counter()
	local count = source(0)

	return create "TextButton" {
		Size = UDim2.fromOffset(200, 50),
		Text = function()
			return `Count: {count()}`
		end,
		Activated = function()
			count(count() + 1)
		end,
	}
end

local destroy = vide.mount(Counter, game.Players.LocalPlayer:WaitForChild("PlayerGui"))
```

## Gotchas and best practices
- Reads outside a tracking context are not reactive; compute in a function (as above) when a property should follow a source.
- Components run once: do not expect them to re-execute on state change like in [[Roact_Legacy]] or React.
- Always keep the destroy handle and call it when UI closes to free effects ([[Memory_Leaks]], [[Cleanup_Libraries]]).
- For global state, sync server data into sources from remotes ([[RemoteEvents]]) or a store ([[UI_State_Management]]).
- Batch writes in the same frame; excessive writes per frame still cost ([[Frame_Budgeting]]).
- Isolate components in [[UI_Labs_and_Storybooks]] to test with fake data.

## Related
- [[Fusion]] — similar reactive model with explicit scopes
- [[React_Lua]] — virtual-tree alternative
- [[UI_State_Management]] — shared state feeding sources
- [[UI_Animation_and_Springs]] — spring helpers
- [[Cleanup_Libraries]] — manual cleanup patterns
- [[Frame_Budgeting]] — limiting per-frame updates
