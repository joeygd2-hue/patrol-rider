# 34 Where to go deeper

This handbook is a map of a platform that changes weekly. The deeper material is
not a list of blogs. It is this repo, the official docs fetched live, and one
working example. Use them in that order.

## The repo files

| File | Use it when | What is inside |
|---|---|---|
| [`SKILL_INDEX.md`](../../SKILL_INDEX.md) | you know the task, not the skill | routing by task, situation and reading order |
| [`RESOURCES.md`](../../RESOURCES.md) | you need a tool, asset source or community | verified links, last checked 2026-12-16 |
| [`references/platform-limits.md`](../../references/platform-limits.md) | you need a hard number | geometry, audio, performance, data and docs limits with source pages |
| [`references/datastore-limits.md`](../../references/datastore-limits.md) | you are designing saving | request budgets, key limits, design rules |
| [`references/luau-cheatsheet.md`](../../references/luau-cheatsheet.md) | you need syntax, not a chapter | Luau idioms and type patterns |
| [`references/remote-events-cheatsheet.md`](../../references/remote-events-cheatsheet.md) | you are wiring client and server | remotes, validation and common mistakes |
| [`references/ui-reference-guide.md`](../../references/ui-reference-guide.md) | you are building UI | reference boards, Scale layout, device pass |
| [`references/thumbnail-icon-guide.md`](../../references/thumbnail-icon-guide.md) | you are making store art | icon and thumbnail specs, rejection rules |
| [`references/skill-authoring.md`](../../references/skill-authoring.md) | you are adding a skill | the house shape and frontmatter rules |
| [`README.md`](../../README.md) | you are orienting someone else | what the library is and how it is organised |

## The skills, by job

There are 26. Load one, not all of them. Each `SKILL.md` ends with handoffs to
its neighbours.

| I want to... | Skill |
|---|---|
| set up a repo, Rojo, Wally, lint and CI | [`skills/roblox-project-setup`](../../skills/roblox-project-setup/SKILL.md) |
| connect Claude or Cursor to Studio | [`skills/roblox-mcp-workflow`](../../skills/roblox-mcp-workflow/SKILL.md) |
| make an agent write Luau my way | [`skills/cursor-luau-rules`](../../skills/cursor-luau-rules/SKILL.md) |
| check whether an API still exists | [`skills/roblox-docs-retrieval`](../../skills/roblox-docs-retrieval/SKILL.md) |
| plan the game before building it | [`skills/game-loop-design`](../../skills/game-loop-design/SKILL.md) |
| write design docs in Obsidian | [`skills/obsidian-game-vault`](../../skills/obsidian-game-vault/SKILL.md) |
| write or review Luau | [`skills/luau-scripting`](../../skills/luau-scripting/SKILL.md) |
| build a map or level | [`skills/roblox-map-building`](../../skills/roblox-map-building/SKILL.md) |
| set a mood with lighting | [`skills/roblox-lighting-atmosphere`](../../skills/roblox-lighting-atmosphere/SKILL.md) |
| animate a character | [`skills/roblox-animation`](../../skills/roblox-animation/SKILL.md) |
| add particles, beams or trails | [`skills/roblox-vfx-particles`](../../skills/roblox-vfx-particles/SKILL.md) |
| add sound and music | [`skills/roblox-sound-design`](../../skills/roblox-sound-design/SKILL.md) |
| make or import a 3D asset | [`skills/blender-to-roblox-assets`](../../skills/blender-to-roblox-assets/SKILL.md) |
| design UI that survives phones | [`skills/roblox-ui-design`](../../skills/roblox-ui-design/SKILL.md) |
| save player data safely | [`skills/datastore-profileservice`](../../skills/datastore-profileservice/SKILL.md) |
| stop exploiters | [`skills/anti-exploit-security`](../../skills/anti-exploit-security/SKILL.md) |
| build combat | [`skills/roblox-combat-system`](../../skills/roblox-combat-system/SKILL.md) |
| build an inventory or hotbar | [`skills/roblox-inventory-system`](../../skills/roblox-inventory-system/SKILL.md) |
| build quests | [`skills/roblox-quest-system`](../../skills/roblox-quest-system/SKILL.md) |
| build player trading | [`skills/roblox-trading-system`](../../skills/roblox-trading-system/SKILL.md) |
| build NPCs or enemies | [`skills/roblox-npc-ai`](../../skills/roblox-npc-ai/SKILL.md) |
| add gamepasses or products | [`skills/monetization-gamepasses`](../../skills/monetization-gamepasses/SKILL.md) |
| understand retention and funnels | [`skills/roblox-analytics-retention`](../../skills/roblox-analytics-retention/SKILL.md) |
| fix frame rate or memory | [`skills/roblox-performance-budget`](../../skills/roblox-performance-budget/SKILL.md) |
| run a Discord community | [`skills/roblox-community-discord`](../../skills/roblox-community-discord/SKILL.md) |
| publish without getting banned | [`skills/publishing-launch-checklist`](../../skills/publishing-launch-checklist/SKILL.md) |

