# Audio pipeline

All PATROLRIDER sound is original: synthesised offline from oscillators, shaped noise and damped
resonances in `tools/audio/` (Python 3 + numpy, ffmpeg/libvorbis for OGG). Nothing is recorded or
downloaded. Roblox has no usable tone generator in live games (research/05 §9.4), so every loop is
shipped as an audio asset and shaped at runtime (PlaybackSpeed, cross-fades, filters, the mixer).

Nothing here has been heard in Roblox yet: everything is **offline-tested only** until the Studio
checklist at the end has been walked.

## Commands

```bash
python3 tools/audio/build.py                 # synthesise everything, regenerate manifests, verify
python3 tools/audio/build.py --only siren_wail
python3 tools/audio/build.py --manifest-only # rewrite manifests from the files on disk (merges)
python3 tools/audio/verify.py --determinism  # re-verify; also rebuild in a temp dir and compare bytes
python3 tools/audio/test_audio.py            # tool self-tests (siren patterns, UI balance, mix rules ...)
python3 tools/audio/analyze.py [ids] [--report]  # loudness, centroid, engine lines; --report writes docs/reports/audio.md
python3 tools/audio/mixsheet.py              # scene-by-scene mix estimate from the live Luau config
python3 tools/audio/apply_ids.py uploads.csv # write uploaded asset ids into the manifest + ledger
```

`tools/check.sh` runs the Luau specs (`tests/specs/art/Audio.spec.luau`, `tests/specs/ui/Audio.spec.luau`,
`tests/specs/audio/EngineModel.spec.luau`); they check the manifest against the files, the last
`verify.py` report, the runtime graph and the engine model. They do not re-run Python.

## Files

| Path | What |
|---|---|
| `tools/audio/dsp.py` | primitives: loop-safe (circular) filtering, shaped noise, periodic phase, levelling |
| `tools/audio/engines.py` | engine synthesis: nine profiles x six layers, turbo, supercharger, pops |
| `tools/audio/sounds.py` | sirens, horns, tyres, road, wind, impacts, radio, radar, ambience |
| `tools/audio/music.py` | menu music fallback, loading bed, headquarters ambience |
| `tools/audio/ui_sounds.py` | the UI cue family |
| `tools/audio/catalog.py` | every id: bus, loop, base volume, RMS target, refRpm, upload priority |
| `tools/audio/build.py` | renders, encodes, writes the manifests and `upload_list.csv`, keeps uploaded ids |
| `tools/audio/verify.py` | import rules, levels, seams, determinism -> `assets/audio/report.json` |
| `tools/audio/apply_ids.py` | uploaded ids -> `AudioManifest.luau` and `assets/audio/uploads.json` |
| `tools/audio/legacy_hashes.json` | sha256 of the 64 files published before the ledger existed |
| `tools/audio/analyze.py`, `mixsheet.py` | measurements and the mix estimate (`docs/reports/audio.md`) |
| `assets/audio/<folder>/<id>.ogg` | 114 files, mono 44.1 kHz Vorbis q4, about 3.4 MB |
| `src/shared/Config/AudioManifest.luau` | generated; `{ [id]: { asset, bus, loop, baseVolume, refRpm?, file? } }` |
| `src/shared/Config/EngineAudio.luau` | engine character per profile, vehicle overrides, model constants |
| `src/shared/Config/AudioMix.luau` | buses, levels, ducking, compressor / limiter, 3D, reverb, speed sounds, music, scenes |
| `src/shared/Config/Sirens.luau` | siren sets and horns -> sound ids |
| `src/shared/Audio/EngineModel.luau`, `AudioMath.luau` | pure runtime maths (unit-tested) |
| `src/client/Controllers/AudioController.luau` + `Audio/*` | mixer graph, players, scenes, zones, engine voices, car effects |
| `src/client/Controllers/VehicleAudioController.luau` | per-car engines, sirens, horns, speed sounds, scenes |

## How each sound is made

### Engines (`engines.py`)

