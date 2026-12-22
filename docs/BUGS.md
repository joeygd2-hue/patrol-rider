# Bug tracker

Every defect found in any system goes here, with the evidence. The finder logs it; the **owner** of the
file fixes it (ownership: `docs/ARCHITECTURE.md` §5, `docs/LOCAL_SESSION.md`). Studio findings from the
local session: paste the Output text verbatim.

## Severity

| Level | Meaning | Examples |
|---|---|---|
| **S1 — blocker** | Boot fails, data loss or corruption, purchase lost or granted twice, exploit that changes another player's data, policy violation | profile overwritten, receipt double-granted, unfiltered text shown |
| **S2 — major** | A core loop (drive, patrol, pursuit, garage) is broken or wrong for many players; no workaround | rewards not paid, vehicle cannot be bought |
| **S3 — minor** | Wrong but with a workaround, or affects few players / an edge case | wrong toast text, rare UI glitch |
| **S4 — cosmetic / tooling** | Polish, docs, test-infrastructure friction | typo, misleading comment |

Status: **open** · **fixed** (commit) · **won't fix** (reason) · **needs engine** (cannot be reproduced offline).

## Open

| ID | Sev | Area / owner | Summary | Evidence | Status |
|---|---|---|---|---|---|
| B-009 | S2 | Net rate limit / lead (`src/shared/Core/Net.luau`) | The per-player token bucket is keyed by remote name but `allow()` runs once per `Net.on` **listener**: every service that listens to the same client remote spends a token from the same bucket. `ClientReady` (rate 0.5, burst 2) has 6 listeners, so only the first two by Loader order (DataService → ProfileSync, TrafficService → TrafficInit) run; IncidentSync, DispatchService.sync, ActivityState and SquadState after ClientReady are dropped and counted as violations. Same engine behaviour (one OnServerEvent connection per listener). Workaround in modes: ActivityState / SquadState are also sent on `DataService.ProfileLoaded` (remote events queue until the client connects). Fix: one `OnServerEvent` connection per remote that runs `allow` + `Check.args` once and dispatches to every handler. | Offline: one `ClientReady` from a fresh player → `Net.violations(player) == 3`, only `TrafficInit` and `ProfileSync` in `env.sent()` (modes engineer, 2026-12-22) | open — lead |
| B-008 | S3 | Economy simulator / backend | After the B-006 fix, live arrest pay = `Economy.Arrest` band × the incident's relative value (1.0 for speeding up to ~2.95 for a robbery getaway) plus the pursuit bonuses of `PursuitConfig.Reward` (clean 35 %, quick stop 25 %, level 8 %/level, precision multiplier). `tools/economy/simulate.luau` still models arrests with `Progression/Rewards.arrest` (weight 1, clean 25 %, no quick-stop bonus), so live progression is probably somewhat faster than `docs/reports/economy.md` says. Not measured. Fix: drive the simulator through `IncidentView.rewardContext` + `PursuitRewards.summary` with a realistic incident mix, then retune `Economy`. | `tools/economy/simulate.luau`, `src/shared/Pursuit/PursuitRewards.luau` on main, 2026-12-21 | open — backend |
| B-007 | S4 | Harness / lead | `Env.luau`'s virtual `os.clock()` starts at 0. ProfileStore ignores session-end messages for 6 s after `os.clock() == 0` (its debounce), so specs must advance > 6 s before simulating another server's request. Live servers are unaffected. Documented in the DataService spec. | `DataService.spec` "saves and steps aside…" | won't fix (documented) |

## Fixed

| ID | Sev | Area / owner | Summary | Fix |
|---|---|---|---|---|
| B-005 | S2 | Pursuit tests | IncidentService spec ignored the commendation rewards paid on a first arrest / first stop. | Lead, 2026-12-21: assertions now add `Achievements.get("first_arrest" / "first_stop").credits`. |
| B-006 | S2 | Economy scale | Two payout tables (Incidents vs Economy). | Lead decision, 2026-12-21: **`Config/Economy` is the single source of payout size.** `Config/Incidents` amounts are relative values (÷ the "speeding" entry) applied by `IncidentView.rewardContext`; `PursuitConfig.Reward.difficultyScale` / `xpScale` are derived from `Economy.Arrest`. Residual modelling gap logged as B-008. |
| B-001 | S2 | Build / lead | `default.project.json` maps `ReplicatedStorage.Assets` to `assets/models`, but git does not keep empty folders, so a fresh checkout fails `rojo build` ("could not be turned into a Roblox Instance… File $path: assets/models"). `tools/check.sh` then silently ran the specs against a stale `build/test.rbxl`, producing 34 bogus world-spec failures. | `assets/models/.gitkeep` committed (backend branch). Lead may prefer to make `check.sh` stop when the build fails. |
| B-002 | S2 | Harness / lead (`tests/harness/Env.luau`) | `task.wait()` / `task.wait(0)` resumed inside the same scheduler pass, so any `while busy do task.wait() end` loop (ProfileStore's shutdown wait) spun forever at 100 % CPU; the DataService spec hung for 10+ minutes. Roblox resumes such waits on the next frame. | Patched in `tests/harness/Services.luau` (backend-owned): zero waits are scheduled 1 µs later, i.e. the next `env.advance` step. The lead may move the fix into `Env.luau`. |
| B-003 | S3 | DataService spec / backend | "persist only reports true once the data is really in the store" expected `receipts == {}` in a key ProfileStore had created with an empty template (no `receipts` field yet). | assertion now checks the purchase id is absent |
| B-004 | S3 | Progression specs / backend | `Progression.spec` pinned literal reward amounts, so any economy tuning broke it. | amounts derived from `Config/Economy` (same formulas checked) |
