# Testing

How PATROLRIDER is tested, what each feature's evidence is, and the in-engine checks that only the
**local session** (Roblox Studio on the owner's computer, `docs/LOCAL_SESSION.md`) can run.

Status words used below: **offline-tested** (a spec under `tests/specs/` exercises it in the Lune harness
and passes in `tools/check.sh`) · **in-engine manual** (needs Studio; steps in §4) · **both**. Nothing in
this repository has been tested in Studio until the development log
(`vault/PATROLRIDER/21 - Development Logs/Development Log.md`) says so.

## 1. Strategy

| Layer | What it proves | Where |
|---|---|---|
| Rojo build | the place assembles; every file maps to an instance | `tools/check.sh build` |
| Strict type check (luau-lsp, current Roblox definitions) | API names, argument types, nil-safety | `tools/check.sh analyze` |
| Pure unit specs | formulas, schemas, rotations, rules — deterministic, fast | `tests/specs/*/` (`Progression`, `ProfileSchema`, `RoadGraph`, `ChassisSim`, `PursuitLogic`, …) |
| Service specs in the harness | real service modules booted on an emulated DataModel with a virtual clock; remotes fired as a client would; cloud services replaced by strict mocks (`tests/harness/Services.luau`, documented in `tests/README.md`) with failure injection, latency, budgets | `tests/specs/backend/*`, `tests/specs/vehicle/VehicleService.spec.luau`, … |
| Boot integration | every server service and client controller boots without errors | `tests/specs/integration/Boot.spec.luau` |
| Simulators | numeric claims (dynamics, economy pacing) come from scripts, not estimates | `tests/sim`, `tools/economy/simulate.luau` → `docs/reports/` |
| In-engine manual | physics, rendering, audio, real networking, real Roblox cloud services, feel | §4, run by the local session |

Rules: every bug fixed gets a regression spec when it can be reproduced offline; never weaken a test to
make it pass; report numbers only from commands that were run.

What the harness cannot show: physics and collisions, rendering and UI layout, audio, real replication
and latency, real DataStore/MessagingService behaviour across servers, MarketplaceService prompts and
receipts, the text filter's real decisions, badge awards, analytics dashboards. All of these are in §4.

## 2. Running the tests

```bash
tools/check.sh                 # build + type check + every spec
tools/check.sh test backend    # specs whose path contains "backend"
lune run tools/economy/simulate.luau   # economy pacing tables (after a build)
```

## 3. Feature × test matrix (backend, data, economy, monetization)

Other systems keep their own matrices in their reports (`docs/reports/world.md`,
`docs/reports/vehicle-dynamics.md`, `docs/reports/pursuit.md`).

| Feature | Evidence | Status |
|---|---|---|
| Profile schema: defaults, deep validation, clamping, migration v1→v2, newer-version refusal | `backend/ProfileSchema.spec.luau` | offline-tested |
| Every catalog starter owned by new and existing profiles | `backend/DataService.spec.luau` ("gives new and existing profiles every starter") | offline-tested |
| Session-locked load/save (ProfileStore), autosave, save on leave | `backend/DataService.spec.luau` (persistent backend) | offline-tested; in-engine D1–D3 |
| Shutdown flush (BindToClose), PlayerRemoving + shutdown saves once | `DataService.spec` | offline-tested; in-engine D3 |
| Failure injection: load retries, kick on load failure, final save retried, write conflicts | `DataService.spec` | offline-tested |
| Corrupt data quarantine (non-profile value, unreadable, repaired), refuse to overwrite what could not be copied | `DataService.spec` (corrupt data) | offline-tested |
| Session locking across servers: wait, steal after timeout, kicked when stolen, step aside on request | `DataService.spec` (session locking) | offline-tested; in-engine D4 |
| ProfileSync: public fields only, ≤ 4 Hz, immutable snapshots | `DataService.spec` | offline-tested; in-engine D1 |
| In-memory backend in Studio (never touches real stores) | `DataService.spec` | offline-tested; in-engine D1 |
| Grants with rank pay, Conduct and squad bonuses, applied once | `backend/EconomyService.spec.luau` | offline-tested |
| Rank boundaries, RankChanged once per grant, rank toast, progression analytics | `EconomyService.spec`, `Progression.spec` | offline-tested; in-engine E1 |
| Spend / atomic purchase (charge and deliver together or not at all) | `EconomyService.spec` | offline-tested |
| Economy analytics (source/sink, transaction type names, ending balance) | `EconomyService.spec` | offline-tested; live dashboard L1 |
| Analytics budget, custom-name cap, funnel sessions, onboarding funnel | `EconomyService.spec` (AnalyticsService) | offline-tested; live dashboard L1 |
| Career stats, top speed as a maximum, unknown events ignored, per-call caps | `backend/ProgressService.spec.luau` | offline-tested |
| Conduct up/down and clamped | `ProgressService.spec`, `Progression.spec` | offline-tested |
| Daily challenges: deterministic rotation, progress, ClaimDaily once, rollover while online | `ProgressService.spec`, `Progression.spec` | offline-tested; in-engine P2 |
| Login streak once per UTC day, reset after a gap | `ProgressService.spec` | offline-tested |
| Achievements unlock once, pay once, badge only when configured | `ProgressService.spec` | offline-tested; in-engine P3 (real badge) |
| Tutorial: only the next step, replays ignored, completion paid once, owner veto | `ProgressService.spec` | offline-tested; in-engine P4 once the tutorial exists |
| Time on duty while a vehicle is deployed | `ProgressService.spec` | offline-tested; in-engine P1 |
| Vehicle purchase: codes unknown/locked/insufficient/owned, idempotent, race-safe | `backend/GarageService.spec.luau` | offline-tested; in-engine G1 |
| Item purchase: rank and pass gates | `GarageService.spec` | offline-tested; in-engine G2 |
| Loadouts sanitized through `Customization.sanitize`; malformed loadouts rejected at the remote | `GarageService.spec` | offline-tested; in-engine G2 |
| Plates: pass-gated, normalised, filtered, kept on filter outage, re-filtered on join, lapse fallback | `GarageService.spec` | offline-tested; in-engine G3 (real filter) |
| Settings: per-key validation, clamping, authoritative re-sync | `backend/SettingsService.spec.luau` | offline-tested; in-engine S1 |
| Client profile cache, optimistic settings, coalesced patches, server correction | `backend/ProfileController.spec.luau` | offline-tested; in-engine S1 |
| Passes: ownership on join with retries, trials, purchase event, lapse at refresh, never persisted | `backend/MonetizationService.spec.luau` | offline-tested; in-engine M1 (needs real pass ids) |
| Receipts: replayed twice grant once, durable before PurchaseGranted, failed save never grants, concurrent duplicates | `MonetizationService.spec` | offline-tested; in-engine M2 (needs real product ids) |
| Leaderboards: sums/bests in the profile, throttled budget-aware writes, Monday reset, cached reads | `backend/LeaderboardService.spec.luau` | offline-tested; in-engine B1 |
| Cloud-service mocks behave like the documented APIs | `backend/ServiceMocks.spec.luau` | offline-tested |
| Economy pacing | `tools/economy/simulate.luau` → `docs/reports/economy.md` | simulated (model, not telemetry) |

## 4. In-engine manual checks — for the local session

Addressed to the local session. Do them in Studio from a fresh build of `main`
(`rojo build -o build/PATROLRIDER.rbxlx`, open it, or `rojo serve` + the plugin). "Output" means the
Studio Output window; copy every error or warning verbatim into your report. Record each check as
**works / broken (with Output) / feels wrong (specifics)** in `coordination/from-local.md`, and log
defects in `docs/BUGS.md`.

**Getting test credits and XP.** Never commit these edits. Before pressing Play, temporarily raise
`Economy.StartingCredits` in `src/shared/Config/Economy.luau` (e.g. to `2_000_000`); every Play starts a
fresh in-memory profile, so it takes effect at once. For XP, use the command bar in the **Server** view
during Play (Test tab → Current: Server):

```lua
local p = game.Players:GetPlayers()[1]
require(game.ServerScriptService.Server.Services.EconomyService).grant(p, { xp = 6500, credits = 0, reason = "admin" })
```

If that line prints nothing and the rank does not change, Studio has given the command bar its own copy of
the module (unverified behaviour): note it in your report and use the `StartingCredits` route only.

### Data (D)

- **D1 — Studio uses memory, profile arrives.** Leave *Game Settings → Security → Enable Studio Access to
  API Services* off. Press Play. Expected: Output has `[Data] backend: memory`, no `[Data]` errors; within
  a second the HUD/garage (when UI exists) shows 5,000 credits, rank Cadet. Until UI exists, in the Server
  command bar: `print(require(game.ServerScriptService.Server.Services.DataService).getProfile(game.Players:GetPlayers()[1]).credits)`
  → `5000` (same command-bar caveat as above).
- **D2 — Real save and reload (only with the owner's approval; uses the real DataStore of the experience).**
  Turn API access on and set `GameConfig.Debug.MockDataInStudio = false` locally (do not commit). Play,
  change a setting (D1 command bar or the settings UI), stop. Play again. Expected: `[Data] backend:
  datastore`; the setting is still changed; no `session_lost` kick. Restore both switches afterwards.
- **D3 — Shutdown flush.** With D2's setup, Play, change a setting, then stop the session within 5 seconds.
  Play again. Expected: the change survived; Output shows no `ProfileStore` warnings about unreleased
  sessions on the second start.
- **D4 — Two servers, one account (needs a published test place; owner's approval).** Join the place on
  two devices with the same account. Expected: the first device is kicked with "Your data is now open on
  another server…"; the second loads the latest data within ~10 s (or ~40 s if the first device crashed).

### Economy and progression (E, P)

- **E1 — Rank-up.** Play, run the XP command with `xp = 500`. Expected: a "Promoted to Trooper" toast (or,
  before UI exists, a `[Economy] … promoted 1 -> 2` line in Output); the public profile's `rank` is 2.
- **P1 — Time on duty.** Drive for three minutes, then exit the vehicle (Y). Expected (Server command bar):
  `getProfile(p).stats.time_on_duty` is about 180 (±60: sampled every minute).
- **P2 — Daily challenges.** Play. Expected: `getProfile(p).daily.challenges` has three entries (easy,
  medium, hard) and every tester on the same UTC day sees the same three ids.
- **P3 — Badges (after real badge ids are pasted into `Config/Achievements`; published place).** Complete
  a first traffic stop. Expected: the "First Stop" commendation toast and the Roblox badge notification.
- **P4 — Tutorial (once the tutorial UI exists).** Play the guided first shift. Expected: each step
  advances once; finishing pays 27,000 credits and 400 XP once; replaying a step does nothing.

### Garage (G)

- **G1 — Buy a vehicle.** Raise starting credits (see above), Play, gain rank 3 (XP 1,500), open the garage
  and buy the Halberd Outrider. Expected: credits drop by exactly 42,000, the car appears as owned,
  buying again shows "owned" and charges nothing. At rank 2 the same button must say locked.
- **G2 — Customization.** Buy a paint, apply it, deploy. Expected: the car wears it; a paint you do not own
  never appears on the car even if selected.
- **G3 — Plates (needs the Custom Plates pass id configured and owned by the tester).** Set plate text
  `MHP 1`. Expected: the plate shows `MHP 1` for you and for a second player. Try an offensive word.
  Expected: rejected with a "filtered" message; the old plate stays.

### Settings (S)

- **S1 — Settings round trip.** Drag a volume slider quickly, switch speed unit to km/h. Expected: the UI
  responds immediately; Output shows no `UpdateSettings` rate warnings; after D2-style reload the values
  persist. Setting an impossible value (if the UI allows it) snaps back within half a second.

### Monetization (M) — test place only, owner's approval for every dashboard change

- **M1 — Pass purchase.** With a real pass id in `Config/Monetization`, buy it in Studio's test purchase
  flow. Expected: a "<pass> unlocked" toast; `hasPass` true immediately; after rejoin still true (looked
  up live, never saved).
- **M2 — Developer product.** With a real product id and items, buy it (Studio test purchase). Expected:
  one toast, items owned once; buying a second time increases the product count to 2; no duplicate items;
  Output shows no `ProcessReceipt` errors.

### Leaderboards (B)

- **B1 — Board writes (published place).** Make two arrests, wait two minutes, then
  `GetLeaderboard("arrests")` from the UI. Expected: you appear with 2 on the weekly and all-time boards.

### Live (L) — after publishing

- **L1 — Analytics.** 24 hours after a play session, Creator Dashboard → Analytics → Economy / Funnels /
  Custom events. Expected: Credits sources and sinks, the Onboarding funnel, `DutyEvent` custom events.

## 5. First Studio session — ordered checklist for the backend

Run after the world checklist in `docs/reports/world.md`:

1. Play; copy the full Output; confirm `[Data] backend: memory` and no `[Data]`, `[Economy]`,
   `[Monetization]`, `[Progress]`, `[Leaderboard]` or `[Analytics]` errors.
2. D1 (profile arrives).
3. E1 (rank-up) — also tells us whether the command bar shares the module cache.
4. P2 (daily challenges present).
5. P1 (time on duty) while doing the driving checks.
6. G1 and G2 if the garage UI exists; otherwise skip and say so.
7. S1 if the settings UI exists.
8. Stop; play again; confirm nothing persisted (memory backend) — the expected behaviour in Studio.
9. Report in `coordination/from-local.md` under "RE: backend first run".
