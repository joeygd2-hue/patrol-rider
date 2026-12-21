# Pursuit

## Purpose
The main event.

## Design specification
Resolve + Arrest Progress, pressure zone, levels L1–L5 with dispatch assets, gadgets, Precision combo, Focus, visual-lost/search/escape. Non-contact by design. [[GAME_DESIGN]] §2.3.

## Technical architecture
`Shared/Pursuit/PursuitLogic` (pure reducer) · server `IncidentService` · client `PursuitController`.

## Dependencies
TrafficService suspect API, VehicleService poses, EconomyService, ProgressService.

## Implementation status
merged on main, offline-tested (dispatch, incidents, pursuit, rewards); awaiting in-engine test

## Testing criteria
Scenario tests: clean tail wins, hanging back never wins, contact never helps, escape path, level timing, co-op scaling, payout sums.

## Known issues
Tuning needs real play.
