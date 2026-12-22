# 06 The AI development loop

An agent is not a developer. It is a fast, confident typist with no memory of
your game and no ability to feel it. The loop below is what makes that
useful instead of dangerous.

## The six steps

1. **Inspect** the real thing.
2. **Plan** in one paragraph.
3. **Edit** the smallest set of files.
4. **Playtest** in Studio.
5. **Verify** with evidence, not narration.
6. **Commit** with a message someone can read in a year.

Skipping step 1 produces confident nonsense. Skipping step 5 produces a
report that says "done" about a feature that does not exist.

## Inspect

Before writing code, the agent reads:

- the tree: what exists, where the bootstrap is, how services are named
- the relevant skill, not the whole library
- the live docs page for any engine API it plans to use, via
  `roblox-docs-retrieval`

With Studio MCP connected, inspection is literal: `search_game_tree`,
`inspect_instance`, `script_read`, `get_console_output`. Without MCP, it reads
the files and the Rojo project.

The failure to watch for: an agent that "inspects" by restating its training
data. Ask it to quote the file and line it read.

## Plan

One paragraph, in the chat, before any edit:

> Change: add a coin pickup that awards one coin per touch, server side.
> Files: `server/services/CoinService.lua` (new), `Main.server.lua` (start it),
> `shared/Config.lua` (add respawn time).
> Validation: player from character, distance check, per-player cooldown.
> Test: play, touch a coin, see the score change, see the coin respawn.

If the plan is wrong, you lost thirty seconds. If the edit is wrong, you lost
an hour finding it.

## Edit

Smallest set of files. One concern per edit. New module rather than a rewrite
of a shared file, because shared files are where concurrent work collides.

Rules that prevent most disasters:
- Never rewrite a file the user has open and edited without reading it first.
- Never reformat unrelated code in the same change. It hides the real diff.
- Never invent an asset id. Use `<your_id>` and say so.
- Never add a dependency without saying why.

## Playtest

Studio's play mode is the only place where the engine agrees or disagrees with
you. With MCP, `start_stop_play`, `get_console_output`, `screen_capture`, and
the playtest subagent can do this without a human clicking.

What to check every time:
- Output window: errors, warnings, your own prints.
- The feature, on the device preset you actually support.
- The negative case: what happens when the player has no data, clicks twice,
  or the remote is fired with garbage.

## Verify

"Done" needs evidence. Accepted evidence, in order of strength:

1. Console output from a real playtest, quoted.
2. A screenshot of the feature working.
3. A passing automated check (`luau-compile`, `selene`, `stylua`, CI build).
4. The diff itself, read by a human.

Rejected evidence: "I have implemented the feature." That is a claim, not a
result.

## Commit

One commit per concern, message naming the behaviour, not the file:

- `Add coin pickup with server validation`
- `Fix data wipe when a player rejoins mid-save`

Not `update stuff`. Future-you is a stranger with no context.

## What each step catches

| Step | Catches |
|---|---|
| Inspect | Wrong assumption about existing code |
| Plan | Wrong approach, before the cost |
| Edit | Scope creep, unrelated churn |
| Playtest | Engine reality: nil, replication, permissions |
| Verify | False completion claims |
| Commit | The "why" getting lost |

## The loop with and without MCP

| Capability | With Studio MCP | Without |
|---|---|---|
| Read the place | `search_game_tree`, `inspect_instance` | Read Rojo files |
| Edit code | `script_read`, `multi_edit` | Write files |
| Run code | `execute_luau` | You press Play |
| See output | `get_console_output` | You read the Output window |
| See the screen | `screen_capture` | You look |
| Playtest | `start_stop_play`, subagent | You play |

Without MCP the agent is a very fast file editor. With MCP it can close the
loop itself, which is powerful and also why chapter 12 exists.

## Anti-patterns

- **Big-bang generation**: "build the whole game" in one prompt. Produces 40
  files, none tested, no owner.
- **Blind iteration**: change, change, change, never playtest, then ask why
  nothing works.
- **Narration as proof**: the agent describes what it would do, and the human
  reads it as done.
- **Silent scope growth**: a bug fix that also renames six files.
- **No baseline**: performance "improved" with no before number.

## Do this now

Take one small task in your game and run the six steps explicitly, narrating
each one in the chat. It feels slow the first time and saves an hour by the
third.

Handoff: [07 Context engineering](07-context-engineering.md),
[10 Reviewing AI code](10-reviewing-ai-code.md),
`skills/roblox-mcp-workflow`.
