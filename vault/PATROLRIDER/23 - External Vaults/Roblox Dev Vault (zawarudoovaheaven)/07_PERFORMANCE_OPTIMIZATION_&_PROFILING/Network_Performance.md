---
aliases: [Network Performance, Replication Cost, Network Optimization]
tags:
  - roblox-dev
  - performance/network
type: concept
last_updated: 2026-12-12
status: complete
---
# Network Performance
> Network cost comes from property replication, remote traffic and physics ownership updates; reduce what changes, how often, and how big each message is.

Up: [[MOC_Performance]]

## Overview
The server sends and receives data under a per-player bandwidth budget (see [[Network_Bandwidth_Budget]]). When it is exceeded, players see lag, rubber-banding and delayed remotes, and the server heartbeat can suffer. Tracking sources in the Developer Console network stats and the [[MicroProfiler]] network lanes tells you whether traffic is replication, remotes, or physics.

## How it works
- **Property replication**: any property change on a replicated Instance (Position of an unanchored part, color tweens on the server, Humanoid state) is sent to relevant clients. Server-side tweens of many parts are expensive; do cosmetic tweening on the client. See [[Replication_Engine]].
- **Instance creation and destruction**: spawning many replicated instances per second costs bandwidth and CPU; use client-side effects and [[Object_Pooling]].
- **Remotes**: cost is proportional to call frequency times payload size. Batch, throttle and shrink payloads; see [[RemoteEvents]] and [[UnreliableRemoteEvent]] for high-rate, loss-tolerant data. Compress via [[Bitpacking]], [[Quantization]] and [[Buffer_Serialization_Pattern]].
- **Physics traffic**: unanchored parts under server or client [[Network_Ownership]] stream position updates continuously; many moving parts multiply this. Anchor what you can.
- **Attributes and values**: frequent updates to Attributes or ValueObjects replicate each change; coalesce into fewer updates.
- **Streaming** reduces what each client receives; see [[StreamingEnabled]].

## Example
Throttle a high-frequency client-to-server update and send it unreliably:
```lua
--!strict
local RunService = game:GetService("RunService")
local remote = game.ReplicatedStorage:WaitForChild("AimUpdate") :: UnreliableRemoteEvent

local SEND_INTERVAL = 1 / 15
local accum = 0
local last: Vector3? = nil

RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	if accum < SEND_INTERVAL then return end
	accum = 0
	local aim = workspace.CurrentCamera.CFrame.LookVector
	if last and (aim - last).Magnitude < 0.01 then return end -- skip unchanged
	last = aim
	remote:FireServer(aim)
end)
```

## Gotchas and best practices
- Only the server validates; throttling on the client is for cost, not security. See [[Rate_Limiting]].
- Send deltas and skip unchanged values; see Delta Compression and Snapshots.
- Do not replicate cosmetic state that clients can derive locally.
- Avoid per-frame `FireAllClients`; aggregate into a snapshot.
- Measure before and after in network stats; community practice is summarized in Digest Network Optimization.

## Related
- [[Network_Bandwidth_Budget]] — the limits to design against
- [[Packet_Compression]] — shrinking payloads
- [[Replication_Engine]] — what replicates by default
- [[Physics_Performance]] — physics ownership traffic
