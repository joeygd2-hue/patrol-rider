---
aliases: [Game Systems and Algorithms]
tags:
  - roblox-dev
  - systems/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Game Systems and Algorithms
> The systems most games need: saving player data, combat, NPC brains, procedural worlds, inventories, economies and match flow.

Up: [[Roblox_Dev_Home]]

## Persistence
- [[DataStoreService]] — GetAsync/SetAsync/UpdateAsync, limits, budgets, keys, metadata
- [[Session_Locking]] — Preventing double-load item dupes across servers, lock timeouts
- [[Data_Versioning_and_Migration]] — Schema versions, reconcile defaults, migration functions
- [[Data_Loss_Prevention]] — BindToClose, autosave, retries, backups, never save nil
- [[OrderedDataStores_and_Leaderboards]] — Sorted pages, global leaderboards, refresh cadence
- [[MemoryStoreService]] — Sorted maps, queues, hash maps, expiry, matchmaking/state use

## Combat
- [[Combat_Framework_Design]] — Ability pipeline, hit validation, combos, stun, hit-stop, feedback
- [[Hitbox_Systems]] — Touched vs spatial queries vs raycasts, client vs server detection
- [[Projectile_Systems]] — Raycast-stepped projectiles, FastCast-style, client visuals server truth
- [[Cooldowns_and_Abilities]] — Server-timed cooldowns, ability data tables, input buffering
- [[Status_Effects]] — Stacking buffs/debuffs, durations, tick effects, replication

## NPC AI
- [[PathfindingService]] — CreatePath, agent params, waypoints, modifiers, blocked recompute
- [[Finite_State_Machines]] — States/transitions for AI, players, rounds
- [[Behavior_Trees]] — Selectors, sequences, decorators, blackboards for NPC AI
- [[Utility_AI]] — Scored action selection, curves, combining with FSM/BT
- [[Steering_and_Crowds]] — Seek/flee/separation, many NPCs cheaply, server cost

## Procedural generation
- [[Procedural_Generation]] — Seeds, Random object, chunks, rooms/corridors, determinism
- [[Noise_Functions]] — math.noise, fractal octaves, domain warping, terrain heightmaps
- [[Wave_Function_Collapse]] — Tile constraint solving for maps, backtracking

## Game structure
- [[Inventory_Systems]] — Item data model, stacking, server authority, UI sync
- [[Economy_Design]] — Sources and sinks, inflation, pacing, progression curves
- [[Round_and_Match_Systems]] — Lobby, intermission, round loop, win conditions
- [[TeleportService_and_Matchmaking]] — TeleportAsync, reserved servers, teleport data, party flows

## Bridges to other areas
- [[ProfileStore]] — Successor to ProfileService: API, migration, session locking model
- [[Server_Validation]] — Type/range checks on remote args, typeof guards, NaN/inf, Instance checks
- [[Lag_Compensation]] — Rewinding hitboxes, ping estimation, favor-the-shooter trade-offs
- [[Raycasting_and_Spatial_Queries]] — Raycast, Blockcast/Spherecast/Shapecast, GetPartBoundsInBox, RaycastParams/OverlapParams
- [[Digest_Combat_and_Hitboxes]] — Synthesized community consensus on responsive, fair combat

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "06_GAME_SYSTEMS_&_ALGORITHMS" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
