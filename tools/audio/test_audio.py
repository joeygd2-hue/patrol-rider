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
