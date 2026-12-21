# UI and HUD

## Purpose
A driving-game interface that never hides the road.

## Design specification
HUD cluster, radar head, lights strip, minimap, dispatch transcript, pursuit HUD, garage with stat deltas and cart, career file, settings; touch and controller first-class. [[GAME_DESIGN]] §8.

## Technical architecture
`Client/UI/*` kit + UI controllers that read gameplay controllers' state and Signals ([[ARCHITECTURE]] §5–6).

## Dependencies
Every client gameplay controller.

## Implementation status
wave 2

## Testing criteria
Construction smoke tests in the harness; layout must be checked on device.

## Known issues
No rendering available offline.
