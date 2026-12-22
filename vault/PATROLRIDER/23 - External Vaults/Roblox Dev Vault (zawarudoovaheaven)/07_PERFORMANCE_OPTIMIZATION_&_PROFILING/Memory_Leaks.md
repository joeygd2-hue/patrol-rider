---
aliases: [Memory Leaks, Leak debugging, Leaking connections]
tags:
  - roblox-dev
  - performance/memory
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Memory Leaks
> A Luau leak is any object that stays reachable after you are done with it; connections and player-keyed tables are the usual culprits.

Up: [[MOC_Performance]]

## Overview
The [[Garbage_Collection|garbage collector]] frees what is unreachable. Leaks are therefore reachable references you forgot: a connection holding a closure, a table still keyed by a departed player, a cached Instance, a thread that never finishes. Symptoms are a LuaHeap that grows per round or per respawn, long-session slowdown and eventual crashes on mobile.

## Pattern
Common leak sources and fixes:
1. **Connections never disconnected.** A connection to a long-lived signal keeps its closure and everything it captured alive. Disconnect them, or tie them to the object's lifetime with a [[Cleanup_Libraries|Maid, Janitor or Trove]].
2. **Tables keyed by Player or Instance.** `players[player] = data` retains the player after leaving. Remove in `Players.PlayerRemoving`, or use a [[Weak_Tables|weak-keyed table]] for caches.
3. **Destroy not called.** `Destroy` disconnects an instance's connections and clears its parent chain. See [[Instance_Lifecycle_and_Destroy]]. Setting `Parent = nil` alone does not.
4. **Threads that never end.** `while true do task.wait()` loops tied to a gone object keep it referenced; add an alive check or cancel with `task.cancel`.
5. **Per-frame closures stored in tables** that are never cleared.

## Example
```lua
--!strict
local Players = game:GetService("Players")

local sessions: {[Player]: {connections: {RBXScriptConnection}}} = {}

local function onPlayerAdded(player: Player)
	local conns: {RBXScriptConnection} = {}
	table.insert(conns, player.CharacterAdded:Connect(function(char)
		-- per-character setup
	end))
	sessions[player] = { connections = conns }
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do onPlayerAdded(p) end

Players.PlayerRemoving:Connect(function(player: Player)
	local s = sessions[player]
	if s then
		for _, c in s.connections do c:Disconnect() end
		sessions[player] = nil -- drop the strong reference
	end
end)
```

## Gotchas and best practices
- Debug by repeating an action (join, respawn, round restart) and watching [[Memory_Categories|LuaHeap]]; call `collectgarbage("collect")` in Studio testing to separate garbage from true leaks.
- Weak tables keyed by Instances can behave oddly; read [[Weak_Tables]] before relying on them.
- Reusing objects through [[Object_Pooling]] avoids both allocation churn and leak surface.
- Recursive signal subscriptions (connecting inside a handler without disconnecting) leak exponentially.
- Closures capture whole upvalues; see [[Closures_and_Upvalues]]. Nil large locals you no longer need in long-lived scopes.
- [[Signal_Libraries]] objects also hold connections; destroy them with their owner.

## Related
- [[Memory_Categories]] — where to see the growth
- [[Cleanup_Libraries]] — structured teardown
- [[Players_Service]] — PlayerRemoving is the main cleanup hook
- [[Weak_Tables]] — caches that do not retain
- [[Garbage_Collection]] — what keeps objects alive
