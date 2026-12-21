# Radar

## Purpose
The patrol loop's trigger: find the violator yourself.

## Design specification
Front/rear antennas; TARGET (nearest in beam) / LOCK / PATROL windows; auto-lock at limit + threshold; plate reader; server-verified readings. [[02-gta-police-mods]] §4.1.

## Technical architecture
`Shared/Radar/RadarMath` (pure) · client `RadarController` (display state) · server `RadarService` (`RadarLock` verification).

## Dependencies
TrafficController views, VehicleController state, TrafficService/VehicleService poses.

## Implementation status
in progress — traffic & radar engineer (wave 1)

## Testing criteria
Cone/range edges, nearest vs fastest, closing-speed correction, auto-lock, server rejection of out-of-beam locks.

## Known issues
—
