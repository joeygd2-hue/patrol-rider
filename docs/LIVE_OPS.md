# Live operations

How PATROLRIDER is run after release: what rotates by itself, what a person changes, and what to watch.
Every change to the live experience needs the owner's approval.

## Rotates by itself (no action)

| What | Rule | Code |
|---|---|---|
| Daily challenges | three per UTC day (easy/medium/hard), the same for every player, drawn so a template does not repeat until its bucket is used up; goals by rank band; rolled again at midnight UTC for players online | `Progression/Daily`, `Config/DailyChallenges`, `ProgressService` |
| Duty streak | paid once per UTC day on the first session; resets after a missed day | `ProgressService`, `Economy.Streak` |
| Weekly leaderboards | new board every Monday 00:00 UTC (week index in the store name: `LB_arrests_w<week>`); old weeks stay readable; all-time boards never reset | `Progression/Leaderboards`, `LeaderboardService` |

## Changed by a person (a code change + release)

| Change | Where | Notes |
|---|---|---|
| Seasonal collection | `Config/Monetization.luau` → `bundle_season.items`, `Config/Customization` items | Cosmetic only. Products already bought keep their items (they are in the profile). Announce dates in game; no countdown pressure. |
| New daily challenge template | `Config/DailyChallenges.luau` | Changing the template list changes future rotations, not the current day's saved challenges. |
| Economy numbers | `Config/Economy.luau`, `Config/Ranks.luau` | Re-run `lune run tools/economy/simulate.luau`; update `docs/reports/economy.md`. Rank thresholds are public: never raise one players already passed in a way that demotes them (rank is derived from XP, so raising a threshold *does* demote). |
| New achievement | `Config/Achievements.luau` | Unlocks retroactively at the player's next progress event if the condition already holds. |
| Badge ids | `Config/Achievements.luau` `badgeId` | `0` = no badge call. |
| Remove a pass from sale | Creator Dashboard (owner) | Owners keep the benefit (live check still true). Never remove the config entry while anyone owns it. |

Avoid: changing `DataService.STORE_NAME` (a full wipe), editing saved data by hand (ProfileStore keys are
session-locked envelopes; use a migration instead), and any change that removes something players bought.

## Watching

| Signal | Where | Healthy |
|---|---|---|
| Credits sources/sinks | Analytics → Economy | sources dominated by `Gameplay`; `Shop` sinks grow with players; no single sku dominating sinks unexpectedly |
| Onboarding funnel | Analytics → Funnels → Onboarding | step 1 (joined) → final tutorial step; first arrest ≥ 50 % of new players (GAME_DESIGN §6) |
| Rank-5 share | Analytics → custom `Commendation` (`id: rank_5`), or the Corporal badge | ≥ 9 % of new players |
| `DutyEvent` mix | Analytics → Custom events | arrests, stops and calls all present; escapes not above arrests |
| Server errors | Developer Console (server) | no `[Data] ERROR`, no `quarantine` lines; `session_lost` kicks rare |
| DataStore budget | Developer Console → DataStores | leaderboard writes skipped only briefly (`LeaderboardService` waits for budget) |
| Analytics drops | `AnalyticsService.droppedCount()` (server console) | near 0; if it grows, raise per-player budget or log less |

## Incidents

- **Data errors spike** (`[Data] ERROR`, many `load_failed` kicks): usually a Roblox DataStore outage. The
  game already kicks rather than playing on unsaved data and retries final saves. Do not publish during
  an outage. Check https://status.roblox.com.
- **A quarantined profile** (`PlayerQuarantine_v1` store, key `<userId>_<time>`): the player got a repaired
  or fresh profile and the original is kept. Restore by migration code, never by hand-writing the
  envelope.
- **Duplicate purchase complaint**: check `profile.receipts` / `profile.products` for the `PurchaseId`;
  `ProcessReceipt` is idempotent, so a duplicate grant indicates a bug — log it S1 in `docs/BUGS.md`.
- **Exploit report** (credits/XP jump): every amount is server-side; check `RankChanged` / economy events
  for the player; `Net.violations(player)` shows rejected remote calls.
