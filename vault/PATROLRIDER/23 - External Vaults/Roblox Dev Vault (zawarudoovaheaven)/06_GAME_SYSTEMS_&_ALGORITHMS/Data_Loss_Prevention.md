---
aliases: [Data Loss Prevention, Safe Saving, DataStore Reliability]
tags:
  - roblox-dev
  - systems/persistence
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Data Loss Prevention
> Saves fail in production, so combine retries, periodic autosave, a shutdown flush, and a refusal to ever overwrite real data with nil or an unloaded default.

Up: [[MOC_Game_Systems]]

## Overview
Almost every catastrophic "my progress is gone" report traces to one of four mistakes: saving defaults over a failed load, not saving on server shutdown, ignoring `pcall` failures, or hitting rate limits with save spam. The defensive pattern is cheap and worth building before any gameplay.

## How it works
- **Load gate.** Track `loaded[player] = true` only after a successful, validated load. Saves for a player not in that set are dropped. If loading fails after retries, kick the player or run in a no-save mode; never substitute fresh defaults silently.
- **Retries.** Wrap [[DataStoreService]] calls in `pcall` with exponential backoff and a cap ([[Error_Handling_pcall_xpcall]]). Distinguish throttling from hard errors by the message and budget.
- **Autosave.** Save each player on an interval (minutes, staggered so you do not burst the budget), and after high-value events such as purchases.
- **Leave save.** Save in `Players.PlayerRemoving`.
- **Shutdown flush.** `game:BindToClose` fires with a short grace window. Save all remaining players in parallel with `task.spawn`, wait on a counter, and do not exceed the window (check current docs for its length). In Studio, `BindToClose` behaves differently, so test in a live server.
- **Backups.** Keep a rolling previous copy (a second key, or use version history through `ListVersionsAsync`) so a bad write can be rolled back.

## Example
```lua
local Players = game:GetService("Players")
local loaded: { [Player]: boolean } = {}

local function savePlayer(player: Player): boolean
	if not loaded[player] then return false end
	local ok, err = pcall(function()
		saveStore:UpdateAsync(`Player_{player.UserId}`, function() return profileFor(player) end)
	end)
	if not ok then warn("save failed", player.UserId, err) end
	return ok
end

game:BindToClose(function()
	local pending = #Players:GetPlayers()
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			savePlayer(p)
			pending -= 1
		end)
	end
	while pending > 0 do task.wait() end
end)
```

## Gotchas and best practices
- Never save `nil` or an empty table over a record; validate shape first ([[Data_Versioning_and_Migration]]).
- Coalesce writes per key; two saves in flight for one key just burn budget.
- Pair with [[Session_Locking]] so a slow shutdown save cannot overwrite a newer session.
- Log failures with player id to analytics ([[AnalyticsService]]) so you notice a problem before players do.
- Do not trust Studio results for shutdown timing; teleports and server crashes behave differently live ([[TeleportService_and_Matchmaking]]).
- Libraries such as [[ProfileStore]] bake most of this in.

## Related
- [[DataStoreService]] — budgets and calls
- [[Session_Locking]] — prevents stale overwrites
- [[ProfileStore]] — packaged implementation
- [[Error_Handling_pcall_xpcall]] — retry foundation
- [[AnalyticsService]] — monitoring save failures
- [[Digest_DataStore_Best_Practices]] — community consensus
