# Game Modes

## Purpose
Distinct ways to play, each a finished slice.

## Design specification
Free Patrol, Training, Highway Enforcement, Time Attack, Pursuit Challenge, Elite Pursuit, squads. [[GAME_DESIGN]] §5.

## Technical architecture
`ActivityService` / `ActivityController` running as activities inside the same server.

## Dependencies
IncidentService.createScripted, LeaderboardService.

## Implementation status
wave 2

## Testing criteria
Per-mode state machine tests.

## Known issues
—
