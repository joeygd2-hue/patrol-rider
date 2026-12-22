# Pursuit, dispatch and incidents — report

Owner: dispatch / incident / pursuit engineer. Everything here is **offline-tested** (Lune harness,
`tools/check.sh`); nothing has run in Roblox Studio. Every number below was printed by a committed spec
(`[measure]` lines) or by `tools/pursuit/chase.luau`, run on 2026-12-22. Re-run `tools/check.sh test pursuit` and `tools/check.sh test dispatch`
after changing `Config/PursuitConfig` or `Config/Incidents` and update this file.

## What exists

| Layer | Module | Role |
|---|---|---|
| Pure | `Pursuit/PursuitLogic` (+ `PursuitPressure`, `PursuitVisual`, `PursuitAssets`, `PursuitRewards`, `PursuitTypes`) | Deterministic reducer: phases, Resolve, Arrest Progress, levels/assets, visual → search → escape, gadgets, Focus, Precision combo, credit shares, `RewardSummary` |
| Pure | `Pursuit/PursuitObserver`, `PursuitPasses`, `PursuitHudCodec` | Pose geometry, clean-pass detection, 77-byte HUD packet |
| Pure | `Pursuit/SuspectDriver`, `Config/SuspectConfig` | What the suspect does about it: driver styles, announced moves, beaten / shaken, mistakes, breaking away, hiding |
| Pure | `Traffic/TrafficManeuver` | Carries out one move in the traffic model (steering, braking, lane changes, exit) |
| Pure | `Pursuit/IncidentScheduler`, `IncidentView` | Call / ambient timing and server limits; replicated snapshot, radio mapping, outcome mapping, progress events |
| Pure | `Config/Incidents`, `Config/DispatchLexicon`, `Dispatch/DispatchComposer`, `CallSign`, `RadioQueue`, `RoutePath` | Incident types, original radio grammar in three voices, call signs, one-channel queue, GPS polyline |
| Server | `DispatchService` | Call signs, unit status, per-player priority radio channel |
| Server | `IncidentService` | Scheduling, suspects, `InitiateStop`, 10 Hz PursuitLogic from server poses, radio, rewards, replication |
| Client | `DispatchController`, `PursuitController` | Mirrors, offer card, status, line stream, route, smoothed HUD, gadgets, toasts, actions |
| Client | `PursuitUiController` (move strip), `SuspectEffectsController` | Calls out the move; tyre smoke and squeal at the suspect's car |

## How hard is a suspect to catch? (`tools/pursuit/chase.luau`)

Whole pursuits on the real map with the real traffic model, 24 per row. The officer is **simulated**: reaction
time, following gap, concentration, and how often it uses a warning on the HUD (`tests/sim/Chase.luau`). It
follows the suspect's line, brakes for corners, dodges traffic and can miss an exit. It does not test how the
car feels to drive. Use the rows to compare settings; only real players show the real rate.

| D | Car | Officer | caught % | escaped % | caught after s (p20 / median / p80) | in contact % | bumps | traffic hits | moves (beaten) | slips | exits (missed) | lost sight |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | sentinel | beginner | 91 | 8 | 79 / 90 / 107 | 55 | 0.2 | 0.9 | 6.0 (1.9) | 1.7 | 0.2 (0.0) | 0.5 |
| 1 | sentinel | average | 95 | 4 | 69 / 79 / 91 | 63 | 0.1 | 0.2 | 4.2 (2.3) | 1.3 | 0.2 (0.0) | 0.1 |
| 1 | sentinel | good | 100 | 0 | 55 / 66 / 83 | 72 | 0.0 | 0.0 | 3.7 (2.4) | 1.1 | 0.1 (0.0) | 0.0 |
| 1 | sentinel | expert | 100 | 0 | 58 / 67 / 72 | 71 | 0.0 | 0.0 | 3.7 (2.5) | 1.1 | 0.0 (0.0) | 0.0 |
| 2 | patrolman | beginner | 75 | 25 | 101 / 132 / 169 | 38 | 0.5 | 3.6 | 8.3 (1.8) | 1.3 | 1.1 (0.0) | 1.3 |
| 2 | patrolman | average | 79 | 20 | 73 / 103 / 155 | 53 | 0.1 | 2.2 | 6.7 (2.6) | 1.2 | 0.6 (0.1) | 1.0 |
| 2 | patrolman | good | 100 | 0 | 68 / 74 / 101 | 70 | 0.2 | 0.4 | 5.7 (2.5) | 1.7 | 0.3 (0.0) | 0.3 |
| 2 | patrolman | expert | 100 | 0 | 62 / 69 / 95 | 74 | 0.3 | 0.2 | 5.0 (2.9) | 1.6 | 0.1 (0.0) | 0.1 |
| 3 | warden | beginner | 66 | 33 | 114 / 156 / 226 | 34 | 0.9 | 4.9 | 10.0 (1.9) | 1.0 | 1.0 (0.2) | 1.6 |
| 3 | warden | average | 79 | 20 | 87 / 117 / 168 | 50 | 0.3 | 2.9 | 8.0 (3.0) | 1.4 | 0.7 (0.1) | 1.1 |
| 3 | warden | good | 75 | 25 | 76 / 83 / 101 | 57 | 0.6 | 2.3 | 6.4 (3.2) | 1.0 | 0.4 (0.2) | 0.8 |
| 3 | warden | expert | 91 | 8 | 74 / 83 / 110 | 67 | 0.6 | 1.4 | 6.6 (3.7) | 1.3 | 0.4 (0.1) | 0.4 |
| 4 | stratos | beginner | 62 | 37 | 143 / 204 / 237 | 31 | 0.6 | 6.3 | 12.2 (2.8) | 1.5 | 0.9 (0.2) | 2.0 |
| 4 | stratos | average | 70 | 29 | 108 / 138 / 235 | 44 | 0.8 | 5.0 | 9.9 (3.5) | 1.3 | 0.9 (0.2) | 1.4 |
| 4 | stratos | good | 95 | 4 | 89 / 101 / 154 | 65 | 0.6 | 1.3 | 8.9 (4.6) | 1.6 | 0.7 (0.0) | 0.6 |
| 4 | stratos | expert | 91 | 8 | 74 / 89 / 178 | 66 | 1.2 | 1.7 | 8.8 (4.5) | 1.5 | 0.5 (0.1) | 0.5 |
| 5 | vantor | beginner | 66 | 33 | 150 / 200 / 358 | 28 | 1.3 | 8.4 | 13.4 (2.3) | 1.1 | 1.6 (0.2) | 2.0 |
| 5 | vantor | average | 62 | 37 | 122 / 199 / 265 | 37 | 0.9 | 7.7 | 12.6 (3.2) | 1.5 | 1.2 (0.3) | 1.9 |
| 5 | vantor | good | 87 | 12 | 90 / 132 / 185 | 56 | 1.0 | 4.8 | 12.0 (4.8) | 1.6 | 1.0 (0.0) | 1.2 |
| 5 | vantor | expert | 87 | 12 | 96 / 134 / 203 | 56 | 1.8 | 3.4 | 11.0 (5.2) | 1.5 | 0.6 (0.2) | 0.8 |

