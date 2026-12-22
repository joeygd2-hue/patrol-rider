---
aliases: [Hitbox Systems, Hit Detection, Melee Hitboxes]
tags:
  - roblox-dev
  - systems/combat
type: architecture
last_updated: 2026-12-12
status: complete
---
# Hitbox Systems
> A hitbox system decides who an attack touched; the sound choice is spatial queries or raycasts evaluated on the server, with the client only supplying intent and visuals.

Up: [[MOC_Game_Systems]]

## Overview
Four common approaches, from weakest to strongest:
1. **`.Touched` on a weapon part.** Unreliable at speed, tied to physics replication, and fires unpredictably. Avoid for anything that matters.
2. **Spatial queries.** `workspace:GetPartBoundsInBox`, `GetPartBoundsInRadius`, `GetPartsInPart` with `OverlapParams` ([[Raycasting_and_Spatial_Queries]]). One query per swing frame or per active window; deterministic and cheap.
3. **Raycasts / shapecasts.** Per-frame casts between the previous and current weapon positions catch fast sweeps that a single box would tunnel past. Blockcast and Spherecast give thickness.
4. **Direct math.** Distance plus dot-product cone checks against character roots, no physics at all. Best for AoE and crowds.

## How it works
- Define a hitbox as data: shape, size, offset, duration, per-target hit-once rule. Spawn it from a [[Combat_Framework_Design]] ability, not from the weapon model.
- Use `OverlapParams` with `FilterDescendantsInstances` for the attacker's exclusions and a [[Collision_Groups]] layer so queries only see characters.
- Resolve parts to a Humanoid or root via `FindFirstAncestorOfClass("Model")`, and keep a `hitSet` per attack so one swing cannot hit the same target twice.

## Where it runs
Server-authoritative detection is the only safe default ([[Server_Authority]]). Client-detected hits feel instant but let exploiters claim any hit, so if you accept them, validate range, line of sight, cooldown, and a plausible position ([[Server_Validation]], [[Movement_Sanity_Checks]]). A hybrid works well: the client predicts hit effects and sends a claim, the server re-runs a lenient hitbox against [[Lag_Compensation]] rewound positions.

## Example
```lua
local function sweepBox(origin: CFrame, size: Vector3, ignore: { Instance }): { Model }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local seen: { [Model]: boolean } = {}
	local hits: { Model } = {}
	for _, part in workspace:GetPartBoundsInBox(origin, size, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") and not seen[model] then
			seen[model] = true
			table.insert(hits, model)
		end
	end
	return hits
end
```

## Gotchas and best practices
- Run active frames on `RunService.Heartbeat` and sample every frame of the animation window, keyed to animation markers ([[Animation_System]]).
- Keep hitboxes slightly generous for latency; reject only clear violations.
- Large queries each frame add up. Throttle NPC attackers ([[Frame_Budgeting]]).
- Visualize hitboxes in a debug mode; most "it didn't hit" bugs are visible immediately.

## Related
- [[Combat_Framework_Design]] — the pipeline that spawns hitboxes
- [[Raycasting_and_Spatial_Queries]] — underlying API
- [[Lag_Compensation]] — fairness at high ping
- [[Server_Authority]] — why the server decides
- [[Projectile_Systems]] — moving hit detection
- [[Digest_Combat_and_Hitboxes]] — community consensus
