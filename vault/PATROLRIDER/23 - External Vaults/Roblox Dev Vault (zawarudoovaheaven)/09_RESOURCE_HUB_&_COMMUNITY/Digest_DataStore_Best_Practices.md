---
aliases: [Digest DataStore Best Practices, DataStore Community Consensus]
tags:
  - roblox-dev
  - community/digests
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Digest: DataStore Best Practices
> The community's settled advice for saving player data without losing or duplicating it.

Up: [[MOC_Resource_Hub]]

Synthesized community consensus, not quotes from any thread. Limits and budgets change; check current docs.

## Overview
Years of forum discussion converge on a few rules. Data bugs are the most damaging bugs in a live game because they destroy player trust, and they are usually caused by missing session locking, unsafe retries, or saving bad data over good.

## How it works
- **Wrap every DataStore call in `pcall`** and retry with backoff; requests fail routinely. See [[Error_Handling_pcall_xpcall]] and [[DataStoreService]].
- **Use `UpdateAsync`** for read-modify-write, not `GetAsync` followed by `SetAsync`, which races across servers.
- **Session locking** prevents two servers from holding one player's data, the root cause of item duplication. Prefer a battle-tested wrapper: [[ProfileStore]] (or legacy [[ProfileService]]). Mechanics in [[Session_Locking]].
- **Never save when load failed.** Mark the profile as "not loaded" and kick the player rather than letting defaults overwrite their real data. See [[Data_Loss_Prevention]].
- **Save on leave, on `BindToClose`, and periodically** (autosave every few minutes with jitter), within request budgets.
- **Keep one key per player** with a versioned schema and reconcile defaults; see [[Data_Versioning_and_Migration]].
- **Store small, compact data**; avoid serializing Instances and watch value size limits.
- **Keep leaderboards separate**: use [[OrderedDataStores_and_Leaderboards]] and update on a cadence, not each change.
- **Cache in memory**; read the store at join, not per action.
- **Game-wide state** needing speed belongs in [[MemoryStoreService]], not DataStore.
- **Honor deletion requests**; see [[Privacy_GDPR_and_Data_Deletion]].

## Example
Safe update pattern with retries:
```lua
--!strict
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("PlayerData")

local function updateWithRetry(key: string, transform: (any) -> any, attempts: number): (boolean, any)
	for i = 1, attempts do
		local ok, result = pcall(store.UpdateAsync, store, key, transform)
		if ok then return true, result end
		task.wait(2 ^ i)
	end
	return false, nil
end
```

## Gotchas and best practices
- Test shutdown and rejoin flows (teleport away and back quickly): they are where dupes occur.
- Studio access to live DataStores can corrupt real data; use a separate test place and keys.
- Log failures and alert on spikes.
- Never trust the client for what gets saved; see [[Server_Authority]].
- Purchases need idempotent grants; see ProcessReceipt Handling.

## Related
- [[Economy_Exploit_Prevention]] — protecting what you store
- [[Digest_Network_Optimization]] — sibling digest on traffic
- [[Community_Modules_Index]] — data module landscape
