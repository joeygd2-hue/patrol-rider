---
aliases: [Roblox Lua Style Guide, Luau Style Guide, Code Style]
tags:
  - roblox-dev
  - community/style
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Roblox Lua Style Guide
> A summary of the naming, layout and idiom conventions from Roblox's published Lua style guide, as adopted by much of the community.

Up: [[MOC_Resource_Hub]]

Summary and paraphrase, not a reproduction. Consult the original guide for the full, current rules; teams may legitimately deviate if they are consistent.

## Overview
Roblox's official style guide aims for readable, consistent code across large codebases. Many community projects adopt it directly or with small changes. Consistency matters more than the particular choice, and tooling should enforce it: [[StyLua]] for formatting and [[Selene]] for lint rules.

## How it works
- **Naming**: PascalCase for classes, modules and types (and Roblox-style API names); camelCase for local variables, functions and methods you define; SCREAMING_SNAKE_CASE for constants; a leading underscore for private members by convention.
- **Layout**: tabs or a fixed indentation width enforced by the formatter, one statement per line, small functions, and a blank line between logical blocks. Avoid very long lines.
- **Module structure**: requires at the top, then constants, types, local helpers, then the public API, returning the module table last. See [[ModuleScripts_and_require]].
- **Services at the top**: fetch with `game:GetService("X")` into locals named after the service. See [[Services_Overview]].
- **Early returns** over deep nesting; guard clauses for invalid input.
- **Types**: annotate function signatures and exported types, use `--!strict` where practical. See [[Luau_Type_System]] and [[Type_Checking_Modes]].
- **Classes**: a consistent metatable pattern; see [[OOP_with_Metatables]].
- **Comments**: explain why, not what; document public APIs briefly.
- **Avoid magic numbers**; name them as constants.
- **Tasks**: use the [[Task_Library]], not legacy `wait`.

## Example
```lua
--!strict
local Players = game:GetService("Players")

local DEFAULT_WALK_SPEED = 16

export type Settings = {
	walkSpeed: number,
}

local SpeedService = {}

function SpeedService.apply(player: Player, settings: Settings?)
	local character = player.Character
	if not character then
		return -- guard clause
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if settings then settings.walkSpeed else DEFAULT_WALK_SPEED
	end
end

return SpeedService
```

## Gotchas and best practices
- Decide conventions once, write them down, and enforce with CI: see [[GitHub_Actions_CI_CD]] and [[Luau_LSP]].
- Do not rename engine API members; match their PascalCase when wrapping them.
- Private-by-underscore is convention only; Luau does not enforce it.
- Reformatting an entire legacy codebase in one commit makes `git blame` useless; separate it from logic changes.
- Mixed conventions inside one module are worse than any single convention.

## Related
- [[Luau_Language_Overview]] — the language the guide targets
- [[Essential_Resources]] — where to find the official guide
- [[Open_Source_Projects_to_Study]] — see conventions in real code
