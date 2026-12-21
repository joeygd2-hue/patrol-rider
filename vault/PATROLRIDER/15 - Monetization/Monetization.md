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
in progress — backend engineer (wave 1)

## Testing criteria
Receipt replay grants once; failed save never grants.

## Known issues
Product and pass ids must be created in Creator Dashboard.
