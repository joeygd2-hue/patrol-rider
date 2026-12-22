---
aliases: [UI Labs, Hoarcekat, Flipbook, Storybooks]
tags:
  - roblox-dev
  - ui/tooling
type: framework
last_updated: 2026-12-12
status: complete
---
# UI Labs and Storybooks
> Storybook-style tools (UI Labs, Hoarcekat, Flipbook) render a component in isolation with fake props, so you can iterate on UI without playing the game.

Up: [[MOC_UI_UX]]

## Overview
Developing UI by launching a server and clicking through menus is slow. Isolated previews let you develop each component against controlled data: empty list, long names, error state, every device size. Hoarcekat is an older plugin that previews "stories" (modules returning a function that mounts UI); Flipbook is a more recent storybook for Roblox with controls and docs; UI Labs is another plugin in this space. Capabilities and maintenance status change, so check each project's current documentation before choosing. Stories fit especially well with [[React_Lua]], [[Fusion]] and [[Vide]], and fake data should mimic your real [[UI_State_Management]] store.

## How it works
- A **story** is a ModuleScript (conventionally `Name.story.luau`) that exports a function or table the tool calls with a container frame.
- The tool mounts the story in a ViewportSize you choose, supports multiple states side by side, and cleans up via the returned function.
- Sync story files into Studio with [[Rojo]] so the plugin sees them; ModuleScript rules apply ([[ModuleScripts_and_require]]).
- Stories can run in CI as smoke tests with [[Testing_Frameworks]] (mount, assert no errors), though visual verification stays manual.
- Studio plugins themselves are covered in [[Studio_Plugins_Development]].

## Example
```lua
-- Button.story.luau
local React = require(Packages.React)
local ReactRoblox = require(Packages.ReactRoblox)
local Button = require(script.Parent.Button)

return function(container: Frame)
	local root = ReactRoblox.createRoot(container)
	root:render(React.createElement(Button, {
		text = "A very long label that should wrap or truncate cleanly",
		disabled = false,
	}))

	return function()
		root:unmount()
	end
end
```

## Gotchas and best practices
- Keep components pure and dependency-injected (props, not `require`d globals) or they cannot be previewed.
- Provide stories for edge cases: zero, max, long localized strings ([[Accessibility_and_Localization]]), RTL, loading and error.
- Preview at phone, tablet and console aspect ratios ([[Responsive_and_Mobile_UI]]).
- Stories must not hit DataStores or remotes; stub those services.
- Always return a cleanup function ([[Cleanup_Libraries]]); leaked stories distort Studio memory ([[Memory_Categories]]).
- Wire story discovery into the project file so the whole team uses the same set ([[Studio_vs_Filesystem_Workflow]]).

## Related
- [[React_Lua]] — most common story target
- [[Rojo]] — syncing story modules
- [[Testing_Frameworks]] — automated story checks
- [[Studio_Plugins_Development]] — how the plugins work
- [[Responsive_and_Mobile_UI]] — device sizes to preview
- [[Cleanup_Libraries]] — story teardown
