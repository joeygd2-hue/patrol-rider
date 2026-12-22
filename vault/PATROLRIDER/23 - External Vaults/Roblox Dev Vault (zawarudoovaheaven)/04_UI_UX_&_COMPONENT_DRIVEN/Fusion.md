---
aliases: [Fusion UI, Elttob Fusion]
tags:
  - roblox-dev
  - ui/declarative-frameworks
type: framework
last_updated: 2026-12-12
status: complete
---
# Fusion
> Fusion is a reactive UI library where State values feed Computed objects and instance properties, so the UI updates itself when state changes.

Up: [[MOC_UI_UX]]

## Overview
Fusion models UI as a graph of reactive objects. You create `Value` (a writable source), `Computed` (derived data), `ForValues`/`ForPairs`/`ForKeys` (derived tables) and `Observer`, then build instances with `New`/`Hydrate` and bind properties to those objects. When a `Value` changes, only dependent computations rerun. Version 0.3 introduced explicit **scopes** (a table of constructors that also owns cleanup), replacing the 0.2-era destructor/`Cleanup` style, and replaced `:get()` with `peek()`; check current docs because APIs differ across versions. It sits beside [[React_Lua]] and [[Vide]] in the same problem space.

## How it works
- **Scopes**: `local scope = scoped(Fusion)` returns a scope; objects created through it are destroyed when you call `doCleanup(scope)`. This replaces manual connection tracking ([[Cleanup_Libraries]]).
- **State**: `scope:Value(0)`, read inside `scope:Computed(function(use) return use(value) * 2 end)`; `use` registers the dependency.
- **Children and events**: `[Children]`, `[OnEvent "Activated"]`, `[OnChange "Text"]` as special keys.
- **Animation**: `scope:Tween(state, TweenInfo)` and `scope:Spring(state, speed, damping)` smooth any numeric or UDim2 state ([[UI_Animation_and_Springs]]).
- Server data is typically written into Values from remote events ([[RemoteEvents]]) or a store ([[UI_State_Management]]).

## Example
```lua
local Fusion = require(game.ReplicatedStorage.Packages.Fusion)
local Children = Fusion.Children
local OnEvent = Fusion.OnEvent
local peek = Fusion.peek

local scope = Fusion.scoped(Fusion)
local count = scope:Value(0)

scope:New "ScreenGui" {
	Parent = game.Players.LocalPlayer:WaitForChild("PlayerGui"),
	[Children] = scope:New "TextButton" {
		Size = UDim2.fromOffset(200, 50),
		Text = scope:Computed(function(use)
			return `Clicked {use(count)} times`
		end),
		[OnEvent "Activated"] = function()
			count:set(peek(count) + 1)
		end,
	},
}
```

## Gotchas and best practices
- Do not read state with `peek()` inside a Computed; use `use` so dependencies are tracked (`peek` is for one-off reads such as event handlers).
- Always destroy the scope when the UI closes, or Observers and connections leak ([[Memory_Leaks]]).
- Pin the exact Fusion version in your package manager ([[Wally]]); upgrades from 0.2 to 0.3 are breaking.
- For list UIs, use the For* helpers instead of rebuilding children.
- Preview components in isolation with [[UI_Labs_and_Storybooks]].
- Prefer one coherent library per project; mixing React and Fusion trees complicates state flow.

## Related
- [[React_Lua]] — component/hooks alternative
- [[Vide]] — fine-grained reactive alternative
- [[UI_Animation_and_Springs]] — Spring/Tween states
- [[UI_Labs_and_Storybooks]] — component previews
- [[Wally]] — installing and pinning the package
- [[Memory_Leaks]] — what unscoped observers cause