- 24 pursuits per row is a small sample: a share can be off by up to 20 points. "Good" below "average" at D3 is
  noise of that size. The trend over the whole table is what counts.
- From D3 to D5 a beginner's chance stays about the same (62 to 66 %), but the pursuit gets longer (median 156 to
  200 s) and busier (10 to 13 moves). If real players win too often at D5, start with `drainByDifficulty`.
- `caught after`: 20 % / median / 80 %, of the pursuits that ended in an arrest.
- The officer drives alone, without Pulse Disabler, Tracker Dart or a second player. All three help.
- To try a change: edit `Config/SuspectConfig` or `PursuitConfig`, then
  `tools/check.sh build && lune run tools/pursuit/chase.luau 16 all 3`.

### What to change for which symptom

| Players say | Change |
|---|---|
| Too hard at low rank | `SuspectConfig.Pause` and `Tell` up (first two numbers), `Accel` down |
| Boring, it only drives straight | `Pause` down, `Styles.*.weights.run` down |
| No time to react to a move | `Tell` up |
| It gets away on every straight | `Accel`, `Moves.run.speed` and `power` down |
| Always lost at exits | `Styles.*.exit` down, `Moves.exit.spare` up |
| Takes too long | `PursuitConfig` `drainByDifficulty` up, `apartPerSecond` down |

## Driving quality of a fleeing suspect

50 pursuits (difficulty 1, 3 and 5; 98 minutes) with an average officer: **0** overlaps with another car, 19
sudden stops, each a near-collision with a car that got in the way. A sudden stop is more than 16 studs/s lost
in one 0.05 s step.

## Without moves: the bare Resolve model (PursuitLogic spec, 0.1 s steps)

| Difficulty | Clean tail, 40 studs behind | Loose tail, 70 back / 24 across |
|---|---|---|
| D1 | 53.6 s | 59.3 s |
| D2 | 59.9 s | 65.8 s |
| D3 | 63.2 s | 70.9 s |
| D4 | 70.2 s | 81.9 s |
| D5 | 80.5 s | 97.4 s |

- Hanging back (beyond `Pressure.behindMax` = 130 studs) never wins (spec "hanging back never wins").
- Contact never helps: D2 clean tail 59.9 s, the same tail with a suspect contact every 5 s 84.1 s.
- Teams: D3 seconds to take Resolve to 50 %: 1 unit 38.0, 2 units 26.2, 3 units 21.4, 4 units 19.5
  (faster with more officers, never twice as fast). D5 clean tail: solo 80.5 s, two units 54.8 s.
- Service end to end (`IncidentService.spec`, real server boot, officer placed 40 studs behind every 0.1 s):
  request → offer → accept → stop → first stop flees → arrest after **64.0 s** (D1).
- Starter car (132 mph) against a difficulty 1 suspect (119 mph): 13 mph in hand. A suspect's top speed is
  capped at a share of the pursuing car's catalog top speed; `run` goes above it for a few seconds.

