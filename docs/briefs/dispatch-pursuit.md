# Brief — Dispatch, incident and pursuit engineer

The pursuit is the main event of the game. Follow `docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §2 and §6, `src/shared/Types.luau`, `Config/RemoteDefs.luau`,
`Traffic/TrafficTypes.luau`, `World/RoadGraph.luau`, `research/02-gta-police-mods.md` §4 (dispatch grammar
with example calls, radio UI states, pursuit ladder, takedown abstraction, scheduling numbers) and §5
(guardrails), `research/05` §4, §13, §17 D.

**You own:** `src/shared/Config/Incidents.luau`, `DispatchLexicon.luau`, `PursuitConfig.luau`,
`src/shared/Dispatch/*`, `src/shared/Pursuit/*`, `src/server/Services/IncidentService.luau`,
`DispatchService.luau`, `src/client/Controllers/DispatchController.luau`, `PursuitController.luau`,
`tests/specs/dispatch/*`, `tests/specs/pursuit/*`, `tests/harness/ext/pursuit.luau`,
`docs/reports/pursuit.md`.

No real-world technique simulation: stopping a suspect is non-contact and fictional (GAME_DESIGN §2.3).
Collisions never help. Dispatch wording is original; radio text never contains unfiltered player text.

## Build order

1. **`PursuitLogic`** — pure, deterministic reducer (explicit `dt`, randomness only through an injected
   `Core/Rng`): phases `Reported → Responding → Pursuit → Escalated → Stopping → Resolved | Failed` plus
   the traffic-stop branch; Suspect Resolve drained by Pressure (per-officer distance, lateral offset,
   relative speed, line of sight; diminishing returns for more officers), gadgets and level assets,
   regenerating without visual, stepping the suspect's speed factor down; Arrest Progress below 35%
   Resolve with a 2.5 s standstill confirm; levels L1–L5 on timers (≥ 60 s apart) with abstract assets;
   visual → grace → last known → search → escaped; clean score, Precision combo, Focus; gadgets (Pulse
   Disabler, Tracker Dart); per-officer contribution with a floor and the squad bonus hook; a
   `Types.RewardSummary` breakdown; a list of events per step.
2. **`Incidents` / `PursuitConfig`:** the launch incident types (GAME_DESIGN §2.4) with difficulty bands,
   compliance odds, flee profiles (`TrafficTypes.DrivingOverride`), vehicle pools, payouts, priority,
   template ids, rank eligibility; difficulty scaled to rank band and vehicle tier (suspect top speed
   never more than a tuned margin above what the pursuing vehicle can reach — read `VehicleCatalog`).
3. **`DispatchComposer` + `DispatchLexicon`** — pure: incident data → `Types.DispatchLine` (text +
   segments + tone) following research §4.2; update forms, acknowledgements, stop outcomes, Code 4; three
   dispatcher personalities; deterministic variation; call signs never derived from the username; lines
   ≤ 280 characters; no immediate repeats.
4. **`DispatchService`** (server): unit status per player, a priority radio queue per player (no overlap,
   higher priority pre-empts, stale updates dropped), call-sign assignment, sends `DispatchLine`.
5. **`IncidentService`** (server): ambient violators and dispatch calls scheduled per research §4.7;
   suspects through `TrafficService.spawnSuspect` / `setDriving`; `InitiateStop(carId)` validated on the
   server (car exists and is a violator/BOLO; player's car close behind with lights at stage ≥ 2), then a
   compliance roll → traffic stop or flee → pursuit (a player's first stop always flees); `PursuitLogic`
   at ~10 Hz from server-observed poses only, outputs applied through `TrafficService`; `PursuitAction`,
   `RespondIncident`, `LeaveIncident`, `RequestCall`, and `ReportContact` kinds `suspect`/`world`
   (re-validated by proximity; only ever costs the reporter); multi-unit incidents; concurrency limits;
   cleanup; rewards through `EconomyService.grant` and `ProgressService.event`; replication
   (`IncidentSync`, `IncidentUpdate`, `IncidentClosed`, `PursuitHud` unreliable ~8 Hz, `RewardSummary`).
   Public API in the module header: `getIncident(id)`, `getActiveFor(player)`, `createScripted(params)`
   (for modes and the tutorial), `Closed` signal `(incidentId, outcome, participants)`.
6. **Client `DispatchController` and `PursuitController`** exactly per ARCHITECTURE §6.4: mirrored
   incident state, offer card with expiry, unit status, radio line stream, route polyline to the active
   incident via `WorldData.get().graph:route`, smoothed HUD state, gadget cooldowns, toasts, actions. Wire
   `InputController.Action` ids `Respond`, `Decline`, `Gadget1`, `Gadget2`, `Secure`, `Boost`. No UI
   instances — the UI engineer consumes your Signals.
7. **Tests:** PursuitLogic scenarios (clean close tail wins in a tuned window; hanging back never wins;
   contact never helps; lost visual → search → escape; regain resumes; level timing; two officers faster
   than one but less than double; arrest needs slow suspect + proximity + standstill; gadget rules; payout
   sums; determinism), composer (grammar order, length, personalities, repeats, every incident renders
   every form), services in the harness with fake players and the traffic service (offer → accept →
   pursuit → resolved pays; decline passes on; InitiateStop rejections; first stop flees; leaving
   mid-pursuit cleans up; remote spam harmless). `docs/reports/pursuit.md` with measured pursuit durations
   by difficulty, tuning tables and an in-engine checklist.
