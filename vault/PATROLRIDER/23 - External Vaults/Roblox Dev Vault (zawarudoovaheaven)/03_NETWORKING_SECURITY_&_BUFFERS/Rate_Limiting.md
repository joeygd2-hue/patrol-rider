---
aliases: [Token Bucket, Remote Throttling]
tags:
  - roblox-dev
  - security/validation
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Rate Limiting
> Throttle how often each player may invoke each remote using a token bucket, with escalating responses for persistent offenders.

Up: [[MOC_Networking_Security]]

## Overview
Even valid requests become attacks at high volume: spamming a purchase remote, flooding chat, or forcing expensive server work. Rate limiting caps request frequency per player per remote, protecting server CPU and your [[Network_Bandwidth_Budget]]. It runs alongside [[Server_Validation]] and feeds [[Anti_Cheat_Architecture]].

## Pattern
- **Token bucket:** each (player, remote) has a bucket with capacity `burst` that refills at `rate` tokens per second. Each request spends one token; no tokens means drop. This allows short legitimate bursts but limits sustained rate.
- **Cost per action:** expensive remotes spend more tokens, or use a lower rate.
- **Cooldowns:** gameplay cooldowns ([[Cooldowns_and_Abilities]]) are separate from anti-spam limits; enforce both on the server.
- **Escalation:** count violations; log first, drop next, then kick (`player:Kick(reason)`) past a high threshold. Prefer flagging for review over auto-bans because lag spikes can deliver bursts.
- **Cleanup:** remove buckets on `Players.PlayerRemoving` ([[Players_Service]]) to avoid leaks ([[Memory_Leaks]]).
- Use `os.clock()` for monotonic time; avoid wall-clock `os.time`.

## Example
```lua
--!strict
local Players = game:GetService("Players")

type Bucket = { tokens: number, last: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

local function allow(player: Player, key: string, rate: number, burst: number): boolean
	local per = buckets[player]
	if not per then per = {}; buckets[player] = per end
	local now = os.clock()
	local b = per[key]
	if not b then b = { tokens = burst, last = now }; per[key] = b end
	b.tokens = math.min(burst, b.tokens + (now - b.last) * rate)
	b.last = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)
```

## Gotchas and best practices
- Call the limiter first in the handler, before validation work.
- Pick limits from legitimate peak behavior (for example a rapid clicker), plus headroom.
- Rate limit client-side too to be polite, but never rely on it.
- Do not kick on a single violation; network jitter delivers bursts.
- Per-player limits do not stop a mass attack by many accounts; also watch aggregate load.
- Return nothing on limited calls so attackers learn little.

## Related
- [[Server_Validation]] — companion gate
- [[Anti_Cheat_Architecture]] — consumes violation flags
- [[Exploit_Taxonomy]] — remote spam class
- [[Players_Service]] — PlayerRemoving cleanup
- [[Memory_Leaks]] — avoid leaking buckets
- [[Cooldowns_and_Abilities]] — gameplay cooldowns
- [[RemoteEvents]] — what is being limited
- [[Network_Bandwidth_Budget]] — traffic caps