## Payouts (PursuitRewards spec)

- D2 clean solo arrest of a 220-credit incident: 512 credits / 195 XP (base + level + clean + quick-stop lines).
- D3 arrest: primary 653 credits; a unit joining at 40 s: 371 credits (share 57 %, floor 40 %).
- Escapes pay no credits, a little XP; abandoned / cancelled pay nothing. Lines always sum to the totals.

## Tuning tables (`Config/PursuitConfig`)

| Group | Key values |
|---|---|
| Resolve | max 100; drain per perfect-weight officer by difficulty 1.7 / 1.35 / 1.1 / 0.92 / 0.78 per s; after 3 s without contact +0.9/s, at most 14 above the lowest value so far; what gadgets and assets took never comes back; regen 1.2/s without visual; speed steps at 75/55/35/20/8 % → ×0.92/0.84/0.72/0.58/0.44 |
| Pressure zone | full weight ≤ 60 studs behind, none past 130; ≤ 18 studs across full, 36 max; speed match within 25 full, 55 max; n-th officer counts 0.6^(n-1); 2 s lockout after a contact |
| Arrest | opens below 35 % Resolve (closes above 42 %); suspect "slow" ≤ 62 % of top speed (≥ 60 mph floor); radius 75; fill 0.12/s (+35 % per extra unit, ×2 cap); 2.5 s standstill confirm; auto-secure after 4 s; bolts after 14 s alone |
| Visual | range 520; grace 4 s; search 35 s (ring 140 → +38/s); updates every 13 s |
| Levels | at 0 / 30 / 90 / 150 / 240 s, ≥ 60 s apart; speed share 0.90–1.00; AI unit L2, air L3, roadblock L4, strip L5; assets never take Resolve below 22 % |
| Gadgets | Pulse Disabler: range 170, 2.5 s lock, 22 s cooldown, −10 Resolve, 3.5 s power cut. Tracker Dart: range 120, once per pursuit, 60 s no-escape |
| Stops | InitiateStop ≤ 140 studs behind, heading alignment ≥ 0.3, light stage ≥ 2; auto-initiate after 0.6 s in position; complying driver waits 75 s |
| Service | ≤ 4 units per incident; 10 s empty grace; 6 s Busy after Code 4; IncidentUpdate ≤ 2 Hz per incident; HUD 8 Hz |
| Schedule | first call 25–45 s, then 90–180 s; accept window 12 s; Request call cooldown 20 s; ambient scan 1 Hz within 400 studs, ≤ 15 rolls, 45 s gap; violators end silently 1000 studs from every unit; limits: active = max(2, ⌈0.75 × players⌉), open calls = max(1, ⌊players / 4⌋) |

## Radio

451 original phrases across three dispatcher voices; 1620 lines rendered (10 incident types × 3 voices × every
form) with no missing keys; the longest line with 36-character map names is 280 characters (cap). Radio text
contains only call signs (from the UserId), server-generated plates and map names — never player text.
`DispatchService` keeps one channel per player: no overlap, priority 3 lines jump the queue, stale lines are
dropped (spec "drops stale lines…").

## In-engine checklist (not covered offline)

1. Boot: `IncidentService`/`DispatchService` start without errors; `IncidentSync` arrives after ClientReady.
2. RequestCall with a deployed car: offer card within a second, 12 s ring, radio subtitle, route line on the map.
3. Accept, drive behind the suspect with lights at stage 2+: stop starts by itself; first stop flees.
4. Hold a clean tail: Resolve bar drains, suspect visibly slows at each step, Arrest Progress opens < 35 %,
   suspect pulls over, Secure confirms in 2.5 s; RewardSummary card; status Busy → Available.
5. Hang back 200 studs: no progress; break line of sight in a tunnel: grace → search ring → escape ~39 s.
6. Ram the suspect: clean bonus lost, no Resolve gained, combo reset.
7. Pulse Disabler / Tracker Dart / Boost inputs and cooldown rings; precision passes raise toasts once.
8. Two players: second attaches from the board; both paid; one leaves → no errors; both leave → closes in 10 s.
9. Server raycast line of sight: verify the Vehicles/Traffic folders are excluded and buildings block sight.
10. Network: PursuitHud ≤ 98 bytes at 8 Hz per officer; watch the client remote budget during a 4-unit pursuit.
11. With the real TrafficService: `setFleeing(id, true, …)` after `pullOver` must resume driving (bolt / driver
    changes mind), ambient promotion works on real traffic, `CarRemoved` fires on release.

12. Suspect moves: the strip on the pursuit panel is readable at speed, amber comes early enough to react, tyre
    smoke is at the rear wheels, a cut looks like steering and not like sliding.
13. Lose a suspect on purpose (stay 200 studs back at difficulty 3): it floors it, then hides in traffic; the
    search ring leads back to it.

## Known gaps

- Street racing spawns one car, not a pair.
- `IncidentService.luau` is ~1100 lines (over the ~500 guideline): the Loader requires every module in
  `Services/`, so splitting needs a helper folder the lead should approve.
- Suspects under cover (tunnels) are not flagged yet (`covered = false`).
