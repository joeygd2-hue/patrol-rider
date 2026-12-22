---
aliases: [Projectile Systems, FastCast Pattern, Bullet Simulation]
tags:
  - roblox-dev
  - systems/combat
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Projectile Systems
> Simulate projectiles as data stepped with raycasts each frame; the server owns the true trajectory and hit result while clients render cheap cosmetic copies.

Up: [[MOC_Game_Systems]]

## Overview
A projectile as a physical Part leans on the physics engine: fast parts tunnel through thin walls, network ownership shifts, and hundreds of them are expensive. The "FastCast" style approach (named after a popular community module; check its current maintenance before adopting) treats a bullet as `{ position, velocity, lifetime }` and, every step, casts a ray from the old position to the new one. Visuals are a separate Part or beam that follows the data.

## How it works
- Each frame (`RunService.Heartbeat`) integrate: `velocity += gravity * dt`, `newPos = pos + velocity * dt`, then `workspace:Raycast(pos, newPos - pos, params)` ([[Raycasting_and_Spatial_Queries]]).
- On a hit, resolve damage (via [[Combat_Framework_Design]]'s single apply function), spawn impact effects, and retire the projectile. Pierce, ricochet, and homing are small variations of the step function.
- Use `RaycastParams` with a filter that excludes the shooter and non-collidable debris; [[Collision_Groups]] keep it clean.
- Fat projectiles use `Spherecast` or `Blockcast` instead of a ray.
- Step with a fixed or clamped `dt` so low-FPS servers do not skip past geometry.

## Client versus server
The server simulates the authoritative projectile and decides hits ([[Server_Authority]]). The firing client may spawn an immediate local visual for responsiveness; other clients receive a compact "fired" event with origin, direction, speed, and a start timestamp, then simulate visuals locally and correct on the server's hit message. Keep payloads small ([[Network_Bandwidth_Budget]], [[Quantization]]). For fast hitscan weapons, a single ray plus [[Lag_Compensation]] is enough and no projectile is needed.

## Example
```lua
local RunService = game:GetService("RunService")
local GRAVITY = Vector3.new(0, -workspace.Gravity * 0.2, 0)

type Bullet = { pos: Vector3, vel: Vector3, life: number, owner: Player }
local active: { Bullet } = {}

RunService.Heartbeat:Connect(function(dt)
	for i = #active, 1, -1 do
		local b = active[i]
		local nextVel = b.vel + GRAVITY * dt
		local delta = (b.vel + nextVel) * 0.5 * dt
		local hit = workspace:Raycast(b.pos, delta, rayParams)
		b.life -= dt
		if hit then
			onImpact(b, hit)
		end
		if hit or b.life <= 0 then
			active[i] = active[#active]
			active[#active] = nil
		else
			b.pos += delta
			b.vel = nextVel
		end
	end
end)
```

## Gotchas and best practices
- Pool visual parts instead of creating one per shot ([[Object_Pooling]]).
- Update in one loop for all projectiles rather than one connection each.
- Despawn on lifetime and distance caps to prevent leaks.
- Validate the player's fire rate ([[Cooldowns_and_Abilities]]) and origin near their character ([[Movement_Sanity_Checks]]).

## Related
- [[Hitbox_Systems]] — non-projectile detection
- [[Raycasting_and_Spatial_Queries]] — the stepped cast
- [[Object_Pooling]] — cheap visuals
- [[Lag_Compensation]] — hitscan fairness
- [[Network_Bandwidth_Budget]] — replication cost
- [[RunService_and_Frame_Events]] — Heartbeat stepping
