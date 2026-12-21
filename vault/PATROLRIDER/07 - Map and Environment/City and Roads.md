# City and Roads

## Purpose
A highway-first world built for 140–220 mph pursuit through traffic.

## Design specification
Meridian City: divided 4+4-lane highway loop (≥ 40k studs) with interchanges, tunnels, bridges; downtown grid, commercial, residential, industrial, civic HQ, test track. [[GAME_DESIGN]] §4.

## Technical architecture
`Shared/World/CityPlan` (pure, seeded) → `PlanTypes.Plan` → `RoadGraph` (lead) and `WorldBuilder` (geometry). `WorldService` builds at boot; day/night and weather as Workspace attributes; `EnvironmentController` renders signals/lights/weather locally.

## Dependencies
RoadGraph, GameConfig.

## Implementation status
merged on main, offline-tested (city, roads, lighting, weather, visual upgrade track A); awaiting in-engine test

## Testing criteria
Plan validity (strong connectivity, signals, neighbours), determinism, reachability of every POI, part budget, build runs in the harness.

## Known issues
Visual quality unverified until seen in Studio; streaming radii need in-engine tuning.