Each profile is a layout plus a character: firing pattern (inline-4 every 180 deg, V6 120 deg with
alternating banks, cross-plane V8 90 deg with the uneven 1-8-4-3-6-5-7-2 bank pattern that makes the
burble, flat-plane V8, V10 72 deg, V12 60 deg), per-bank exhaust pipes (delay comb + resonances,
crossover blending), muffler low-pass that opens with load, tailpipe radiation, intake roar through an
airbox, valve train ticks, per-cylinder timing / amplitude jitter, cam lope at idle, saturation,
afterfire on the overrun. Every exhaust event is a steep-front pulse (rise `edge` ms, exponential
decay scaled with rpm), so the spectrum falls about 6 dB/octave like a real exhaust, not like a sine.

| profile | sounds like | idle / redline | used by |
|---|---|---|---|
| `i4_compact` | small four, buzzy | 850 / 6900 | dart |
| `v6_sedan` | smooth six, civil | 800 / 6300 | sentinel |
| `v6_turbo` | six with turbo whistle and blow-off | 800 / 6900 | vantage, stratos |
| `v8_suv` | big, dark, heavy V8 | 750 / 6200 | outrider, outrider_hp (+ turbo) |
| `v8_sedan` | police cross-plane V8 burble | 800 / 6600 | sentinel_pi, warden |
| `v8_muscle` | big-cam lope, loud crackle | 780 / 7000 | fury, fury_interceptor, warden_srx (+ supercharger) |
| `v10_super` | mid-engine V10 howl, sharp | 1000 / 8600 | vantor |
| `v12_exotic` | silky V12 scream | 900 / 7600 | kestrel |
| `v8_hyper` | flat-plane twin-turbo hypercar | 900 / 8000 | apex |

Six loops per profile: `idle` (3 lope periods of 1.4 s), `low` (2.1 x idle), `high` (0.8 x redline),
`mid` (geometric mean), and the closed-throttle `off_low` (1.15 x low) and `off_high`. Each loop
holds a whole number of engine cycles at its exact `refRpm` (written to the manifest), levelled to
-16 dBFS RMS. Extras: `turbo_whistle` (3.7 kHz, loop), `turbo_blowoff`, `supercharger_whine`
(three-lobe blower at 4000 rpm, loop), `exhaust_pop_1..3`.

### Engine at runtime (`Audio/EngineModel`, `Config/EngineAudio`)

- **Audio rpm** follows the drivetrain rpm (35 ms). During an upshift the drivetrain's clutch-open
  rpm free-revs; the sound ignores that and glides to `rpm x shiftDrop` (70 ms) with the overrun
  loops and a `cutDb` dip, then barks (`exhaust_pop_2`, `bark`) and bumps `bumpDb` when the clutch
  bites. Downshifts blip up to `rpm / shiftDrop`.
- **Cross-fade**: the idle loop hands over to the bands around `idle x 1.55` (no load) .. `x 1.2`
  (full load). The rest splits on / off throttle by `load^0.7` and within each group by log-rpm,
  handing over at the geometric mean of neighbouring `refRpm`s over 0.45 octave. Gains are
  `sqrt(weight)` (equal power); idle and overrun get `idleDb` / `offDb`.
- **Pitch** of every loop = audio rpm / `refRpm` (0.3 .. 3); in practice 0.7 .. 1.4.
- **Level** over the rev range from `loudIdleDb` to `loudRedlineDb`.
- **Limiter**: at 98.5 % of the redline with throttle >= 0.6 the local car's `AudioTremolo` chops
  the engine at `limiterHz`.
- **Overrun**: lifting above 45 % of the redline pops at `crackle` per second for 0.9 s.
- **Turbo**: boost spools with load above 30 % of the rev range (0.55 s), the whistle follows boost;
  a lift with boost >= 0.45 plays the blow-off. **Supercharger**: whine pitched by rpm / 4000,
  louder with load.
- The local car's chain: layers -> `EngineIn` -> `EngineLoad` low-pass (3.2 kHz off throttle ->
  16 kHz on) -> `EngineLimiter` tremolo -> engine bus. Other cars: one emitter group per car, rpm and
  gear guessed from replicated speed, throttle from acceleration.

