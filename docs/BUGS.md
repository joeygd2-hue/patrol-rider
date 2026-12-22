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
| B-011 | S2 | Traffic / lead + traffic | **No traffic on the client in the engine**: `Workspace.Traffic` stayed empty for 7 minutes while the server had cars (dispatch offered one). Most likely cause: B-009. TrafficService only sends cars to players whose `ClientReady` it received, and that remote dropped four of six listeners; the engine does not promise which listener runs first, so TrafficService was probably one of the dropped ones. B-009 is fixed; verify in Studio. | `docs/studio/2026-12-22-main-first-boot.md`, problem 2 (local session, 2026-12-22) | fixed by B-009, verified in Studio 2026-12-22 (27 to 35 cars on the client; `docs/studio/2026-12-22-rojo-first-boot.md`) |
| B-013 | S3 | World build / world | Server worst frame 1,739 ms at 2.37 s after boot (plus 428 and 435 ms) on the first-run build; client worst 124 ms. Probably plan generation or the first synchronous build step. | `docs/studio/2026-12-21-first-run.md` (local session) | mostly fixed offline (stream L, 2026-12-22): terrain and road jobs split, 30 ms frame budget; left: plan generation (~0.2 s) in the boot frame and the first Buildings job (60 ms, stream S). Verify in Studio |
| B-014 | S2 | Project file / lead | Studio opened every Rojo build with Soft lighting: on load it derives `LightingStyle` and `PrioritizeLightingQuality` from the legacy `Technology` property and overwrites the file's values. | `docs/studio/2026-12-22-rojo-first-boot.md` (local session, 2026-12-22) | fixed: `"Technology": "Future"` in `default.project.json` (the local session verified that line in Studio) |
| B-008 | S3 | Economy simulator / backend | After the B-006 fix, live arrest pay = `Economy.Arrest` band × the incident's relative value (1.0 for speeding up to ~2.95 for a robbery getaway) plus the pursuit bonuses of `PursuitConfig.Reward` (clean 35 %, quick stop 25 %, level 8 %/level, precision multiplier). `tools/economy/simulate.luau` still models arrests with `Progression/Rewards.arrest` (weight 1, clean 25 %, no quick-stop bonus), so live progression is probably somewhat faster than `docs/reports/economy.md` says. Not measured. Fix: drive the simulator through `IncidentView.rewardContext` + `PursuitRewards.summary` with a realistic incident mix, then retune `Economy`. | `tools/economy/simulate.luau`, `src/shared/Pursuit/PursuitRewards.luau` on main, 2026-12-21 | open — backend |
| B-007 | S4 | Harness / lead | `Env.luau`'s virtual `os.clock()` starts at 0. ProfileStore ignores session-end messages for 6 s after `os.clock() == 0` (its debounce), so specs must advance > 6 s before simulating another server's request. Live servers are unaffected. Documented in the DataService spec. | `DataService.spec` "saves and steps aside…" | won't fix (documented) |

## Fixed

| ID | Sev | Area / owner | Summary | Fix |
|---|---|---|---|---|
| B-010 | S1 | World build / lead | **Boot failure in the engine**: `WorldService.Start failed: The current thread cannot write 'Decoration' (lacking capability PluginOrOpenCloud)`. The world build stopped after its first jobs and Patrol hung on DEPLOYING forever. `Terrain.GrassLength` needs the same capability. The offline harness cannot see capabilities. | Local session hot-fix (pcall), then lead, 2026-12-22: both values set in `default.project.json` (Workspace > Terrain), runtime writes removed; `tools/lint/restricted_writes.py` (data: `tools/lint/restricted-members.json` from the full API dump) runs in `tools/check.sh analyze` and fails on any write or call that needs PluginOrOpenCloud & co.; `WorldBuilder.step` now skips a job that throws (recorded in `failures`, logged) instead of stopping the build. |
| B-012 | S2 | Boot / lead | One failed service left a game that looked alive but could never deploy (menu stuck on DEPLOYING). | Lead, 2026-12-22: `Loader.loadFolder(folder, onFailure)`; the server publishes the first failure as the `BootError` attribute on ReplicatedStorage and the menu shows it; `VehicleService.deploy` gives up after 90 s with `world_not_ready` instead of waiting forever. |
| B-009 | S2 | Net rate limit / lead | Every `Net.on` listener spent a token from the same per-player bucket, so only the first two of six `ClientReady` listeners ran (IncidentSync, dispatch sync, ActivityState, SquadState dropped). Found by the modes engineer. | Lead, 2026-12-22: one `OnServerEvent` connection per remote; rate limit and validation run once per call, then every handler runs in its own thread (an error in one does not stop the others). Regression test in `Core.spec` "runs every listener of a remote on one rate-limit token". The modes' extra send on `ProfileLoaded` stays (harmless). |
| B-005 | S2 | Pursuit tests | IncidentService spec ignored the commendation rewards paid on a first arrest / first stop. | Lead, 2026-12-21: assertions now add `Achievements.get("first_arrest" / "first_stop").credits`. |
| B-006 | S2 | Economy scale | Two payout tables (Incidents vs Economy). | Lead decision, 2026-12-21: **`Config/Economy` is the single source of payout size.** `Config/Incidents` amounts are relative values (÷ the "speeding" entry) applied by `IncidentView.rewardContext`; `PursuitConfig.Reward.difficultyScale` / `xpScale` are derived from `Economy.Arrest`. Residual modelling gap logged as B-008. |
| B-001 | S2 | Build / lead | `default.project.json` maps `ReplicatedStorage.Assets` to `assets/models`, but git does not keep empty folders, so a fresh checkout fails `rojo build` ("could not be turned into a Roblox Instance… File $path: assets/models"). `tools/check.sh` then silently ran the specs against a stale `build/test.rbxl`, producing 34 bogus world-spec failures. | `assets/models/.gitkeep` committed (backend branch). Lead may prefer to make `check.sh` stop when the build fails. |
| B-002 | S2 | Harness / lead (`tests/harness/Env.luau`) | `task.wait()` / `task.wait(0)` resumed inside the same scheduler pass, so any `while busy do task.wait() end` loop (ProfileStore's shutdown wait) spun forever at 100 % CPU; the DataService spec hung for 10+ minutes. Roblox resumes such waits on the next frame. | Patched in `tests/harness/Services.luau` (backend-owned): zero waits are scheduled 1 µs later, i.e. the next `env.advance` step. The lead may move the fix into `Env.luau`. |
| B-003 | S3 | DataService spec / backend | "persist only reports true once the data is really in the store" expected `receipts == {}` in a key ProfileStore had created with an empty template (no `receipts` field yet). | assertion now checks the purchase id is absent |
| B-004 | S3 | Progression specs / backend | `Progression.spec` pinned literal reward amounts, so any economy tuning broke it. | amounts derived from `Config/Economy` (same formulas checked) |
