# Brief — Backend, QA and monetization engineer

Player data, economy, purchases, analytics and the service test infrastructure. Follow
`docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §6–§7, `tests/harness/Env.luau` (`Env.extend`),
`src/shared/Types.luau`, `Config/RemoteDefs.luau`, `research/01-reference-games.md` §B.3 and §D,
`research/04-repository-audit.md` §9.1, `research/05` §6, §7, §8, §13, §15, §16, §17 E and Appendix A.

**You own:** `src/shared/Progression/*`, `src/shared/Config/Economy.luau`, `Ranks.luau`,
`Achievements.luau`, `DailyChallenges.luau`, `Monetization.luau`, `src/server/Services/DataService.luau`,
`EconomyService.luau`, `ProgressService.luau`, `GarageService.luau`, `SettingsService.luau`,
`MonetizationService.luau`, `AnalyticsService.luau`, `LeaderboardService.luau`, `src/server/Vendor/*`,
`src/client/Controllers/ProfileController.luau`, `tests/harness/Services.luau`, `tests/specs/backend/*`,
`tools/economy/*`, `docs/TESTING.md`, `docs/BUGS.md`, `docs/MONETIZATION.md`,
`docs/RELEASE_CHECKLIST.md`, `docs/LIVE_OPS.md`, `docs/reports/economy.md`.

Keep every public signature of the stubs you replace (ARCHITECTURE §6.5). Use only the documented API of
`VehicleCatalog` and `Customization` (other owners). No pay-to-win, no loss-recovery products, no revenue
claims. Never persist "owns pass" (free trials and refunds make ownership non-permanent).

## Build order

1. **Harness mocks** `tests/harness/Services.luau` (`install(Env)` via `Env.extend`): DataStoreService
   (incl. OrderedDataStore pages, budgets, failure injection and latency on the virtual clock),
   MemoryStoreService essentials, MessagingService loopback, MarketplaceService (ownership, product info,
   prompts, `ProcessReceipt`, purchase-finished signal, test helpers), AnalyticsService recorder with the
   exact signatures of research/05 §8, TextService filtering, BadgeService, PolicyService. Control surface
   on `env.services`; document it in `tests/README.md`.
2. **Progression & economy (pure):** 12 ranks with public XP thresholds, reward scaling helpers, conduct,
   prestige (cosmetic), profile template with versioned reconcile/migration and deep validation.
3. **`DataService`:** session-locked persistence (vendored ProfileStore, Apache-2.0, with LICENSE and
   NOTICE — or an original lock if it cannot be obtained/verified), an in-memory backend used in Studio
   without API access and in tests, corrupt-data quarantine, autosave, save on leave and shutdown, kick on
   load failure, throttled `ProfileSync` of `Types.PublicProfile` only.
4. **Services:** `EconomyService` (grant with bonuses, rank-ups, `RankChanged`, `Notify` toasts, spend,
   economy analytics), `ProgressService` (career stats, time on duty, conduct, daily challenges with
   deterministic rotation and `ClaimDaily`, login streak, achievements, tutorial progress for
   `TutorialStep`), `GarageService` (`PurchaseVehicle`, `SelectVehicle`, `PurchaseItem`, `ApplyLoadout`
   through `Customization.sanitize`, `SetPlateText` filtered and pass-gated; idempotent, race-safe, error
   codes), `SettingsService` (`UpdateSettings` per-key validation), `MonetizationService` (pass ownership
   cache with retries, `hasPass`, idempotent `ProcessReceipt`; ids of 0 = not configured), 
   `AnalyticsService` (funnels, custom and economy events, rate-limit safety), `LeaderboardService`
   (`GetLeaderboard`; weekly and all-time boards on OrderedDataStore with a Monday reset key scheme, write
   throttling, cached reads; `submit(player, boardId, value)`).
5. **Client `ProfileController`:** latest `PublicProfile`, settings helpers with optimistic update.
6. **Economy pacing simulator** in `tools/economy/` reading the real catalog prices and rank gates;
   `docs/reports/economy.md` with hours to each rank, tier and first upgrade (inside the first session),
   every assumption stated; tune `Economy`/`Ranks` until reasonable and say what "reasonable" was.
7. **QA documents:** `docs/TESTING.md` (strategy; feature × test matrix marking each row offline-tested
   with the spec name or in-engine manual with exact steps; ordered first-Studio-session checklist),
   `docs/BUGS.md` (tracker with severity definitions; log real defects found, including in other owners'
   code, without fixing files you do not own), `docs/MONETIZATION.md`, `docs/RELEASE_CHECKLIST.md`,
   `docs/LIVE_OPS.md`.
8. **Tests:** receipts replayed twice grant once; a failed save never grants; purchases rejected with the
   right code when unaffordable/locked/owned; loadouts sanitized; plates filtered; settings clamped; rank
   boundaries; daily rotation determinism; achievements unlock once; load/save/rejoin, shutdown flush,
   failure injection, corrupt-data recovery, session-lock behaviour.
