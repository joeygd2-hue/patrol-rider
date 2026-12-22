---
aliases: [React-Lua, ReactRoblox, Roblox React]
tags:
  - roblox-dev
  - ui/declarative-frameworks
type: framework
last_updated: 2026-12-12
status: complete
---
# React Lua
> React-Lua is Roblox's Luau port of React: function components, hooks and a reconciler (ReactRoblox) that turns element trees into GuiObjects.

Up: [[MOC_UI_UX]]

## Overview
React-Lua mirrors React's model: UI is a pure function of props and state, expressed as elements (`React.createElement`) that the reconciler diffs into real instances. It replaced [[Roact_Legacy]] and is used in Roblox's own Lua apps. It suits large, stateful, componentized UIs with a team; for small HUDs it can be heavier than needed, where [[Fusion]] or [[Vide]] may feel lighter. Package names and versions vary, so check current docs and the repository you install from.

## How it works
- **Elements**: `React.createElement("TextLabel", props, children)`; function components return elements.
- **Hooks**: `useState`, `useEffect`, `useMemo`, `useCallback`, `useRef`, `useBinding`. Follow the rules of hooks: call at top level, same order every render.
- **Bindings**: `React.createBinding(initial)` returns a binding and an updater; bindings update an instance property directly without re-rendering, ideal for per-frame values (health bars, springs) ([[UI_Animation_and_Springs]]).
- **ReactRoblox**: `ReactRoblox.createRoot(container):render(element)` mounts a tree; `createPortal` renders into another instance.
- **Context** shares themes and stores; combine with a store library ([[UI_State_Management]]).
- Server data arrives through remotes ([[RemoteEvents]]) and is set into state in an effect with proper cleanup.

## Example
```lua
local React = require(Packages.React)
local ReactRoblox = require(Packages.ReactRoblox)

local function Counter(props: { start: number })
	local count, setCount = React.useState(props.start)

	return React.createElement("TextButton", {
		Size = UDim2.fromOffset(200, 50),
		Text = `Count: {count}`,
		[React.Event.Activated] = function()
			setCount(function(n) return n + 1 end)
		end,
	})
end

local root = ReactRoblox.createRoot(Instance.new("Folder"))
root:render(ReactRoblox.createPortal(
	React.createElement(Counter, { start = 0 }),
	game.Players.LocalPlayer:WaitForChild("PlayerGui")
))
```

## Gotchas and best practices
- Create stable references: new tables or closures each render trigger child re-renders; memoize with `useMemo`/`useCallback` and `React.memo`.
- Do not store per-frame values in state; use bindings or you will re-render at 60 Hz ([[Frame_Budgeting]]).
- Effects must return cleanup functions that disconnect signals ([[Signals_and_Events]], [[Memory_Leaks]]).
- Types: use Luau type annotations for props ([[Luau_Type_System]]); type coverage for packages varies.
- Install and pin with [[Wally]] and sync with [[Rojo]]; develop components in [[UI_Labs_and_Storybooks]].
- Migrating from Roact: lifecycle methods become hooks; see [[Roact_Legacy]].

## Related
- [[Roact_Legacy]] — predecessor
- [[Fusion]] — reactive alternative
- [[Vide]] — fine-grained alternative
- [[UI_State_Management]] — stores feeding components
- [[Luau_Type_System]] — typing props
- [[Rojo]] — workflow for packages
