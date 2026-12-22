---
aliases: [Speed Hack Detection, Teleport Detection]
tags:
  - roblox-dev
  - security/anti-cheat
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Movement Sanity Checks
> Server-side checks compare reported character movement to what is physically plausible, with tolerance for latency and legitimate effects.

Up: [[MOC_Networking_Security]]

## Overview
Characters are simulated by their owning client ([[Network_Ownership]]), so position updates reach the server as claims. Sanity checks sample positions at intervals and flag impossible displacement. They detect speed hacks, teleports and some fly/noclip ([[Exploit_Taxonomy]]) and feed a scoring system ([[Anti_Cheat_Architecture]]). Combine with server-controlled `Humanoid` settings ([[Humanoid_and_Characters]]).

## Pattern
- **Sample:** every 0.5 to 1 s on the server, record `HumanoidRootPart.Position` and time with `os.clock()`.
- **Horizontal speed:** `distance(XZ) / dt` compared to `WalkSpeed * tolerance`. The tolerance should absorb ping jitter, slopes, and seat/vehicle mounts (use 1.3x to 2x plus slack, tuned from your logs).
- **Vertical:** allow for jumps and falls; flag sustained upward velocity or hovering with no ground (raycast down, see [[Raycasting_and_Spatial_Queries]]) beyond a time window.
- **Teleport:** single large jumps beyond a max (such as > 100 studs/s equivalent) unless the server just teleported them. Maintain an "allowed teleport" token that your own scripts set.
- **Noclip:** spherecast or raycast between consecutive positions against collidable geometry ([[Collision_Groups]]); repeated wall crossings score.
- **Exemptions:** knockback, ragdolls, vehicles, dashes, spawns, [[TeleportService_and_Matchmaking|teleports]]. Expose a function to grant a short grace window.
- **Response:** reset the character to the last good position, add to flag score, kick only after repeated hits.

## Example
```lua
--!strict
local last: { [Player]: { pos: Vector3, t: number } } = {}
local SLACK = 1.6

local function check(player: Player, graceUntil: number?): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and hum) then return true end
	local now = os.clock()
	local prev = last[player]
	last[player] = { pos = hrp.Position, t = now }
	if not prev or (graceUntil and now < graceUntil) then return true end
	local dt = math.max(now - prev.t, 1e-3)
	local flat = (hrp.Position - prev.pos) * Vector3.new(1, 0, 1)
	return flat.Magnitude / dt <= hum.WalkSpeed * SLACK + 4
end
```

## Gotchas and best practices
- Check the server-side WalkSpeed, not a client-reported value; the property is replicated from the client for the owner, so set and verify it from the server.
- Use rolling averages to survive lag spikes.
- Always reset to the last valid position instead of kicking at first sight.
- Collect telemetry before enforcing; tune thresholds on real data.
- For critical modes (races), consider server-owned movement ([[Server_Authority]]).
- Clean up per-player tables on leave.

## Related
- [[Anti_Cheat_Architecture]] — scoring and response
- [[Exploit_Taxonomy]] — movement exploits
- [[Network_Ownership]] — why positions are claims
- [[Humanoid_and_Characters]] — WalkSpeed and states
- [[Raycasting_and_Spatial_Queries]] — ground and wall tests
- [[Collision_Groups]] — noclip tests
- [[TeleportService_and_Matchmaking]] — legit teleports
- [[Client_Prediction_and_Reconciliation]] — server-simulated alternative
