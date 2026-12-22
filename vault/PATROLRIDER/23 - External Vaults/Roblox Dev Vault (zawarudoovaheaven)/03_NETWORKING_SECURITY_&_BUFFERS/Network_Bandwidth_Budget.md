---
aliases: [Bandwidth Budget, Network Budget]
tags:
  - roblox-dev
  - networking/bandwidth
type: concept
last_updated: 2026-12-12
status: complete
---
# Network Bandwidth Budget
> A bandwidth budget is a per-player, per-second cap on bytes sent and received that you design against and measure.

Up: [[MOC_Networking_Security]]

## Overview
Roblox replicates properties, physics and your remotes over the same connection, so your custom traffic competes with the engine's. A budget turns "feels laggy" into numbers: for example, aim for a few KB/s per player of remote traffic in steady state, with brief bursts allowed. The exact engine limits and recommended figures change, so check current docs. The budget drives decisions in [[Bitpacking]], [[Quantization]], [[Packet_Compression]] and [[Delta_Compression_and_Snapshots]], and is the core subject of [[Network_Performance]].

## How it works
- **Allocate by category:** movement/state, combat events, UI/economy, chat. Give each a share and a send rate.
- **Estimate:** bytes per message times messages per second times recipients. `FireAllClients` multiplies by player count; a 100-byte message at 20 Hz to 50 players is 100 KB/s server upstream.
- **Measure:** use Studio's Network stats and the microprofiler, and add your own counters (bytes per remote, per second) behind a debug flag. Test with a network profile that simulates latency and loss. See [[MicroProfiler]].
- **Reduce:** send less often, send only to relevant players (distance/team interest management), send changes only, shrink encodings with [[Buffer_Library]] writers, move cosmetic traffic to [[UnreliableRemoteEvent]].
- **Defend:** a hostile client controls its upload; cap incoming rate with [[Rate_Limiting]] so spam cannot saturate server handling.

## Example
```lua
local counters: { [string]: number } = {}

local function track(name: string, bytes: number)
	counters[name] = (counters[name] or 0) + bytes
end

task.spawn(function()
	while true do
		task.wait(1)
		for name, bytes in counters do
			print(string.format("%s: %.1f KB/s", name, bytes / 1024))
			counters[name] = 0
		end
	end
end)

-- when sending a buffer payload:
-- track("combat", buffer.len(payload)); remote:FireClient(player, payload)
```

## Gotchas and best practices
- Count the whole fan-out, not one message; broadcast cost scales with player count.
- Per-message overhead exists beyond your payload; many tiny messages cost more than one batched message.
- Mobile and low-bandwidth users are the budget's real target; test on throttled profiles.
- Do not optimize blindly: profile first, since property replication of Parts can dwarf your remotes.
- Interest management (only sending nearby entities) is usually a bigger win than bit tricks.
- Re-measure after every content update; new features quietly add traffic.

## Related
- [[Network_Performance]] — performance-side measurement and fixes
- [[Bitpacking]] — shrinking payloads
- [[Quantization]] — cutting float precision
- [[Packet_Compression]] — batching and dedup
- [[Digest_Network_Optimization]] — community consensus on network tuning
- [[MicroProfiler]] — observing network cost
- [[Buffer_Library]] — compact payload type
- [[Rate_Limiting]] — incoming caps
