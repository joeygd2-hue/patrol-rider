---
aliases: [Network Owner, SetNetworkOwner, Physics Ownership]
tags:
  - roblox-dev
  - engine/physics
  - engine/replication
type: concept
last_updated: 2026-12-12
status: complete
---
# Network Ownership
> Network ownership assigns the simulation of an unanchored assembly to either the server or one specific client, trading input latency for exploit exposure.

Up: [[MOC_Engine_DataModel]]

## Overview
Physics for unanchored parts is computed by exactly one peer per assembly ([[Assemblies_and_Anchoring]]). By default the engine assigns ownership automatically, usually to the nearest player, so their own character and nearby objects feel responsive. The owner simulates and sends position updates; the server and other clients accept them. This is why a lagging player's pushed crate feels smooth for them. It is also the root of many exploits: an owner can send arbitrary positions for their parts. See [[Replication_Engine]].

## How it works
- `part:SetNetworkOwner(player)` assigns an owner; `SetNetworkOwner(nil)` makes the server the owner; `SetNetworkOwnershipAuto()` restores automatic assignment.
- `part:GetNetworkOwner()` returns the Player or `nil` (server); `GetNetworkOwnershipAuto()` tells whether auto mode is active.
- Only applies to unanchored parts. Anchored parts are always server-owned and calling `SetNetworkOwner` on an assembly containing an anchored part raises an error. Setting is a server-only call.
- Ownership is per assembly (the whole welded group follows the root part).
- Characters are owned by their player. The server can take ownership of a character's root part, but that breaks client-side movement responsiveness, so it is rarely the right fix.

## Example
```lua
-- Server: keep a high-stakes projectile fully server-simulated
local function lockToServer(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			d:SetNetworkOwner(nil)
		end
	end
end

-- Server: give a driver ownership of a vehicle for smooth steering
local function giveToDriver(seat: VehicleSeat, driver: Player)
	seat:SetNetworkOwner(driver)
end
```

## Gotchas and best practices
- Anything client-owned can be teleported, flung, or given absurd velocity by an exploiter. Anything that matters (projectiles, pickups, doors, hitboxes) should be server-owned or validated. See [[Exploit_Taxonomy]], [[Server_Authority]], and [[Movement_Sanity_Checks]].
- Switching owners causes a short hitch; set ownership once at spawn rather than toggling per frame.
- Server-owned physics adds server CPU load and visible latency for the client ([[Physics_Performance]]); balance by object importance.
- For responsive combat, compensate latency instead of handing over authority ([[Lag_Compensation]], [[Client_Prediction_and_Reconciliation]]).
- Ownership of parts you attach to a character may transfer implicitly; set it explicitly after welding.
- Models using constraints with a root and another assembly may split into two owners; check `GetRootPart`.
- Anti-fling checks belong in [[Anti_Cheat_Architecture]].

## Related
- [[Assemblies_and_Anchoring]] — what an owner simulates.
- [[Physics_Engine]] — the solver being owned.
- [[Replication_Engine]] — physics as client-to-server exception.
- [[Exploit_Taxonomy]] — fling, teleport, and speed abuse.
- [[Server_Authority]] — policy for sensitive objects.
- [[Lag_Compensation]] — alternative to client ownership.
- [[Physics_Performance]] — cost of server ownership.
