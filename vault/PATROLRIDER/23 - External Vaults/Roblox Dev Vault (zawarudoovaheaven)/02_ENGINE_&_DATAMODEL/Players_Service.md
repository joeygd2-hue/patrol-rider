---
aliases: [Players, Player Object, leaderstats]
tags:
  - roblox-dev
  - engine/players
type: api
last_updated: 2026-12-12
status: complete
---
# Players Service
> `Players` tracks every connected `Player`, fires join and leave events, and links each player to a character, a UserId and per-player containers such as PlayerGui and Backpack.

Up: [[MOC_Engine_DataModel]]

## Overview
Each connected user is a `Player` instance under `Players`. On the client, `Players.LocalPlayer` is the local one. A Player is not its character: the character is a Model that is created and destroyed repeatedly ([[Humanoid_and_Characters]]), while the Player persists for the whole session. Identity should be keyed on `Player.UserId`, never on `Name`, which can change.

## Key API
- **Events**: `PlayerAdded`, `PlayerRemoving`; on Player: `CharacterAdded`, `CharacterRemoving`, `CharacterAppearanceLoaded`.
- **Lookup**: `GetPlayers()`, `GetPlayerByUserId`, `GetPlayerFromCharacter`.
- **Fields**: `UserId`, `Name`, `DisplayName`, `Character`, `Team`, `MembershipType`, `AccountAge`.
- **Containers**: `PlayerGui`, `Backpack`, `PlayerScripts`.
- **Info**: `GetNameFromUserIdAsync`, `GetUserIdFromNameAsync`, `GetHumanoidDescriptionFromUserId` (yielding, can fail; wrap in `pcall`).
- **Leaderstats**: a Folder named `leaderstats` under the Player containing IntValue/StringValue children appears in the default leaderboard UI.

## Example
```lua
local Players = game:GetService("Players")

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = 0
	coins.Parent = stats
	stats.Parent = player -- parent last

	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Once(function() print(player.Name, "died") end)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do -- players who joined before this script ran
	task.spawn(onPlayer, p)
end

Players.PlayerRemoving:Connect(function(player)
	-- save data here; see Data_Loss_Prevention
end)
```

## Gotchas and best practices
- Always run the `GetPlayers()` loop alongside `PlayerAdded`; the script may start after players join.
- `PlayerRemoving` fires before the player leaves, but yielding work may be cut off at shutdown. Pair it with `game:BindToClose` ([[Data_Loss_Prevention]]).
- Clean per-player tables on `PlayerRemoving`, or they leak; see [[Memory_Leaks]].
- Only the server should write authoritative leaderstats. Client edits to a leaderstats value never replicate to the server ([[Replication_Engine]]).
- Respect [[Text_Filtering_TextService]] for any user-visible names or text shown to others.
- Persisting values is the job of [[DataStoreService]], not leaderstats objects.
- Teleport arrivals can fire `PlayerAdded` with join data ([[TeleportService_and_Matchmaking]]).

## Related
- [[Humanoid_and_Characters]] — characters spawned for players.
- [[Services_Overview]] — one of the core services.
- [[Replication_Engine]] — what a client can change.
- [[Data_Loss_Prevention]] — saving on leave.
- [[DataStoreService]] — where player data persists.
- [[Server_Authority]] — treat the player as an input device.
- [[Memory_Leaks]] — per-player cleanup.
- [[TeleportService_and_Matchmaking]] — cross-place joins.
