# Audio pipeline

Engines, exhaust backfires and tyre squeal are cut from openly licensed recordings (CC0 and CC BY 4.0);
everything else (sirens, horns, wind, road, impacts, turbo whistle and blow-off, supercharger, radio, UI,
music) is synthesised offline in `tools/audio/` (Python 3 + numpy, ffmpeg/libvorbis for OGG). Which is which:
`assets/audio/SOURCES.md` and the `origin` column of `upload_list.csv`. Every sound is shipped as an audio
asset and shaped at runtime (PlaybackSpeed, cross-fades, overdrive, filters, the mixer).

**Before release** the game must show the CC BY credits in `src/shared/Config/AudioCredits.luau`.

Nothing here has been heard in Roblox yet: everything is **offline-tested only** until the Studio
checklist at the end has been walked.

## Commands

```bash
python3 tools/audio/cutsources.py <folder>   # recordings -> tools/audio/sources (only for a new recording)
python3 tools/audio/build.py                 # render everything, regenerate manifests, verify
python3 tools/audio/build.py --only siren_wail
python3 tools/audio/build.py --manifest-only # rewrite manifests from the files on disk (merges)
python3 tools/audio/verify.py --determinism  # re-verify; also rebuild in a temp dir and compare bytes
python3 tools/audio/test_audio.py            # tool self-tests (siren patterns, UI balance, mix rules ...)
python3 tools/audio/analyze.py [ids] [--report]  # loudness, centroid, engine lines; --report writes docs/reports/audio.md
python3 tools/audio/compare_engines.py --report  # engine loops against their recordings -> docs/reports/audio-engines.md
python3 tools/audio/demo.py <folder> [cars]  # mp3 per engine, stock then stage 4, through the real EngineModel (never commit)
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
| `tools/audio/enginesources.py` | the recordings: author, title, licence, engine, and the stretches used of each |
| `tools/audio/sources/*.ogg` | 92 short clips cut from them, about 3.9 MB |
| `tools/audio/enginetrack.py` | follows the engine speed through a recording |
| `tools/audio/engineloops.py` | recordings -> loops: ten banks x seven layers |
| `tools/audio/recorded.py` | backfires and tyre loops from recordings |
| `tools/audio/engines.py` | synthetic turbo whistle, blow-off, supercharger whine |
| `tools/audio/sourcesdoc.py` | writes `SOURCES.md` and `AudioCredits.luau` (run by build.py) |
| `tools/audio/sounds.py` | sirens, horns, road, wind, impacts, radio, radar, ambience |
| `tools/audio/music.py` | menu music fallback, loading bed, headquarters ambience |
| `tools/audio/ui_sounds.py` | the UI cue family |
| `tools/audio/catalog.py` | every id: bus, loop, base volume, RMS target, refRpm, upload priority |
| `tools/audio/build.py` | renders, encodes, writes the manifests and `upload_list.csv`, keeps uploaded ids |
| `tools/audio/verify.py` | import rules, levels, seams, determinism -> `assets/audio/report.json` |
| `tools/audio/apply_ids.py` | uploaded ids -> `AudioManifest.luau` and `assets/audio/uploads.json` |
| `tools/audio/legacy_hashes.json` | sha256 of the 64 files published before the ledger existed |
| `tools/audio/analyze.py`, `mixsheet.py` | measurements and the mix estimate (`docs/reports/audio.md`) |
| `assets/audio/<folder>/<id>.ogg` | 132 files, mono 44.1 kHz Vorbis (q4, engines q7), about 4.1 MB |
| `src/shared/Config/AudioManifest.luau` | generated; `{ [id]: { asset, bus, loop, baseVolume, refRpm?, file? } }` |
| `src/shared/Config/EngineAudio.luau` | engine per car (28), character per profile, garage tuning, model constants |
| `src/shared/Config/AudioMix.luau` | buses, levels, ducking, compressor / limiter, 3D, reverb, speed sounds, music, scenes |
| `src/shared/Config/Sirens.luau` | siren sets and horns -> sound ids |
| `src/shared/Audio/EngineModel.luau`, `AudioMath.luau` | pure runtime maths (unit-tested) |
| `src/client/Controllers/AudioController.luau` + `Audio/*` | mixer graph, players, scenes, zones, engine voices, car effects |
| `src/client/Controllers/VehicleAudioController.luau` | per-car engines, sirens, horns, speed sounds, scenes |

## How each sound is made

### Engines (`enginesources.py`, `enginetrack.py`, `engineloops.py`)

A **bank** is seven loops of one kind of engine: `idle`, `low`, `mid`, `high`, `top` (pulling), `off_low`,
`off_high` (overrun). A **profile** is a bank plus a character (stock exhaust, shifts, limiter, pops, turbo). Each
**car** has a profile plus small differences (`tone` = pitch, `open` = how open the stock exhaust is).

How a loop is made: the engine speed is followed through the recording by its firing orders; stretches near the
wanted rpm are resampled along the crank angle to exactly one speed; slow level changes are evened out; takes are
matched to each other, joined and looped where the waveforms agree. No generated sound is mixed into them.

| bank | made of | origin |
|---|---|---|
| `v8` | two Ford Mustangs, top half a 1700 hp 454 ci V8 on a dyno | recording |
| `v8_blown` | supercharged drag car, the dyno V8 | recording; idle, low, off_low stretched |
| `v8_turbo` | Maserati V8, the dyno V8 | derived: no usable twin-turbo V8 recording |
| `i6` | BMW M3 on an airstrip | recording |
| `v6` | Mercedes-AMG C43, V6 formula car | recording; off_high stretched |
| `f6` | Porsche flat six up to 3800 rpm, above that the M3 six | low half recording, high / top / off_high derived |
| `f4` | Subaru WRX, Scion FR-S on a dyno | recording |
| `v10` | Audi R8, Lamborghini V10, an unnamed V10 pulling through the gears | recording |
| `v12` | Lamborghini V12 (phone quality), top two sixes 60 degrees apart | recording; top and off_high derived |
| `w16` | two V8 banks 45 degrees apart | derived |

| profile | bank | cars |
|---|---|---|
| `v6_sedan` | v6 | dart, sentinel_pi, patrolman |
| `v6_turbo` | v6 | outrider, bruiser, ronin |
| `i4_compact` | f4 | vantage (+ turbo) |
| `f4_turbo` | f4 | rally_rs |
| `v8_suv` | v8 | bastion |
| `v8_sedan` | v8 | sentinel |
| `v8_muscle` | v8 | warden, mustero, outrider_hp, stingray |
| `v8_super` | v8_blown | fury, warden_srx, fury_interceptor |
| `v8_turbo` | v8_turbo | regent, avanti_rs, argent, colossus |
| `v8_hyper` | v8_turbo | papilio |
| `i6_turbo` | i6 | stratos |
| `f6_turbo` | f6 | kestrel |
| `v10_super` | v10 | apex, vantor |
| `v12_exotic` | v12 | tempest |
| `w16_hyper` | w16 | monarch |

`EngineAudio.vehicles` wins over the catalog's `audio` field; a car missing there uses the catalog value. While a
bank is not uploaded, `EngineAudio.FALLBACK` borrows the nearest one that is.

### Garage tuning (`EngineAudio.tune`)

The server writes the car model's attributes `Tune_exhaust`, `Tune_turbo`, `Tune_engine` (0..4); missing = stock.
Changes apply to a running engine at once.

| | per stage |
|---|---|
| exhaust | +1.3 dB, low-pass opens, brighter, more overdrive, +2 overrun pops per second for longer, louder pops and shift bark; launch bangs from stage 2 (1, 2, 3); shots on the limiter |
| turbo | louder whistle and blow-off, faster spool; on an engine without forced induction it fits a turbo |
| engine | +0.4 dB, a little more overdrive, harder limiter chop, more limiter shots |

Measured offline (`demo.py`): level and brightness rise on every bank. The rasp figure (modulation of 0.8 to 6 kHz) rises
on the V8, flat-six and W16 banks, stays level on V10 and V12 and falls on `i6`, `v6` and `f4`: the opened exhaust lets in
steadier high-frequency noise, and less overdrive does not help. The master compressor also takes back about half of the
extra level: +6 to +11 dB at the engine bus is +3.5 to +5 dB at the output. Whether tuned cars sound raspy enough has to be judged by ear (checklist 19).

### Engine at runtime (`Audio/EngineModel`, `Config/EngineAudio`)

- **Audio rpm** follows the drivetrain rpm (35 ms). During an upshift the drivetrain's clutch-open
  rpm free-revs; the sound ignores that and glides to `rpm x shiftDrop` (70 ms) with the overrun
  loops and a `cutDb` dip, then barks (`exhaust_pop_2`, `bark`) and bumps `bumpDb` when the clutch
  bites. Downshifts blip up to `rpm / shiftDrop`.
- **Cross-fade**: the idle loop hands over to the bands around `idle x 1.55` (no load) .. `x 1.2`
  (full load). The rest splits on / off throttle by `load^0.7` and within each group by log-rpm,
  handing over at the geometric mean of neighbouring `refRpm`s over 0.45 octave. Gains are
  `sqrt(weight)` (equal power); idle and overrun get `idleDb` / `offDb`.
- **Pitch** of every loop = audio rpm x `tone` / `refRpm` (0.3 .. 3).
- **Level** over the rev range from `loudIdleDb` to `loudRedlineDb`, plus `Tune.levelDb`.
- **Limiter**: at 98.5 % of the redline with throttle >= 0.6 the local car's `AudioTremolo` chops
  the engine at `limiterHz`; tuned cars fire shots on it.
- **Overrun**: lifting above 45 % of the redline pops at `Tune.crackle` per second for `Tune.crackleTime`.
- **Launch**: flooring it in first gear from low revs plays `Tune.launch` bangs.
- **Turbo**: boost spools with load above 30 % of the rev range, the whistle follows boost; a lift with
  boost >= 0.45 plays the blow-off. **Supercharger**: whine pitched by rpm / 4000, louder with load.
- The local car's chain: layers -> `EngineIn` -> `EngineDrive` (AudioDistortion) -> `EngineTone`
  (AudioEqualizer) -> `EngineLoad` low-pass (closed off throttle) -> `EngineLimiter` tremolo -> engine bus.
  Other cars: one emitter group per car with a low-pass that closes with distance, no overdrive; rpm and gear
  guessed from replicated speed, throttle from acceleration.

### Sirens and horns (`sounds.py`)

Synthetic: an amplifier clipping harder on one side into a horn-speaker band-pass. The harmonic levels
follow five CC0 recordings of US sirens (used for measurement only, not in the repo), set brighter than those
because they are of passing cars. Patterns checked against typical published electronic-siren figures: `siren_wail` 650-1475 Hz, 5.2 s per sweep
(~11.5 cycles/min); `siren_yelp` same range, 0.32 s (~188/min); `siren_phaser` 800-1650 Hz, 0.08 s
(~12.5 Hz); `siren_hilo` 725 / 975 Hz, 1.1 s cycle; `siren_mechanical` (rotary growl), `siren_rumbler`
(low woofer layer), `siren_airhorn`. Horns: `horn_standard`, `horn_dual`, `horn_deep` (held loops),
`horn_short` (chirp); the Air Horn item uses `siren_airhorn`. Other cars' sirens: siren distance
bounds 25-1400 studs, air-absorption low-pass 16 kHz at 60 studs -> 2.2 kHz at 1200, Doppler from
radial velocity (speed of sound 1225 studs/s, scale 1.2).

### Speed sounds (`sounds.py`, `Audio/CarEffects`)

`road_rumble` is tyre roar (road-texture rumble 40-300 Hz + the tread's air-pumping band near 900 Hz
+ hiss); `road_wet` spray (hiss, droplet fizz, surging swish); `wind` (roar, irregular buffeting, tearing
hiss on the gusts; full level at 300 studs/s, 200 mph is 320); `tire_squeal` and `tire_skid` (recorded);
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

1. `assets/audio/upload_list.csv`: `id,file,bus,loop,seconds,bytes,priority,status,sha256,origin`, pending
   files first, priority 1 first. Priority 1 (60 files) is what a first session needs: five engine banks (`v8`,
   `v6`, `i6`, `v10`, `v8_turbo`; every other car borrows one of them until batch 2), backfires, turbo, three
   siren tones and air horn, the standard horn, tyre roar, wind, squeal, an impact, radio squelch / alert, the
   essential UI cues and menu music. Accounts without ID verification may upload 100 audio files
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

1. **Loop points.** Hold steady on `siren_wail`, `engine_v8_mid` (cruise at ~3000 rpm),
   `wind` (top speed), `amb_hq` (stand in the hub). Any click: report the id (rebuild issue, not a
   config value).
2. **Graph alive.** Play: `SoundService.PatrolriderAudio` exists, `PatrolriderListener` sits under
   the camera, other cars are audible. If 3D sound is silent: `AudioMix.OWN_LISTENER = false`.
3. **Idle.** Sit in a `sentinel` / `fury`: the lope is audible and the V8 burble reads. Idle too
   loud / quiet at a standstill: `EngineAudio.profiles.<p>.idleDb` (and `loudIdleDb`).
4. **Revving in neutral and first gear.** Smooth sweep idle -> redline with no "two engines": too
   phasey -> lower `EngineAudio.XFADE_OCTAVES`; steps in tone -> raise it. Engine lags the needle ->
   lower `RPM_TAU`.
5. **On / off throttle.** Lift at 5000 rpm: tone darkens, crackle on the muscle / V10 / hyper.
   Coasting too loud -> `offDb`; too bright -> `EXHAUST.*.offHz`; pops too many -> `crackle`, too
   loud -> `POP_VOLUME`.
6. **Gear shifts.** Full-throttle run through the gears: each upshift dips, drops and barks.
   Inaudible -> `SHIFT.cutDb` more negative, `bumpDb` up, profile `bark` up; drop too big / small ->
   profile `shiftDrop`.
7. **Rev limiter.** Hold first gear at the redline: a chop at `limiterHz`; harsh -> `LIMITER.depth`.
8. **Turbo / supercharger.** `stratos` / `rally_rs` whistle builds and blows off on a lift;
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
19. **Garage tuning.** Set `Tune_exhaust` 0 -> 4 on the car model while holding 4000 rpm, then launch, hit the
    limiter and lift. Each stage must be plainly louder and raspier, stock must be civil. Fizzy or harsh ->
    `EXHAUST.open.drive`, then `EXHAUST.open.highDb`; no difference in rasp -> `AudioDistortion` behaves
    differently from the formula in `EngineAudio.driveGainDb`: report it; radio drowned -> `TUNING.*.levelDb`.
20. **Right engine per car.** Drive one car of every bank after batch 2: `sentinel`, `fury`, `regent`, `stratos`,
    `dart`, `kestrel`, `rally_rs`, `apex`, `tempest`, `monarch`. Weakest sources, judge these first: `tempest`
    (phone recording), `regent` / `papilio` and `monarch` (derived). Two cars too alike -> `vehicles.<id>.tone`.
