---
aliases: [OrderedDataStore, Global Leaderboards, Leaderboard Design]
tags:
  - roblox-dev
  - systems/persistence
type: api
last_updated: 2026-12-12
status: complete
---
# OrderedDataStores and Leaderboards
> An OrderedDataStore holds integer values sortable by rank, which is what you need for global leaderboards, but it must be read on a cadence and cached, never queried per player.

Up: [[MOC_Game_Systems]]

## Overview
`DataStoreService:GetOrderedDataStore(name)` behaves like a normal store ([[DataStoreService]]) except values must be non-negative integers and no metadata or `userIds` are supported. Its extra method is `GetSortedAsync(ascending, pageSize, minValue?, maxValue?)`, which returns a `DataStorePages` object. Use it for rank, not as your source of truth: keep the real save in a regular store and mirror a single score here.

## Key API
- `SetAsync(key, score)` and `UpdateAsync` write a score; `IncrementAsync` works for counters.
- `GetSortedAsync(false, 100)` returns the top 100 descending. `pages:GetCurrentPage()` yields entries of `{ key, value }`; `AdvanceToNextPageAsync()` moves on.
- Scores are integers, so store fixed-point (multiply times by 1000) or pack fields; decimals will not round-trip.
- A missing key reads as nil; `RemoveAsync` removes a player from the board.

## Example
```lua
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local board = DataStoreService:GetOrderedDataStore("Wins_v1")

local cache: { { name: string, wins: number } } = {}

local function refresh()
	local ok, pages = pcall(function() return board:GetSortedAsync(false, 50) end)
	if not ok then return end
	local rows = {}
	for rank, entry in pages:GetCurrentPage() do
		local userId = tonumber(entry.key)
		local nameOk, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		rows[rank] = { name = nameOk and name or "?", wins = entry.value }
	end
	cache = rows
end

task.spawn(function()
	while true do
		refresh()
		task.wait(120)
	end
end)
```

## Gotchas and best practices
- Refresh on a timer (a minute or more) and serve every client from a server-side cache; never call `GetSortedAsync` per join.
- Resolve names once and cache; `GetNameFromUserIdAsync` is also throttled. Prefer storing a display name snapshot server-side.
- Write scores sparingly: on round end or on a timer, not per kill ([[Data_Loss_Prevention]] covers budgets).
- Show clients through a UI, and keep exploit-sensitive scores server-written ([[Server_Authority]]). A leaderboard fed by client values invites fake entries ([[Exploit_Taxonomy]]).
- For resettable seasons, put the season number in the store name.
- For fast-changing or per-server boards, [[MemoryStoreService]] sorted maps fit better and expire automatically.
- Displaying ranks in-world uses [[BillboardGui_and_SurfaceGui]].

## Related
- [[DataStoreService]] — the base store API
- [[MemoryStoreService]] — real-time and seasonal boards
- [[Server_Authority]] — who may write scores
- [[BillboardGui_and_SurfaceGui]] — in-world leaderboard display
- [[Players_Service]] — name and avatar lookups
- [[Frame_Budgeting]] — spreading rank-list UI updates
