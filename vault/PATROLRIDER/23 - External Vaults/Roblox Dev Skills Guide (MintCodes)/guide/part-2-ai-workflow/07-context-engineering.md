# 07 Context engineering

An agent's output is bounded by what is in its context. Not by the model's
intelligence: by the context. Most "the AI is dumb today" is a context
problem.

## What belongs in context

In rough priority order:

1. **The rules of the project**: server authority, file layout, naming,
   banned APIs. This is `CLAUDE.md`, `AGENTS.md`, or a Cursor rule.
2. **The one skill for the task**, not all 26.
3. **The actual files** being changed, read in full.
4. **The live doc page** for any engine API in play.
5. **The failure**: the real error text and the line it came from.
6. **A worked example** of the pattern you want, if one exists in the repo.

Everything else is noise. A 500-line skill is not noise when it is the right
skill; it is 500 lines of exactly the rules you need.

## What does not belong

- The whole repo dumped in. An agent that reads everything attends to nothing.
- Screenshots of code. Text is searchable, images are not.
- Three competing tutorials. Pick the repo's skill.
- Your guess at the cause ("it's probably a replication bug") before the error
  text.
- Old chat. Compaction loses detail; restate the constraint that matters.

## The project file

Keep it short and imperative. `templates/claude/CLAUDE.md` is the shape:

```markdown
# Project context
Roblox game built with Rojo.

## Layout
src/server  server services
src/client  controllers
src/shared  modules both require

## Rules
- Server authority. Client requests, server decides.
- Validate every remote: type, range, ownership, cooldown.
- Typed Luau. task.wait. No globals.
- Player data only through PlayerData.

## Commands
rojo serve
rojo build -o build.rbxlx
selene src
stylua --check src

## Done
- rojo build passes
- no console errors in playtest
- works on the phone preset
```

Under one screen. If it grows to three pages, the agent stops reading it and
starts skimming, which is worse than not having it.

## Retrieval beats memory

Roblox ships weekly. Training data does not. Any factual claim about the
engine should come from a page fetched now:

```
GET https://create.roblox.com/docs/api/search?q=how%20do%20i%20save%20player%20data
GET https://create.roblox.com/docs/en-us/cloud-services/data-stores.md
```

`skills/roblox-docs-retrieval` wraps both, plus the deprecation inventory and
the current-guidance JSON. Give an agent that skill and the phrase "verify
before you write", and the invented-API class of bug mostly disappears.

## Sourcemaps and types

`rojo sourcemap` produces the map that `luau-lsp` uses to resolve
`game.ServerScriptService.Foo` to a real file. Without it, type checking is
blind and the agent's type errors are noise. Regenerate after adding files.

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

## Context budget

Rough allocation for a coding turn:

| Slot | Share | Why |
|---|---|---|
| Project rules | 10 percent | Always true, always relevant |
| Task skill | 25 percent | The tactical detail |
| Files in play | 40 percent | The actual code |
| Docs excerpt | 15 percent | The engine fact |
| The error | 10 percent | The reason you are here |

If you are over, drop files, not rules. An agent that forgets "server
authority" will write an insecure feature confidently.

## Compaction and long sessions

Long sessions degrade: earlier constraints get summarised into vagueness. Two
habits:
- Restate the hard constraint at the start of a new task ("server validates,
  as always").
- Keep a `DECISIONS.md` in the repo with the five rules that must not drift.

## Do this now

Write your `CLAUDE.md` in ten lines. Then ask your agent to list the rules it
will follow. If its list does not match the file, the file is too long or too
vague.

Handoff: [08 Prompt patterns](08-prompt-patterns.md), `skills/cursor-luau-rules`,
`templates/claude/CLAUDE.md`.
