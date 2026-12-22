# Audio

## Purpose
Engines, sirens and radio carry half the feeling.

## Design specification
Per-vehicle engine profiles, sirens (wail/yelp/phaser/hi-lo), radio chain, mix buses with user volumes. [[GAME_DESIGN]] §9.

## Technical architecture
`Config/AudioManifest` (ids) · synthesised originals in `assets/audio` (`tools/audio`) · client `AudioController`, `VehicleAudioController`, `RadioController` on the Audio API (AudioPlayer/Wire/AudioEmitter).

## Dependencies
Uploads to Roblox (ids are 0 until then); platform text-to-speech.

## Implementation status
merged on main, offline-tested (part-built cars, mesh loader, lights, 138 items, 64 original sounds not yet uploaded) (assets) / merged on main, offline-tested (HUD, dispatch, pursuit, radar, minimap, menus, garage, settings, touch, runtime audio) (runtime)

## Testing criteria
Loop seams, levels, durations, manifest ↔ file consistency.

## Known issues
No engine/siren audio exists first-party on Roblox; the game is silent for those until the generated files are uploaded.
