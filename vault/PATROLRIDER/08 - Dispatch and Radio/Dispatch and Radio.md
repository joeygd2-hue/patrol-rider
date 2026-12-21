# Dispatch and Radio

## Purpose
Make every call feel like a call.

## Design specification
Grammar: tone · addressee · incident · vehicle · location · response code; updates and Code 4; three dispatcher personalities; text always, voice through platform text-to-speech with a radio filter. [[02-gta-police-mods]] §4.2–4.3.

## Technical architecture
`Shared/Dispatch/DispatchComposer` + `Config/DispatchLexicon` (pure) · server `DispatchService` (priority queue, unit status) · client `DispatchController` · `RadioController` (voice/tones).

## Dependencies
IncidentService, RoadGraph.describe, AudioTextToSpeech (rate limited: 1 + 6×CCU per minute).

## Implementation status
in progress — dispatch & pursuit engineer (wave 1) (logic) / not started — wave 2 (voice + panel)

## Testing criteria
Composer: grammar order, ≤ 280 chars, no immediate repeats, every incident renders every form.

## Known issues
Voice quality and rate limits can only be judged in a live server.
