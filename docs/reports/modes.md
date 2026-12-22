# Game modes, squads and tutorial — report

Owner: modes engineer. Everything here is **offline-tested** (Lune harness, `tools/check.sh`); nothing has run
in Roblox Studio. Every number below was printed by a committed spec (`[measure]` lines) on 2026-12-22:
`VERBOSE=1 tools/check.sh test specs/modes` reproduces them. Re-run after changing `Config/Activities`,
`Config/Economy`, `Config/PursuitConfig` or the city plan, and update this file.

## What exists

| Layer | Module | Role |
|---|---|---|
| Config | `Config/Activities` | modes, variants, rank gates, timing, grades, rewards, reward cooldowns, tutorial / squad tuning, the pay ceiling |
| Pure | `Activity/ActivityCore` | run lifecycle (countdown → running → finished), start gates, grades, base rewards, cooldown, bests, board position, `Types.ActivityState` |
| Pure | `Activity/TutorialScript`, `Enforcement`, `TimeAttack`, `Routes`, `PursuitScenario`, `SquadLogic`, `ActivityEconomy` | one machine per mode (+ its driver glue over injected `Drivers.Deps`), route generation, squads, the pay ceiling |
| Server | `ActivityService` | start / leave / getState / complete / register, remotes, rewards (silent grant + results card), boards, progress events, clean-up |
| Server | `TutorialService`, `SquadService` | the guided first shift; squads, squad bonus hook, backup notices |
| Client | `ActivityController`, `TutorialController`, `SquadController` | mirrors + actions (no UI) |
| Client UI | `ActivityUiController` + `UI/ActivityViews`, `UI/ModesViews`; `TutorialUiController` + `UI/TutorialViews`; `SquadUiController` + `UI/SquadViews` | HUD strip, countdown, results card, Modes page, gates; tutorial card, graduation card, menu banner; squad page, invite card, minimap squadmates |

Every mode runs inside the same server and world as an activity; Free Patrol is "no activity". Starting a mode
deploys the active car at the variant's spawn (kept when already within 80 studs), sets the unit Busy for modes
that should not get dispatch offers, and ends cleanly on LeaveActivity, the car being removed (Return to
station, character death) or disconnect. The server decides start gates, timing, checkpoint validation, scores,
grades, rewards (`EconomyService.grant`, reason `activity`), boards and progress events.

## Modes and tuning

| Mode | Gate | Rules | Grades | Base reward (S ×1.5, A ×1.2, B ×1, C ×0.7) | Cooldown | Board |
|---|---|---|---|---|---|---|
| Training | 1 | drive to a marker 320 studs ahead → lights ≥ Code 2 → server-verified radar lock on a speeder placed ahead → stop (forced flee) → D1 pursuit → arrest; escape → a new runner 4 s later | — | graduation `Economy.Tutorial` (27,000 cr / 400 XP) once, via ProgressService; replays pay nothing | — | — |
| Time Attack | 1 | 4 routes from the lane graph; gates in order, server samples at 10 Hz, interpolated splits, gate radius 60, impossible split (> top speed × 1.15) rejects, false start > 30 studs; limit = par × 2.5 + 20 s | time / par ≤ 1.00 S, ≤ 1.12 A, ≤ 1.30 B, else C | 340 / 70 (Beltway), 320 / 70, 320 / 70, 300 / 65 (Downtown) | 150 s | `timeattack.<route>` best time |
| Highway Enforcement | 2 | 6-min shift on the Beltway: verified speeder (≥ +10 mph, once per car) +100, stop +250, arrest +600, stop/arrest without radar evidence −150, lock on a legal car −40; score × (0.5 + 0.5 × accuracy) | ≥ 3200 S, ≥ 2200 A, ≥ 1200 B | 280 / 55 (+ normal incident pay) | — | `enforcement` |
| Pursuit Challenge | 3 | fixed scenarios (rush_hour D2 150 s, stolen_wheels D3 180 s, downtown_dash D2 150 s); unpaid scripted incident; score = 500 + 900 × time left share + 600 × clean | ≥ 1600 S, ≥ 1350 A, ≥ 1100 B | 760 / 120 | 240 s | `challenge.<scenario>` |
| Elite Pursuit | 9 | robbery getaway D4 start L4 (vault_run) / D5 start L5 (midnight_express), 240 s, full asset ladder scheduled from the start level; same score | as Challenge | 1700 / 195 | 360 s | `elite.<scenario>` (new board) |

Squads: up to 4, any member invites, invites lapse after 30 s, leader hand-over, disband at one member; squad
bonus +5 % per squadmate on the same incident (cap 20 %, `Economy.Squad`) passed as `squadmates` to
`EconomyService.grant`; members within 3,000 studs who are free are told when a squadmate starts an incident and
can JOIN from the squad panel.

## Measured (offline harness)

