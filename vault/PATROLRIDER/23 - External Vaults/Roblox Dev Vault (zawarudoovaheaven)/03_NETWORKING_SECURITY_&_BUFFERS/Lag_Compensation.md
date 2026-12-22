---
aliases: [Hitbox Rewinding, Favor the Shooter]
tags:
  - roblox-dev
  - networking/netcode
type: concept
last_updated: 2026-12-12
status: complete
---
# Lag Compensation
> Lag compensation lets the server evaluate a hit against where targets were when the shooter fired, not where they are now.

Up: [[MOC_Networking_Security]]

## Overview
With latency, a shooter sees targets in the past. If the server tests against current positions, accurate shots miss. Lag compensation stores recent positions and rewinds to the shooter's view time. It is a fairness policy as much as a technique: you choose whose experience to favor. Hit detection mechanics live in [[Hitbox_Systems]] and [[Raycasting_and_Spatial_Queries]]; the broader combat view is in [[Digest_Combat_and_Hitboxes]].

## How it works
- **History buffer:** each tick the server records positions (and relevant hitbox CFrames) per entity with a timestamp, for the last ~0.5 to 1 s.
- **Rewind time:** `rewindTo = serverNow - shooterLatency - interpolationDelay`. Estimate latency from `Player:GetNetworkPing()` (round-trip, so use half where appropriate) or your own ping measurements, and **clamp** the rewind (for example to 200-300 ms) so high-ping players cannot hit around corners absurdly far back.
- **Test:** interpolate history at `rewindTo`, move hitboxes (or just compute against stored CFrames) and raycast; then apply the result at current server time.
- **Trade-offs:** favor-the-shooter gives satisfying hits but victims can be hit "after" taking cover. Tune the clamp; melee and short-range may need less rewind. Projectiles are usually simulated forward on the server instead ([[Projectile_Systems]]).
- Relies on trustworthy timing, so never accept a client-supplied timestamp without bounding it against server time ([[Server_Validation]]).

## Example
```lua
--!strict
local HISTORY = 1.0
local history: { [Player]: { { t: number, cf: CFrame } } } = {}

local function record(p: Player, cf: CFrame)
	local h = history[p] or {}
	history[p] = h
	table.insert(h, { t = os.clock(), cf = cf })
	while #h > 0 and os.clock() - h[1].t > HISTORY do table.remove(h, 1) end
end

local function rewound(p: Player, t: number): CFrame?
	local h = history[p]
	if not h then return nil end
	for i = #h - 1, 1, -1 do
		if h[i].t <= t then
			local a, b = h[i], h[i + 1]
			return a.cf:Lerp(b.cf, (t - a.t) / math.max(b.t - a.t, 1e-4))
		end
	end
	return nil
end
```

## Gotchas and best practices
- Always clamp rewind time; unbounded rewind is an exploit.
- The shooter's ping can be spoofed by deliberately delaying packets; the clamp limits the benefit.
- Store compact history for relevant entities only.
- Document the policy so design knows what players experience.
- Do not rewind world state you cannot reproduce (doors, abilities) unless designed for it.
- Validate the claimed shot (origin near the shooter, rate) before rewinding.

## Related
- [[Hitbox_Systems]] — server hit detection
- [[Raycasting_and_Spatial_Queries]] — the tests used
- [[Projectile_Systems]] — alternative approach
- [[Digest_Combat_and_Hitboxes]] — community advice
- [[Server_Authority]] — server decides
- [[Client_Prediction_and_Reconciliation]] — local feel
- [[Movement_Sanity_Checks]] — origin checks
- [[Combat_Framework_Design]] — fits into combat design