### Sirens and horns (`sounds.py`)

Electronic siren driver (saturated sine) into a horn-speaker band-pass. Patterns checked against
typical published electronic-siren figures (no recordings): `siren_wail` 650-1475 Hz, 5.2 s per sweep
(~11.5 cycles/min); `siren_yelp` same range, 0.32 s (~188/min); `siren_phaser` 800-1650 Hz, 0.08 s
(~12.5 Hz); `siren_hilo` 725 / 975 Hz, 1.1 s cycle; `siren_mechanical` (rotary growl), `siren_rumbler`
(low woofer layer), `siren_airhorn`. Horns: `horn_standard`, `horn_dual`, `horn_deep` (held loops),
`horn_short` (chirp); the Air Horn item uses `siren_airhorn`. Other cars' sirens: siren distance
bounds 25-1400 studs, air-absorption low-pass 16 kHz at 60 studs -> 2.2 kHz at 1200, Doppler from
radial velocity (speed of sound 1225 studs/s, scale 1.2).

### Speed sounds (`sounds.py`, `Audio/CarEffects`)

`road_rumble` is tyre roar (road-texture rumble 40-300 Hz + the tread's air-pumping band near 900 Hz
+ hiss); `road_wet` spray (hiss, droplet fizz, surging swish); `wind` (pink noise band, gusts, faint
whistle); `tire_squeal` (three wandering stick-slip partials over scrub); `tire_skid`;
`susp_thump_1/2`; `impact_light/medium/heavy`. The local car drives them from DriveState, the
chassis' vertical speed and workspace `Wetness` (`Config/AudioMix.ROAD`).

### Music and ambience (`music.py`, `sounds.py`)

`music_menu` (150 BPM, A minor, 16 bars; kick / clap / hats, pumping saw bass, pad, arpeggio),
`music_loading` (slow pad on the same harmony), `amb_hq` (room tone with a breathing 800-1100 Hz
band, muffled radio, keyboards, a door, a phone), `amb_city`, `amb_rain` (fades with `Wetness`).
`Config/AudioMix.MUSIC.<scene>.creatorStoreId` replaces the fallback with a licensed Creator Store
track once the local session picks one.

### UI (`ui_sounds.py`)

One voice for every tonal cue (sine body + FM glass overtone + soft transient + a shared two-tap
room), notes from A major / A minor pentatonic. Ids: `click`, `hover`, `tab`, `open`, `close`,
`confirm`, `cancel`, `error`, `warning`, `toast`, `offer`, `reward`, `coins`, `purchase`, `combo`,
`rankup`, `achievement`, `countdown`, `go`. Base volumes balance short-term loudness (event cues
within 3 dB of each other, ticks quieter). `AudioController.UI_CUES` lists the names the UI may pass
to `playUi` (aliases: `levelup` -> rankup, `notify` -> toast, `back` -> cancel, `radar_lock` ->
radar_beep, `radar_bolo` -> radar_alert, `rank` -> rankup). Four verified Roblox-owned UI sounds stay
as fallbacks until uploads land (research/05 §9.7).

## The mixer (`Config/AudioMix`)

```
engine  effects  siren ──┐                     ┌─> ReverbSend ─> AudioReverb ─┐
our AudioListener (camera, group PatrolriderWorld) ─┴─> World ──┴───────────────────────────────┴─> Bus_master
radio  ui  music  ambient ─────────────────────────────────────────────────────────────────────> Bus_master
Bus_master ─> Glue (AudioCompressor -14 dB, 2.5:1) ─> Limiter (AudioLimiter, MaxLevel -1 dBFS) ─> AudioDeviceOutput
```

Bus gain = user volume setting x `LEVEL_DB` x active ducks. Ducks: `radio` (engine, effects, sirens,
music, ambience step back while the dispatcher talks), `siren` (own siren: music and beds), `horn`,
`menu` (a menu open while driving). 3D sounds play on `AudioEmitter`s in interaction group
`PatrolriderWorld`, heard only by our own listener, so they pass the world bus, reverb and limiter;
set `OWN_LISTENER = false` to fall back to the engine's default camera listener.

