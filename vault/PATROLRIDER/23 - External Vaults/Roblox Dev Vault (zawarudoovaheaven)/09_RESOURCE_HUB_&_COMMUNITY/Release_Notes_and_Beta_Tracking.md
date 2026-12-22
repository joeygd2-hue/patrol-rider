---
aliases: [Release Notes and Beta Tracking, Staying Current, Studio Betas]
tags:
  - roblox-dev
  - community/news
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Release Notes and Beta Tracking
> A routine for tracking engine releases, Studio betas and feature flags so changes never surprise your game.

Up: [[MOC_Resource_Hub]]

Synthesized community practice, not quotes. Where exact locations may have moved, check current docs.

## Overview
Roblox ships engine and Studio updates frequently, and they sometimes change behavior your game depends on. A small, regular habit of reading notes and testing betas turns surprises into planned work.

## How it works
- **Release notes**: Roblox publishes release notes in the documentation (https://create.roblox.com/docs) and announces them on the DevForum (https://devforum.roblox.com). Skim each release for API additions, behavior changes and deprecations; search for classes you use.
- **DevForum announcements**: engineers post updates, beta announcements and bug-fix lists. Subscribe to the relevant categories and notification tags rather than reading everything.
- **Studio Beta Features**: Studio has a Beta Features settings panel where preview features can be toggled. Enable ones relevant to you in a test copy of the project first; behavior can change or be removed before release.
- **Luau changes**: language updates and their rollout appear in the Luau repository releases and docs (https://github.com/luau-lang, https://luau.org); see [[Luau_RFC_Process]] and [[Notable_Luau_RFCs]].
- **Feature flags (FFlags)**: internal switches that gate engine behavior. Roblox controls them; changing client flags on your own is not supported and can violate terms. Treat flags as a reason an issue appears only for some users, and rely on official beta toggles instead.
- **Deprecations**: banners in docs and notes; map them with [[Deprecated_APIs_and_Migrations]].
- **Bug reports**: reproduce in a minimal place, then search and report on the DevForum bug category.

## Example
Log environment details with bug reports and automated checks so regressions are easy to date:
```lua
--!strict
local RunService = game:GetService("RunService")

local function environmentInfo(): string
	return string.format(
		"version=%s studio=%s server=%s",
		version(),
		tostring(RunService:IsStudio()),
		tostring(RunService:IsServer())
	)
end

print(environmentInfo())
```

## Gotchas and best practices
- Test on a beta before release when you use fragile features (physics, rendering, streaming).
- Run CI that exercises critical flows through [[Open_Cloud_Luau_Execution]] and [[Testing_Frameworks]] to catch regressions early.
- Do not ship dependent features on a beta-only API.
- Keep tooling current: [[Luau_LSP]], [[Rojo]] and [[Selene]] may need updates for new syntax or classes.
- Record the Studio version in bug reports.
- Re-read [[Historical_Engine_Changes]] when an old project behaves differently.

## Related
- [[Essential_Resources]] — where official channels live
- [[Engine_Quirks_and_Gotchas]] — behaviors that releases can alter
- [[Studio_vs_Filesystem_Workflow]] — workflow impacts of tooling updates
