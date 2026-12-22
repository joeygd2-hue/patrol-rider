---
aliases: [RemoteEvent, FireServer]
tags:
  - roblox-dev
  - networking/remotes
type: api
last_updated: 2026-12-12
status: complete
---
# RemoteEvents
> RemoteEvent is the one-way, reliable, ordered message channel between client and server.

Up: [[MOC_Networking_Security]]

## Overview
A RemoteEvent carries fire-and-forget messages across the replication boundary: clients call `FireServer`, the server calls `FireClient` or `FireAllClients`. It is the default tool for client requests ("I pressed attack") and server notifications ("you earned a reward"). Everything the client sends is untrusted input, so each handler is an attack surface; see [[Server_Validation]] and [[Server_Authority]]. Instances live in [[Storage_Containers]] such as ReplicatedStorage so both sides can find them.

## Key API
- `RemoteEvent:FireServer(...)` runs `OnServerEvent(player, ...)`; the engine prepends the real `Player`, which the client cannot forge.
- `FireClient(player, ...)` and `FireAllClients(...)` run `OnClientEvent(...)` on clients. There is no client-to-client path.
- Delivery is reliable and ordered per remote, but ordering between different remotes is not guaranteed relative to each other.
- Arguments are copied (serialized). Functions, threads and most userdata cannot be sent. Table metatables are dropped, mixed array/dictionary tables are mangled, and non-string/number keys are lost or converted. Instances only arrive if the receiver can see them (for example, not if streamed out or server-only), otherwise they arrive as `nil`.
- Handlers run on the receiving side's [[Signals_and_Events]] machinery; a slow handler delays only its own thread. See [[Replication_Engine]] for how traffic is queued.

## Example
```lua
-- Server
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local Attack = Remotes:WaitForChild("Attack") :: RemoteEvent

Attack.OnServerEvent:Connect(function(player: Player, targetId: unknown)
	if typeof(targetId) ~= "number" or targetId % 1 ~= 0 then return end
	-- look up the target by id on the server; never trust a client-sent Instance
end)

-- Client
Attack:FireServer(42)
```

## Gotchas and best practices
- Always validate argument count, types and ranges in `OnServerEvent`; a client can send anything, including NaN or huge tables.
- Do not accept a client-sent price, damage, or `Player` object as authority; derive these from server state.
- Never fire `FireAllClients` per frame for cosmetic data; budget with [[Network_Bandwidth_Budget]] or use [[UnreliableRemoteEvent]].
- Create remotes on the server at startup (or ship them in the place file) so clients can `WaitForChild` them; avoid naming remotes after what they do for the exploiter, e.g. `GiveMoney`.
- Throttle per player; see [[Rate_Limiting]].
- Many small remotes cost little; thousands of unique ones do not. Consider [[Remote_Architecture_Patterns]] for multiplexing.

## Related
- [[RemoteFunctions]] — request/response variant and its yielding risks
- [[UnreliableRemoteEvent]] — droppable, unordered sibling for high-rate data
- [[Server_Validation]] — how to guard every handler
- [[Rate_Limiting]] — stop remote spam
- [[Remote_Architecture_Patterns]] — organizing many remotes
- [[Networking_Libraries]] — typed, buffer-based replacements
