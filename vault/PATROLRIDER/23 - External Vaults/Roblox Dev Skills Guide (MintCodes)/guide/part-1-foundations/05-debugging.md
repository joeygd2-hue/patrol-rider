# 05 Debugging and errors

Debugging is a reading skill before it is a coding skill. Roblox names the
file, the line, the value and the side. Most sessions go wrong because that
text is summarised into "it does not work" before anyone reads it. An agent is
worse: given a paraphrase it guesses; given the stack trace it usually finds
the line.

## The error text is the asset

A typical error:

```text
ServerScriptService.Services.Combat:42: attempt to index nil with 'Humanoid'
```

Four parts:
- The instance path maps to a file, here `src/server/Services/Combat.luau`.
- `:42` is the line.
- The text after the colon is the failure.
- Lines below are the stack, the calls that led there. Read bottom-up for the
  path and top-down for the failure.

`[string "..."]` instead of a path means the code came from `loadstring` or the
Command Bar, not a file. Studio makes the path clickable in Output, MCP returns
it from `get_console_output`, and a live session shows it in `F9`. It is the
same string each time, so treat the string as the unit of debugging.

## print, warn, Output

`print` is for a value you are inspecting. `warn` is for a problem that should
stay visible: yellow, filterable, carrying the script and line. `error` is for
the case where continuing is wrong. A failed invariant should stop the path,
not return a default that hides it.

Output has four filters: Output, Information, Warning, Error. During play,
client messages carry a blue label and server messages green. If a print is
missing, check the filter and the side before the code.

Debug prints are temporary. A print that survives review is either a log with a
purpose or noise.

## Developer Console (F9)

`F9` opens it in a Studio playtest and in any live game.

- Log: client/server toggle, the four filters, and a command bar in the Server
  view for users with edit permission.
- Memory: live memory by category, plus Luau heap snapshots to compare two
  moments.
- Network: every web call with status, duration and URL. This is where a
  DataStore 403 is proved.

It also opens with `/console` in chat. The client/server toggle is the most
useful control here: a client-only bug and a server-only bug have different
causes.

## MicroProfiler

The MicroProfiler measures frame time task by task. Open it with `Ctrl+F6`
(`Cmd+F6` on macOS), or from the View tab if your build uses the older
`Ctrl+Alt+F6`.

- At 60 FPS a frame is 16.67 ms (`references/platform-limits.md`). A task
  taking 8 ms is half a frame.
- Consistency beats average: one long frame a minute is a visible stutter,
  even when the mean looks healthy.
- Find the biggest bar in the worst second, fix it, measure again. If the bar
  did not move, revert.
- The server heartbeat is capped at 60. A server bar over 16.67 ms is a server
  problem.

It answers "what is slow", not "what is broken". Use it after the error is
fixed, or when there is no error and the game still feels wrong.

## Four error strings, and what they mean

The wording drifts between versions; the shape does not.

| Error text | What it means | Usual cause | First check |
|---|---|---|---|
| `attempt to index nil with 'Humanoid'` | The value before the dot was nil | Not replicated, wrong path, or `Character` is nil (dead, not spawned, `LocalPlayer` on the server) | Print the parent chain; guard with `FindFirstChild` and `IsA` |
| `Infinite yield possible on 'Workspace.Map:WaitForChild("Door")'` | `WaitForChild` waited long enough to be a bug | The child is never created, is created on the other side, or sits under another parent | Find the side that creates it; add a timeout that handles nil |
| `HTTP 403 (Forbidden)` from a DataStore call | The request was not authorised | In Studio, `StudioAccessToApisNotAllowed`; also an unpublished place or no permission | Enable Studio Access to API Services; publish; check ownership |
| `Failed to load animation with sanitized ID rbxassetid://<id>` | The animation could not be loaded | Not owned by the experience owner or group, moderated, or the wrong id | Test it in the Animation Editor under the same owner; check `Animation.AnimationId` |

Two more shapes: `X is not a valid member of Y` (a typo, a missing property, or
a child not replicated yet) and `attempt to call a nil value` (a function name
typo, a missing method, or a callback never assigned).

## Triage order

1. Reproduce once, deliberately: same place, side and steps. Note Studio or
   live.
2. Read the first error, not the last. Later ones are usually consequences.
3. Decide the side. A client error can stop the script that would have fired
   the remote, leaving the server looking innocent.
4. Locate the value, not just the line. Print the object, its class, its
   parent, and whether it exists on both sides.
5. Classify: nil or replication, permission or asset, logic, performance. Each
   has a different fix.
6. Change one thing, re-run, and confirm the error is gone rather than hidden
   by a `pcall`.
7. Leave a guard or a test.

## Breakpoints and logpoints

Prints are fine until the value only exists mid-frame or the loop runs a
thousand times. In the Script tab: a breakpoint pauses on a line; a conditional
breakpoint pauses only when its condition is true; a logpoint prints without
pausing; the call stack and watch panes show how you got there.

The debugger is a human tool. With an agent driving, the equivalent is
`get_console_output` plus a targeted `print` or `warn`.

## Giving an agent the error it needs

A bad report: "the shop is broken, it says nil". The agent will guess,
plausibly and wrongly.

A good report has six parts: the exact error text, the full stack, the file and
line, the side and whether it is Studio or live, what you did in order, and
what you already ruled out.

```text
Server error, Studio playtest, 2 players.
ServerScriptService.Services.Shop:31: attempt to index nil with 'Profile'
Stack:
  ServerScriptService.Services.Shop:31
  ServerScriptService.Main:14
File: src/server/Services/Shop.luau line 31.
Happens on the second purchase, not the first.
Checked: the player is in Players, and PlayerData.get returns a table on join.
The line is `local coins = profile.coins`.
State a hypothesis and the check that confirms it, then patch.
```

That prompt removes the guesswork, asks for a hypothesis before an edit, and
says where to stop. An agent told "reproduce first" reads the file and the
docs; an agent told "fix it" changes the line and moves on.

The code side of the habit is keeping the message when you catch it:

```lua
-- server: keep the real message instead of a silent false
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("PlayerData")

local function save(key: string, payload: { [string]: any }): boolean
	local ok, err = pcall(function()
		store:SetAsync(key, payload)
	end)
	if not ok then
		warn(`save failed for {key}: {err}`)
		return false
	end
	return true
end
```

`warn` with the key and the error is the difference between "saving is flaky"
and a repair. In a live game, that line is also what you search when a player
reports lost progress.

## Do this now

Run `print(workspace:FindFirstChild("NoSuchPart").Name)` in the Command Bar.
Read the error: it is this chapter's first string, produced on demand. Then put
`workspace:WaitForChild("NoSuchPart")` in a server `Script` and press `F5`. No
error, only the infinite yield warning, and a script that never continues.

Two failures, two responses. That is the chapter.

## Failure modes

- Debugging the symptom a player described instead of the first error.
- Fixing the client when the server never received the request.
- A `pcall` that discards the error string.
- Living with infinite yield instead of finding the missing object.
- Judging performance from one fast machine.
- Sending an agent a screenshot instead of the error text.
- Debug prints left in a published place.

Handoff: `skills/luau-scripting` for the fixes and the review checklist,
`skills/roblox-performance-budget` for the MicroProfiler workflow,
`skills/roblox-docs-retrieval` before trusting an error's suggested API.
