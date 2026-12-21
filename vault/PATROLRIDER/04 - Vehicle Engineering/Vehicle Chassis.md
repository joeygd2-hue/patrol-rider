# Vehicle Chassis

## Purpose
Make driving the reason people join: responsive, stable, distinct per vehicle.

## Design specification
Original raycast, single-rigid-body chassis. Pure `ChassisSim.step` (suspension by frequency/damping ratio, combined-slip tyres, torque curve, auto/manual gearbox, RWD/FWD/AWD, ABS/TCS/stability, aero, governed top speed, Focus boost). See [[GAME_DESIGN]] §3.

## Technical architecture
`Shared/Vehicle/ChassisSim` (pure) · client `VehicleController` (PreSimulation forces, wheel visuals) · `InputController` · `CameraController` · server `VehicleService` (spawn, ownership, motion validation). Classic network ownership; Server Authority is a later adapter. [[ARCHITECTURE]] §3, §6.2.

## Dependencies
VehicleBuilder (art), GarageService (backend), WorldService (world), RoadGraph (lead).

## Implementation status
merged on main, offline-tested (chassis, 14 cars, input, camera, motion validation); awaiting in-engine test

## Testing criteria
Offline numeric rig (`tests/sim`): rest stability at 20–240 FPS, 0–60, top speed, braking, skidpad, lane change, slope hold, gearbox behaviour — for every catalog vehicle. In-engine feel: manual checklist in `docs/reports/vehicle-dynamics.md`.

## Known issues
Never run in the Roblox engine. Handling of the two reference games is unmeasured ([[01-reference-games]] §E.1).
