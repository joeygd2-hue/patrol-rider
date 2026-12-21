# Vehicle Catalog and Progression

## Purpose
Retention through a collection that feels different car to car.

## Design specification
14 vehicles, 5 tiers, invented marques, two free starters, rank gate + credit price. [[GAME_DESIGN]] §3.

## Technical architecture
`Shared/Config/VehicleCatalog` (VehicleDef = summary + chassis spec + BodySpec + audio profile + slots).

## Dependencies
Chassis (vehicle), Ranks/Economy (backend), VehicleBuilder (art).

## Implementation status
merged on main, offline-tested (chassis, 14 cars, input, camera, motion validation); awaiting in-engine test

## Testing criteria
Tier ordering and garage-card numbers asserted against the sim; pacing checked by the economy simulator.

## Known issues
Prices and gates need live data to tune.
