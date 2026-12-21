# Audio pipeline

All PATROLRIDER sound is original: synthesised offline from oscillators, shaped noise and damped
resonances in `tools/audio/` (Python 3 + numpy, ffmpeg/libvorbis for OGG). Nothing is recorded or
downloaded. Roblox has no usable tone generator in live games (research/05 §9.4), so every loop is
shipped as an audio asset and shaped at runtime (PlaybackSpeed, cross-fades, filters).

## Commands

```bash
python3 tools/audio/build.py                 # synthesise everything, regenerate manifests, verify
python3 tools/audio/build.py --only siren_wail
python3 tools/audio/verify.py --determinism  # re-verify; also rebuild in a temp dir and compare bytes
python3 tools/audio/test_audio.py            # tool self-tests (no audio files needed)
python3 tools/audio/apply_ids.py uploads.csv # write uploaded asset ids into the manifest
```

`tools/check.sh` runs `tests/specs/art/Audio.spec.luau`, which checks the manifest against the files
and the last `verify.py` report (it does not re-run Python).

## Files

| Path | What |
|---|---|
| `tools/audio/dsp.py` | primitives: loop-safe (circular) filtering, shaped noise, periodic phase, levelling |
| `tools/audio/sounds.py` | recipes: sirens, horns, engines, tyres, road, wind, impacts, radio, radar, ambience, UI |
| `tools/audio/catalog.py` | every sound id: bus, loop flag, base volume, RMS target, engine reference RPM |
| `tools/audio/build.py` | renders, encodes, writes `Config/AudioManifest.luau`, `assets/audio/manifest.json`, `upload_list.csv` |
| `tools/audio/verify.py` | import rules, levels, seams, determinism → `assets/audio/report.json` |
| `tools/audio/apply_ids.py` | uploaded ids → `AudioManifest.luau` (kept by later rebuilds) |
| `assets/audio/<folder>/<id>.ogg` | 64 files, mono 44.1 kHz Vorbis q4, about 1.2 MB in total |
| `src/shared/Config/AudioManifest.luau` | generated; `{ [id]: { asset, bus, loop, baseVolume, refRpm?, file? } }` |
| `src/shared/Config/Sirens.luau` | siren sets (Customization `siren` items) and horns → sound ids |

## Sound list

- **Sirens** (bus `siren`, loops): `siren_wail` (620–1420 Hz, 4.4 s cycle), `siren_yelp` (0.33 s),
  `siren_phaser` (0.105 s), `siren_hilo` (760/980 Hz two-tone), siren-pack `siren_mechanical`
  (rotary growl) and `siren_rumbler` (low woofer layer), `siren_airhorn`. Sets in `Config/Sirens`
  reuse these at different PlaybackSpeeds; the Rumbler set adds its loop as a layer.
- **Horns**: `horn_standard`, `horn_dual`, `horn_deep`, `horn_air` (held loops), `horn_short` (chirp).
- **Engines** (bus `engine`, loops): `engine_<profile>_<low|mid|high>` for `i4_compact`, `v6_sedan`,
  `v8_sedan`, `v8_muscle`, `v6_turbo`, `v12_exotic`. Each loop holds a whole number of four-stroke
  cycles at its `refRpm` (exhaust pulses at the firing times of that cylinder count, per-cylinder
  timing/amplitude character, pipe resonances, saturation; turbo whistle on `v6_turbo`). Runtime:
  cross-fade the two bands around the current RPM and set `PlaybackSpeed = rpm / refRpm`.
  Plus `exhaust_pop_1..3`, `trans_whine` (refRpm 4000).
- **Vehicle**: `tire_squeal`, `tire_skid`, `road_rumble`, `wind` (loops), `susp_thump_1/2`,
  `impact_light/medium/heavy`.
- **Radio** (bus `radio`): `radio_static` (loop), `radio_squelch`, `radio_click`, `radio_alert`
  (priority three-tone), `radio_ack`, `radio_code4`. **Radar** (bus `ui`): `radar_beep`,
  `radar_alert`, `radar_lock` (loop).
- **Ambience** (bus `ambient`, loops): `amb_rain`, `amb_city`.
- **UI** (bus `ui`, ids from ARCHITECTURE §6.6): `click`, `hover`, `confirm`, `error`, `toast`,
  `reward`, `rankup`, `purchase`, `countdown`, `go`; plus four verified Roblox-account assets that
  need no upload (`ui_roblox_click`, `ui_roblox_whoosh`, `ui_roblox_notify`, `ui_roblox_stinger`,
  research/05 §9.7).

## How loops stay seamless

Every loop buffer is exactly periodic: tones use whole numbers of cycles, swept tones are integrated
from a periodic frequency curve whose total phase is nudged to a whole number of cycles, noise is
filtered in the frequency domain (circular), pulses wrap around the buffer end, and saturation is
memoryless. Played end-to-start, the buffer continues without a seam. `verify.py` measures it on the
synthesised PCM and on the decoded OGG: the wrap-around step may not exceed the largest step inside
the loop (5 % float tolerance), and the level of a window straddling the seam must match its
neighbours within 3 dB.

## Verification rules (`verify.py`)

Per file: OGG Vorbis, < 20 MB, <= 7 minutes, sample rate <= 48 kHz, mono or stereo (research/05 §9.6);
stream length (granule positions) exactly the synthesised length; decoded peak <= -0.3 dBFS; loops
within 1.5 dB of their RMS target (engines -16, sirens -14, ambience -20 to -24 dBFS ...); one-shots
peak-normalised to -2 dBFS and ending in 30 ms of silence; decoded audio matches the source (codec
SNR >= 6 dB; noise-like sounds score lowest, worst 8.6 dB on rain). Whole set: no orphan files,
total under 10 MB (budget: well under 40 MB). Rebuilds are byte-identical (`--determinism`).

ffmpeg 6.1's built-in Vorbis decoder sometimes trims or pads the final block of a stream, although
the container's granule positions are exact; verify.py therefore trusts the stream length and checks
seams on the exact source as well. Roblox's decoder is expected to honour granule positions — confirm
by ear in Studio (checklist below).

## Upload (local session, owner approval per batch)

1. `assets/audio/upload_list.csv` lists every file to upload (id, file, bus, loop, seconds, bytes).
2. Upload under the account or group that owns the experience (audio is private to the uploader;
   research/05 §9.6), e.g. through the Asset Manager or the Open Cloud Assets API.
3. Record the results as `id,asset` lines (or a JSON object) and run
   `python3 tools/audio/apply_ids.py uploads.csv`; commit `AudioManifest.luau`.
4. Ids stay `0` until then; the audio layer skips `0` silently.

## In-engine checklist (untested in engine)

- Loops: listen for clicks at the loop point on `siren_wail`, `engine_v8_sedan_mid`, `wind`, `radar_lock`.
- Engine: cross-fade low/mid/high while revving; pitch stays natural between 0.7x and 1.4x speed.
- Sirens: tone switching wail → yelp → phaser; air horn ducks the siren; Rumbler layer audible on bass.
- Levels: engine vs siren vs radio balance at default bus volumes; no clipping with several cars.
