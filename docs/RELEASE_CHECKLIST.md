# Release checklist

Every step that touches the live experience, the Creator Dashboard, passes, products, badges or uploads
needs the **owner's explicit approval** and is done by the owner (or the local session with that
approval). Agents never publish.

## A. Code is ready (cloud session)

- [ ] `main` is green: `tools/check.sh` (build + type check + every spec) — paste the summary line.
- [ ] `docs/BUGS.md` has no open S1, and every open S2 has an owner decision.
- [ ] `Config/GameConfig.Debug`: `MockDataInStudio = true` (Studio only — live servers always use
      DataStores), `AutoDeploy` set as the menu flow requires, `LogLevel = "info"` or `"warn"`.
- [ ] `DataService.STORE_NAME` is `PlayerProfiles_v1` (changing it wipes everyone) and
      `ProfileTemplate.VERSION` migrations exist for every schema change since the last release.
- [ ] `docs/reports/economy.md` re-generated with the release config (`lune run tools/economy/simulate.luau`).
- [ ] Version string bumped in `Config/GameConfig` and noted in the development log.

## B. Verified in the engine (local session)

- [ ] Every check in `docs/TESTING.md` §4 that applies to this release: works, or a logged bug accepted by
      the owner.
- [ ] World and vehicle checklists (`docs/reports/world.md`, `docs/reports/vehicle-dynamics.md`).
- [ ] Performance budgets (`docs/ARCHITECTURE.md` §9) measured on a mid-range phone and a PC.
- [ ] A real save round trip (TESTING D2/D3) on a **test place in the same universe**, not production.

## C. Dashboard configuration (owner)

- [ ] Game passes and developer products created; ids pasted into `Config/Monetization.luau`; bundle item
      lists filled; prices match `docs/MONETIZATION.md` or the doc is updated.
- [ ] Badges created (5 free per 24 h); ids pasted into `Config/Achievements.luau` (`badgeId`). Funnel
      badges first: First Arrest, Corporal.
- [ ] Experience questionnaire / maturity rating answered (target: Minimal — non-lethal, vehicle-based).
- [ ] *Security*: API Services enabled for the live place; HTTP requests off unless a system needs them.
- [ ] Private servers configured if `private_patrol` is sold.
- [ ] Thumbnails and a 30-second trailer that show the actual HUD (research/01 §D.3 items 23–24); no real
      police logos or real vehicle brands.

## D. Publish (owner)

- [ ] Publish to a **test place** first; play 15 minutes with two accounts (session lock: TESTING D4).
- [ ] Make a test purchase of each pass and product on the test place (TESTING M1/M2).
- [ ] Publish to production; keep the previous version number for rollback (Creator Dashboard → version
      history).
- [ ] First hour: watch the server Output in the Developer Console for `[Data]`, `[Monetization]`
      errors; check DataStore request budgets in the console.

## E. After release

- [ ] Day 1: analytics charts appear (economy, onboarding funnel, `DutyEvent`) — TESTING L1.
- [ ] Day 7: compare onboarding funnel (first arrest ≥ 50 %) and rank-5 share (≥ 9 %) with
      GAME_DESIGN §6; replace simulator assumptions with measured rates and re-tune.
- [ ] Record the release and its verification in the development log.

## Rollback

Code rollback: publish the previous version from version history. Data is forward-compatible only within
the same `ProfileTemplate.VERSION`: if the release migrated profiles to a new version, an old server
refuses them ("newer version" kick, nothing overwritten) — so roll forward with a fix instead of back,
or roll back only before any player has joined the new version.