**Reverb zones.** The camera probes up (70 studs) and left / right (45) five times a second; only
Terrain or parts at least 24 studs across count. Covered and walled = `tunnel`, covered only =
`underpass`. **For world builders:** tag a part `AudioReverbZone` (a tunnel ceiling, an overpass deck,
or an invisible non-collidable box around a tunnel, garage or bay) and give it the string attribute
`ReverbPreset` = `tunnel` | `underpass` | `garage` | `open`. A tagged box containing the camera wins;
a probe hit on a tagged part uses its preset. In tunnels, wind drops and tyre roar rises.

**Scenes.** `hub` (on foot: `amb_hq`), `drive` (in a car: `amb_city`), and UI scenes over them:
`menu` (menu music; VehicleAudioController sets it while MenuController shows a page on foot, and
ducks the world when a menu opens while driving) and `loading` (`AudioController.setUiScene("loading")`
from a loading screen, `setUiScene(nil)` when it closes).

## Upload and ids

1. `assets/audio/upload_list.csv`: `id,file,bus,loop,seconds,bytes,priority,status,sha256`, pending
   files first, priority 1 first. Priority 1 (42 files) is what a first session needs: three engine
   profiles (`v6_sedan`, `i4_compact`, `v8_sedan`), pops, the four core sirens and air horn, the
   standard horn, tyre roar, wind, squeal, a thump, an impact, radio squelch / alert, the essential UI
   cues, menu music and the HQ ambience. Accounts without ID verification may upload 100 audio files
   per 30 days, verified ones 2000.
2. Upload under the account or group that owns the experience (research/05 §9.6).
3. Record the results as `id,asset` lines and run `python3 tools/audio/apply_ids.py uploads.csv`; it
   writes the ids into `AudioManifest.luau` and adds `{ asset, sha256, file, date }` per id to
   `assets/audio/uploads.json`. Commit both.
4. A rebuild keeps an uploaded id only while the file's sha256 still matches the one uploaded
   (`uploads.json`, or `tools/audio/legacy_hashes.json` for the first 64 files); a changed file goes
   back to 0 and to the top of the upload list. Ids stay 0 until uploaded; the audio layer skips 0
   silently.

**Merging a branch that changed sounds** when ids were applied on main meanwhile: take main's
`AudioManifest.luau` / `uploads.json` for the conflict, then run `python3 tools/audio/build.py
--manifest-only`. Ids whose file is unchanged survive; changed files reset to 0 and are listed for
upload.

## Verification rules (`verify.py`)

Per file: OGG Vorbis, < 20 MB, <= 7 minutes, sample rate <= 48 kHz, mono (research/05 §9.6); stream
length exactly the synthesised length; decoded peak <= -0.3 dBFS; loops within 1.5 dB of their RMS
target; seam step no bigger than the largest inner step (5 %) and seam level within 3 dB;
one-shots peak-normalised to -2 dBFS and ending in silence; codec SNR >= 6 dB. Whole set: no orphan
files, total under 10 MB; rebuilds byte-identical (`--determinism`).

ffmpeg 6.1's built-in Vorbis decoder sometimes trims or pads the final block of a stream, although
the container's granule positions are exact; verify.py therefore trusts the stream length and checks
seams on the exact source as well. Roblox's decoder is expected to honour granule positions — confirm
by ear (checklist item 1).

## Studio listening checklist (not yet done)

Walk in order; each item names the value to tune. Record results in the development log.

1. **Loop points.** Hold steady on `siren_wail`, `engine_v8_sedan_mid` (cruise at ~3000 rpm),
   `wind` (top speed), `amb_hq` (stand in the hub). Any click: report the id (rebuild issue, not a
   config value).
2. **Graph alive.** Play: `SoundService.PatrolriderAudio` exists, `PatrolriderListener` sits under
   the camera, other cars are audible. If 3D sound is silent: `AudioMix.OWN_LISTENER = false`.
