---
aliases: [DataStoreService, DataStores, Roblox DataStore]
tags:
  - roblox-dev
  - systems/persistence
type: api
last_updated: 2026-12-12
status: complete
---
# DataStoreService
> DataStoreService is Roblox's server-only key-value persistence layer, rate-limited per key and per server, and the foundation of all player saves.

Up: [[MOC_Game_Systems]]

## Overview
`DataStoreService:GetDataStore(name, scope?)` returns a store of JSON-like values addressed by string key. It is available on the server only and yields on every call. Each request type draws from a budget that scales with player count; exact numbers and size limits change, so check current docs and read `GetRequestBudgetForRequestType` at runtime rather than hardcoding them.

## Key API
- `GetAsync(key)` returns `(value, DataStoreKeyInfo)`; the key info carries `Version`, `CreatedTime`, `UpdatedTime`, `GetMetadata()` and `GetUserIds()`.
- `SetAsync(key, value, userIds?, options?)` overwrites blindly. Avoid it for anything another server could also write.
- `UpdateAsync(key, transform)` reads, runs your callback, and writes only if the key did not change in between; the callback may run several times and must be pure. Returning `nil` cancels the write.
- `IncrementAsync` is the atomic counter; `RemoveAsync` deletes while keeping a version history.
- `ListKeysAsync` and `ListVersionsAsync` enumerate keys and history, useful for GDPR cleanup (see [[Privacy_GDPR_and_Data_Deletion]]).
- Values must be serializable: no Instances, no mixed-key tables, no `nil` holes, no cyclic references, no NaN/inf.

## Example
```lua
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("PlayerData_v1")

local function withRetry<T...>(fn: () -> T..., attempts: number): (boolean, T...)
	local lastErr
	for i = 1, attempts do
		local results = table.pack(pcall(fn))
		if results[1] then
			return table.unpack(results, 1, results.n)
		end
		lastErr = results[2]
		task.wait(2 ^ i)
	end
	return false, lastErr
end

local ok, result = withRetry(function()
	return store:UpdateAsync(`Player_{userId}`, function(old)
		old = old or { coins = 0 }
		old.coins += 10
		return old
	end)
end, 4)
```

## Gotchas and best practices
- Always wrap calls in `pcall`; see [[Error_Handling_pcall_xpcall]]. Throttled calls queue and eventually fail.
- Key by `UserId`, never by name. Version the store name or the data ([[Data_Versioning_and_Migration]]).
- Do not save on every change. Autosave on a timer and on leave ([[Data_Loss_Prevention]]).
- Use `UpdateAsync` plus a lock for loads that must not be double-held ([[Session_Locking]]).
- Studio only touches real data when API access is enabled for the place; use a separate test place and store name.
- Prefer [[ProfileStore]] over hand-rolling lock and retry logic; [[ProfileService]] is the legacy equivalent.
- Cross-server messaging is not a store feature: use [[MessagingService]] or [[MemoryStoreService]].

## Related
- [[Data_Loss_Prevention]] — autosave, BindToClose, retries
- [[Session_Locking]] — exclusive ownership of a save
- [[OrderedDataStores_and_Leaderboards]] — sorted integer stores
- [[Economy_Exploit_Prevention]] — atomic transactions on saved currency
- [[Digest_DataStore_Best_Practices]] — community consensus
- [[Open_Cloud]] — external access to the same stores
