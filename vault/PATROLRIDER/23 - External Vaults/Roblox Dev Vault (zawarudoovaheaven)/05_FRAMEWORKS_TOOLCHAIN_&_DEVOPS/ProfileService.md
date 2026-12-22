---
aliases: [ProfileService, Profile Service, LoleriS ProfileService]
tags:
  - roblox-dev
  - framework/data
type: framework
last_updated: 2026-12-12
status: complete
---
# ProfileService
> ProfileService is the legacy session-locked DataStore wrapper by loleris that became the community standard for player data; new projects should use its successor, ProfileStore.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Raw [[DataStoreService]] calls give you no protection against two servers editing one player's data at once. ProfileService added **session locking** ([[Session_Locking]]): a profile can be active on only one server, and loading it while another server holds the lock makes that server release it first. It also handles auto-save, retries, template reconciliation and release on leave. It is now superseded by [[ProfileStore]], which keeps the same model with a smaller, modernised API. Existing games using ProfileService still work; migration is optional but advisable.

## How it works
- `ProfileService.GetProfileStore(name, template)` returns a store; `store:LoadProfileAsync(key, notReleasedHandler)` returns a profile or nil.
- `notReleasedHandler` returns `"Repeat"`, `"Cancel"`, `"ForceLoad"` or `"Steal"`, deciding what to do when another server still holds the session. The default is to repeat a few times, which usually works as the other server releases on leave.
- `profile:Reconcile()` fills in missing keys from the template, so adding new fields needs no migration of old saves ([[Data_Versioning_and_Migration]]).
- `profile:ListenToRelease(fn)` fires when the lock is lost; kick the player and stop using the data. `profile:AddUserId` associates a user ID for GDPR-style deletion requests ([[Privacy_GDPR_and_Data_Deletion]]).
- `profile.Data` is a plain table you mutate in memory; saves happen automatically about every 30 seconds and on release.

## Example
```lua
local Players = game:GetService("Players")
local ProfileService = require(game.ServerScriptService.ProfileService)

local template = { Coins = 0, Inventory = {} }
local store = ProfileService.GetProfileStore("PlayerData", template)
local profiles: { [Player]: any } = {}

Players.PlayerAdded:Connect(function(player)
	local profile = store:LoadProfileAsync("Player_" .. player.UserId, "ForceLoad")
	if not profile then
		player:Kick("Data could not be loaded")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile:ListenToRelease(function()
		profiles[player] = nil
		player:Kick("Data session ended")
	end)
	if player.Parent == Players then
		profiles[player] = profile
	else
		profile:Release()
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local profile = profiles[player]
	if profile then profile:Release() end
end)
```

## Gotchas and best practices
- Legacy: no new features are expected; follow [[ProfileStore]] for new work and check its migration guidance.
- Always check the player is still in the game after the yielding load, and release if not.
- Never store Instances or non-serializable values in `profile.Data`; see [[Data_Loss_Prevention]].
- Do not use `ForceLoad` as a default without understanding the rollback risk if the other server is slow to save.
- Grant purchases through [[ProcessReceipt_Handling]] and write the result into the profile before returning granted.

## Related
- [[ProfileStore]] — the successor.
- [[Session_Locking]] — the concept explained generically.
- [[DataStoreService]] — what it wraps.
- [[Data_Loss_Prevention]] — safe data practices.
- [[ProcessReceipt_Handling]] — receipts that write to profiles.
