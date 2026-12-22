---
aliases: [Session Locking, Data Locking, Anti-Dupe Lock]
tags:
  - roblox-dev
  - systems/persistence
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Session Locking
> Session locking guarantees that only one server holds a player's save at a time, which prevents item duplication when a player hops servers faster than a save lands.

Up: [[MOC_Game_Systems]]

## Overview
The classic dupe: a player leaves server A, joins server B, and B loads the old save before A has written the latest one. Both servers then save, and whichever writes last wins, or worse, the player trades items on one and keeps them on the other. A session lock stores an owner id (usually `game.JobId`) and a timestamp inside the saved record; a server must claim the lock inside an atomic [[DataStoreService]] `UpdateAsync` before it treats the data as loaded.

## How it works
1. On join, call `UpdateAsync`. If the record has no lock, or the lock is older than a timeout, or it is already ours, write `{ jobId, time }` and return success.
2. If a live foreign lock exists, do not write. Wait and retry for a bounded time, optionally ask the owning server to release early via [[MessagingService]], then kick the player with a clear message if it never frees.
3. While held, refresh the lock timestamp during every autosave so a healthy server never looks stale.
4. On leave or in `BindToClose`, save the data and clear the lock in the same `UpdateAsync` call.
5. A crashed server never releases, so the lock needs a timeout comfortably longer than the autosave interval (many libraries use several minutes; tune it).

## Example
```lua
local LOCK_TIMEOUT = 30 * 60 -- seconds; must exceed autosave interval

local function claim(store: DataStore, key: string): (boolean, any)
	local claimed = false
	local data = store:UpdateAsync(key, function(old)
		old = old or { data = {}, lock = nil }
		local lock = old.lock
		local stale = lock and (os.time() - lock.time) > LOCK_TIMEOUT
		if lock == nil or stale or lock.jobId == game.JobId then
			old.lock = { jobId = game.JobId, time = os.time() }
			claimed = true
			return old
		end
		return nil -- foreign live lock: cancel the write
	end)
	return claimed, data
end
```

## Gotchas and best practices
- `os.time()` comparisons across servers assume roughly synced clocks; it is fine at minute granularity.
- Release the lock only if you still own it; a late write from a timed-out server must not clobber the new owner.
- Never let a player play on a failed load. Kick, or run in a read-only "safe mode" that does not save ([[Data_Loss_Prevention]]).
- Teleports within your own experience hit this race constantly; see [[TeleportService_and_Matchmaking]].
- Do not hand-roll this unless you must. [[ProfileStore]] implements it with tested edge cases; [[ProfileService]] is the legacy version.
- Locks protect saves, not trades. Trading still needs atomic transactions ([[Economy_Exploit_Prevention]]).
- Handle `Players.PlayerRemoving` before the claim finishes: cancel and release.

## Related
- [[DataStoreService]] — UpdateAsync is the atomic primitive
- [[Data_Loss_Prevention]] — the release-on-close half
- [[ProfileStore]] — ready-made locking
- [[MessagingService]] — session-release requests across servers
- [[Digest_DataStore_Best_Practices]] — community view
- [[Exploit_Taxonomy]] — dupes as an exploit class
