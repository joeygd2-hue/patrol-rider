---
aliases: [ProfileStore, Profile Store, ProfileService successor]
tags:
  - roblox-dev
  - framework/data
type: framework
last_updated: 2026-12-12
status: complete
---
# ProfileStore
> ProfileStore is the successor to [[ProfileService]]: a smaller, modernised session-locking wrapper over DataStores that keeps one active server per player profile.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Created by the same author as ProfileService, ProfileStore keeps the model (in-memory `Data` table, auto-save, session lock, reconcile) but simplifies the API into a single module with consistent naming, built-in handling of the lock loading flow, and options for starting sessions and ending them. It also offers a way to view data without taking a lock (read-only), which was awkward before. Check the module's current documentation for exact signatures, since they are the part most likely to have changed.

## How it works
- `ProfileStore.New(name, template)` creates a store for a DataStore name and template table of default values.
- `store:StartSessionAsync(key, params)` loads the profile and acquires the session lock. If another server holds the lock, ProfileStore asks it to release and waits, then retries; the optional `Cancel` callback in params decides when to give up.
- `profile:Reconcile()` merges template defaults into saved data ([[Data_Versioning_and_Migration]] covers real migrations beyond additive fields).
- `profile.OnSessionEnd:Connect(fn)` signals the lock was lost; stop using the data and remove the player ([[Signals_and_Events]]).
- `profile:EndSession()` saves and releases. Auto-saves run periodically in the background.
- `store:GetAsync(key)` fetches a read-only copy (for example for admin tools or leaderboards sourced from other players' data).
- Mock stores (`store.Mock`) let you test in Studio without hitting live DataStores.

## Example
```lua
local Players = game:GetService("Players")
local ProfileStore = require(game.ServerScriptService.ProfileStore)

local DEFAULT = { Coins = 0, Level = 1 }
local store = ProfileStore.New("PlayerStore", DEFAULT)
local active: { [Player]: typeof(store:StartSessionAsync("x"))? } = {}

Players.PlayerAdded:Connect(function(player: Player)
	local profile = store:StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("Could not load data, please rejoin")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		active[player] = nil
		player:Kick("Session ended")
	end)
	active[player] = profile
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local profile = active[player]
	if profile then profile:EndSession() end
end)
```
Verify method names against the current module before copying.

## Gotchas and best practices
- Do all currency, inventory and purchase changes on the server against `profile.Data` ([[Server_Authority]]).
- Treat a failed load as fatal for that player; never let them play with default data and overwrite the save.
- Shutdowns: ProfileStore already hooks `BindToClose` to end sessions and flush saves; do not add a second save path that races it, and check current docs for its shutdown behaviour.
- Migration from ProfileService: key names and template format carry over; change calls rather than data. Test on copies first ([[Data_Loss_Prevention]]).
- It lives in server-only package space ([[Wally]] server realm).

## Related
- [[ProfileService]] — the legacy predecessor.
- [[Session_Locking]] — core concept.
- [[DataStoreService]] — underlying persistence.
- [[Data_Versioning_and_Migration]] — migrating schemas.
- [[Digest_DataStore_Best_Practices]] — community consensus on data safety.