## The Roblox docs endpoints

Roblox publishes 2,341 documentation pages with no public URL pattern. Do not
guess a path; use the machine-readable layer. Every endpoint below is documented
in [`RESOURCES.md`](../../RESOURCES.md) and implemented by
`skills/roblox-docs-retrieval/scripts/roblox_docs.py`.

| Endpoint | Answers | Note |
|---|---|---|
| `https://create.roblox.com/docs` | the docs home | start here when browsing by hand |
| `https://create.roblox.com/docs/api/search?q=<question>` | a plain-language question | returns JSON with titles, summaries and Markdown URLs |
| any docs URL with `.md` appended | the clean page | removes navigation and page furniture; carries `last_updated` |
| `https://create.roblox.com/docs/best-practices.json` | what Roblox currently recommends | status is stable, beta or deprecated |
| `https://create.roblox.com/docs/reference/engine/deprecated.md` | whether a member is deprecated | names the replacement when one exists |
| `https://create.roblox.com/docs/reference/engine/llms.txt` | engine API index, in-experience Luau | classes, properties and methods |
| `https://create.roblox.com/docs/cloud/llms.txt` | Open Cloud API index, external HTTP | separate system from the engine API |
| `https://create.roblox.com/docs/llms.txt` | the index of every page, with rules | useful for orientation, not for answers |

Never fetch `llms-full.txt`. It inlines every page, runs to tens of megabytes,
and answers nothing a single page would not answer better.

A worked lookup:

```bash
python3 skills/roblox-docs-retrieval/scripts/roblox_docs.py search "how do i save player data between sessions"
python3 skills/roblox-docs-retrieval/scripts/roblox_docs.py get cloud-services/data-stores --grep "4 MB"
python3 skills/roblox-docs-retrieval/scripts/roblox_docs.py deprecated --grep "Attachment"
```

The script prints the source URL and `last_updated`, which is the citation you
put next to any number in a design doc.

## The example project

[`examples/coin-rush`](../../examples/coin-rush/README.md) is the three-day sprint
as running code: one mechanic, a goal, a HUD, saving, server validation and one
effect.

| File | What it shows |
|---|---|
| `src/shared/Config.lua` | every tunable number in one place |
| `src/server/CoinService.lua` | server-owned scoring and a distance check |
| `src/server/PlayerData.lua` | load, autosave, save on leave, `BindToClose` |
| `src/client/Hud.client.lua` | Scale layout that survives a phone |
| `src/client/Effects.client.lua` | one burst, one sound, no leaked instances |
| `src/server/Main.server.lua` | bootstrap order |

Run it with `rokit install` then `rojo serve` from the example folder, connect
the Rojo plugin to a fresh Baseplate, add a part named `CoinSpawn`, and press
Play. Read the file whose behaviour you are about to change in your own game.
The example deliberately has no art, no shop, no analytics and no session
locking, so do not treat it as a production template.

## The sprint, the install guides and the vault

- [`docs/first-game-in-3-days.md`](../../docs/first-game-in-3-days.md): nine
  blocks with an exit test each. The fastest path from nothing to published.
- [`docs/install-claude-code.md`](../../docs/install-claude-code.md) and
  [`docs/install-cursor.md`](../../docs/install-cursor.md): tool setup.
- [`docs/faq.md`](../../docs/faq.md): short answers to the questions that come up
  before any of the chapters make sense.
- [`vault/`](../../vault/README.md): a working Obsidian vault with folders for
  design, mechanics, UI, art, systems, playtests, devlog, marketing and
  decisions. Open it in Obsidian and write in it while you build.
- [`templates/`](../../templates/README.md): `claude/CLAUDE.md`, Cursor rules, a
  Rojo project, toolchain pins, VS Code settings, GitHub Actions CI, and vault
  note templates for a GDD, playtest, decision log and system design.

## Keeping it current

- `python3 scripts/validate_skills.py` checks frontmatter, the skill count and
  relative links. It is the check CI runs.
- `python3 scripts/check_links.py` re-fetches every external URL and writes
  `scripts/link-report.csv`.
- [`RESOURCES.md`](../../RESOURCES.md) was verified on 2026-12-16. Dead links are
  removed, not left to rot. If one dies, open an issue.
- When this repo and Roblox docs disagree, the docs win. Fetch the page, quote
  its date, and fix the file.

## What is deliberately not here

No course list, no affiliate links, no "top 10 games" to copy, no revenue or
player-count claims. [`RESOURCES.md`](../../RESOURCES.md) is the only external
link list, and every URL in it was checked. Everything else in this handbook is
either an internal path or an official Roblox endpoint.

Handoff: [31 Glossary](31-glossary.md) for terms,
[32 Troubleshooting](32-troubleshooting.md) for symptoms, and
[33 Checklists](33-checklists.md) for the gates.
