---
aliases: [Client-Side Prediction, Rollback and Replay]
tags:
  - roblox-dev
  - networking/netcode
type: architecture
last_updated: 2026-12-12
status: complete
---
# Client Prediction and Reconciliation
> The client applies its own inputs immediately, the server confirms authoritatively, and the client rewinds and replays when they disagree.

Up: [[MOC_Networking_Security]]

## Overview
Waiting a full round trip to see your character move feels terrible. Prediction hides latency: the owning client simulates its inputs locally, while the server remains the authority ([[Server_Authority]]). Reconciliation corrects drift. Roblox already predicts default character movement via network ownership ([[Network_Ownership]]); this pattern is for custom movement, vehicles and abilities you simulate yourself.

## How it works
- **Input commands:** every client frame produces a numbered input (move vector, jump, dt). The client applies it locally, stores it in a pending list, and sends it to the server ([[RemoteEvents]] or [[UnreliableRemoteEvent]] with redundancy).
- **Server simulation:** the server applies inputs in order using the same shared simulation function, then sends back `(lastProcessedInput, authoritativeState)` in a snapshot ([[Delta_Compression_and_Snapshots]]).
- **Reconciliation:** the client discards pending inputs up to `lastProcessedInput`, sets its state to the server's, then replays the remaining pending inputs. If the result matches the prediction, nothing is visible; if not, smooth the correction over a few frames rather than snapping.
- **Shared code:** put the step function in a ModuleScript used by both sides ([[ModuleScripts_and_require]]); use fixed timesteps and avoid nondeterminism like unseeded randomness or physics-engine dependence.
- **Input buffering on server:** hold a small queue to absorb jitter, and cap the inputs accepted per tick so a client cannot speed-hack via burst inputs ([[Movement_Sanity_Checks]]).

## Example
```lua
--!strict
type Input = { seq: number, move: Vector3, dt: number }
local pending: { Input } = {}
local state = { pos = Vector3.zero }

local function step(s: { pos: Vector3 }, i: Input)
	s.pos += i.move * 16 * i.dt
end

local function onServerState(lastSeq: number, serverPos: Vector3)
	while #pending > 0 and pending[1].seq <= lastSeq do
		table.remove(pending, 1)
	end
	state.pos = serverPos
	for _, i in pending do step(state, i) end
end
```

## Gotchas and best practices
- The server must clamp `dt` and input rate; a client-supplied dt is a speed-hack vector.
- Prediction only suits actions the client can compute; keep outcomes (damage, loot) server-decided.
- Large corrections look like rubber-banding; blend and tune the error threshold.
- Floating-point drift between sides is normal; reconcile on a threshold, not exact equality.
- Test with a high-latency, lossy network profile.
- Do not predict other players; interpolate them instead.

## Related
- [[Server_Authority]] — why the server always wins
- [[Network_Ownership]] — engine-level prediction for physics
- [[Delta_Compression_and_Snapshots]] — state returning to the client
- [[Lag_Compensation]] — hit detection counterpart
- [[Movement_Sanity_Checks]] — validating inputs
- [[Humanoid_and_Characters]] — default character behavior
- [[RunService_and_Frame_Events]] — fixed step drivers
