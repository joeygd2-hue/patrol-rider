---
aliases: [GDPR, Data Deletion, Right to Erasure, Privacy]
tags:
  - roblox-dev
  - compliance/privacy
type: concept
last_updated: 2026-12-12
status: complete
---
# Privacy, GDPR and Data Deletion
> If you store data about players, you may need to honor erasure requests, minimize what you collect, and be able to find and delete everything keyed to a user.

Up: [[MOC_Monetization_Compliance]]

## Overview
Privacy laws such as the GDPR give people rights over their personal data, including erasure. Roblox provides a process through which creators are notified of user data deletion requests and are expected to delete the data they store for that user. The exact mechanism (notification channels, deadlines, tooling) is defined by Roblox and changes, and this note is not legal advice; check current docs and consult counsel for your situation. Your obligations also include data minimization: do not collect what you do not need.

## How it works
- **Inventory your data**: list every store that holds user-linked data ([[DataStoreService]], [[OrderedDataStores_and_Leaderboards]], [[MemoryStoreService]], external databases via [[HttpService_and_External_APIs]], analytics events [[AnalyticsService]]).
- **Key by UserId**: consistent keys (`"Player_" .. userId`) make deletion a single known operation. DataStore keys with other prefixes or versions must be enumerable too.
- **Deletion**: `DataStore:RemoveAsync(key)` removes the current value; versioned data may keep older versions retrievable until they expire, so check current docs for the exact semantics and use the platform's user-data deletion endpoint if provided ([[Open_Cloud]] describes the REST side).
- **Ordered stores and leaderboards**: remove entries for the user as well, and refresh cached boards.
- **External services**: delete from your own databases; propagate to backups on a schedule.
- **Minimization**: avoid storing names, free text, or anything beyond gameplay needs; do not store sensitive data in attributes or logs.

## Example
```lua
local DataStoreService = game:GetService("DataStoreService")

local profileStore = DataStoreService:GetDataStore("PlayerData")
local boardStore = DataStoreService:GetOrderedDataStore("Wins")

local function eraseUser(userId: number): boolean
	local key = "Player_" .. tostring(userId)
	local ok1, err1 = pcall(function()
		profileStore:RemoveAsync(key)
	end)
	local ok2, err2 = pcall(function()
		boardStore:RemoveAsync(key)
	end)
	if not ok1 then warn("profile erase failed", err1) end
	if not ok2 then warn("board erase failed", err2) end
	return ok1 and ok2
end
```

## Gotchas and best practices
- Run erasure from a trusted server or tool; make it idempotent and retry on failure ([[Error_Handling_pcall_xpcall]], [[Data_Loss_Prevention]]).
- Do not let a deleted user's data be re-created by a stale session; coordinate with [[Session_Locking]].
- Log that a deletion happened, but not the deleted content.
- Never put personal info in public places (badges, leaderboards, chat) beyond what the platform shows ([[Text_Filtering_TextService]]).
- Children's data has stricter rules; see [[Content_Maturity_and_Guidelines]].
- Keep secrets out of scripts ([[Secrets_Store]]).

## Related
- [[DataStoreService]] — main storage to purge
- [[Session_Locking]] — avoid resurrecting data
- [[Open_Cloud]] — REST access for tooling
- [[AnalyticsService]] — event data minimization
- [[Content_Maturity_and_Guidelines]] — related compliance
