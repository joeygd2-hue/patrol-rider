# 08 Prompt patterns that work

A prompt is a task specification. The model is not reading your mind, and it
is not reading your game. Everything it needs must be in the message or in
files it can open.

## The anatomy of a task prompt

1. **Goal**, one sentence, in player behaviour.
2. **Files**, exact paths it may change.
3. **Rules**, the constraints that must not drift.
4. **Shape**, the signature or data model it must match.
5. **Test**, how you will both know it worked.
6. **Out of scope**, what not to touch.

```
Goal: when a player touches a coin, the server adds 1 to their score and the
HUD shows it within one frame.

Files: src/server/services/CoinService.lua (new), src/server/Main.server.lua
(add start), src/shared/Config.lua (add respawn seconds).

Rules: server authoritative, validate the toucher is a player character and
within 8 studs, per-player cooldown 0.15s, no client score changes.

Shape:
  CoinService.start(): ()
  CoinService.award(player: Player, amount: number): boolean

Test: play, touch one coin, score goes 0 -> 1, coin returns after the respawn
delay, console clean.

Out of scope: shop, sounds, meshes, mobile layout.
```

That prompt produces a reviewable diff. "add coins pls" produces an
architecture argument.

## Patterns

### Implement with a spec

Use when the shape is known. Give the signature and the behaviour, not the
implementation. Let the model choose the body.

```
Implement CoinService.award(player, amount) -> boolean.
Rules: amount must be a positive integer; returns false on invalid input;
marks data dirty; no remote calls. Use PlayerData.get.
```

### Fix with the error

Use when something fails. Paste the exact error and the file, and forbid
guessing.

```
This errors: "attempt to index nil with 'coins'".
File: src/server/services/Economy.lua line 14.
Read the file and the PlayerData module first. Do not guess: tell me what
returns nil and why before you change anything.
```

The "tell me why first" clause is the highest-value sentence in this chapter.
It converts a random edit into a diagnosis.

### Refactor with invariants

Use when moving code. Name what must not change.

```
Move the coin respawn logic out of CoinService into CoinSpawner.
Invariants: same respawn delay, same max coins in world, no behaviour change
for the player, no new remotes. Show the diff before applying it.
```

### Review the diff

Use after every implementation, especially your own.

```
Review this diff as a Roblox reviewer. Check: server authority, remote
validation, pcall coverage, connection leaks, per-frame work, deprecated APIs,
mobile cost. List findings by severity. Do not rewrite unless I ask.
```

### Explain with a quote

Use when you want to understand, not change.

```
Explain how the round system works. Quote the file and line for every claim.
If something is inferred rather than read, mark it as inferred.
```

### Generate a test

Use before trusting a system.

```
Write a TestEZ spec for Economy.award: negative amount, non-integer, missing
player data, valid award, and two rapid awards. No mocks of Roblox services
that do not exist. List what the tests do not cover.
```

### Compare options

Use when the decision is architectural, not syntactic.

```
Compare two ways to store inventory: a dict keyed by item id inside the player
profile, versus an array of {id, count}. For each: save size, lookup cost, UI
binding, migration pain. Recommend one for 40 item types. Do not write code.
```

## Anti-patterns

| Anti-pattern | What happens | Fix |
|---|---|---|
| "Build the whole game" | 40 untested files, no owner | One mechanic per task |
| "Make it better" | Unbounded rewrite | Name the metric or the behaviour |
| Three tasks in one message | Partial completion, unclear diff | One concern per turn |
| No file paths | Edits the wrong module | List the files |
| No test | "Done" with nothing proven | State the acceptance test |
| "Use your best judgement" | Averages two patterns | Give the rule |
| Screenshot of code | Cannot grep, cannot diff | Paste text |
| Long backstory | Context spent on mood | Goal, constraints, test |

## The constraint sentence

Every prompt for this platform should carry one line from this list:

- Server authority: the client requests, the server decides.
- Validate type, range, ownership, cooldown before granting anything.
- No new dependency without a reason.
- Typed Luau, `task.wait`, no globals.
- Works on the phone preset.

Pick the one that is load-bearing for the task. Do not paste all five every
time; an agent that sees the same five rules ignores them.

## When the agent is wrong

Do not rephrase the same request. Add information:

1. The exact error or the failing behaviour.
2. The file and function.
3. The constraint it violated.
4. A pointer to a correct example in the repo.

"That is wrong" teaches nothing. "That grants currency on the client, which
violates server authority; move the grant into the server handler and validate
the remote first" teaches the whole pattern.

## Do this now

Take your next task and write it in the six-part form. If you cannot fill in
the Test line, the task is not defined yet; that is the finding.

Handoff: [09 Studio MCP reference](09-studio-mcp.md),
[10 Reviewing AI code](10-reviewing-ai-code.md), `skills/cursor-luau-rules`.
