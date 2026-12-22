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
import engineloops  # noqa: E402
import enginesources  # noqa: E402
import enginetrack  # noqa: E402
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
    for sound_id in ("siren_wail", "engine_v8_mid", "engine_v10_idle", "wind", "radar_lock"):
        x = catalog.CATALOG[sound_id]["recipe"](sound_id)
        twice = np.concatenate([x, x])
        steps = np.abs(np.diff(twice))
        joint = steps[len(x) - 1]
        assert joint <= np.max(np.abs(np.diff(x))) * 1.05, sound_id


def test_tracker_follows_a_known_engine():
    # a made-up V8 pull, 2000 -> 6000 rpm in 3 s, half orders and noise included
    n = 3 * dsp.SR
    rpm = np.linspace(2000, 6000, n)
    phase = np.cumsum(rpm / 120 / dsp.SR)
    r = dsp.rng("tracker")
    x = sum(a * np.sin(2 * np.pi * k * phase + k) for k, a in ((3, 0.3), (5, 0.3), (8, 1.0), (16, 0.6), (24, 0.3)))
    x = x + 0.5 * r.standard_normal(n)
    track = enginetrack.track(x, 8, 1500, 7000)
    t = np.linspace(0.2, 2.8, 50)
    error = np.abs(track.rpm(t) / np.interp(t, np.arange(n) / dsp.SR, rpm) - 1)
    assert np.median(error) < 0.01 and np.max(error) < 0.04, (np.median(error), np.max(error))


def test_warped_takes_turn_at_one_speed():
    # a pull resampled to 4500 rpm: the firing order stands still at 300 Hz
    name = "dyno_on1"
    t0, t1 = engineloops.stretches(name, 4500, 0.12)[0]
    y = engineloops.warp(name, t0, t1, 4500)
    f = np.fft.rfftfreq(1 << 18, 1 / dsp.SR)
    half = len(y) // 2
    for part in (y[:half], y[half:]):
        spec = np.abs(np.fft.rfft(part * np.hanning(len(part)), 1 << 18))
        spec[(f < 270) | (f > 330)] = 0
        assert abs(f[np.argmax(spec)] - 300) < 2.5, f[np.argmax(spec)]


def test_catalog_covers_banks_layers_and_tones():
    for bank, spec in engineloops.BANKS.items():
        refs = [spec["layers"][layer]["ref"] for layer in ("idle", "low", "mid", "high", "top")]
        assert refs == sorted(refs), bank
        for layer in engineloops.LAYERS:
            sound_id = f"engine_{bank}_{layer}"
            assert sound_id in catalog.CATALOG, sound_id
            entry = catalog.CATALOG[sound_id]
            assert entry["bus"] == "engine" and entry["loop"], sound_id
            assert entry["origin"] in ("recording", "stretched", "derived") and entry["sources"], sound_id
    for tone in ("wail", "yelp", "phaser", "hilo"):
        assert f"siren_{tone}" in catalog.CATALOG
    for spec in catalog.CATALOG.values():
        assert spec["bus"] in catalog.BUSES


def test_runtime_banks_match_the_loops():
    # Config/EngineAudio.luau may only name banks that exist, and must use them all
    with open(os.path.join(ROOT, "src", "shared", "Config", "EngineAudio.luau"), encoding="utf-8") as f:
        used = set(re.findall(r'\bbank = "(\w+)"', f.read()))
    assert used == set(engineloops.BANKS), used ^ set(engineloops.BANKS)


def test_recordings_are_free_to_redistribute():
    used = {p["src"] for p in enginesources.PASSES.values()} | {c[0] for c in enginesources.CLIPS.values()}
    for source in used:
        assert enginesources.SOURCES[source][2] in ("CC0 1.0", "CC BY 4.0"), source
    for entry in catalog.CATALOG.values():
        assert entry["origin"] == "synthetic" or entry["sources"]


def test_stretched_loops_are_labelled():
    # a loop called "recording" is resampled by at most a fifth, on average
    for bank, spec in engineloops.BANKS.items():
        for layer, loop in spec["layers"].items():
            ratio = max(loop["ref"], loop["at"]) / min(loop["ref"], loop["at"])
            assert ratio <= 1.2 or engineloops.origin(bank, layer) != "recording", (bank, layer, ratio)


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
