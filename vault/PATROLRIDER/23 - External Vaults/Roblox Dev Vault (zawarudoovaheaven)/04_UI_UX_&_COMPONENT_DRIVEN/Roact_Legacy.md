---
aliases: [Roact, Legacy Roact]
tags:
  - roblox-dev
  - ui/declarative-frameworks
type: framework
last_updated: 2026-12-12
status: complete
---
# Roact Legacy
> Roact was Roblox's original React-inspired UI library; it is deprecated and superseded by React-Lua, so new projects should not start on it.

Up: [[MOC_UI_UX]]

## Overview
Roact (an early port of React's concepts) let developers describe UI as element trees with stateful and function components, then `Roact.mount` to create instances. It popularized declarative UI on Roblox but lacked hooks, had its own reconciler quirks and is no longer developed. Roblox moved its own apps to [[React_Lua]]. You still meet Roact in older codebases, plugins and tutorials, so you should read it fluently and plan migration. This is a legacy framework: see [[Deprecated_APIs_and_Migrations]].

## How it works
- **Elements**: `Roact.createElement("Frame", props, children)`.
- **Components**: `Roact.Component:extend("Name")` with `init`, `render`, `didMount`, `willUnmount`, `setState`; function components for stateless pieces.
- **Special keys**: `Roact.Event.Activated`, `Roact.Change.Text`, `Roact.Children`, `Roact.Ref`.
- **Bindings**: `Roact.createBinding` for values that update without re-rendering, used with [[TweenService]] or spring libraries.
- **Mounting**: `Roact.mount(tree, parent, key)` returns a handle; `Roact.unmount(handle)` cleans up.

## Example
```lua
local Roact = require(Packages.Roact)

local Button = Roact.Component:extend("Button")

function Button:init()
	self:setState({ clicks = 0 })
end

function Button:render()
	return Roact.createElement("TextButton", {
		Size = UDim2.fromOffset(160, 40),
		Text = "Clicks: " .. self.state.clicks,
		[Roact.Event.Activated] = function()
			self:setState(function(state)
				return { clicks = state.clicks + 1 }
			end)
		end,
	})
end

local handle = Roact.mount(
	Roact.createElement(Button),
	game.Players.LocalPlayer:WaitForChild("PlayerGui")
)
-- later: Roact.unmount(handle)
```

## Gotchas and best practices
- Migrate to [[React_Lua]]: class lifecycle becomes hooks, `Roact.Event` becomes `React.Event`, bindings map to `React.createBinding`. Do it screen by screen; the two reconcilers should not share a tree.
- Roact paired with [[UI_State_Management]] via Rodux; both are legacy, with Reflex and Charm as modern choices.
- Pin the last published version in [[Wally]] if you must keep it; do not expect fixes.
- Unmount in `PlayerRemoving` or UI close to avoid leaks ([[Memory_Leaks]]).
- Do not build new shared libraries on Roact; consumers will have to adapt.
- For non-framework simple HUDs, plain instances ([[GUI_Fundamentals]]) are often enough.

## Related
- [[React_Lua]] — the successor
- [[UI_State_Management]] — Rodux era and modern stores
- [[Deprecated_APIs_and_Migrations]] — migration checklist
- [[Wally]] — pinned dependencies
- [[GUI_Fundamentals]] — baseline without frameworks
