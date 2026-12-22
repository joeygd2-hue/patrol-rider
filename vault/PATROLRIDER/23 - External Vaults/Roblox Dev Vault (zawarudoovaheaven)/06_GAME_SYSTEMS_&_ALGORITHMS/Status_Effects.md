---
aliases: [Status Effects, Buffs and Debuffs, Stat Modifiers]
tags:
  - roblox-dev
  - systems/combat
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Status Effects
> Model buffs and debuffs as timed modifiers layered over base stats, resolved by a central manager that handles stacking, expiry, tick damage, and replication.

Up: [[MOC_Game_Systems]]

## Overview
Hardcoding "set WalkSpeed to 8 for 3 seconds" breaks the moment two slows overlap: the first to expire restores a wrong value. The robust design never mutates base stats. It keeps a list of active effects per entity and recomputes derived stats (`speed`, `damageTaken`, `canAct`) from base plus modifiers whenever the list changes.

## How it works
- **Definition (data).** `{ id, duration, stackRule, maxStacks, tickInterval, modifiers }`. Stack rules: `refresh` (reset timer), `stack` (add a stack, optionally refresh), `replace` (keep the strongest), `ignore`.
- **Instance.** `{ def, stacks, expiresAt, source }`. Store `expiresAt` as a deadline; the manager sweeps on a single Heartbeat or a coarse timer, not a thread per effect.
- **Modifiers.** Apply in a fixed order: flat adds, then additive percents, then multiplicative. Hard states (stun, root, silence) are boolean flags counted by reference so two stuns do not cancel each other.
- **Ticks.** Damage-over-time runs from the manager at `tickInterval` using each effect's `nextTick`, routed through the same damage function as normal hits ([[Combat_Framework_Design]]).
- **Replication.** The server is authoritative. Replicate a compact list to the owning client for icons and prediction using [[Attributes]] on the character (simple, replicated automatically) or a remote ([[RemoteEvents]]). Visual effects play client-side from the effect id.

## Example
```lua
type Def = { duration: number, maxStacks: number, speedMult: number }
local Defs: { [string]: Def } = { Slow = { duration = 3, maxStacks = 1, speedMult = 0.6 } }

local active: { [Model]: { [string]: { stacks: number, expiresAt: number } } } = {}

local recompute: (Model) -> ()

local function apply(target: Model, id: string)
	local def = Defs[id]
	local list = active[target] or {}
	active[target] = list
	local e = list[id] or { stacks = 0, expiresAt = 0 }
	e.stacks = math.min(e.stacks + 1, def.maxStacks)
	e.expiresAt = os.clock() + def.duration
	list[id] = e
	recompute(target)
end

function recompute(target: Model)
	local speed = 16
	for id, e in active[target] or {} do
		speed *= Defs[id].speedMult ^ e.stacks
	end
	local hum = target:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = speed end
end
```

## Gotchas and best practices
- Clear all effects on death, respawn, and `Destroying`; use [[Cleanup_Libraries]] or a weak-keyed table ([[Weak_Tables]]) to avoid leaks.
- Immunity and cleanse are just filters at apply time and a removal pass.
- Do not let clients set WalkSpeed; the server owns movement stats ([[Humanoid_and_Characters]], [[Movement_Sanity_Checks]]).
- Cooldown-speed effects tie into [[Cooldowns_and_Abilities]].

## Related
- [[Combat_Framework_Design]] — applies effects on hit
- [[Cooldowns_and_Abilities]] — haste and reduction
- [[Attributes]] — replication vehicle
- [[Humanoid_and_Characters]] — stats being modified
- [[Weak_Tables]] — leak-free per-entity maps
- [[Cleanup_Libraries]] — teardown on death
