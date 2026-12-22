---
tags: [index]
updated: 2026-12-13
---
# Game-dev vault: Home

> [!info] Session start = read **only this note**. Open other notes only when a task needs them. All reference notes: [[Reference Index]].

## What this vault is
A curated, public set of reusable game-development notes (mostly Roblox, Luau, Blender, VFX, animation, UI and a coding assistant workflow). It was written while building games with a coding assistant and is meant to be used as **long-term memory for an AI coding assistant** and as a plain reading library.

Every note describes a technique, recipe or breakdown in its own words. Project status, designs, economy numbers and private asset ids were removed.

## Status labels
Workflow notes carry one of: **Tested** (really run and checked), **Used but unverified**, or **Idea / unfinished**. Recipes and breakdowns are **Used but unverified** unless a note says otherwise: measured from files or built once, not benchmarked. Numbers (counts, timings) are what the author measured at the time.

## Folder map
| Folder | What |
|---|---|
| `03 Notes\` | Short technique and workflow notes: recipes (quadruped gait, hover mount, pet tail, weapon rigging), VFX tricks, critic-loop and multi-agent workflows, UI style |
| `05 Reference\Animation\` | Animation craft guides (cat, katana) |
| `05 Reference\VFX\` | VFX guides, layered recipes and effect breakdowns |
| `05 Reference\UI\` | UI research and a pickup-prompt breakdown |
| `05 Reference\Roblox\` | Studio and file tricks, Moon Animator format, discovery/retention/monetization research |
| `05 Reference\ViewportStencil\` | ViewportFrame masking and window techniques |
| `05 Reference\Breakdowns\` | Studies of community kits: conventions, script patterns, combo timing |
| `99 Templates\` | Note, Project and Session templates |

## How to use this as a coding assistant long-term memory
The pattern: **read only Home at session start, open notes on demand, log sessions.**

1. Put this folder somewhere stable and open it as an Obsidian vault (optional, plain Markdown works too).
2. Add one line to your project instructions (see the README).
3. At session start the assistant reads only this note. Keep the "Now" list below short (3 to 5 lines).
4. When a task needs a technique, it opens the matching note through [[Reference Index]] instead of reading everything.
5. At the end of a session, log what was decided and what is next (template below), then update the "Now" list.

### Session note template
Copy `99 Templates\Session.md` into a `04 Sessions\` folder (create it when you need it):

```
---
tags: [session]
date: YYYY-MM-DD
---
# YYYY-MM-DD short title
**Decisions:**
**Done:**
**Open:**
**Next:**
```

### Rules that keep the memory useful
- Home stays short. Details live in notes; Home only links to them.
- One idea per note; link related notes with wikilinks (double square brackets).
- Record measured facts with their numbers, and mark anything unverified.
- Never store keys, tokens, ids of private assets or personal data in the vault.

## Now
- (Replace this list with your own current work: one line per active project, with a link to its note.)

## Reference
See [[Reference Index]].
