---
aliases: [Digest Combat and Hitboxes, Combat Community Consensus]
tags:
  - roblox-dev
  - community/digests
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Digest: Combat and Hitboxes
> The community's consensus on making combat feel responsive while keeping the server in charge.

Up: [[MOC_Resource_Hub]]

Synthesized community consensus, not quotes from any thread. Treat tolerances as starting points to tune per game.

## Overview
Players judge combat by feel: input latency, animation snap, and fair hits. Developers judge it by exploit resistance. The common resolution is client-side prediction and visuals, with server-side validation and a bounded trust window.

## How it works
- **Client predicts, server confirms.** Play the swing animation and effects instantly on the client; the server decides damage. See [[Client_Prediction_and_Reconciliation]] and [[Server_Authority]].
- **Pick a hit-detection style per move.** Melee often uses spatial queries (`GetPartBoundsInBox`, shape casts) sampled over the swing; projectiles use stepped raycasts; hitscan uses a single ray. Avoid relying on `Touched`. See [[Hitbox_Systems]], [[Raycasting_and_Spatial_Queries]] and [[Projectile_Systems]].
- **Client-reported hits, server-verified.** Some games let the client report who it hit and have the server check range, line of sight, cooldown and plausibility, trading exploit risk for feel. Others do fully server-side detection. Many settle on a hybrid.
- **Lag compensation.** For fast ranged combat, rewind target positions by estimated latency, with a cap on how far back; see [[Lag_Compensation]].
- **Server owns timing.** Cooldowns, combos and stun are server-timed; the client only displays. See [[Cooldowns_and_Abilities]] and [[Status_Effects]].
- **Feedback sells hits.** Hit-stop, camera shake, sounds and VFX should fire immediately on a predicted hit and be corrected if the server disagrees. See [[Combat_Framework_Design]].
- **Collision filtering** keeps queries cheap and correct; see [[Collision_Groups]].
- **Anti-exploit.** Validate arguments, rate limit, check distance and facing; see [[Server_Validation]], Rate Limiting and Movement Sanity Checks.

## Example
Server-side validation of a client-reported melee hit:
```lua
--!strict
local MAX_RANGE = 12
local lastAttack: {[Player]: number} = {}

local function validateHit(attacker: Player, victim: Model): boolean
	local aChar, vRoot = attacker.Character, victim:FindFirstChild("HumanoidRootPart")
	local aRoot = aChar and aChar:FindFirstChild("HumanoidRootPart")
	if not (aRoot and vRoot) then return false end
	local now = os.clock()
	if now - (lastAttack[attacker] or 0) < 0.35 then return false end -- cooldown
	local dist = ((aRoot :: BasePart).Position - (vRoot :: BasePart).Position).Magnitude
	if dist > MAX_RANGE then return false end -- includes latency slack
	lastAttack[attacker] = now
	return true
end
```

## Gotchas and best practices
- Allow tolerance for ping; strict thresholds produce false rejects. Log rejects before adding punishment.
- Never let the client set damage values or hit counts.
- Test with simulated latency; combat that feels fine at 20 ms often breaks at 150 ms.
- Keep hitbox queries per attack bounded; budget them via Frame Budgeting.
- Check hit rates on mobile; low frame rates under-sample swings.

## Related
- [[Digest_Network_Optimization]] — keeping combat traffic small
- [[Anti_Cheat_Architecture]] — layering defenses
- [[Exploit_Taxonomy]] — what attackers try
