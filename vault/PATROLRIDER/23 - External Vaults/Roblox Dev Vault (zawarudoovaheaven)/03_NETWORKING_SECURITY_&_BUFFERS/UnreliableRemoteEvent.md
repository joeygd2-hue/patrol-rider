---
aliases: [Unreliable Remote, UnreliableRemote]
tags:
  - roblox-dev
  - networking/remotes
type: api
last_updated: 2026-12-12
status: complete
---
# UnreliableRemoteEvent
> UnreliableRemoteEvent trades delivery guarantees for lower latency and no head-of-line blocking, ideal for continuous, replaceable state.

Up: [[MOC_Networking_Security]]

## Overview
An UnreliableRemoteEvent has the same API shape as [[RemoteEvents]] but messages may be dropped or arrive out of order, and they are not retransmitted. Use it where the next message supersedes the last: aim direction, camera look, cosmetic particle triggers, interpolation targets. It matches the snapshot approach in [[Delta_Compression_and_Snapshots]] and reduces load tracked in [[Network_Performance]].

## Key API
- Same methods: `FireServer`, `FireClient`, `FireAllClients`, with `OnServerEvent` / `OnClientEvent`.
- No guarantee of delivery or ordering. Never use it for purchases, inventory changes, kills, or anything that must happen exactly once.
- Payloads have a small size limit (on the order of 1 KB; check current docs for the exact figure); larger payloads are dropped. Pack data with [[Buffer_Serialization_Pattern]] or [[Bitpacking]] to stay under it.
- Because loss is expected, send full state or sequence-numbered updates, not deltas that depend on every previous message. Include a sequence number so the receiver can discard stale packets.

## Example
```lua
-- Client: send look direction at ~20 Hz
local Aim = game:GetService("ReplicatedStorage"):WaitForChild("Aim") :: UnreliableRemoteEvent
local seq = 0
task.spawn(function()
	while true do
		seq = (seq + 1) % 65536
		Aim:FireServer(seq, workspace.CurrentCamera.CFrame.LookVector)
		task.wait(1 / 20)
	end
end)

-- Server: keep only the newest packet per player
local latest: { [Player]: number } = {}
Aim.OnServerEvent:Connect(function(player, seq, look)
	if typeof(seq) ~= "number" or typeof(look) ~= "Vector3" then return end
	if look.Magnitude ~= look.Magnitude then return end -- NaN guard
	-- compare seq with latest[player] using wraparound math before accepting
	latest[player] = seq
end)
```

## Gotchas and best practices
- Validate exactly like reliable remotes; unreliable does not mean trusted.
- Do not mix state-critical and cosmetic data on one remote; give each its own reliability class.
- Unreliable messages are still bandwidth: cap send rate with [[Rate_Limiting]] and plan with [[Network_Bandwidth_Budget]].
- Test under simulated packet loss (Studio network profile tools) to see how your interpolation behaves.
- Sequence numbers need wraparound-safe comparison.
- Packets fired right at join may be dropped; send authoritative state through a reliable remote.

## Related
- [[RemoteEvents]] — reliable counterpart
- [[Network_Performance]] — where to measure the savings
- [[Delta_Compression_and_Snapshots]] — state streams tolerant of loss
- [[Bitpacking]] — shrinking payloads under the limit
- [[Buffer_Serialization_Pattern]] — buffer payloads
- [[Network_Bandwidth_Budget]] — sizing send rates
- [[RunService_and_Frame_Events]] — fixed-rate send loops
- [[CFrame_Math]] — look vectors being sent
