# Vehicle Customization

## Purpose
Self-expression and a credit sink that never sells power.

## Design specification
Exterior, lighting, sirens, interior and balanced setup trade-offs; persisted per vehicle. [[GAME_DESIGN]] §3.

## Technical architecture
`Shared/Config/Customization` (slots, items, sanitize) · `VehicleBuilder.applyLoadout` · server `GarageService` (purchase, apply, plate filtering).

## Dependencies
VehicleCatalog, DataService, MonetizationService (cosmetic pass items), TextService filtering.

## Implementation status
merged on main, offline-tested (part-built cars, mesh loader, lights, 138 items, 64 original sounds not yet uploaded) / merged on main, offline-tested (session-locked data, economy, garage, monetization plumbing, leaderboards)

## Testing criteria
Every item applies without error; sanitize rejects unknown/unowned/foreign-slot items; plate text filtered.

## Known issues
Part-built visuals only until meshes are imported.
