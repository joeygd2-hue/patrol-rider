# 02 Luau for AI assisted development

An AI writes Luau the way it writes Lua: fluently, and with the habits of a
language that is not quite this one. Luau is close enough to Lua 5.1 that the
code parses, which is the problem: it runs, it does something, and the
something is wrong. This chapter is the part of Luau that decides whether
agent-written code survives playtest.

## Luau is Lua with rules

Luau is Roblox's language. The baseline is Lua 5.1, plus gradual types,
backtick interpolation, `continue`, compound assignment (`+=`, `..=`),
generalized iteration and if-expressions. It is not Lua 5.4 and it is not
TypeScript: no `goto`, no `?.`, no `&&`, no `===`, and `//` is floor division.

Two environments run it: the server and each client. A module required on both
sides runs twice, once per environment, and the copies share nothing. A table
used as a cache is two caches with one name. That is why a "global" counter
resets when the client reads it.

## Types are the cheapest review you get

`--!strict` asks the type checker to prove what it can. It will not catch a
bad remote contract or a missing `WaitForChild`, but it catches what an agent
gets wrong most: a misspelled field, a function called with the wrong
arguments, a value that can be nil used as if it cannot.

Habits: new files start `--!strict`; public functions get parameter and return
types; shared contracts get `export type`.

```lua
--!strict
-- server: ServerScriptService/Services/CurrencyService.luau
export type CurrencyService = {
	get: (self: CurrencyService, player: Player) -> number,
	award: (self: CurrencyService, player: Player, amount: number) -> boolean,
}

local CurrencyService = {} :: CurrencyService
local balances: { [Player]: number } = {}

function CurrencyService:get(player: Player): number
	return balances[player] or 0
end

function CurrencyService:award(player: Player, amount: number): boolean
	if amount <= 0 or amount ~= math.floor(amount) then
		return false
	end
	balances[player] = self:get(player) + amount
	return true
end

return CurrencyService
```

`::` is a cast, not a runtime check. `value :: Player` tells the checker to
stop asking and does nothing at runtime. An agent stuck on a type error will
reach for `:: any`, and that is how a strict file becomes decoration. Nil
safety is an early return, and the checker follows it:

```lua
-- server: the guard narrows the type for the rest of the function
local character = player.Character
if not character then
	return
end

local humanoid = character:FindFirstChild("Humanoid")
if not humanoid or not humanoid:IsA("Humanoid") then
	return
end

humanoid.Health = 100
```

After the guard, `humanoid` is a `Humanoid`; the rest of the function needs no
casts.

## task, not wait

The legacy globals are deprecated, and the replacements are not cosmetic:

| Do not write | Write | Why |
|---|---|---|
| `wait(n)` | `task.wait(n)` | Resumes on the first Heartbeat when due; returns the time actually waited |
| `spawn(f)` | `task.spawn(f)` | Returns the thread, so it can be cancelled |
| `delay(n, f)` | `task.delay(n, f)` | No throttling; runs on the first Heartbeat when due |

`task.spawn` runs the function immediately until its first yield. `task.defer`
waits until the end of the current resumption cycle, for work that should wait
until the handler finishes. Both return a thread, and `task.cancel(thread)`
stops work that is no longer wanted.

A diff containing `wait(`, `spawn(` or `delay(` without the `task.` prefix is
training data from before the deprecation. Read the rest of the file.

## Modules and the require graph

A `ModuleScript` runs once per Luau environment and returns exactly one value.
Later requires get the same table. That makes modules the right home for
services, and module-level state the wrong home for anything player-specific.

The require graph has one direction:

```text
client -> shared
server -> shared
shared -> nothing
```

Server and client never require each other. When they need the same rules, the
rules live in `shared` and remotes carry the requests. A `shared` module never
touches `Players.LocalPlayer` or a server-only service, because one of its two
callers does not have them.

