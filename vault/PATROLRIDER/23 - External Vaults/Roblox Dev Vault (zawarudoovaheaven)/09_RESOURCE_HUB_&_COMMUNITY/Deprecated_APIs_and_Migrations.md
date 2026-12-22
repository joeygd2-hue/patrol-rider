---
aliases: [Deprecated APIs and Migrations, Legacy Roblox APIs, Migration Guide]
tags:
  - roblox-dev
  - community/deprecations
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Deprecated APIs and Migrations
> A map from legacy Roblox APIs and libraries to their modern replacements, with what changes in practice.

Up: [[MOC_Resource_Hub]]

Synthesized community consensus, not quotes. Deprecation status evolves; confirm in the docs before a large migration.

## Overview
Old code and old tutorials are everywhere. Legacy items still run for a long time, but they lack fixes, perform worse, or interact badly with newer features. Migrate when you touch the code, not in a risky big-bang rewrite.

## How it works
| Legacy | Use instead | Notes |
|---|---|---|
| `wait()`, `spawn()`, `delay()` | [[Task_Library]] (`task.wait`, `task.spawn`, `task.delay`) | Legacy versions throttle and resume with extra latency |
| BodyVelocity, BodyPosition, BodyGyro and other BodyMovers | [[Constraints_and_Mechanisms]] (LinearVelocity, AlignPosition, AlignOrientation) | Constraints are the supported movers |
| Roact | [[React_Lua]] | See [[Roact_Legacy]]; Rodux stores often become [[UI_State_Management|Reflex or Charm]] |
| Knit | Plain modules, [[Single_Script_Architecture]], or [[Flamework]] | Archived; see [[Knit]] |
| ProfileService | [[ProfileStore]] | Same author line, newer API; see [[ProfileService]] |
| Legacy chat (Chat service, ChatScript) | TextChatService | See [[Text_Filtering_TextService]] |
| `Humanoid` animations via `Humanoid:LoadAnimation` | `Animator:LoadAnimation` | See Animation System |
| `tick()` | `os.clock()` for durations, `os.time()`/`DateTime` for wall time | Precision differs |
| Old Sound objects only | New Audio API (AudioPlayer, wires) for new work | Sound objects still work; see Sound and Audio API |
| `FindPartOnRay` family | `Workspace:Raycast` | See Raycasting and Spatial Queries |
| Direct `require(assetId)` of Toolbox modules | Vendored, reviewed modules | See Backdoors and Malicious Models |

## Example
Migrating a legacy delayed loop:
```lua
--!strict
-- Before (legacy):
-- spawn(function()
--     while true do
--         wait(1)
--         tick_()
--     end
-- end)

-- After:
local handle = task.spawn(function()
	while true do
		task.wait(1)
		doTick()
	end
end)
-- later: task.cancel(handle)
```

## Gotchas and best practices
- Migrating mover code changes behavior, not just API: tune forces and responsiveness; do not assume a drop-in.
- Keep an old and new path behind a flag while migrating, then delete the old one.
- Search your codebase with `grep` for the legacy names; add a linter rule such as Selene checks to prevent regressions.
- Not everything deprecated is dangerous; weigh effort against benefit.
- Read Historical Engine Changes for context on why each change happened.

## Related
- [[Engine_Quirks_and_Gotchas]] — surprises that legacy APIs amplify
- [[Release_Notes_and_Beta_Tracking]] — where deprecations are announced
- [[Community_Modules_Index]] — modern library choices
