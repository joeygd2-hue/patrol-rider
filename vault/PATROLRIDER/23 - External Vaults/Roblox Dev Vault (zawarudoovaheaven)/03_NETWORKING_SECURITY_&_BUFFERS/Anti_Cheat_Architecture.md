---
aliases: [Anti-Cheat Layers, Exploit Detection]
tags:
  - roblox-dev
  - security/anti-cheat
type: architecture
last_updated: 2026-12-12
status: complete
---
# Anti Cheat Architecture
> Defend in layers: design out the exploit, validate on the server, detect anomalies, then respond proportionally.

Up: [[MOC_Networking_Security]]

## Overview
No client-side anti-cheat survives an attacker who controls the client, so Roblox anti-cheat is mostly about server design and server-side detection. The best defense is making the exploit impossible ([[Server_Authority]]); detection catches what slips through. Know the threats in [[Exploit_Taxonomy]]. Roblox also operates platform-level protections; check current docs for what the engine provides.

## How it works
1. **Prevent:** authoritative design, [[Server_Validation]], [[Rate_Limiting]]. Cheats that can't change server state don't matter.
2. **Detect:** server-side signals: impossible speed or teleports ([[Movement_Sanity_Checks]]), currency growth beyond the maximum earn rate, actions faster than cooldowns, remote calls from impossible states, repeated validation failures.
3. **Score, don't convict:** accumulate flags per player with weights and decay. A single anomaly is probably lag; ten in a minute is not.
4. **Respond proportionally:** silently correct state (reset position), then disable the offending feature, then kick, then ban via the Roblox ban API (`Players:BanAsync`, check current docs) for confirmed cases. Prefer shadow-limiting over instant visible reactions that teach attackers your thresholds.
5. **Review:** log context (player id, place version, flagged values) to analytics ([[AnalyticsService]]) so humans can inspect and tune thresholds.
- **False positives:** high ping, vehicles, knockback, teleport abilities and Studio-sanctioned moves must be whitelisted by server-controlled "allowed" windows.
- **Client checks:** they only add friction; never trust their reports as evidence.

## Example
```lua
--!strict
local flags: { [Player]: number } = {}
local DECAY_PER_SEC = 0.5
local KICK_AT = 10

local function flag(player: Player, weight: number, reason: string)
	flags[player] = (flags[player] or 0) + weight
	warn(("[AC] %s +%d %s"):format(player.Name, weight, reason))
	if flags[player] >= KICK_AT then
		player:Kick("Unexpected behavior detected.")
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		for p, v in flags do flags[p] = math.max(0, v - DECAY_PER_SEC) end
	end
end)
```

## Gotchas and best practices
- Never ban automatically on one heuristic; ban waves from reviewed data.
- Keep detection thresholds server-side and out of ReplicatedStorage.
- Protect against server backdoors too: [[Backdoors_and_Malicious_Models]].
- Exploiters adapt; rotate and vary detections, and keep economy logs for rollbacks ([[Economy_Exploit_Prevention]]).
- Do not announce why someone was kicked.
- Remove flag tables on PlayerRemoving.

## Related
- [[Server_Authority]] — the foundation
- [[Exploit_Taxonomy]] — what to detect
- [[Movement_Sanity_Checks]] — movement signals
- [[Economy_Exploit_Prevention]] — economy signals
- [[Rate_Limiting]] — spam signals
- [[Server_Validation]] — input gate
- [[AnalyticsService]] — logging flagged events
- [[Backdoors_and_Malicious_Models]] — server-side compromise
- [[Players_Service]] — PlayerRemoving cleanup and ban APIs
- [[Cooldowns_and_Abilities]] — legitimate timing to whitelist
