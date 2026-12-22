---
aliases: [Data Versioning, Save Migration, Schema Migration]
tags:
  - roblox-dev
  - systems/persistence
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Data Versioning and Migration
> Store a schema version inside every save, reconcile missing fields against defaults, and run ordered migration functions on load so old data never breaks new code.

Up: [[MOC_Game_Systems]]

## Overview
Player data outlives your code. A save written two years ago must still load after you rename a field, split a currency, or change an inventory layout. Two tools cover it: **reconcile** (fill in keys that did not exist when the save was written) and **migrate** (transform shapes that changed). Both run on the server right after a successful load from [[DataStoreService]], before any other system sees the data.

## How it works
- Keep a `schemaVersion` integer at the top of the record. New players start at the current version.
- Keep `migrations[n]` as a function taking version `n` data and returning version `n + 1` data. On load, loop while `data.schemaVersion < CURRENT`.
- Run reconcile last: recursively copy defaults for any missing key, without overwriting existing values and without touching arrays whose contents are player data.
- Migrations should be pure and idempotent-safe; never read other stores inside them.
- Save the migrated data back only through the normal save path, so the lock rules in [[Session_Locking]] still apply.

## Example
```lua
local CURRENT = 3
local DEFAULTS = { schemaVersion = CURRENT, coins = 0, gems = 0, inventory = {} }

local migrations: { [number]: (any) -> any } = {
	[1] = function(d) -- v1 -> v2: rename cash to coins
		d.coins = d.cash or 0
		d.cash = nil
		return d
	end,
	[2] = function(d) -- v2 -> v3: add gems
		d.gems = d.gems or 0
		return d
	end,
}

local function reconcile(data: any, defaults: any)
	for k, v in defaults do
		if data[k] == nil then
			data[k] = type(v) == "table" and table.clone(v) or v
		elseif type(v) == "table" and type(data[k]) == "table" and #v == 0 then
			reconcile(data[k], v)
		end
	end
end

local function upgrade(data: any)
	data.schemaVersion = data.schemaVersion or 1
	while data.schemaVersion < CURRENT do
		data = migrations[data.schemaVersion](data)
		data.schemaVersion += 1
	end
	reconcile(data, DEFAULTS)
	return data
end
```

## Gotchas and best practices
- Never edit a shipped migration; add a new one. Players sit at every old version.
- Version data, not store names, unless you intend a hard reset. Renaming a store orphans every save.
- Beware `table.clone` being shallow; deep-copy nested defaults, as the recursive call above does.
- Keep a backup copy before migrating very large changes ([[Data_Loss_Prevention]]).
- Test migrations with real saved samples via [[Testing_Frameworks]]; a migration bug corrupts the whole population.
- [[ProfileStore]] offers a template and reconcile helper, but you still own schema migration.
- Strictly type your data shape with [[Luau_Type_System]] exported types so reconcile gaps show up as type errors.

## Related
- [[DataStoreService]] — the storage being versioned
- [[Data_Loss_Prevention]] — backups before risky migrations
- [[ProfileStore]] — reconcile helpers
- [[Luau_Type_System]] — typing the schema
- [[Testing_Frameworks]] — migration unit tests
- [[Privacy_GDPR_and_Data_Deletion]] — schema changes and deletion obligations
