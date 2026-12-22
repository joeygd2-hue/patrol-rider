# 15 Combat

The client sees the hit first. The server sees it last. Every combat design is a decision about that gap.

## The problem

Combat has to feel immediate and be decided by someone the player cannot edit. If the client decides, a modified client one-shots anything that moves. If the server decides with no slack, a melee swing at 120 ms ping misses a target the player clearly hit.

The design that works is a contract. The client predicts presentation: animation, sound, camera shake, a hitmarker. The server re-derives the outcome from state it owns: who was in the arc, how much damage the ability does, whether the cooldown had elapsed. The client sends an intent, never a result.

## The data model

Abilities are data, in a server-readable config module. Each entry carries damage, range, arc, cooldown, windup, stamina cost, knockback, and any status effect. Balance changes edit that table, not handler code.

Per player, the server keeps one combat state table: `nextReady` per ability, stamina, `stunnedUntil`, a swing counter, and the hit set for the current swing. Status effects are another server-owned table per character: effect id, stacks, expiry on the server clock, source. Clients receive a summary for UI, never a value that decides an outcome.

The damage funnel is a single server function, `ApplyDamage(source, target, amount, tags)`. It handles i-frames, spawn protection, friendly fire, resistances, kill credit, and logging. Every ability, projectile, trap, and fall path calls it. Combat bugs multiply when damage is applied in six places with slightly different rules.

## The server/client split

The whole contract fits in one table:

| The client sends | The server does |
|---|---|
| Ability id and an aim direction | Looks up the definition, validates, resolves |
| A target and a damage number | Ignores both; the remote gets rewritten |
| "The animation marker fired" | Treats it as presentation, never a hit trigger |
| "My cooldown is finished" | Ignores it; the server timestamp decides |
| A hit position on the target | At most a hint; re-derives with a query or raycast |

The client also plays the swing immediately, before any reply. That prediction is why combat feels responsive. If the server rejects the hit, the client corrects the hitmarker.

## Hit registration

Melee resolves from the server's view of the character, not the client's. Build an `OverlapParams` that excludes the attacker's character, query a box in front of the server-known root with `workspace:GetPartBoundsInBox`, then filter the results by distance and facing angle. Ranged attacks use `workspace:Raycast` with a `RaycastParams` from a server-known origin. Area attacks use `GetPartBoundsInRadius`.

Three filters catch most bad hits:

- **Range.** Target within the ability range plus a small tolerance.
- **Arc.** Angle between the attacker's facing and the target within the ability arc plus a tolerance.
- **Line of sight.** A raycast for ranged attacks, and for melee where the design promises it.

Tolerances exist for latency. They are not a second, larger hitbox. Write the numbers in the config, and test them against a target behind a wall.

A character is many parts: head, torso, arms, accessories. Deduplicate by character, and keep a hit set keyed by the swing id. That one rule kills the double hits that survive every other fix.

## Cooldowns and commitment

Cooldowns live on the server as timestamps, not as a number the client counts down. Store `nextReadyAt` per player per ability. On an attack request: check alive, equipped, state, stamina, and the timestamp, then commit the cost and the new timestamp before any yield. If the windup is a `task.delay`, re-check that the attacker is alive when it fires.

The client's cooldown display is a countdown view of a value the server already decided. It can be a frame behind. It can never be the gate.

## Lag compensation limits

There are three postures, and only one of them is free:

| Posture | Feel | Risk |
|---|---|---|
| Server state only | Hits can miss moving targets at high ping | Smallest |
| Documented tolerance window | Forgiving melee | Moderate, if the slack is small and tested |
| Rewind target positions | Best feel for hitscan | Largest; needs history and strict caps |

Default to tolerance windows for melee and none or a small window for hitscan. Position rewind is a real system: a history buffer per character, a server-authoritative timestamp to rewind to, and a rule for when the history is too old. Do not add it because a hitscan felt late in one playtest. Measure the latency first, then decide whether the design needs it.

```lua
-- server: attack intent, validated and committed before any yield
local function onAttack(player, abilityId, aim)
    if typeof(abilityId) ~= "string" or typeof(aim) ~= "Vector3" then return end
    local def = ABILITIES[abilityId]
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not def or not hum or hum.Health <= 0 then return end
    local st = state[player]
    local now = os.clock()
    if now < st.stunnedUntil or now < (st.nextReady[abilityId] or 0) then return end
    if st.stamina < def.Stamina then return end
    st.stamina -= def.Stamina
    st.nextReady[abilityId] = now + def.Cooldown
    task.delay(def.Windup, function()
        if player.Parent and hum.Health > 0 then
            resolveMelee(player, def) -- query, arc/range filter, damage funnel
        end
    end)
end
```

## Failure cases

**The trusted target.** A sword remote accepts `(targetPlayer, damage)` because the client already raycast. Within a day, someone fires it from spawn with damage 9999. The remote must carry an ability id and an aim hint; the server decides who was in the arc.

**The animation-marker hit.** Hits trigger from a client animation marker, so a modified client fires the marker thirty times per swing. The server had a cooldown but no hit set, so one swing deleted a boss. Server-timed windup plus a swing id and hit set closes it.

**The generous tolerance.** A range tolerance of 15 studs fixes high-ping complaints. It also lets players hit through thin walls and from behind. Every tolerance is a hitbox you shipped by accident; test wall and behind cases after every change.

## Do this now

Write the ability table and the state transition table for three abilities before writing a handler. Include what each state allows and what interrupts it. Then run the forged-request test in a two-client Studio session: fire with no cooldown, while dead, while stunned, and with a non-finite aim vector. All four must be rejected without an error in the output.

## Failure modes

- Damage, target, or hit confirmation accepted from the client.
- Cooldown enforced only on the client, so abilities become a metronome.
- No hit set, so multi-part characters take two or three hits per swing.
- A yield between the cooldown check and the commit, letting two swings pass in one frame.
- Hitbox dimensions copied from a part instead of the ability config.
- Damage applied in several scripts, so i-frames and friendly fire apply unevenly.
- Tolerances widened to fix feel, without re-running the wall test.
- `Touched` on a client-owned projectile treated as a server hit.

Handoff: [16 Inventory](16-inventory.md), `skills/roblox-combat-system`, `skills/anti-exploit-security`.
