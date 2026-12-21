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
| B-005 | S2 | Pursuit tests / gameplay | `tests/specs/pursuit/IncidentService.spec.luau` asserts `profile.credits == creditsBefore + summary.totalCredits` after the first arrest and the first stop. With the real `ProgressService` the first arrest / first stop also unlock the "First Arrest" / "First Stop" commendations, which pay their own reward, so the two tests fail (`expected 7370 to be 5870`, `expected 5990 to be 5490`: exactly the 1,500 and 500 commendation rewards). The backend behaviour is intended (commendations pay separately, GAME_DESIGN §6); the assertions should add the commendation rewards or compare `summary` lines only. Not edited by backend (not its file). | `tools/check.sh` on branch `worktree-agent-aed545538c2c4f05c` after merging main, 2026-12-21: 2 failures, both in that spec | open — gameplay owner |
| B-006 | S2 | Economy scale / gameplay + backend | Two payout tables exist. `IncidentService` pays `PursuitRewards` amounts built from `Config/Incidents` (arrest base 220–320 cr / 110–160 XP at difficulty 1, × `PursuitConfig.Reward.difficultyScale` 1–2.5), not `Config/Economy.Arrest` (1,300–3,800 cr / 200–250 XP by band), which the pacing simulator and `docs/reports/economy.md` model. Live arrests therefore pay roughly 3–5× fewer credits than the report assumes, and the first paid car would not land in the first session. `EconomyService.grant` adds rank pay and Conduct on top of either (as documented by both modules), so nothing is counted twice. Fix: one table — either `PursuitRewards.basePay` reads `Economy.Arrest` (via `Rewards.arrestBase`), or the backend re-runs the simulator with the `Incidents` amounts and re-tunes. Needs a decision by the lead. | `src/shared/Config/Incidents.luau`, `src/shared/Config/PursuitConfig.luau:192`, `src/shared/Pursuit/PursuitRewards.luau` on main, 2026-12-21 | open — lead decision |
| B-007 | S4 | Harness / lead | `Env.luau`'s virtual `os.clock()` starts at 0. ProfileStore ignores session-end messages for 6 s after `os.clock() == 0` (its debounce), so specs must advance > 6 s before simulating another server's request. Live servers are unaffected. Documented in the DataService spec. | `DataService.spec` "saves and steps aside…" | won't fix (documented) |

## Fixed

| ID | Sev | Area / owner | Summary | Fix |
|---|---|---|---|---|
| B-001 | S2 | Build / lead | `default.project.json` maps `ReplicatedStorage.Assets` to `assets/models`, but git does not keep empty folders, so a fresh checkout fails `rojo build` ("could not be turned into a Roblox Instance… File $path: assets/models"). `tools/check.sh` then silently ran the specs against a stale `build/test.rbxl`, producing 34 bogus world-spec failures. | `assets/models/.gitkeep` committed (backend branch). Lead may prefer to make `check.sh` stop when the build fails. |
| B-002 | S2 | Harness / lead (`tests/harness/Env.luau`) | `task.wait()` / `task.wait(0)` resumed inside the same scheduler pass, so any `while busy do task.wait() end` loop (ProfileStore's shutdown wait) spun forever at 100 % CPU; the DataService spec hung for 10+ minutes. Roblox resumes such waits on the next frame. | Patched in `tests/harness/Services.luau` (backend-owned): zero waits are scheduled 1 µs later, i.e. the next `env.advance` step. The lead may move the fix into `Env.luau`. |
| B-003 | S3 | DataService spec / backend | "persist only reports true once the data is really in the store" expected `receipts == {}` in a key ProfileStore had created with an empty template (no `receipts` field yet). | assertion now checks the purchase id is absent |
| B-004 | S3 | Progression specs / backend | `Progression.spec` pinned literal reward amounts, so any economy tuning broke it. | amounts derived from `Config/Economy` (same formulas checked) |
