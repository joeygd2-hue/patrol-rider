# 19 NPCs and enemies

An NPC is the most expensive thing on your server per unit of gameplay. A Humanoid walks, falls, collides, and replicates. Pathfinding hands you waypoints. Perception wants a raycast. None of it is free, and all of it multiplies by the number of NPCs alive.

## The problem

The first version spawns forty bandits with `Humanoid:MoveTo` straight at the player. They hug walls, jitter at corners, and server frame time doubles. The second adds `PathfindingService` and computes a path every frame for every NPC, which is worse: `ComputeAsync` yields, and forty requests per frame turn a chase into a stutter.

The design that holds is a small state machine per NPC, perception and pathing on a staggered tick, and a spawn budget you measured.

## The data model

Every NPC type gets a spec before its script: role, count alive, rig, states, perception values, combat values, home and leash rules, failure behaviour. The spec is the contract the code implements.

Per NPC, runtime state is separate from the model: current state, target, last known position, next perception tick, next path compute, home position, and a path object. Keep that state in a table keyed by the model, not in attributes scattered across parts.

## Humanoid cost

A Humanoid brings physics, animation, and network ownership. Some cost is mandatory for a walking enemy; some is waste.

- Unanchor every part, especially `HumanoidRootPart`. A perfect path means nothing if the root is anchored.
- Set the model's `PrimaryPart`.
- Call `HumanoidRootPart:SetNetworkOwner(nil)` on the server so physics stays server-simulated. Client-owned NPCs stutter when ownership changes and can be dragged by an exploiter.
- Use collision groups so NPCs do not shove each other or the player.
- Use `AnimationController` and `Animator` for turrets, floaters, and props that never walk. Do not pay for a Humanoid you do not use.
- Cosmetic crowds belong on the client; an NPC that cannot affect gameplay needs no server copy.

## Pathfinding cost

`PathfindingService:CreatePath` takes agent parameters: `AgentRadius`, `AgentHeight`, `AgentCanJump`, `AgentCanClimb`, `WaypointSpacing`. Match them to the body and the map's doors. A radius smaller than the body produces paths through gaps the NPC cannot fit through; a radius larger than a doorway produces no path through it.

`path:ComputeAsync(start, goal)` yields. Check `path.Status == Enum.PathStatus.Success` before walking. Then iterate `path:GetWaypoints()`, call `Humanoid:MoveTo(waypoint.Position)`, wait for `MoveToFinished`, and jump when `waypoint.Action == Enum.PathWaypointAction.Jump`.

The costs that matter:

- Reuse one Path object per NPC. Creating one per compute allocates garbage.
- Recompute on a cadence, not per frame: every 0.5 to 1 second, or when the target has moved several studs.
- Skip pathfinding when line of sight is clear and the target is close; a straight `MoveTo` is cheap and correct.
- Subscribe to `path.Blocked` and recompute once when the blocked waypoint is still ahead. Doors and crates move.
- Budget computes per second across all NPCs, staggered so fifty do not recompute on one tick.
- Log stuck spots by position; a crate that traps a boss is a level bug too.

## State machines and perception

One current state per NPC, explicit transitions, and entry and exit actions. `Idle`, `Patrol`, `Chase`, `Attack`, `Flee`, `Return`, `Dead` covers most enemies. Every state answers three questions: what do I do, what makes me leave, and what if my target vanishes.

Perception runs on a tick, not a frame loop. Cheap checks first: distance, then a vision cone using the dot product of the look vector and the direction to the target, then one line-of-sight raycast with a `RaycastParams` that excludes the NPC. Tick at 0.1 to 0.5 seconds and stagger the phase across NPCs.

Use hysteresis for aggro. Aggro at 40 studs and drop at 70, or aggro on sight and drop after five seconds unseen. One threshold flaps at the boundary and produces NPCs that chase and give up in a loop.

Memory matters for fairness. Chase the last known position for a few seconds, search briefly, then return home. Tracking through walls feels like cheating; instant amnesia feels broken.

## Spawn budgets

Set caps per spawn zone, not per map. Respawn timers stop a boss being farmed in a corner. Pool NPCs when counts are high: reset health, state, aggro, and position on reuse. Destroy is fine at low counts.

Distance is the cheapest optimization. NPCs far from any player tick slower, or sleep until a player enters their zone. The player cannot see the difference; the server can.

Profile the real maximum: max NPCs plus max players. Server frame time is the budget. If the frame holds at 40 NPCs but not 60, your spawn cap is 40 until you change the design.

```lua
-- server: one NPC think tick, staggered and budgeted
local function think(npc, now)
    if now < npc.nextThink then return end
    npc.nextThink = now + 0.2 + (npc.index % 5) * 0.05

    local target = perceive(npc) -- distance, cone, then one raycast
    if target then
        npc.lastSeen, npc.state = target.Position, "Chase"
    end

    if npc.state == "Chase" and now - npc.pathAt > 0.75 then
        npc.pathAt = now
        if not walkTo(npc, npc.lastSeen) then npc.state = "Return" end
    end
end
```

`perceive` does the cheap checks in order. `walkTo` reuses the NPC's path object and checks the status before moving.

## The server/client split

The server owns health, damage, aggro, rewards, and spawn decisions. The client may play animations, sounds, and cosmetic crowd movement. It never decides that an NPC died, that a hit landed, or that a reward is due.

NPC damage goes through the same funnel as player combat. An NPC that calls `Humanoid:TakeDamage` directly bypasses i-frames, friendly fire, and kill credit, and quests never see the kill.

## Failure cases

**MoveTo-only chasing.** The guard walks into every wall between it and the player. The rig is fine; the movement model is wrong. Pathfind when geometry is in the way, and use direct `MoveTo` only with clear line of sight.

**Pathfinding every frame.** Forty NPCs each call `ComputeAsync` on a heartbeat. The frame collapses and the paths are stale before they are walked. Recompute on a cadence, reuse the Path object, and skip computes when the target has barely moved.

**The anchored root.** A designer anchors the root to stop an NPC sliding, and it never moves again, whatever the path says. Check anchored parts first, then `MoveToFinished`, then network ownership.

## Do this now

Write the spec for one enemy type: states, transitions, perception, agent parameters, spawn cap, and failure behaviour. Then spawn the cap and measure path computes per second and server frame time for a minute. If computes exceed your budget, stagger harder before adding another NPC.

## Failure modes

- `Humanoid:MoveTo` only, producing wall-hugging NPCs.
- `ComputeAsync` per NPC per frame, collapsing server frame time.
- An anchored root or a missing `PrimaryPart`.
- Client-owned NPC physics, causing stutter and exploiter drag.
- Perception with no line-of-sight check or no memory expiry.
- No stuck or `NoPath` recovery, so one prop ends a boss fight.
- Instant contact damage with no telegraph or cooldown.
- Uncapped group attacks, so a pack deletes a player instead of pressuring them.
- NPCs spawned with no per-zone cap or respawn timer.

Handoff: [20 UI systems](20-ui-systems.md), `skills/roblox-npc-ai`, `skills/roblox-animation`.
