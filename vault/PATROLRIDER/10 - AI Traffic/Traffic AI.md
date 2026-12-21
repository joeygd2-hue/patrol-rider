# Traffic AI

## Purpose
Dense, believable traffic is the content.

## Design specification
Server lane agents (IDM car following, safe lane changes, signals, six personalities, emergency yielding, suspect overrides); clients render pooled local models with dead reckoning. [[GAME_DESIGN]] §2.

## Technical architecture
`Shared/Traffic/TrafficModel` (pure) · `TrafficCodec` (buffer snapshots, unreliable 10 Hz) · server `TrafficService` (population around players, relevancy) · client `TrafficController`.

## Dependencies
RoadGraph, CivilianBuilder, VehicleService poses.

## Implementation status
merged on main, offline-tested (lane-agent traffic, six personalities, radar); awaiting in-engine test

## Testing criteria
10-minute sim with zero overlaps, signal obedience, personality differences, codec size ≤ 900 bytes, contact-report validation.

## Known issues
Collision feel between a client-simulated car and anchored local traffic is unverified in engine.
