---
aliases: [RemoteFunction, InvokeServer]
tags:
  - roblox-dev
  - networking/remotes
type: api
last_updated: 2026-12-12
status: complete
---
# RemoteFunctions
> RemoteFunction gives request/response semantics across the network by yielding the caller until the other side returns.

Up: [[MOC_Networking_Security]]

## Overview
A RemoteFunction lets a client ask the server a question and wait for the answer (`InvokeServer`). It looks convenient, but it hides latency and failure modes, so many teams restrict it to client-to-server queries and use [[RemoteEvents]] for everything else. The server-to-client direction (`InvokeClient`) is something to avoid entirely.

## Key API
- `InvokeServer(...)` yields the calling thread until the server's `OnServerInvoke` callback returns; the returned values come back to the caller. The callback receives the `Player` first, like [[RemoteEvents]].
- Only one callback can be assigned per RemoteFunction, per side. Assigning twice overwrites.
- If the callback errors, the caller's `InvokeServer` throws; wrap it in `pcall` (see [[Error_Handling_pcall_xpcall]]).
- `InvokeClient(player, ...)` yields the server thread until a client replies. A malicious or lagging client may never return, or can leave and throw, so a server thread can hang indefinitely. This is why it is considered dangerous: a client can stall server logic simply by not answering.
- The same serialization limits as RemoteEvents apply to arguments and return values.

## Example
```lua
-- Server
local GetInventory = Instance.new("RemoteFunction")
GetInventory.Name = "GetInventory"
GetInventory.Parent = game:GetService("ReplicatedStorage")

GetInventory.OnServerInvoke = function(player: Player)
	-- return only data this player may see
	return { coins = 10 }
end

-- Client
local ok, result = pcall(function()
	return GetInventory:InvokeServer()
end)
if ok then print(result.coins) end
```

## Gotchas and best practices
- Never use `InvokeClient`; if you need a client answer, send a RemoteEvent and accept a reply event with a timeout and request id.
- Always `pcall` `InvokeServer` on the client and handle failure; the server callback may error or yield for long.
- Do not yield for long inside `OnServerInvoke`; the caller's thread is blocked, and players will see UI freeze if it is on a render path.
- Validate inputs exactly as for events: see [[Server_Validation]] and apply [[Rate_Limiting]], since each invoke costs a server thread.
- Return plain data only; return values go through the same serializer and drop metatables.
- For a unified request/response layer, see [[Remote_Architecture_Patterns]] and [[Promise_Library]].

## Related
- [[RemoteEvents]] — one-way default
- [[Remote_Architecture_Patterns]] — building request ids and timeouts on events
- [[Server_Validation]] — guard callbacks
- [[Rate_Limiting]] — limit invoke spam
- [[Promise_Library]] — wrapping invokes in promises
- [[Error_Handling_pcall_xpcall]] — handle failed invokes
- [[Task_Library]] — timeouts and spawning around yielding invokes
- [[Signals_and_Events]] — event-based alternative
- [[Server_Authority]] — why the server decides
