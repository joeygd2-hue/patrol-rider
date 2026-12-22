# Multiplayer

## Purpose
Company on patrol; coordination pays.

## Design specification
16-player servers; shared incidents with contribution-based credit; squads (+5% per squadmate to +20%). [[GAME_DESIGN]] §2.3.

## Technical architecture
Server-authoritative incidents and traffic; client-owned vehicles with server motion validation; `Core/Net` validated, rate-limited remotes.

## Dependencies
All services.

## Implementation status
merged on main, offline-tested (dispatch, incidents, pursuit, rewards); awaiting in-engine test (shared incidents) / wave 2 (squads)

## Testing criteria
Multi-unit pursuit tests with fake players; remote spam and malformed input dropped.

## Known issues
No real multi-client test has been possible.
