# 00 How to use this repo

## The problem this solves

An AI agent will happily write Roblox code that looks right and fails on
contact with the engine: a remote the client controls, a DataStore call
without a `pcall`, an animation that never plays because it was loaded on the
wrong object. The fix is not a better prompt. It is giving the agent, and
you, the actual rules of the platform.

This repo is that body of rules, in three forms: a handbook you read, skills
an agent loads, references you check.

## The four layers

| Layer | Path | Read it when |
|---|---|---|
| Handbook | `guide/` | You are learning or deciding |
| Skills | `skills/<name>/SKILL.md` | You are doing the task now |
| References | `references/*.md` | You need a number or a spec |
| Templates | `templates/` | You are starting a project |

The handbook and the skills overlap on purpose. The handbook explains why;
the skill is the checklist and code you use while doing it. If they ever
disagree, the skill is newer and wins. If both disagree with Roblox docs, the
docs win: fetch them with `skills/roblox-docs-retrieval`.

## Three ways in

### If you want a published game this week

Follow [`docs/first-game-in-3-days.md`](../docs/first-game-in-3-days.md). It
is nine blocks, three hours a day, each with an exit test. Come back here when
a block fails and you need to understand why.

### If you want to learn the craft

Part 1 in order. It is five chapters and it prevents most of the expensive
mistakes: the platform model, Luau, the filesystem workflow, architecture,
debugging. Do not skip 04.

### If you already build and want the AI part

Part 2 in order. The loop, context, prompts, MCP, review, testing, safety. It
is the part most repos skip.

## How to use an agent with this repo

1. Put `SKILL_INDEX.md` in front of the agent, or point it at one skill.
2. Give it `templates/claude/CLAUDE.md` as project context.
3. For any engine fact, make it use `roblox-docs-retrieval` rather than its
   memory.
4. Use `templates/cursor-rules/roblox-luau.mdc` if you are in Cursor.
5. Keep the review gate from chapter 10. The agent writes, you ship.

## What is deliberately not here

- A game engine comparison. Roblox is the platform.
- Hype about AI replacing developers. It does not. It removes typing.
- Copyable games. The repo teaches structure, not content to clone.
- Revenue claims. If a number is not from Roblox docs, it is not here.

## Conventions

- Server code is authoritative. If a chapter shows client logic granting
  something, that is a bug in the chapter, not a pattern.
- `--!strict` at the top of Luau examples means typed code.
- `<your_id>` is a placeholder. Replace it.
- "Do this now" takes under ten minutes.

## Do this now

Open `SKILL_INDEX.md`, find the row that matches what you are doing today, and
read that skill instead of reading this guide cover to cover. The guide is a
map, not a prerequisite.

Handoff: [01 The Roblox platform model](part-1-foundations/01-the-roblox-platform.md).
