# Roblox Dev Skills: Zero to Hero

![Roblox Dev Skills — Zero to Hero](assets/hero-banner.png)

**A free full course, handbook and AI skills library for Roblox game dev.**
From "I have no idea what to make" to a published game players can find, play
and pay for: idea generation, market research, game design, building, Luau,
UI, thumbnails, pricing, publishing, growth, analytics, and scaling to income,
honestly, with no fake promises.

Thirty-four detailed Claude / AI agent skills (13,600+ lines), a 13-module
beginner course, a 34-chapter technical handbook, a 48-prompt library, a quiz
bank, 230+ verified resource links, project templates, a runnable example
project and a working Obsidian game-design vault.

By the numbers: 34 skills, 13 course modules, 34 handbook chapters, 48 prompts,
about 39,000 words of handbook, 230+ checked links, 1 example project, 1 vault.
Everything free, MIT, and dated where a fact could age.

[![Join our Discord](https://img.shields.io/badge/Join_our_Discord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/WHJ6qtTfDH)
[![Free Newsletter](https://img.shields.io/badge/Free_Newsletter-Subscribe-FF6719?style=for-the-badge&logo=substack&logoColor=white)](https://justins-newsletter-b04c9e.beehiiv.com/subscribe)
[![Follow on X](https://img.shields.io/badge/Follow_%40mintvait-000000?style=for-the-badge&logo=x&logoColor=white)](https://x.com/mintvait)
[![MIT License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

Built for Claude Code, Cursor, Codex and any tool that reads the Agent Skills
format (`SKILL.md` with YAML frontmatter). Original content, MIT licence, no
invented stats.

> Note on tools: people ask about "CursorForge" for Roblox UI. We could not
> verify a tool by that name exists. This library covers the real stack
> instead: Cursor rules, Figma to Roblox import plugins (FigBloxUI, RoImport),
> reference-image workflows, and the official Roblox Studio MCP server.

![Course map](assets/course-map.png)

## Start here: three ways in

| You want | Go to | Size |
|---|---|---|
| Set up in ten minutes | [`QUICKSTART.md`](QUICKSTART.md) | Studio, Rojo, agent connected |
| A guided beginner course | [`course/`](course/README.md) | 13 modules, plain language, exercises |
| A published game in three days | [`docs/first-game-in-3-days.md`](docs/first-game-in-3-days.md) | 9 blocks, 9 hours |
| The full technical manual | [`guide/`](guide/README.md) | 34 chapters, about 39,000 words |
| Prompts to give an agent | [`prompts/`](prompts/README.md) | 48 specifications by job |
| To check what stuck | [`course/quiz-bank.md`](course/quiz-bank.md) | 40 questions with answers |
| To finish with a rubric | [`course/capstone.md`](course/capstone.md) | Final project, 50 points |
| To run it for a child or class | [`course/for-parents-and-teachers.md`](course/for-parents-and-teachers.md) | Support without doing it for them |

## Zero to Hero course: 13 modules

The main path for kids (and anyone) who want to become Roblox devs. Exercises
and checkpoints in every module. Full index: [`course/README.md`](course/README.md).

| # | Module | What you learn |
|---|---|---|
| 00 | [Start Here](course/00-start-here.md) | How the course works, free setup: Studio, Claude, Cursor, Obsidian, Blender |
| 01 | [Idea Generation](course/01-idea-generation.md) | Finding ideas, trends, genres that work, validating, scoring rubric |
| 02 | [Market Research](course/02-market-research.md) | Reading charts, competitor teardowns, CCU and retention signals, finding a gap |
| 03 | [Game Design](course/03-game-design.md) | Core loop, progression, first 60 seconds, session design |
| 04 | [Building in Studio](course/04-building-in-studio.md) | Maps, blockout, lighting, assets, Blender pipeline |
| 05 | [Scripting Luau](course/05-scripting-luau.md) | Variables to remotes to data to security, debugging, using AI safely |
| 06 | [UI Design](course/06-ui-design.md) | Reference images, Scale versus Offset, mobile-safe UI |
| 07 | [Thumbnails and Icons](course/07-thumbnails-and-icons.md) | High-CTR thumbnails, reference boards, prompting image generators |
| 08 | [Monetization and Pricing](course/08-monetization-pricing.md) | Pricing gamepasses and products, psychology, discounts, experiments |
| 09 | [Publishing](course/09-publishing.md) | Launch checklist, title and description, private to public |
| 10 | [Growth and Marketing](course/10-growth-marketing.md) | TikTok and Shorts, Discord, updates, algorithm basics |
| 11 | [Analytics and Iteration](course/11-analytics-iteration.md) | D1 and D7 retention, session length, fixing drop-off |
| 12 | [Scaling to Income](course/12-scaling-to-income.md) | DevEx honestly, team, reinvesting, avoiding scams and burnout |

## The handbook: 34 chapters

The technical manual, in six parts. Start at
[`guide/README.md`](guide/README.md), or build it as a site with search:

```bash
pip install mkdocs-material
./scripts/build_site.sh          # stages the markdown, builds site/
python3 -m http.server -d site   # open http://localhost:8000
```

Deploying the site: in the repo, Settings, Pages, set Source to **GitHub
Actions**. The `pages` workflow builds on every push and deploys after that
switch is on.

- **Foundations**: the platform model, Luau, Studio and the filesystem,
  project architecture, debugging.
- **The AI workflow**: the development loop, context engineering, prompt
  patterns, the full Studio MCP tool reference, reviewing AI code, testing,
  agent safety.
- **Systems**: player data, economy, combat, inventory, quests, trading, NPCs,
  UI.
- **Art and feel**: Blender, lighting, VFX, animation, audio.
- **Shipping**: performance, analytics, monetization, publishing, live ops.
- **Reference**: glossary, troubleshooting, checklists, further reading.

If you read one part, read the AI workflow. It is the part most Roblox
resources skip.

## The library: 34 skills

### Getting started
| Skill | What it does |
|---|---|
| [roblox-project-setup](skills/roblox-project-setup/SKILL.md) | Rojo, Wally, Rokit, Selene, StyLua, CI |
| [roblox-mcp-workflow](skills/roblox-mcp-workflow/SKILL.md) | Official Studio MCP, safe inspect-edit-playtest loop |
| [cursor-luau-rules](skills/cursor-luau-rules/SKILL.md) | Cursor rules and CLAUDE.md so AI writes Luau your way |
| [roblox-docs-retrieval](skills/roblox-docs-retrieval/SKILL.md) | Live docs search instead of guessed APIs |
| [obsidian-game-vault](skills/obsidian-game-vault/SKILL.md) | Design docs, UI reference boards, devlogs |
| [game-loop-design](skills/game-loop-design/SKILL.md) | Core, session and meta loops, onboarding, economy |

### Building
| Skill | What it does |
|---|---|
| [luau-scripting](skills/luau-scripting/SKILL.md) | Typed Luau, architecture, remotes, performance |
| [roblox-physics-and-ownership](skills/roblox-physics-and-ownership/SKILL.md) | Network ownership, collision groups, Touched, raycasts |
| [roblox-map-building](skills/roblox-map-building/SKILL.md) | Terrain, layout, sightlines, streaming |
| [roblox-npc-ai](skills/roblox-npc-ai/SKILL.md) | Pathfinding, state machines, NPC budgets |
| [datastore-profileservice](skills/datastore-profileservice/SKILL.md) | Session-locked saving that does not dupe or wipe |
| [anti-exploit-security](skills/anti-exploit-security/SKILL.md) | Server authority, remote validation, sanity checks |

### Systems
| Skill | What it does |
|---|---|
| [roblox-combat-system](skills/roblox-combat-system/SKILL.md) | Server-validated combat, hitboxes, cooldowns |
| [roblox-inventory-system](skills/roblox-inventory-system/SKILL.md) | Items, hotbar, stacking, saving |
| [roblox-quest-system](skills/roblox-quest-system/SKILL.md) | Objectives, rewards, progression |
| [roblox-trading-system](skills/roblox-trading-system/SKILL.md) | Atomic player trades, anti-dupe, anti-scam |

### Art, UI and feel
| Skill | What it does |
|---|---|
| [roblox-ui-design](skills/roblox-ui-design/SKILL.md) | Reference images, Figma to Roblox, mobile-safe layout |
| [roblox-input-and-controls](skills/roblox-input-and-controls/SKILL.md) | Input Action System, touch, gamepad, console focus |
| [roblox-localization](skills/roblox-localization/SKILL.md) | LocalizationTable, translators, long strings, RTL |
| [roblox-ui-art-pipeline](skills/roblox-ui-art-pipeline/SKILL.md) | 9-slice, image budgets, Figma export, icons |
| [blender-to-roblox-assets](skills/blender-to-roblox-assets/SKILL.md) | Blender MCP to FBX to Studio, triangle budgets |
| [roblox-animation](skills/roblox-animation/SKILL.md) | Animation Editor, tracks, priorities, markers, IK |
| [roblox-vfx-particles](skills/roblox-vfx-particles/SKILL.md) | Particles, beams, trails, layering, mobile cost |
| [roblox-sound-design](skills/roblox-sound-design/SKILL.md) | SoundGroups, 3D audio, music, licensing |
| [roblox-lighting-atmosphere](skills/roblox-lighting-atmosphere/SKILL.md) | Lighting technology, Atmosphere, post effects, mood |

### Shipping and growth
| Skill | What it does |
|---|---|
| [monetization-gamepasses](skills/monetization-gamepasses/SKILL.md) | Gamepasses and products, idempotent receipts, odds |
| [publishing-launch-checklist](skills/publishing-launch-checklist/SKILL.md) | Creator Dashboard to launch day, no traps |
| [roblox-analytics-retention](skills/roblox-analytics-retention/SKILL.md) | Events, funnels, retention, what to fix first |
| [roblox-performance-budget](skills/roblox-performance-budget/SKILL.md) | Profilers, frame and memory budgets, low-end testing |
| [roblox-open-cloud-automation](skills/roblox-open-cloud-automation/SKILL.md) | API keys, CI publishing, data migration, rate limits |
| [roblox-testing-and-ci](skills/roblox-testing-and-ci/SKILL.md) | TestEZ, Lune, static gates, GitHub Actions |
| [roblox-moderation-and-safety](skills/roblox-moderation-and-safety/SKILL.md) | Text filtering, reports, age ratings, safe design |
| [roblox-liveops-events](skills/roblox-liveops-events/SKILL.md) | Events, cross-server messages, patch cadence |
| [roblox-community-discord](skills/roblox-community-discord/SKILL.md) | Discord community, webhooks, moderation, events |

## How to find the right skill

Do not read 30 skills. Read one, then its handoffs.
[`SKILL_INDEX.md`](SKILL_INDEX.md) routes by task, by situation and by role,
and disambiguates the pairs that look alike.

## What is inside

```
roblox-dev-skills/
├── course/        Zero to Hero course: 13 modules, quiz, capstone,
│                  parent and teacher guide
├── prompts/       48 prompt specifications by job
├── QUICKSTART.md  ten minutes to a working setup
├── guide/         the handbook: 34 chapters, foundations to shipping
├── skills/        34 SKILL.md skills, one folder each
├── examples/      coin-rush, a runnable reference project
├── references/    Luau, RemoteEvents, DataStore limits, UI, thumbnails,
│                  platform limits, skill authoring rules
├── docs/          3-day sprint, install guides, FAQ
├── vault/         Working Obsidian vault: design, mechanics, UI refs,
│                  data model, economy, playtests, devlog, decisions
├── templates/     Cursor rules, CLAUDE.md, project configs, CI, vault notes
├── scripts/       validate_skills.py, check_links.py, build_zip.sh,
│                  build_site.sh
├── SKILL_INDEX.md Route by task, situation and role
├── RESOURCES.md   230+ verified links with licence notes
└── AGENTS.md      Instructions for coding agents entering this repo
```

## Install

```bash
git clone https://github.com/MintCodes/roblox-dev-skills
# Claude Code, all skills:
cp -r roblox-dev-skills/skills/* ~/.claude/skills/
# Or one skill:
cp -r roblox-dev-skills/skills/roblox-ui-design ~/.claude/skills/
```

Cursor: copy `templates/cursor-rules/roblox-luau.mdc` into your project's
`.cursor/rules/`, and `templates/claude/CLAUDE.md` to the project root. Codex
and other agents: point them at `AGENTS.md` and `SKILL_INDEX.md`.

Verify the copy:

```bash
python3 roblox-dev-skills/scripts/validate_skills.py
```

Download `roblox-dev-skills.zip` if you want the whole library in one file.
Open `vault/` in Obsidian: it is a working vault, not a screenshot.

## The stack at a glance

| Layer | Tool |
|---|---|
| Editor / agent | Claude Code, Cursor, Codex |
| Studio bridge | Official Roblox Studio MCP (built in) |
| Sync | Rojo |
| Packages | Wally (Pesde is a newer alternative) |
| Toolchain pinning | Rokit |
| Lint / format | Selene / StyLua |
| Types | luau-lsp + sourcemap |
| Data | ProfileStore (ProfileService successor) |
| UI design | Figma plus reference images, FigBloxUI or RoImport optional |
| 3D assets | Blender plus Blender MCP |
| Design docs | Obsidian vault |
| Framework | Plain modules plus a bootstrap. Knit is archived, do not start new projects on it. Flamework if you are on roblox-ts |

## Rules every skill follows

- Server is authority. The client is untrusted, always.
- Honest proof: no fake stats, thumbnails show the real game.
- Synthetic examples are labelled synthetic.
- Human reviews and playtests before publishing.
- No copied assets, code or UI from other games.

## Contributing

Read [`SKILL_INDEX.md`](SKILL_INDEX.md) first so a new skill does not duplicate
an existing one. The house shape and review rubric are in
[`references/skill-authoring.md`](references/skill-authoring.md). Run
`python3 scripts/validate_skills.py` and
`python3 scripts/check_links.py --quick` before opening a PR. Dead links get
removed, not left to rot.

## Price it right

![Price it right](assets/monetization.png)

Module 08 covers gamepass and developer-product pricing, tiers, bundles and
experiments, honestly, with no income promises.

## Community

[![Join our Discord](https://img.shields.io/badge/Join_our_Discord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/WHJ6qtTfDH)

Get new skills and workflows by email:

[![Free Newsletter](https://img.shields.io/badge/Free_Newsletter-Subscribe-FF6719?style=for-the-badge&logo=substack&logoColor=white)](https://justins-newsletter-b04c9e.beehiiv.com/subscribe)

## Who made this

Justin Vaitkus ([@mintvait](https://x.com/mintvait)). I also build
[Impostro](https://impostro.com), lookalike-domain monitoring. Fake games and
impersonator places are the same problem as phishing domains: check yours free
at [impostro.com/lookalike-domain-checker](https://impostro.com/lookalike-domain-checker).

MIT licence. PRs welcome; keep examples synthetic and claims honest.
