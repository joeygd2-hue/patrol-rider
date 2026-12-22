---
aliases: [Digest Network Optimization, Remote Optimization Consensus]
tags:
  - roblox-dev
  - community/digests
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Digest: Network Optimization
> The community's consensus on keeping remotes and replication cheap without sacrificing correctness.

Up: [[MOC_Resource_Hub]]

Synthesized community consensus, not quotes from any thread. Numbers and limits change; check current docs.

## Overview
Network problems show up as lag, rubber-banding and delayed remotes. The community's recurring lesson: first find what is actually being sent, then reduce frequency, then size. Clever compression is a late step, not the first.

## How it works
1. **Measure first.** Use the Developer Console network stats and the [[MicroProfiler]] to see what dominates. See [[Network_Bandwidth_Budget]].
2. **Send less often.** Throttle continuous data (aim, position) to 10 to 20 Hz and send only on change. Replace per-frame events with state plus events.
3. **Do cosmetics on the client.** Servers should send intent ("explosion at P"), not the animation of every particle; do not tween replicated parts on the server. See [[Network_Performance]].
4. **Use the right remote.** [[UnreliableRemoteEvent]] for loss-tolerant, high-rate data; [[RemoteEvents]] when order and delivery matter. Avoid [[RemoteFunctions]] from server to client.
5. **Batch.** Merge many small messages per frame into one; see [[Packet_Compression]].
6. **Shrink payloads.** Send numbers, not strings; use [[Quantization]], [[Bitpacking]] and [[Buffer_Serialization_Pattern]] once measurement shows a need.
7. **Use schema tools** such as ByteNet, Zap or Blink for typed binary networking; see [[Networking_Libraries]] and Zap and Blink IDL.
8. **Replicate deltas**, not full state; see Delta Compression and Snapshots.
9. **Validate everything on the server** and rate limit; see Server Validation and Rate Limiting.
10. **Reduce physics traffic** by anchoring and trimming unanchored parts; see Physics Performance.

## Example
A coalescing sender that sends one batch per interval:
```lua
--!strict
local RunService = game:GetService("RunService")
local remote = game.ReplicatedStorage:WaitForChild("Batch") :: RemoteEvent

local pending: {{kind: string, data: any}} = {}

local function queue(kind: string, data: any)
	table.insert(pending, { kind = kind, data = data })
end

local accum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	if accum >= 0.1 and #pending > 0 then
		accum = 0
		remote:FireAllClients(pending)
		pending = {}
	end
end)
```

## Gotchas and best practices
- Compression that costs more CPU than bandwidth saved is a loss; benchmark. See Benchmarking Methodology.
- Do not silently drop security-relevant messages with unreliable remotes.
- Beware per-player loops that fire to everyone; scope by relevance and distance.
- A spiky network profile often comes from joins, round starts and respawns; stagger them.
- Test with simulated latency and packet loss.

## Related
- [[Digest_DataStore_Best_Practices]] — sibling digest on persistence
- [[Digest_Combat_and_Hitboxes]] — latency-sensitive gameplay
- [[Custom_Serialization]] — schema-based formats
