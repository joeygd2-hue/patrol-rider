# 26 Performance

Performance is a number, not a feeling. It is captured on the device your
players own, at the moment the game does the most work. This chapter is how to
capture it, read it and move it without guessing.

## The budget you write down

Roblox targets 60 FPS on client and server. At 60 FPS a frame gets 16.67 ms,
and the server heartbeat is capped at 60 FPS, so a server step over that budget
shows up as lag everywhere downstream. Both numbers are on Roblox's
performance pages (`performance-optimization/identify`), copied with the fetch
date into [`references/platform-limits.md`](../../references/platform-limits.md).

Write the budget before you profile anything:

| Budget | Set it to | Why it matters |
|---|---|---|
| Target device | the weakest phone you support | the only frame rate that counts |
| Client FPS | 60 | the platform default target |
| Server step | under 16.67 ms | over it, every system feels late |
| Memory | a ceiling measured on device | mobile kills the app, not the frame |
| Load time | seconds to first control | decides whether minute one happens |
| Active NPCs | a number per scene | every Humanoid costs server time |
| Parts in view | a number per scene | instance count is the client lever |
| Particles on screen | a number per scene | overdraw is the mobile killer |
| Remotes per second | a number per player | spam saturates the server |

Put the numbers next to the scene they describe, in the vault. A budget without
a number is a wish, and a number without a scene is a rumour.

## Measure before you change

| Tool | Where | Shortcut | Answers |
|---|---|---|---|
| Developer Console | Studio and live | `F9` | errors, memory tags, server heartbeat, per-script activity |
| MicroProfiler | Studio and live | `Ctrl+Alt+F6` | which task eats the frame |
| Scene Analysis | Studio | toolbar | which instances own the cost |
| Network Simulation | Studio | `Alt+S` | latency, jitter and packet loss |
| Performance Dashboard | Creator Dashboard | web | aggregate memory, frame rate, heartbeat, crashes |

The loop is: reproduce the worst moment, capture it, change one thing, capture
again. If the bar you aimed at did not move, revert the change. A change you
cannot measure is a guess with extra steps.

Two traps: measuring the average frame hides the stutter players feel, and
measuring in Studio with one local player measures code cost, not the live
experience, because Studio has no real latency.

## Server and client are different budgets

The server has a step time and a heartbeat, not a frame rate you can watch. If
the server cannot finish each frame, every player waits, and no amount of client
optimization fixes it. The client has the frame rate players see. Profile the
server for logic and the client for rendering, and never use one number to
excuse the other.

| Symptom | Where to look |
|---|---|
| Everyone lags at once | server heartbeat |
| One player stutters | that client, its device, its connection |
| FPS falls as a round goes on | leaks: instances and connections |

## Server compute

The causes below are ordered by how often they are the answer.

1. **Per-frame loops over many instances.** `workspace:GetDescendants()` inside
   `Heartbeat` is the classic. Cache the list at startup, or react to events.
2. **Too many active Humanoids.** Pathfinding and state machines for every NPC
   at once is expensive. Cap active NPCs and disable far ones.
3. **Physics on parts that do not need it.** Anchor static geometry. Set
   `CanCollide`, `CanQuery` and `CanTouch` to false where unused.
4. **Remote spam.** One remote per player per frame saturates the server. Batch
   into one call per 0.1 seconds.
5. **DataStore calls in hot paths.** Saving on every coin is a bottleneck and a
   throttling risk. Save on a timer and on leave.

## Client rendering

- **Instance count** is the biggest lever. Tens of thousands of parts in view
  will hurt any device. Merge static geometry, use meshes for detail, delete
  what is never seen.
- **Draw calls** come from unique materials, textures and meshes. Reusing one
  texture and one material across many parts is cheaper than variety.
- **Overdraw.** Large transparent surfaces stacked in front of the camera are
  the mobile killer. Glass, fog planes and stacked particle sprites all cost
  fill rate.
- **Lighting.** Many dynamic lights force rebuilds. `Future` is the most
  expensive technology; `ShadowMap` is the usual choice.
- **StreamingEnabled** cuts client memory and load time in large worlds. It also
  adds pauses and pop-in, so test a player sprinting into a dense area.
- **UI.** Hundreds of frames with `UIScale` and `UIStroke` cost layout time. Use
  one scrolling frame with pooled rows, not one frame per item rebuilt each
  update.

## Luau cost

`Instance.new` is expensive; pool bullets, damage numbers and UI rows.
`:GetChildren()` allocates; keep a registry. `task.wait` in a tight loop is not a
scheduler; use `Heartbeat` with a time accumulator. `pcall` in a hot loop is
measurable; validate at the boundary. String concatenation in a loop builds
garbage; use `table.concat`. Property writes replicate; write only when state
changes.

## Code that removes a per-frame scan

```lua
-- server: cache the tagged set once, react to changes
local CollectionService = game:GetService("CollectionService")

local coins = CollectionService:GetTagged("Coin")
CollectionService:GetInstanceAddedSignal("Coin"):Connect(function(coin)
	table.insert(coins, coin)
end)
CollectionService:GetInstanceRemovedSignal("Coin"):Connect(function(coin)
	local index = table.find(coins, coin)
	if index then
		table.remove(coins, index)
	end
end)
```

Compare that with `workspace:GetDescendants()` inside a `Heartbeat` loop. Same
answer, wildly different cost. Remotes follow the same rule: batch to one call
per 0.1 seconds instead of one per event. Most performance work is not a clever
algorithm; it is removing work that did not need to happen at that frequency.

## The regression scene

Pick one scene, one camera and one 20 second scripted run. Capture the same
window every release, so a moving number points at a release. After launch, the
Creator Dashboard Performance Dashboard reports aggregate memory, frame rate,
heartbeat and crashes, the only view you get of devices you do not own.

## Do this now

Press Play, then `Ctrl+Alt+F6`. Capture five seconds during the busiest moment
you can create. Name the biggest bar in one sentence and write its cost in
milliseconds next to your budget. If there is no busy moment yet, there is
nothing to profile; go build one.

## Failure modes

- Optimizing without a baseline.
- Testing only on the development machine.
- Assuming unions fix part count; they often trade it for triangles.
- Shipping `Future` lighting to phones because it looked better on a desktop.
- Enabling `StreamingEnabled` after the content exists, then fighting pop-in.
- Caching everything forever; a cache that grows is a leak with better manners.
- Killing the effect that was not the problem. Trust the bar, not the vibe.

Handoff: `skills/roblox-performance-budget` for the full workflow and budgets,
`skills/roblox-vfx-particles` when the bar is particles, `skills/roblox-npc-ai`
when it is Humanoids, `skills/roblox-ui-design` when it is layout, and
[29 Publishing](29-publishing.md) for what to test before launch.
