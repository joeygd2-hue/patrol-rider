---
aliases: [Snapshot Interpolation, Delta Snapshots, State Replication]
tags:
  - roblox-dev
  - networking/replication
type: concept
last_updated: 2026-12-12
status: complete
---
# Delta Compression and Snapshots
> Replicate world state as periodic snapshots, encode only changes against an acknowledged baseline, and interpolate on the client.

Up: [[MOC_Networking_Security]]

## Overview
For custom entities (projectiles, NPC crowds, vehicles you simulate yourself) engine property replication is often too heavy or too coarse. A snapshot system sends compact state at a fixed tick and lets clients render slightly in the past, smoothing jitter. It combines [[Quantization]], [[Bitpacking]] and [[UnreliableRemoteEvent]]-style transport, and is the receive side of [[Client_Prediction_and_Reconciliation]].

## How it works
- **Tick:** the server simulates and sends at a fixed rate (10 to 30 Hz is common), driven from [[RunService_and_Frame_Events]]. Each snapshot has a sequence number.
- **Baseline and ack:** the client acknowledges the latest snapshot it received. The server encodes the next snapshot as a delta from that acknowledged baseline: unchanged entities are omitted, changed fields carry new values. If acks stop, fall back to a full snapshot.
- **Interpolation:** the client buffers two or three snapshots and renders about 100 ms behind the newest, interpolating between the two surrounding ones (`CFrame:Lerp`, see [[CFrame_Math]]). Extrapolate only briefly when data is missing.
- **Interest management:** send each player only entities relevant to them (distance, team); this saves more than encoding tricks ([[Network_Bandwidth_Budget]]).
- **Entity ids:** use small integer ids mapped server-side; do not send Instance references.
- Pair with [[Packet_Compression]] ideas like batching to keep message count low.

## Example
```lua
--!strict
type Snapshot = { t: number, pos: Vector3 }
local buffer_: { Snapshot } = {}
local INTERP_DELAY = 0.1

local function onSnapshot(s: Snapshot)
	table.insert(buffer_, s)
	if #buffer_ > 20 then table.remove(buffer_, 1) end
end

local function sample(now: number): Vector3?
	local renderT = now - INTERP_DELAY
	for i = #buffer_ - 1, 1, -1 do
		local a, b = buffer_[i], buffer_[i + 1]
		if a.t <= renderT and renderT <= b.t then
			local alpha = (renderT - a.t) / math.max(b.t - a.t, 1e-4)
			return a.pos:Lerp(b.pos, alpha)
		end
	end
	return nil
end
```

## Gotchas and best practices
- Use a shared clock estimate (server time) for snapshot timestamps; client `os.clock` is not comparable.
- Delta from an unacked baseline corrupts state on loss; track acks or send periodic full snapshots.
- Interpolation delay is a latency/smoothness trade-off; make it tunable.
- Never let client-supplied snapshots drive server state ([[Server_Authority]]).
- Cap entities per snapshot and split large ones across messages.
- Roblox physics and Humanoid replication already interpolate; do not duplicate it for engine-owned parts.

## Related
- [[Client_Prediction_and_Reconciliation]] — owner's local prediction
- [[Lag_Compensation]] — server-side rewinding
- [[Quantization]] — compact fields
- [[Bitpacking]] — bit layout
- [[UnreliableRemoteEvent]] — loss-tolerant transport
- [[Network_Bandwidth_Budget]] — sizing
- [[CFrame_Math]] — interpolation
- [[RunService_and_Frame_Events]] — tick source
- [[Packet_Compression]] — batching
