#!/usr/bin/env python3
"""Self-tests for the audio tools that need no audio files:
    python3 tools/audio/test_audio.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import re  # noqa: E402
import tempfile  # noqa: E402

import apply_ids  # noqa: E402
import build  # noqa: E402
import catalog  # noqa: E402
import dsp  # noqa: E402
import engines  # noqa: E402
import mixsheet  # noqa: E402
import sounds  # noqa: E402
import ui_sounds  # noqa: E402
import analyze  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

SAMPLE = '''local AudioManifest = {
\t["siren_wail"] = { asset = 0, bus = "siren", loop = true, baseVolume = 0.9, file = "siren/siren_wail.ogg" },
\t["click"] = { asset = 0, bus = "ui", loop = false, baseVolume = 0.6, file = "ui/click.ogg" },
}
'''


def test_apply_ids():
    new, applied, unknown = apply_ids.apply(SAMPLE, {"siren_wail": 1234567})
    assert applied == ["siren_wail"] and unknown == []
    assert '["siren_wail"] = { asset = 1234567, bus = "siren"' in new
    assert '["click"] = { asset = 0,' in new
    _, _, unknown = apply_ids.apply(SAMPLE, {"nope": 1})
    assert unknown == ["nope"]
    assert apply_ids.parse_asset("rbxassetid://987") == 987
    try:
        apply_ids.parse_asset("abc")
        raise AssertionError("bad id accepted")
    except ValueError:
        pass


def test_loops_are_periodic():
    # a periodic buffer repeated twice must have no step at the joint bigger than inside
    for sound_id in ("siren_wail", "engine_v8_sedan_mid", "engine_v8_muscle_idle", "wind", "radar_lock"):
        x = catalog.CATALOG[sound_id]["recipe"](sound_id)
        twice = np.concatenate([x, x])
        steps = np.abs(np.diff(twice))
        joint = steps[len(x) - 1]
        assert joint <= np.max(np.abs(np.diff(x))) * 1.05, sound_id


def test_engine_loop_lengths_hold_whole_cycles():
    for profile in engines.PROFILES:
        rpms = engines.layer_rpms(profile)
        for layer in engines.LAYERS:
            seconds = 3 * engines.LOPE_PERIOD if layer == "idle" else engines.LOOP_SECONDS
            n, cycles, exact = engines.loop_length(rpms[layer], seconds)
            assert abs(exact - rpms[layer]) / rpms[layer] < 0.01, (profile, layer, exact)
            assert abs(n * exact / 120 / dsp.SR - cycles) < 1e-6
        # on-throttle references ascend and the overrun loops sit between them
        assert rpms["idle"] < rpms["low"] < rpms["mid"] < rpms["high"] < engines.PROFILES[profile]["redline"]
        assert rpms["low"] < rpms["off_low"] < rpms["off_high"] < rpms["high"]


def test_catalog_covers_profiles_layers_and_tones():
    for profile in engines.PROFILES:
        for layer in engines.LAYERS:
            sound_id = f"engine_{profile}_{layer}"
            assert sound_id in catalog.CATALOG, sound_id
            spec = catalog.CATALOG[sound_id]
            assert spec["bus"] == "engine" and spec["loop"], sound_id
            assert abs(spec["ref_rpm"] - engines.exact_rpm(profile, layer)) < 0.1
    for tone in ("wail", "yelp", "phaser", "hilo"):
        assert f"siren_{tone}" in catalog.CATALOG
    for spec in catalog.CATALOG.values():
        assert spec["bus"] in catalog.BUSES


def test_runtime_profiles_match_the_synthesis():
    # Config/EngineAudio.luau must know every synthesized profile, with the same idle
    with open(os.path.join(ROOT, "src", "shared", "Config", "EngineAudio.luau"), encoding="utf-8") as f:
        text = f.read()
    for profile, p in engines.PROFILES.items():
        m = re.search(r"\b%s = profile\(\"%s\", \{\s*idleRpm = (\d+)" % (profile, profile), text)
        assert m, f"{profile} missing from EngineAudio.luau"
        assert int(m.group(1)) == p["idle"], (profile, m.group(1), p["idle"])


def test_firing_patterns_are_even_where_they_should_be():
    # crossplane V8 fires every 90 degrees (uneven per bank), V12 every 60
    for layout, step in (("inline4", 180), ("v8_cross", 90), ("v8_flat", 90), ("v12", 60), ("v10", 72)):
        events = engines.firing(layout)
        angles = sorted(angle for angle, _bank in events)
        gaps = np.diff(angles + [angles[0] + 720])
        assert np.allclose(gaps, step), (layout, gaps)
    # the crossplane burble: each bank fires at uneven intervals, the flat-plane one evenly
    for layout, uneven in (("v8_cross", True), ("v8_flat", False)):
        left = sorted(angle for angle, bank in engines.firing(layout) if bank == 0)
        gaps = np.diff(left + [left[0] + 720])
        assert (len(set(gaps.tolist())) > 1) == uneven, (layout, gaps)


def test_ledger_keeps_uploaded_ids_only_for_the_same_file():
    known = {"wind": "aaa"}
    assert build.keep_asset("wind", 0, None, known)  # not uploaded: nothing to keep
    assert build.keep_asset("wind", 123, "aaa", known)  # same file
    assert not build.keep_asset("wind", 123, "bbb", known)  # file changed: id must be reset
    assert not build.keep_asset("click", 456, "ccc", known)  # unknown upload


def test_apply_ids_records_the_uploaded_file_hash():
    with tempfile.TemporaryDirectory() as tmp:
        os.makedirs(os.path.join(tmp, "ui"))
        with open(os.path.join(tmp, "ui", "click.ogg"), "wb") as f:
            f.write(b"not really ogg")
        old = apply_ids.AUDIO
        apply_ids.AUDIO = tmp
        try:
            ledger = apply_ids.record({}, SAMPLE, {"click": 42}, ["click"], "2026-12-22")
        finally:
            apply_ids.AUDIO = old
        assert ledger["click"]["asset"] == 42
        assert ledger["click"]["file"] == "ui/click.ogg"
        assert len(ledger["click"]["sha256"]) == 64


def pitch_track(x, hop_s=0.004, win_s=0.024, lo=450, hi=2200):
    """Dominant frequency per frame (parabolic peak of a Hann-windowed FFT)."""
    hop, win = int(hop_s * dsp.SR), int(win_s * dsp.SR)
    pad = np.concatenate([x, x[:win]])
    w = np.hanning(win)
    nfft = 8192
    f = np.fft.rfftfreq(nfft, 1 / dsp.SR)
    band = (f >= lo) & (f <= hi)
    out = []
    for start in range(0, len(x), hop):
        spec = np.abs(np.fft.rfft(pad[start : start + win] * w, nfft))
        spec[~band] = 0
        k = int(np.argmax(spec))
        a, b, c = spec[k - 1], spec[k], spec[k + 1]
        out.append(f[k] + 0.5 * (a - c) / (a - 2 * b + c + 1e-12) * (f[1] - f[0]))
    return np.array(out), hop_s


def measure_siren(sound_id, win_s=0.024):
    """(low Hz, high Hz, period s) of a siren loop from its pitch track: the
    period is the loop length over the number of sweeps (mean up-crossings
    with hysteresis, counted around the loop)."""
    x = catalog.CATALOG[sound_id]["recipe"](sound_id)
    track, hop = pitch_track(x, win_s=win_s)
    lo, hi = np.percentile(track, 2), np.percentile(track, 98)
    mid, band = 0.5 * (lo + hi), 0.15 * (hi - lo)
    state, crossings = track[-1] > mid, 0
    for value in track:
        if not state and value > mid + band:
            state, crossings = True, crossings + 1
        elif state and value < mid - band:
            state = False
    return lo, hi, len(track) * hop / max(crossings, 1)


def test_siren_tones_match_their_patterns():
    for kind, (period, lo, hi, _rise, _curve, _count) in sounds.SIREN_PATTERNS.items():
        m_lo, m_hi, m_period = measure_siren(f"siren_{kind}", min(0.024, period / 6))
        assert abs(m_lo - lo) / lo < 0.06, (kind, m_lo, lo)
        assert abs(m_hi - hi) / hi < 0.06, (kind, m_hi, hi)
        assert abs(m_period - period) / period < 0.06, (kind, m_period, period)
    lo, hi, cycle, _count = sounds.HILO
    m_lo, m_hi, m_period = measure_siren("siren_hilo")
    assert abs(m_lo - lo) / lo < 0.04 and abs(m_hi - hi) / hi < 0.04, (m_lo, m_hi)
    assert abs(m_period - cycle) / cycle < 0.06, m_period


def short_term_lufs(x):
    """Loudest 400 ms K-weighted window (approximate short-term loudness)."""
    pad = np.concatenate([x, np.zeros(dsp.SR)])
    f = np.fft.rfftfreq(len(pad), 1 / dsp.SR)
    y = np.fft.irfft(np.fft.rfft(pad) * analyze.k_weight(f), len(pad))
    w = int(0.4 * dsp.SR)
    return 10 * np.log10(np.convolve(y**2, np.ones(w) / w, "same").max() + 1e-12) - 0.691


def test_ui_cues_are_one_balanced_family():
    # event cues land within 3 dB of their median; ticks sit well below them
    level = {}
    for kind, volume in ui_sounds.CUES.items():
        x = dsp.level(ui_sounds.cue(kind, kind), None, -2.0) * volume
        level[kind] = short_term_lufs(x)
        assert np.max(np.abs(x[-int(0.01 * dsp.SR) :])) < 0.01, kind  # ends in silence
    ticks = ("click", "hover", "tab")
    events = [k for k in level if k not in ticks + ("open", "close")]
    median = float(np.median([level[k] for k in events]))
    for k in events:
        assert abs(level[k] - median) <= 3.0, (k, level[k], median)
    for k in ticks:
        assert level[k] < median - 5, (k, level[k], median)


def test_mix_sheet_rules_hold():
    # the player's engine is the loudest source while driving; peaks stay near the limiter
    cfg = mixsheet.config()
    rows = mixsheet.scenes(cfg)
    assert any(r["driving"] for r in rows)
    assert mixsheet.check(cfg, rows) == [], mixsheet.check(cfg, rows)


if __name__ == "__main__":
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for test in tests:
        test()
        print("ok", test.__name__)
    print(f"{len(tests)} audio tool tests passed")
