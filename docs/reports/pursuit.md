# Pursuit, dispatch and incidents — report

Owner: dispatch / incident / pursuit engineer. Everything here is **offline-tested** (Lune harness,
`tools/check.sh`); nothing has run in Roblox Studio. Every number below was printed by a committed spec
(`[measure]` lines), run on 2026-12-21. Re-run `tools/check.sh test pursuit` and `tools/check.sh test dispatch`
after changing `Config/PursuitConfig` or `Config/Incidents` and update this file.

## What exists

| Layer | Module | Role |
|---|---|---|
| Pure | `Pursuit/PursuitLogic` (+ `PursuitPressure`, `PursuitVisual`, `PursuitAssets`, `PursuitRewards`, `PursuitTypes`) | Deterministic reducer: phases, Resolve, Arrest Progress, levels/assets, visual → search → escape, gadgets, Focus, Precision combo, credit shares, `RewardSummary` |
| Pure | `Pursuit/PursuitObserver`, `PursuitPasses`, `PursuitHudCodec` | Pose geometry, clean-pass detection, 74-byte HUD packet |
| Pure | `Pursuit/IncidentScheduler`, `IncidentView` | Call / ambient timing and server limits; replicated snapshot, radio mapping, outcome mapping, progress events |
| Pure | `Config/Incidents`, `Config/DispatchLexicon`, `Dispatch/DispatchComposer`, `CallSign`, `RadioQueue`, `RoutePath` | Incident types, original radio grammar in three voices, call signs, one-channel queue, GPS polyline |
| Server | `DispatchService` | Call signs, unit status, per-player priority radio channel |
| Server | `IncidentService` | Scheduling, suspects, `InitiateStop`, 10 Hz PursuitLogic from server poses, radio, rewards, replication |
| Client | `DispatchController`, `PursuitController` | Mirrors, offer card, status, line stream, route, smoothed HUD, gadgets, toasts, actions |

## Measured pursuit durations (PursuitLogic spec, synthetic officer policy, 0.1 s steps)

| Difficulty | Clean tail, 40 studs behind | Loose tail, 70 back / 24 across | Peak level |
|---|---|---|---|
| D1 | 45.6 s | 53.2 s | 2 |
| D2 | 52.0 s | 59.5 s | 2 |
| D3 | 58.8 s | 67.5 s | 2 |
| D4 | 65.8 s | 75.8 s | 2 |
| D5 | 73.3 s | 85.5 s | 2 |

- Hanging back (beyond `Pressure.behindMax` = 130 studs) never wins (spec "hanging back never wins").
- Contact never helps: D2 clean tail 52.0 s vs the same tail with a suspect contact every 5 s 67.0 s.
- Teams: D3 seconds to take Resolve to 50 %: 1 unit 30.4, 2 units 19.0, 3 units 15.5, 4 units 14.2
  (faster with more officers, never twice as fast). D5 clean tail: solo 73.3 s, two units 52.4 s.
- Service end to end (`IncidentService.spec`, real server boot, stub traffic service, officer placed 40 studs
  behind every 0.1 s): RequestCall → offer → accept → auto-initiated stop → first stop flees → arrest at
  **45.1 s** (D1).
- Fairness: starter Sentinel (142 mph) vs a rookie suspect (120 mph): 22 mph in hand; flee top speed is
  capped at 90–98 % of the pursuing car's catalog top speed by difficulty.

## Payouts (PursuitRewards spec)

- D2 clean solo arrest of a 220-credit incident: 462 credits / 232 XP (base + level + clean + quick-stop lines).
- D3 arrest: primary 591 credits; a unit joining at 40 s: 329 credits (share 56 %, floor 40 %).
- Escapes pay no credits, a little XP; abandoned / cancelled pay nothing. Lines always sum to the totals.

## Tuning tables (`Config/PursuitConfig`)

| Group | Key values |
|---|---|
| Resolve | max 100; drain per perfect-weight officer by difficulty 2.4 / 2.0 / 1.65 / 1.4 / 1.2 per s; regen 1.2/s without visual; speed steps at 75/55/35/20/8 % → ×0.92/0.84/0.72/0.58/0.44 |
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
10. Network: PursuitHud ≤ 95 bytes at 8 Hz per officer; watch the client remote budget during a 4-unit pursuit.
11. With the real TrafficService: `setFleeing(id, true, …)` after `pullOver` must resume driving (bolt / driver
    changes mind), ambient promotion works on real traffic, `CarRemoved` fires on release.

## Known gaps

- Street racing spawns one car, not a pair.
- `IncidentService.luau` is ~1100 lines (over the ~500 guideline): the Loader requires every module in
  `Services/`, so splitting needs a helper folder the lead should approve.
- Suspects under cover (tunnels) are not flagged yet (`covered = false`).
