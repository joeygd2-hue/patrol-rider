#!/usr/bin/env python3
"""Measurements of the synthesised sounds, for tuning by numbers (nothing can
be listened to where the sounds are made) and for docs/reports/audio.md.

    python3 tools/audio/analyze.py                 # every sound, from assets/audio (decoded OGG)
    python3 tools/audio/analyze.py engine_v8_idle siren_wail
    python3 tools/audio/analyze.py --report        # write docs/reports/audio.md

Per sound: length, RMS and peak dBFS, crest factor, approximate loudness
(K-weighted, ITU-R BS.1770 curve, ungated) and spectral centroid. Engine
loops add: the firing frequency the profile predicts at refRpm against the
strongest low-frequency spectral line spacing, and for idle loops the
dominant slow amplitude modulation (the lope) and its depth.
"""

import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import catalog  # noqa: E402
import dsp  # noqa: E402
import engineloops  # noqa: E402
import enginesources  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
REPORT_MD = os.path.join(ROOT, "docs", "reports", "audio.md")


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(dsp.SR), "-"],
        check=True,
        capture_output=True,
    ).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def k_weight(f: np.ndarray) -> np.ndarray:
    """Magnitude of the BS.1770 K-weighting (high shelf +4 dB above ~1.7 kHz,
    high-pass ~38 Hz), as an analog approximation."""
    f = np.maximum(f, 1e-3)
    shelf = np.sqrt((1 + (f / 1681.0) ** 2 * 10 ** (4.0 / 10)) / (1 + (f / 1681.0) ** 2))
    hp = (f / 38.1) ** 2 / np.sqrt(1 + (f / 38.1) ** 4)
    return shelf * hp


def loudness(x: np.ndarray) -> float:
    spectrum = np.fft.rfft(x)
    f = dsp.freqs(len(x))
    y = np.fft.irfft(spectrum * k_weight(f), len(x))
    return -0.691 + 10 * np.log10(np.mean(y**2) + 1e-20)


def centroid(x: np.ndarray) -> float:
    """Power-weighted spectral centroid (Hz): where the energy sits."""
    power = np.abs(np.fft.rfft(x)) ** 2
    f = dsp.freqs(len(x))
    return float(np.sum(f * power) / (np.sum(power) + 1e-12))


def line_spacing(x: np.ndarray, lo: float, hi: float) -> float:
    """Fundamental of the harmonic comb in [lo, hi] Hz: the lag of the strongest
    peak of the autocorrelation of the band-limited signal."""
    y = dsp.shape(x, dsp.bandpass(lo * 0.5, hi * 12, 2))
    spectrum = np.abs(np.fft.rfft(y)) ** 2
    ac = np.fft.irfft(spectrum, len(y))
    min_lag = int(dsp.SR / hi)
    max_lag = int(dsp.SR / lo)
    lag = min_lag + int(np.argmax(ac[min_lag:max_lag]))
    return dsp.SR / lag


def envelope_modulation(x: np.ndarray):
    """(frequency Hz, depth dB) of the strongest slow (0.3-3 Hz) amplitude modulation."""
    w = int(0.05 * dsp.SR)
    count = len(x) // w
    env = np.sqrt(np.mean(x[: count * w].reshape(count, w) ** 2, axis=1))
    env_db = 20 * np.log10(env + 1e-9)
    centred = env_db - np.mean(env_db)
    spectrum = np.abs(np.fft.rfft(centred))
    f = np.fft.rfftfreq(count, 0.05)
    band = (f >= 0.3) & (f <= 3.0)
    if not np.any(band):
        return 0.0, 0.0
    idx = np.argmax(np.where(band, spectrum, 0))
    smooth = np.convolve(env_db, np.ones(5) / 5, mode="same")
    depth = float(np.percentile(smooth, 95) - np.percentile(smooth, 5))
    return float(f[idx]), depth


def measure(sound_id: str, x: np.ndarray) -> dict:
    out = {
        "id": sound_id,
        "seconds": round(len(x) / dsp.SR, 3),
        "rmsDb": round(dsp.rms_db(x), 2),
        "peakDb": round(dsp.peak_db(x), 2),
        "crestDb": round(dsp.peak_db(x) - dsp.rms_db(x), 2),
        "lufs": round(loudness(x), 2),
        "centroidHz": round(centroid(x)),
    }
    if sound_id.startswith("engine_"):
        bank, layer = engine_parts(sound_id)
        loop = engineloops.BANKS[bank]["layers"][layer]
        ref = loop["ref"]
        cyl = enginesources.PASSES[loop["takes"][0]]["cyl"] * (2 if loop.get("twin") else 1)
        out["bank"] = bank
        out["layer"] = layer
        out["origin"] = engineloops.origin(bank, layer)
        out["refRpm"] = round(ref, 1)
        out["firingHz"] = round(ref / 120 * cyl, 2)
        out["cycleHz"] = round(ref / 120, 2)
        out["lineSpacingHz"] = round(line_spacing(x, ref / 120 * 0.9, ref / 120 * cyl * 1.1), 2)
        if layer == "idle":
            f, depth = envelope_modulation(x)
            out["lopeHz"] = round(f, 3)
            out["lopeDepthDb"] = round(depth, 2)
    return out


