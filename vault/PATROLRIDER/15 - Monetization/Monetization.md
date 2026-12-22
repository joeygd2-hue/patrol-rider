# Monetization

## Purpose
Sustainable without selling power or loss-recovery.

## Design specification
Cosmetic and convenience passes, cosmetic bundles; no pay-to-win. [[GAME_DESIGN]] §7, `docs/MONETIZATION.md`.

## Technical architecture
`MonetizationService` (pass ownership, idempotent ProcessReceipt) · `Config/Monetization` (ids 0 until created).

## Dependencies
DataService, PolicyService.

## Implementation status
merged on main, offline-tested (session-locked data, economy, garage, monetization plumbing, leaderboards)

## Testing criteria
Receipt replay grants once; failed save never grants.

## Known issues
Product and pass ids must be created in Creator Dashboard.
