#!/usr/bin/env python3
"""Self-tests for the audio tools that need no audio files:
    python3 tools/audio/test_audio.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import apply_ids  # noqa: E402
import catalog  # noqa: E402
import dsp  # noqa: E402
import sounds  # noqa: E402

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
    for sound_id in ("siren_wail", "engine_v8_sedan_mid", "wind", "radar_lock"):
        x = catalog.CATALOG[sound_id]["recipe"](sound_id)
        twice = np.concatenate([x, x])
        steps = np.abs(np.diff(twice))
        joint = steps[len(x) - 1]
        assert joint <= np.max(np.abs(np.diff(x))) * 1.05, sound_id


def test_engine_loop_lengths_hold_whole_cycles():
    for profile, bands in sounds.ENGINE_BANDS.items():
        for rpm in bands:
            n, cycles, exact = sounds.engine_loop_length(rpm)
            assert abs(exact - rpm) / rpm < 0.01, (profile, rpm, exact)
            assert abs(n * exact / 120 / dsp.SR - cycles) < 1e-6


def test_catalog_covers_profiles_and_tones():
    for profile in ("i4_compact", "v6_sedan", "v8_sedan", "v8_muscle", "v6_turbo", "v12_exotic"):
        for band in ("low", "mid", "high"):
            assert f"engine_{profile}_{band}" in catalog.CATALOG
    for tone in ("wail", "yelp", "phaser", "hilo"):
        assert f"siren_{tone}" in catalog.CATALOG


if __name__ == "__main__":
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for test in tests:
        test()
        print("ok", test.__name__)
    print(f"{len(tests)} audio tool tests passed")