Cycles are the failure worth memorising. Roblox's documentation is explicit:
cyclic `require` calls do not generate errors. The requiring thread hangs and
never halts. There is no stack trace, no red line in Output, just a boot script
that never finishes. An agent creates one by requiring A from B and B from A
to share a type.

Two habits prevent it:
- Types shared by two modules live in a third module that requires neither.
- `require` at the top of a file, once. Not inside a loop or a handler.

On the client, require replicated modules through `WaitForChild`, because
replication order is not guaranteed:

```lua
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
```

## Metatables, only where they earn it

Most Roblox code does not need one. Use a metatable for a value type with
methods (`__index`), for readable logs (`__tostring`), or for a class pattern
that shares methods across many objects.

Do not use one to add methods to an `Instance`: instances are not tables, and
`setmetatable` will not give a `Part` behaviour. Wrap the instance instead. Do
not build an inheritance tree either; a three-level chain is hard to debug and
an agent copies it everywhere. If the metatable does more than share three
methods, the design wants to be a module.

## Idioms an AI gets wrong

| Looks right | Is wrong because | Write instead |
|---|---|---|
| `wait(1)` | Deprecated global, coarse scheduling | `task.wait(1)` |
| `for i = 0, #items do` | Luau arrays start at 1 | `for index, item in items do` |
| `if x != nil then` | Not Luau syntax | `if x ~= nil then` |
| `local hp = player.Character.Humanoid.Health` | Two chances to index nil | Guard `Character`, then `FindFirstChild` and `IsA` |
| `Players.LocalPlayer` in a server `Script` | Exists only on the client | Pass the player from the event |
| `Instance.new("Part", workspace)` | Parent argument is deprecated; parents a half-built instance | Set properties, parent last |
| `while true do task.wait() ... end` | Polls what an event announces | `GetPropertyChangedSignal`, `Changed`, `ChildAdded` |
| `game:GetService("Players")` inside a loop | A lookup per iteration | Cache it at the top |
| `--!strict` with `:: any` everywhere | Types that check nothing | Validate, then cast to a named type |

Watch the last row: an agent that cannot satisfy the checker will silence it.

## Performance basics

- At 60 FPS a frame is 16.67 ms, and the server heartbeat is capped at 60.
  Server work competes with physics and replication for that budget.
- Cache service and instance lookups outside loops. A `FindFirstChild` per
  part per frame is a table scan you chose to write.
- Do not allocate per frame. New tables, closures and string concatenation in
  a `Heartbeat` handler add up across players.
- Signals over polling. `GetPropertyChangedSignal`, `ChildAdded`,
  `PlayerAdded` and `PlayerRemoving` exist so you do not scan.
- `Instance.new` is expensive. Pool projectiles and UI rows, or clone a
  template instead of building one each time.
- Anchor static parts and turn off `CanCollide`, `CanQuery` and `CanTouch`
  where unused. Physics is a design decision (chapter 26).
- Profile before optimizing. The MicroProfiler names the hot spot (chapter
  05); a guess names the wrong one.

The fixed numbers are the frame budget and the heartbeat cap, both in
`references/platform-limits.md` with a date.

## Do this now

```bash
# terminal, in the project root: find legacy globals
rg -n "(^|[^a-zA-Z0-9_.])(wait|spawn|delay)\(" src
```

Each hit is a bug or a deliberate decision. Replace the bugs with `task.*`,
then add `--!strict` to one touched file and fix its first type error.

## Failure modes

- Agent output uses `wait()` because the training data predates the
  deprecation.
- `--!strict` with `:: any` at every boundary; typed in name only.
- A require cycle hangs the boot script with no error.
- A module used as a cache returns different values per side.
- A metatable pattern copied into every module.
- A per-frame loop polling a value that has a `Changed` event.
- `Instance.new` in a firing loop, found later as a memory sawtooth.

Handoff: `skills/luau-scripting` for the module, remote, cleanup and review
checklists, `references/luau-cheatsheet.md` for syntax you can copy,
`skills/roblox-docs-retrieval` before trusting an API name.
