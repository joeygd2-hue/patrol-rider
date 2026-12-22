# Brief — Game modes, squads and tutorial engineer

Distinct ways to play, each a finished vertical slice (GAME_DESIGN §5), plus the first-session tutorial
that must put a new player in a pursuit within 60 seconds (GAME_DESIGN §1 pillar 2). Follow
`docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §1, §2, §5, §6, `docs/reports/pursuit.md`,
`docs/reports/traffic.md`, `docs/reports/economy.md`, `docs/reports/ui.md`, the headers of
`IncidentService` (`createScripted`, `getActiveFor`, `Closed`), `TrafficService`, `ProgressService`
(`setTutorialSteps`, `setTutorialValidator`, `event`), `LeaderboardService` (`submit`) and
`Progression/Leaderboards`, `Config/RemoteDefs` (`StartActivity`, `LeaveActivity`, `ActivityState`,
`ActivityCheckpoint`, `Squad*`, `TutorialStep`, `GetLeaderboard`), `Types` (`ActivityState`, `SquadState`,
`LeaderboardEntry`), the UI kit in `src/client/UI/` (Theme, Components, Layout, Motion, Format) and
`MenuController`.

**You own:** `src/shared/Config/Activities.luau`, `src/shared/Activity/*`,
`src/server/Services/ActivityService.luau`, `SquadService.luau`, `TutorialService.luau`,
`src/client/Controllers/ActivityController.luau`, `SquadController.luau`, `TutorialController.luau`,
`ActivityUiController.luau`, `SquadUiController.luau`, `TutorialUiController.luau`,
`src/client/UI/ActivityViews.luau`, `SquadViews.luau`, `TutorialViews.luau`, `tests/specs/modes/*`,
`docs/reports/modes.md`.

Other owners' files you may need to touch: `MenuController` / `MenuViews` (add a **Modes** entry and a
squad entry to the main and pause menus) — keep the change small and additive, and list it in your report.
Everything else: use the public APIs; if one is missing, add the smallest additive function to the owning
module and list it.

## Rules for every mode

- Modes run as **activities inside the same server and world** (no teleports). One activity per player at a
  time; Free Patrol is "no activity". Leaving, dying, despawning or disconnecting ends the activity cleanly.
- **The server decides everything:** start conditions (rank gate, vehicle), timing (server clock), checkpoint
  validation against the server-observed vehicle pose (`VehicleService.getPose`; reject impossible times or
  skipped gates), scores, grades, rewards (`EconomyService.grant` with a `RewardSummary`, reason ids that
  exist in `Config/Economy`), leaderboard submissions, progress events.
- Each mode is a **pure state machine** in `src/shared/Activity/` (explicit `dt` / `now`, injected `Core/Rng`)
  driven by a thin service, so it is unit-testable; the service owns Instances, remotes and other services.
- Rewards use `Economy` activity tables (`Rewards.activity` / grades); add entries to `Config/Economy` only
  if missing (additive edit, list it). No mode may pay more per hour than Free Patrol's typical rate by more
  than the factor stated in `docs/reports/economy.md` (measure it in a test).
- UI per mode with the existing UI kit: an activity HUD strip (title, objective, timer, score/progress,
  next checkpoint distance/arrow), a countdown, a results card (grade S–C, best, rank on the board), and a
  **Modes** screen listing each mode with description, rank gate, best result, and Start. Touch and gamepad
  work everywhere.

## Build order

1. **Framework:** `Config/Activities` (mode ids, titles, descriptions, rank gates, rewards, variants),
   `ActivityService` (`start(player, modeId, variant?)`, `leave(player)`, `getState(player)`, `Ended` signal),
   `StartActivity` / `LeaveActivity` / `ActivityState` / `ActivityCheckpoint` handlers, client
   `ActivityController`, the Modes screen, the activity HUD and results card.
2. **Training / tutorial (most important):** `TutorialService` + `TutorialController` + `TutorialUiController`.
   First join (profile `tutorial.completed == false`) goes straight into a guided first shift from the menu:
   drive to a marker → lights on → radar lock on a scripted speeder → initiate the stop → the suspect flees
   (first stop always flees) → a short, forgiving pursuit at difficulty 1 → arrest → reward card → garage
   hint. Steps are validated on the server through `ProgressService.setTutorialSteps/setTutorialValidator`
   with server-observed facts (never trust `TutorialStep` alone). Skippable; replayable from the Modes
   screen. Measure in a test that the scripted path reaches "pursuit active" in under 60 s of game time.
3. **Highway Enforcement:** a timed shift (e.g. 6 minutes) on the Beltway: verify speeders with radar and
   stop them; score by verified speeders, stops, arrests and accuracy (wrongful stops cost points); weekly
   board.
4. **Time Attack:** 4–6 checkpoint routes over real roads (Beltway sprint, downtown circuit, interchange run,
   tunnel run), generated from the road graph so every gate sits on a lane; gates as client-side visuals
   only; server-validated splits; personal bests and a weekly board per route; ghost-free.
5. **Pursuit Challenge:** fixed scenarios (incident type, difficulty, start location, time limit) built on
   `IncidentService.createScripted`; graded S–C by time and clean score; weekly board.
6. **Elite Pursuit:** rank-gated (rank 9+) level-4/5 suspects with the full asset ladder; bigger reward;
   board.
7. **Squads (Multiplayer Patrol):** `SquadService` (invite, accept/decline, leave, leader, max 4, persists
   while all are in the server), `SquadController` + squad panel (members, invite list of nearby/online
   players, squadmate markers on the minimap through a small additive API if needed), squad bonus passed to
   `EconomyService.grant` via `squadmates` (ARCHITECTURE §6.5) when squadmates work the same incident, shared
   incident offers to the squad.
8. **Tests:** every state machine (start gates, timer expiry, checkpoint order and cheating rejection,
   scoring, grades, rewards, leave/disconnect cleanup), service flows in the harness with fake players and
   the real traffic/incident services, tutorial path timing, squad invites/accept/leave/limits and bonus,
   UI construction for keyboard/gamepad/touch. `docs/reports/modes.md`: each mode's rules, tuning values,
   measured durations/payouts, and an in-engine checklist for the local session.