| Measure | Result |
|---|---|
| Tutorial: PATROL → pursuit active (kinematic driver ≤ 70 studs/s street, ≤ 140 chasing, reaction delays) | **16.2 s** of game time (limit 60 s) |
| Tutorial: whole first shift / pursuit part | 54.2 s / 38.0 s; paid 30,684 cr (27,000 graduation + D1 arrest + commendations) |
| Routes (length, S time) | Beltway Sprint 7,213 studs, 39.0 s · Tunnel Run 6,420, 36.7 s · Interchange Run 3,935, 32.8 s · Downtown Circuit 5,871, 83.9 s |
| Time Attack Beltway Sprint at 85 % of the starter's top speed | 39.8 s, grade A, paid 408 cr (rank 1) |
| Pursuit Challenge rush_hour, clean 40-stud tail | 58.7 s, score 1647, S, paid 1,368 cr / 180 XP; incident paid 0 |
| Elite vault_run (D4, L4 start), clean tail | 55.9 s, score 1790, paid 4,590 cr (rank 9 pay grade) |
| Enforcement test shift (shortened to 90 s): 1 false reading, 1 verified, 1 citation | score 258, grade C, paid 216 cr / 39 XP; the stop resolved in 9.4 s |
| Squad arrest, two squadmates, D1 | 25.7 s; lead paid 2,184 cr including a 104 cr squad bonus |
| UI instances | Activity 123, Modes 204, Tutorial 81 (keyboard, gamepad and touch alike) |

Pay ceiling (`ModeEconomy.spec`): Free Patrol's typical hour (economy report "Typical" profile priced with the
shipped formulas, base before rank pay) is 8,940 / 11,468 / 14,000 / 17,540 / 21,588 cr for bands 1–5.
`docs/reports/economy.md` states no factor, so `Activities.MaxHourlyFactor = 1.5` was chosen. Worst case per hour
(every run an S, back to back): Time Attack 1.21–1.37×, Enforcement 1.47× (counting Free Patrol pay earned
during the shift), Challenge 1.49×, Elite 1.45× of the typical hour at the mode's rank band; XP 1.31–1.48×.

## Shared-file changes (additive)

`Types` (ActivityState result fields, SquadState member status) · `RemoteDefs` (ActivityState payload comment) ·
`Progression/Leaderboards` (`enforcement`, `elite` boards) · `IncidentService` (`ScriptedParams.forceFlee`,
`.rewards`; `cancelScripted`; `setSquadResolver` → `grant.squadmates`) · `MinimapController` (`getOverlay`,
`mapOffset`) · `MenuViews` / `MenuController` (MODES and SQUAD entries, pages) · `docs/BUGS.md` (B-009).

## In-engine checklist (local session)

1. New profile: main menu shows the NEW RECRUIT banner; PATROL deploys at HQ and the first shift starts (card
   STEP 1/6, blue gate up Patrol Drive, minimap diamond). Time PATROL → pursuit on a stopwatch (target < 60 s).
2. Q twice → speeder appears ahead in the same direction; T (or auto-lock) → card advances; close in → stop starts
   by itself → driver flees; pursuit HUD; arrest → reward card, then ACADEMY COMPLETE with +$27,000; GARAGE opens it.
3. SKIP TRAINING mid-shift: back to patrol, no banner on the next menu visit, Training in MODES still works and pays nothing.
4. MODES from the main and pause menus: rank chips, locked Elite text, variants, weekly board loads, START deploys at
   the spawn, 3-2-1-GO, HUD strip under the minimap (touch: below the location sign — check it clears the steering pad).
5. Time Attack: gates stand across the road on every route (Downtown corners, ramp, tunnel), arrow and distance
   correct, splits feel right; drive past a gate's edge (60 studs) and through it at 200+ mph; false start by rolling early.
6. Results card: grade, reward lines sum, NEW PERSONAL BEST, WEEKLY BOARD #n after a few seconds, practice note on
   a quick retry, RETRY / CONTINUE and the Respond / Decline keys; card auto-hides after 20 s.
7. Enforcement: verified speeders count once, a manual lock on a slow car costs points, a stop on an unverified
   car is penalised, the shift ends on the timer with the dispatch status untouched.
8. Challenge / Elite: suspect spawns ahead and flees at once (Elite: roadblock / air / strip from the start),
   no incident reward card, the activity card pays; leaving mid-run cancels the suspect.
9. Squads with two clients: invite card, ACCEPT, green squadmate dots on the minimap, JOIN a squadmate's pursuit,
   squad bonus line on both reward cards, leader hand-over on leave, disband on disconnect.
10. Watch Output for `[Activity]` / `[Tutorial]` / `[Squad]` warnings; MicroProfiler: no per-frame allocation in the
    strip / gates (gates rebuild only when the objective changes).

## Known gaps

- B-009 fixed by the lead (2026-12-22): every `ClientReady` listener now runs; the extra send on profile load stays.
- Speeder placement converts a same-direction car 120–600 studs ahead; without one it falls back to
  `TrafficService.spawnSuspect` near/ahead of the player, whose lane choice is not guaranteed to face the same way
  (not measured).
- Time Attack gates are straight-line segments for the split plausibility check (a lower bound); motion-validator
  resets during a run are not treated specially (the run usually continues; a reset backwards costs time).
- Scenario arrests are not career arrests (unpaid incidents record no duty events) by design, so challenge
  farming cannot inflate the arrest boards; revisit if designers want them counted.
- `ActivityUiController` is 550 lines (slightly over the ~500 guideline).
