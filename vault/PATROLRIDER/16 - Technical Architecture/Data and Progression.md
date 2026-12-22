# Data and Progression

## Purpose
Persistent career that survives failures.

## Design specification
12 ranks, credits, conduct, career stats, dailies, achievements. [[GAME_DESIGN]] §6.

## Technical architecture
`DataService` (session-locked profiles, in-memory backend for Studio/tests) · `EconomyService` · `ProgressService` · `GarageService` · `LeaderboardService`.

## Dependencies
DataStoreService.

## Implementation status
merged on main, offline-tested (session-locked data, economy, garage, monetization plumbing, leaderboards)

## Testing criteria
Load/save/rejoin, shutdown flush, failure injection, corrupt-data recovery against mocks.

## Known issues
Never run against real DataStores.
