---
aliases: [TeleportService, Matchmaking, Reserved Servers]
tags:
  - roblox-dev
  - systems/matchmaking
type: api
last_updated: 2026-12-12
status: complete
---
# TeleportService and Matchmaking
> TeleportService moves players between places and servers, and combined with reserved servers and shared queues it forms the backbone of lobbies, parties, and matchmaking.

Up: [[MOC_Game_Systems]]

## Overview
Matchmaking splits into three problems: **grouping** players (queue, party, skill), **provisioning** a server for them, and **moving** them there. [[MemoryStoreService]] queues handle grouping across servers, `ReserveServer` provisions a private instance, and `TeleportAsync` moves the group. Details and limits change, so check current docs for per-call player caps and data size limits.

## Key API
- `TeleportService:TeleportAsync(placeId, players, teleportOptions?)` yields and teleports a batch together. It returns a `TeleportAsyncResult` and errors if it fails, so wrap it in `pcall`.
- `TeleportOptions`: `ShouldReserveServer`, `ReservedServerAccessCode`, `ServerInstanceId`, and `SetTeleportData(table)`.
- `TeleportService:ReserveServer(placeId)` returns `(accessCode, privateServerId)` for a private instance.
- Read arrival data with `player:GetJoinData().TeleportData`, or `TeleportService:GetLocalPlayerTeleportData()` on the client.
- `TeleportInitFailed` fires on the client when a teleport fails; the server should also handle failures and retry or return players to the lobby.

## Example
```lua
local TeleportService = game:GetService("TeleportService")
local MATCH_PLACE_ID = 123456789 -- your match place

local function startMatch(players: { Player }, mode: string)
	local ok, code = pcall(TeleportService.ReserveServer, TeleportService, MATCH_PLACE_ID)
	if not ok then return end

	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	options:SetTeleportData({ mode = mode, matchId = game:GetService("HttpService"):GenerateGUID(false) })

	local success, err = pcall(TeleportService.TeleportAsync, TeleportService, MATCH_PLACE_ID, players, options)
	if not success then
		warn("teleport failed", err) -- retry with backoff or return players to lobby
	end
end
```

## Gotchas and best practices
- Teleport data is client-readable context, not trusted state; do not put authority-bearing values in it, and re-verify on arrival ([[Server_Authority]], [[Server_Validation]]).
- Save player data before you teleport and respect [[Session_Locking]]; the destination loads while the source may still be writing ([[Data_Loss_Prevention]]).
- Parties: teleport the whole group in one `TeleportAsync` so they land together; solo teleports can scatter them across servers.
- Queue flow: players write tickets to a [[MemoryStoreService]] queue, a matcher loop forms groups, then reserves and teleports. Notify other servers with [[MessagingService]] if needed.
- Reserved servers do not appear in the public server list and persist only while occupied or recently used.
- Show a loading UI and handle failure states; teleports fail more often than devs expect ([[Responsive_and_Mobile_UI]]).
- Round-based matches inside a single server need no teleport ([[Round_and_Match_Systems]]).

## Related
- [[MemoryStoreService]] — queues and tickets
- [[MessagingService]] — cross-server signals
- [[Round_and_Match_Systems]] — in-match loop
- [[Session_Locking]] — safe handoff of data
- [[Server_Validation]] — never trust teleport data
- [[Players_Service]] — GetJoinData and player lifecycle
