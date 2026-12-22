---
aliases: [Combat Framework, Combat System Design, Ability Pipeline]
tags:
  - roblox-dev
  - systems/combat
type: architecture
last_updated: 2026-12-12
status: complete
---
# Combat Framework Design
> A combat framework routes every attack through one server-side pipeline: request, validate, execute, hit-detect, apply, and then feedback, so abilities become data instead of one-off scripts.

Up: [[MOC_Game_Systems]]

## Overview
Most combat code rots because each weapon owns its own damage logic. A framework centralizes the rules so a new move is a table entry plus an animation. The client is an input device and a presentation layer; the server owns state ([[Server_Authority]]).

## How it works
**Pipeline stages**
1. *Input.* The client sends `{ abilityId, aimDirection, timestamp }` only. Never damage or targets.
2. *Validation.* Server checks the ability exists, is unlocked, off cooldown ([[Cooldowns_and_Abilities]]), the actor is alive and not stunned or mid-action, and arguments pass [[Server_Validation]] and [[Rate_Limiting]].
3. *Execution.* Server enters an action state (windup, active, recovery), typically via a [[Finite_State_Machines|state machine]], and plays the animation; replicated animation drives visuals.
4. *Detection.* Active frames spawn a hitbox or projectile ([[Hitbox_Systems]], [[Projectile_Systems]]).
5. *Application.* One function `applyHit(attacker, target, hitData)` handles damage, blocking, parry, knockback, and [[Status_Effects]]. All damage goes through it.
6. *Feedback.* Remote events trigger hit sparks, sounds, camera shake, and hit-stop on the involved clients.

**Combos and buffering.** Track a combo index and a reset timer on the server. Accept the next input during a late window of the current move and queue it; clients also buffer so a press just before recovery ends still fires.

**Hit-stop.** A few frames of animation speed reduction (`AnimationTrack:AdjustSpeed`) on attacker and victim makes hits feel heavy. It is cosmetic, so run it client-side and keep gameplay timers unchanged.

## Example
```lua
type AbilityDef = {
	windup: number, active: number, recovery: number,
	damage: number, cooldown: number, hitbox: { size: Vector3, offset: CFrame },
}

local Abilities: { [string]: AbilityDef } = {
	Slash1 = { windup = 0.1, active = 0.15, recovery = 0.3, damage = 12, cooldown = 0.5,
		hitbox = { size = Vector3.new(5, 4, 6), offset = CFrame.new(0, 0, -3) } },
}

local function tryUse(player: Player, id: string)
	local def = Abilities[id]
	if not def or not canAct(player) or onCooldown(player, id) then return end
	startCooldown(player, id, def.cooldown)
	runAction(player, def) -- windup, then hitbox for def.active, then recovery
end
```

## Gotchas and best practices
- Damage numbers, ranges, and timings live in data, never in the client.
- Interrupt rules (stun, knockback, death) must cancel pending action coroutines; use `task.cancel` and a version token ([[Task_Library]]).
- Keep PvE NPC attacks on the same pipeline ([[Behavior_Trees]] choose the ability, the pipeline executes it).

## Related
- [[Hitbox_Systems]] — detection stage
- [[Cooldowns_and_Abilities]] — gating stage
- [[Status_Effects]] — post-hit effects
- [[Server_Authority]] — design rationale
- [[Lag_Compensation]] — fairness
- [[Digest_Combat_and_Hitboxes]] — community consensus
- [[Sound_and_Audio_API]] — hit sounds played on the client the moment a hit is predicted, so impacts feel instant