def engine_parts(sound_id: str):
    rest = sound_id[len("engine_") :]
    for layer in sorted(engineloops.LAYERS, key=len, reverse=True):
        if rest.endswith("_" + layer):
            return rest[: -len(layer) - 1], layer
    raise ValueError(sound_id)


def load(sound_id: str) -> np.ndarray:
    spec = catalog.CATALOG[sound_id]
    return decode(os.path.join(AUDIO, f"{spec['folder']}/{sound_id}.ogg"))


def main(argv) -> int:
    ids = [a for a in argv[1:] if not a.startswith("--")]
    if not ids:
        ids = list(catalog.CATALOG.keys())
    results = [measure(i, load(i)) for i in ids]
    if "--report" in argv:
        write_report(results)
    if "--json" in argv:
        print(json.dumps(results, indent=1))
    else:
        for r in results:
            extra = ""
            if "firingHz" in r:
                extra = f"  ref {r['refRpm']:7.1f} rpm  firing {r['firingHz']:6.1f} Hz  lines {r['lineSpacingHz']:6.1f} Hz"
                if "lopeHz" in r:
                    extra += f"  lope {r['lopeHz']:.2f} Hz / {r['lopeDepthDb']:.1f} dB"
            print(
                f"{r['id']:28s} {r['seconds']:6.2f} s  rms {r['rmsDb']:6.1f}  peak {r['peakDb']:5.1f}  "
                f"crest {r['crestDb']:4.1f}  {r['lufs']:6.1f} LUFS  centroid {r['centroidHz']:5d} Hz{extra}"
            )
    return 0


def write_report(results: list):
    import mixsheet

    lines = [
        "# Audio: measured numbers (offline-tested only)",
        "",
        "Generated by `python3 tools/audio/analyze.py --report` from the decoded OGG files in",
        "`assets/audio/` and the runtime curves in `src/shared/Config/EngineAudio.luau` /",
        "`src/shared/Config/AudioMix.luau` (mirrored in `tools/audio/mixsheet.py`). Nothing here has",
        "been heard in Roblox; the Studio listening checklist is in `docs/AUDIO_PIPELINE.md`.",
        "",
        "## Every file",
        "",
        "| id | s | RMS dBFS | peak dBFS | crest dB | LUFS (ungated) | power centroid Hz |",
        "|---|---|---|---|---|---|---|",
    ]
    for r in results:
        lines.append(
            f"| `{r['id']}` | {r['seconds']} | {r['rmsDb']} | {r['peakDb']} | {r['crestDb']} | {r['lufs']} | {r['centroidHz']} |"
        )
    lines += [
        "",
        "## Engine loops",
        "",
        "Cut from recordings (`assets/audio/SOURCES.md`); how close each loop is to its recording, and how far the",
        "former synthetic loops were, is in `docs/reports/audio-engines.md`. Line spacing = strongest periodicity of",
        "the band-limited loop (autocorrelation).",
        "",
        "| bank | layer | origin | ref rpm | cycle Hz | firing Hz | line spacing Hz | power centroid Hz | lope Hz | lope depth dB |",
        "|---|---|---|---|---|---|---|---|---|---|",
    ]
    for r in results:
        if "firingHz" in r:
            lines.append(
                f"| {r['bank']} | {r['layer']} | {r['origin']} | {r['refRpm']} | {r['cycleHz']} | {r['firingHz']} | {r['lineSpacingHz']} | "
                f"{r['centroidHz']} | {r.get('lopeHz', '')} | {r.get('lopeDepthDb', '')} |"
            )
    lines += [""] + mixsheet.report_lines() + [""]
    os.makedirs(os.path.dirname(REPORT_MD), exist_ok=True)
    with open(REPORT_MD, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"wrote {os.path.relpath(REPORT_MD, ROOT)}")


if __name__ == "__main__":
    sys.exit(main(sys.argv))
