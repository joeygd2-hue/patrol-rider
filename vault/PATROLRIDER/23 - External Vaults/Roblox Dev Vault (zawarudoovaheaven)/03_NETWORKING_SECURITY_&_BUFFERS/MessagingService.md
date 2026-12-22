---
aliases: [Cross-Server Messaging, PublishAsync]
tags:
  - roblox-dev
  - networking/messaging
type: api
last_updated: 2026-12-12
status: complete
---
# MessagingService
> MessagingService is a best-effort publish/subscribe channel between servers of the same experience.

Up: [[MOC_Networking_Security]]

## Overview
Use it for global announcements, cross-server events, live config nudges and admin tools. It is not storage and not a reliable queue: messages go only to currently running servers that are subscribed. For durable shared state use [[DataStoreService]]; for ephemeral shared data with expiry use [[MemoryStoreService]]. Matchmaking flows often combine it with [[TeleportService_and_Matchmaking]].

## Key API
- `MessagingService:SubscribeAsync(topic, callback)` returns a connection; callback receives a table with `Data` and `Sent`. 
- `MessagingService:PublishAsync(topic, message)` delivers to all subscribed servers, including the publisher's own.
- Messages are strings/serializable values with a small size cap (about 1 KB; check current docs). Topic names have length limits too.
- Limits are per-universe and per-server and scale with player count; excess calls throw errors. Check current docs for exact numbers.
- Delivery is best-effort: no ordering guarantee, no persistence, no acknowledgement. Servers that start later will not get past messages.
- Calls can fail, so wrap them in `pcall` and retry sparingly ([[Error_Handling_pcall_xpcall]]).

## Example
```lua
--!strict
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")

local TOPIC = "GlobalAnnounce"

local ok, conn = pcall(function()
	return MessagingService:SubscribeAsync(TOPIC, function(msg)
		local text = msg.Data
		if typeof(text) ~= "string" or #text > 200 then return end
		print("[Announce]", text) -- filter before showing to players
	end)
end)

local function announce(text: string)
	local success, err = pcall(MessagingService.PublishAsync, MessagingService, TOPIC, text)
	if not success then warn(err) end
end
```

## Gotchas and best practices
- Treat message contents as untrusted; a compromised server can publish anything, so validate and authorize commands (do not run privileged actions based on an unsigned message).
- Never use it for currency transfers without a durable ledger and idempotency; combine with DataStores ([[Economy_Exploit_Prevention]]).
- Disconnect subscriptions you no longer need to avoid leaks ([[Memory_Leaks]]).
- Batch frequent updates; don't publish per frame.
- Studio testing can behave differently from live servers; test on a published test place.
- Text sent to players still needs [[Text_Filtering_TextService]].

## Related
- [[MemoryStoreService]] — ephemeral shared state
- [[DataStoreService]] — durable state
- [[TeleportService_and_Matchmaking]] — server discovery
- [[Text_Filtering_TextService]] — announcement text
- [[Economy_Exploit_Prevention]] — do not move money by message
- [[Memory_Leaks]] — unsubscribe
- [[Error_Handling_pcall_xpcall]] — handle quota errors
