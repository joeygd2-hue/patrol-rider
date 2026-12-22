---
aliases: [MemoryStoreService, MemoryStore, MemoryStore Queues]
tags:
  - roblox-dev
  - systems/persistence
type: api
last_updated: 2026-12-12
status: complete
---
# MemoryStoreService
> MemoryStoreService is a fast, shared, in-memory store with mandatory expiry, ideal for cross-server state such as matchmaking queues, live leaderboards, and temporary locks.

Up: [[MOC_Game_Systems]]

## Overview
Unlike [[DataStoreService]], data in MemoryStore is ephemeral: every entry carries a TTL and disappears when it expires (maximum lifetime and size limits exist; check current docs). In exchange you get low latency and structures built for concurrent access from many servers. It is server-only and quotas scale with player count, so budget calls just as you would with DataStores.

## Key API
- **SortedMap** (`GetSortedMap(name)`): key to value with a sort key. `SetAsync(key, value, ttl, sortKey?)`, `GetAsync`, `UpdateAsync`, `GetRangeAsync(direction, count, lower?, upper?)`. Good for live ranked lists.
- **Queue** (`GetQueue(name, invisibilityTimeout?)`): `AddAsync(value, ttl, priority?)`, `ReadAsync(count, allOrNothing?, waitTimeout?)` returns `(items, id)`, then `RemoveAsync(id)` to confirm. Items not removed before the invisibility timeout reappear, giving at-least-once delivery.
- **HashMap** (`GetHashMap(name)`): simple key-value with `SetAsync`, `GetAsync`, atomic `UpdateAsync`, `RemoveAsync` and `ListItemsAsync` (no `IncrementAsync`; count with `UpdateAsync`).

## Example
```lua
local MemoryStoreService = game:GetService("MemoryStoreService")
local queue = MemoryStoreService:GetQueue("MatchQueue", 30)

local function enqueue(userId: number, mmr: number)
	pcall(function()
		queue:AddAsync({ userId = userId, mmr = mmr }, 120)
	end)
end

local function takeMatch(size: number)
	local ok, items, id = pcall(function()
		return queue:ReadAsync(size, true, 5) -- all-or-nothing, wait up to 5 s
	end)
	if ok and items then
		queue:RemoveAsync(id) -- confirm, otherwise items reappear after 30 s
		return items
	end
	return nil
end
```

## Gotchas and best practices
- Treat every operation as fallible: wrap in `pcall` and design for retry ([[Error_Handling_pcall_xpcall]]).
- Because queue delivery is at-least-once, make consumers idempotent; a crashed matcher will cause re-reads.
- It is not a database. Anything the player owns belongs in [[DataStoreService]]; MemoryStore holds state you can afford to lose.
- For pure notification (not state), [[MessagingService]] is lighter; combine both: write state to a map, announce with a message.
- Matchmaking flows are the main use ([[TeleportService_and_Matchmaking]], [[Round_and_Match_Systems]]); a temporary lock record is also a useful building block for [[Session_Locking]]-style claims on non-save resources.
- Sorted maps suit ephemeral leaderboards; for permanent ranks see [[OrderedDataStores_and_Leaderboards]].
- Use compact values; big tables burn the per-request size and memory quota ([[Custom_Serialization]] helps).

## Related
- [[DataStoreService]] — durable counterpart
- [[MessagingService]] — pub/sub signalling
- [[TeleportService_and_Matchmaking]] — queue consumers teleport matched players
- [[Round_and_Match_Systems]] — server-side match lifecycle
- [[OrderedDataStores_and_Leaderboards]] — permanent ranks
- [[Open_Cloud]] — inspect or seed MemoryStore from outside