3. **Idle.** Sit in a `sentinel_pi` / `fury`: the lope is audible and the V8 burble reads. Idle too
   loud / quiet at a standstill: `EngineAudio.profiles.<p>.idleDb` (and `loudIdleDb`).
4. **Revving in neutral and first gear.** Smooth sweep idle -> redline with no "two engines": too
   phasey -> lower `EngineAudio.XFADE_OCTAVES`; steps in tone -> raise it. Engine lags the needle ->
   lower `RPM_TAU`.
5. **On / off throttle.** Lift at 5000 rpm: tone darkens, crackle on the muscle / V10 / hyper.
   Coasting too loud -> `offDb`; too bright -> `LOAD_FILTER.offHz`; pops too many -> `crackle`, too
   loud -> `POP_VOLUME`.
6. **Gear shifts.** Full-throttle run through the gears: each upshift dips, drops and barks.
   Inaudible -> `SHIFT.cutDb` more negative, `bumpDb` up, profile `bark` up; drop too big / small ->
   profile `shiftDrop`.
7. **Rev limiter.** Hold first gear at the redline: a chop at `limiterHz`; harsh -> `LIMITER.depth`.
8. **Turbo / supercharger.** `vantage` / `apex` whistle builds and blows off on a lift;
   `warden_srx` whines with revs. Level -> `EngineAudio.vehicles.<id>.inductionLevel` or the
   profile's `inductionLevel`; spool too slow -> `TURBO.tauUp`.
9. **Speed sounds.** Accelerate to top speed: wind and roar grow, the engine stays on top. Wind too
   strong -> `ROAD.wind.exponent` up / `refSpeed` up; speed feels slow -> `refSpeed` down;
   `LEVEL_DB.effects`.
10. **Wet road.** Set workspace `Wetness` = 1: spray appears, roar drops, squeal softens:
    `ROAD.wet.refSpeed`, `ROAD.roar.wetCut`, `ROAD.squeal.wetCut`.
11. **Squeal / skid / thumps / impacts.** Hard corner, handbrake turn, kerb, jump, wall tap:
    squeal too eager -> `ROAD.squeal.slipStart`; thumps on every seam -> `ROAD.thump.minJolt`;
    impact tiers -> `ROAD.impact.mediumAt` / `heavyAt`.
12. **Tunnel.** Drive through a tunnel and under an overpass: reverb comes in smoothly, wind drops.
    Too washy -> `REVERB.tunnel.send` / `decay`; reverb under small bridges -> `PROBE.up`; snaps on
    -> `REVERB_FADE`.
13. **Sirens.** Cycle wail -> yelp -> phaser -> hilo on every set; the air horn ducks the siren; the
    Rumbler layer is felt. Own siren masks the engine -> `LEVEL_DB.siren`.
14. **Other cars.** A second player passes at speed with the siren on: audible from far, brighter as
    it closes, pitch drops as it passes. Heard too late -> `EMITTER_BOUNDS.siren[2]`; Doppler too
    strong / weak -> `DOPPLER.scale`; far sirens too bright -> `AIR.farHz`; engines carry too far ->
    `EMITTER_BOUNDS.engine[2]`.
15. **Radio.** A dispatch line during a pursuit: engine, sirens and music step back, voice clear.
    Voice lost -> lower `DUCK.radio.engine` / `.siren`; engine pumping -> raise them.
16. **Overall level and clipping.** Full-throttle pursuit with three cars and an impact: no
    distortion; compared with other Roblox games the level feels normal. Quieter than other games ->
    `LEVEL_DB.master` up; squashed / pumping -> down, or `COMPRESSOR.threshold` up.
17. **Menu, loading, hub.** Main menu music loops cleanly and sits under the clicks; hub room tone
    is present but quiet. `LEVEL_DB.music`, `MUSIC.menu.volume`, `LEVEL_DB.ambient`; a chosen
    Creator Store track goes in `MUSIC.menu.creatorStoreId`.
18. **UI.** Click through every menu: cues are one family, none jumps out. Per-cue level ->
    base volume in `tools/audio/ui_sounds.py` `CUES` (rebuild), whole set -> `LEVEL_DB.ui`.
