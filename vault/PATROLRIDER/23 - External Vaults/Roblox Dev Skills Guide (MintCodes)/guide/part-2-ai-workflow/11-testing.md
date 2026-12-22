# 11 Testing with an agent

Roblox has no built-in test runner in the engine. That is not permission to
ship untested systems. It means the tests live outside the engine, or they run
inside Studio on purpose.

## Three layers

| Layer | Runs where | Catches | Cost |
|---|---|---|---|
| Static | CI, no engine | Syntax, types, lint, format, broken requires | Seconds |
| Unit | Lune or Studio via TestEZ | Pure logic: economy math, inventory rules, validators | Minutes |
| Playtest | Studio, by hand or MCP | Replication, permissions, touch, camera, timing | Slow, highest value |

Most teams do the third and none of the first two, then wonder why the same
class of bug returns every week.

## Static, first

```bash
rojo sourcemap default.project.json -o sourcemap.json
selene src
stylua --check src
luau-lsp analyze --sourcemap=sourcemap.json src
rojo build default.project.json -o build.rbxlx
```

These catch a surprising amount of AI output: unknown globals, deprecated
calls if your Selene config bans them, missing modules, type mismatches in
typed code. They are also cheap enough to run on every commit.

The `templates/github/ci.yml` file wires this into GitHub Actions.

## Unit tests for logic

TestEZ is the established framework. It runs inside Studio, or headless with a
runner. Keep tests for things with rules, not for things with pixels.

```lua
-- src/shared/__tests__/Economy.spec.lua
return function()
	local Economy = require(script.Parent.Parent.Economy)

	it("rejects negative amounts", function()
		expect(Economy.validateAmount(-1)).to.equal(false)
	end)

	it("rejects fractional amounts", function()
		expect(Economy.validateAmount(1.5)).to.equal(false)
	end)

	it("accepts a positive integer", function()
		expect(Economy.validateAmount(5)).to.equal(true)
	end)
end
```

What to test:
- Money and inventory arithmetic, including overflow and zero.
- Validators: the function that decides whether a remote payload is legal.
- Quest state transitions: can a completed quest be completed twice?
- Trade atomicity: does a failed swap leave both sides unchanged?
- Migration functions: old schema in, new schema out.

What not to test with unit tests: whether a part looks right, whether a button
is reachable, whether the game is fun.

## Lune for logic outside Roblox

Lune is a standalone Luau runtime. It cannot run Roblox instances, but it runs
pure modules: config validation, economy math, save migrations. Useful in CI
because it needs no Studio.

```lua
-- tests/run.lua, run with: lune run tests/run
local Config = require("../src/shared/Config")

assert(Config.coinsToWin > 0, "coinsToWin must be positive")
assert(Config.saveIntervalSeconds >= 30, "autosave under 30s is a DataStore risk")
print("config ok")
```

Keep the boundary honest: if a module requires `game`, it cannot run in Lune.

## Playtest scripts

A playtest is a test when it has steps and a pass condition. Write it down
before you run it.

```
Playtest: coin pickup
Setup: fresh server, one player, phone preset
Steps:
1. Join. Expect score 0 / 20.
2. Touch one coin. Expect 1 / 20 within one frame.
3. Touch the same spot twice within 0.1s. Expect one increment, not two.
4. Leave and rejoin. Expect 1 / 20.
5. Fire the score remote from the client with 999. Expect no change.
Pass: all five.
```

Step 5 is the one people skip. It is the one that matters.

With MCP, steps 1 to 5 can be driven by the agent: `start_stop_play`,
`character_navigation`, `execute_luau` on the client, `get_console_output`,
`screen_capture`. Then a human reviews the evidence.

## Testing the negative case

Every system has a negative case. Write it down or it does not exist.

| System | Negative case |
|---|---|
| Purchase | Receipt replayed twice |
| Trade | One side leaves mid-swap |
| Inventory | Item removed while equipped |
| Quest | Objective completed after the quest is abandoned |
| Data | Save fails, then the player keeps playing |
| Combat | Two hits land on the same frame |

## Do this now

Write one playtest script with five steps and one cheat attempt, run it, and
paste the console output into the PR description. That single habit separates
a hobby project from a shippable one.

## Failure modes

- Tests that only test the happy path.
- A test suite nobody runs because it needs a human to click.
- Mocking Roblox services with fakes that behave nothing like the real ones.
- "Tested in Studio" with no steps and no output.
- Testing balance instead of rules: balance changes, rules should not.

Handoff: `skills/luau-scripting`, `templates/github/ci.yml`,
[10 Reviewing AI code](10-reviewing-ai-code.md).
