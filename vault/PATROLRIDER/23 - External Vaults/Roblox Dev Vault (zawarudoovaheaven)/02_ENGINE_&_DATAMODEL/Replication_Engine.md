---
aliases: [Replication, FilteringEnabled, Client-Server Model]
tags:
  - roblox-dev
  - engine/replication
type: architecture
last_updated: 2026-12-12
status: complete
---
# Replication Engine
> Roblox runs an authoritative server and many clients; the server's DataModel changes replicate down, while client changes stay local unless they travel through remotes or owned physics.

Up: [[MOC_Engine_DataModel]]

## Overview
All experiences use the server-authoritative model historically called FilteringEnabled, which can no longer be turned off. The server holds the truth; each client has a replica of the parts of the tree it is allowed to see. This one-way flow is the foundation of [[Server_Authority]] and everything in the security folder.

## How it works
- **Server to client**: instances in replicated containers ([[Storage_Containers]]) and Workspace, plus property changes, attribute changes, and child additions or removals, are sent to clients. Server-only containers never replicate.
- **Client to server**: edits a client makes to its local copy do *not* reach the server or other clients. The exceptions are specific: input and character movement for the player's own character, and physics for parts whose network owner is that client ([[Network_Ownership]]). Data otherwise travels via [[RemoteEvents]] and [[RemoteFunctions]].
- **Local instances**: instances a client creates exist only for that client. Local effects, UI, and prediction rely on this.
- **Initial replication**: on join the client receives the replicated tree. With [[StreamingEnabled]], the Workspace portion is streamed by area.
- **Ordering**: replication is asynchronous. A child may arrive after its parent; use `WaitForChild`. Properties set before parenting arrive together ([[Instance_Lifecycle_and_Destroy]]).

## Example
```lua
-- Server
local tag = Instance.new("StringValue")
tag.Name = "Title"
tag.Value = "Champion"
tag.Parent = player -- replicates to all clients

-- Client (local only; the server never sees this)
local gui = Instance.new("ScreenGui")
gui.Parent = game.Players.LocalPlayer:WaitForChild("PlayerGui")
```

## Gotchas and best practices
- Server code must never trust data or properties from the client. Validate every remote argument ([[Server_Validation]]).
- A client changing `Humanoid.WalkSpeed` on itself changes only its own simulation, but the server still replicates its own value; exploit mitigation lives in [[Movement_Sanity_Checks]].
- Replicating more stuff costs bandwidth: tune property churn, particle spawns on server, and remote frequency ([[Network_Performance]], [[Network_Bandwidth_Budget]]).
- [[Attributes]] and Value objects replicate automatically; remotes are better for events.
- Server-side `Destroy` replicates, so mass-destroying large models causes a burst of traffic.
- Characters are replicated from their owner: clients drive their own Humanoid, the server accepts it with checks ([[Humanoid_and_Characters]]).

## Related
- [[Server_Authority]] — policy built on this model.
- [[Network_Ownership]] — the physics exception.
- [[Storage_Containers]] — visibility rules.
- [[RemoteEvents]] — client-to-server messages.
- [[Server_Validation]] — checking those messages.
- [[Network_Performance]] — cost of replication.
- [[StreamingEnabled]] — partial replication.
- [[Historical_Engine_Changes]] — FilteringEnabled history.
