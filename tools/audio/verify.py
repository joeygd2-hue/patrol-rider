#!/usr/bin/env python3
"""Verify assets/audio against Roblox import rules, levels and loop seams,
decoding every OGG back to PCM (what the engine will play). Writes
assets/audio/report.json and exits non-zero on any failure.

    python3 tools/audio/verify.py
    python3 tools/audio/verify.py --determinism   # also rebuild and compare bytes

Rules (research/05 §9.6): .ogg, < 20 MB and <= 7 minutes each, sample rate
<= 48 kHz, mono or stereo. House rules: total well under 40 MB; decoded peak
<= catalog.PEAK_CEILING_DBFS; loops within catalog.LOOP_RMS_TOLERANCE_DB of
their RMS target, decoded length exactly the synthesised length, and the
wrap-around step no larger than the largest step inside the loop; one-shots
end in silence.
"""

import hashlib
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import catalog  # noqa: E402
import dsp  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
REPORT = os.path.join(AUDIO, "report.json")
MAX_FILE_BYTES = 20 * 1024 * 1024
MAX_SECONDS = 7 * 60
MAX_TOTAL_BYTES = 40 * 1024 * 1024
TOTAL_BUDGET_BYTES = 10 * 1024 * 1024  # "well under" 40 MB: we hold ourselves to 10


def probe(path: str) -> dict:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,sample_rate,channels,duration_ts:format=duration,format_name", "-of", "json", path],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    data = json.loads(out)
    stream = data["streams"][0]
    return {
        "codec": stream["codec_name"],
        "sampleRate": int(stream["sample_rate"]),
        "channels": int(stream["channels"]),
        "duration": float(data["format"]["duration"]),
        "durationTs": int(stream.get("duration_ts", 0)),
        "format": data["format"]["format_name"],
    }


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(dsp.SR), "-"],
        check=True,
        capture_output=True,
    ).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def seam(x: np.ndarray) -> dict:
    """Wrap-around step vs the largest step inside, and level continuity: the
    window straddling the seam against the windows just before and after."""
    steps = np.abs(np.diff(x))
    wrap = abs(x[0] - x[-1])
    worst_inside = float(np.max(steps))
    w = int(0.05 * dsp.SR)
    across = np.concatenate([x[-w:], x[:w]])
    neighbours = 0.5 * (dsp.rms_db(x[-3 * w : -w]) + dsp.rms_db(x[w : 3 * w]))
    return {
        "wrapStep": float(wrap),
        "maxStep": worst_inside,
        "seamRatio": float(wrap / (worst_inside + 1e-12)),
        "seamRmsDeltaDb": float(dsp.rms_db(across) - neighbours),
    }


def source(sound_id: str) -> np.ndarray:
    """The synthesised PCM (deterministic), quantised like the encoder input."""
    import build

    x = build.render(sound_id, catalog.CATALOG[sound_id])
    return np.clip(np.round(x * 32767), -32768, 32767) / 32767


def check_sound(entry: dict) -> dict:
    path = os.path.join(AUDIO, entry["file"])
    problems = []
    result = {"id": entry["id"], "file": entry["file"], "loop": entry["loop"]}
    if not os.path.exists(path):
        return {**result, "ok": False, "problems": ["missing file"]}
    size = os.path.getsize(path)
    info = probe(path)
    result.update(info, bytes=size)
    if not entry["file"].endswith(".ogg") or info["codec"] != "vorbis":
        problems.append(f"not OGG Vorbis ({info['codec']})")
    if size >= MAX_FILE_BYTES:
        problems.append(f"{size} bytes >= 20 MB")
    if info["duration"] > MAX_SECONDS:
        problems.append(f"{info['duration']:.1f} s > 7 min")
    if info["sampleRate"] > 48000:
        problems.append(f"sample rate {info['sampleRate']} > 48 kHz")
    if info["channels"] not in (1, 2):
        problems.append(f"{info['channels']} channels")

    # The container's granule positions give the true length; ffmpeg's own
    # Vorbis decoder sometimes trims or pads the last block, so the decoded
    # PCM is cut to that length and the seam is measured on the exact source
    # too (the engine's decoder honours granule positions).
    src = source(entry["id"])
    x = decode(path)
    exact = info["durationTs"] or len(x)
    if exact != len(src):
        problems.append(f"stream holds {exact} samples, synthesised {len(src)}")
    x = x[:exact]
    overlap = min(len(x), len(src))
    err = x[:overlap] - src[:overlap]
    snr = dsp.rms_db(src[:overlap]) - dsp.rms_db(err)
    peak = dsp.peak_db(x)
    rms = dsp.rms_db(x)
    result.update(samples=exact, decodedSamples=len(x), peakDb=round(peak, 2), rmsDb=round(rms, 2), codecSnrDb=round(snr, 1))
    if snr < catalog.MIN_CODEC_SNR_DB:
        problems.append(f"decoded audio differs from the source (SNR {snr:.1f} dB)")
    if peak > catalog.PEAK_CEILING_DBFS:
        problems.append(f"peak {peak:.2f} dBFS > {catalog.PEAK_CEILING_DBFS}")
    if entry["loop"]:
        s = seam(src)
        result.update({k: round(v, 5) for k, v in s.items()})
        if len(x) == exact == len(src):
            d = seam(x)
            result["decodedSeamRatio"] = round(d["seamRatio"], 5)
            if d["seamRatio"] > 1.05:
                problems.append(f"decoded loop seam step {d['wrapStep']:.4f} > largest inner step {d['maxStep']:.4f}")
        target = entry.get("rms_target")
        if target is not None and abs(rms - target) > catalog.LOOP_RMS_TOLERANCE_DB:
            problems.append(f"rms {rms:.2f} dBFS, target {target} +/- {catalog.LOOP_RMS_TOLERANCE_DB}")
        if s["seamRatio"] > 1.05:
            problems.append(f"loop seam step {s['wrapStep']:.4f} > largest inner step {s['maxStep']:.4f}")
        if abs(s["seamRmsDeltaDb"]) > 3.0:
            problems.append(f"loop seam level jump {s['seamRmsDeltaDb']:.1f} dB")
        if len(src) < dsp.SR * 0.5:
            problems.append("loop shorter than 0.5 s")
    else:
        tail = dsp.rms_db(src[-int(0.005 * dsp.SR) :])
        result["tailDb"] = round(tail, 1)
        if tail > -50:
            problems.append(f"one-shot does not end in silence ({tail:.1f} dBFS)")
        if peak < -6:
            problems.append(f"one-shot too quiet (peak {peak:.1f} dBFS)")
    result["ok"] = not problems
    result["problems"] = problems
    return result


def determinism(entries: list) -> list:
    """Re-render and re-encode every sound into a temp dir; report mismatches."""
    import build

    mismatches = []
    with tempfile.TemporaryDirectory() as tmp:
        for e in entries:
            if not e.get("file"):
                continue
            spec = catalog.CATALOG[e["id"]]
            x = build.render(e["id"], spec)
            wav = os.path.join(tmp, "a.wav")
            ogg = os.path.join(tmp, "a.ogg")
            build.write_wav(wav, x)
            build.encode(wav, ogg, build.quality_of(spec))
            with open(ogg, "rb") as a, open(os.path.join(AUDIO, e["file"]), "rb") as b:
                if hashlib.sha256(a.read()).digest() != hashlib.sha256(b.read()).digest():
                    mismatches.append(e["id"])
    return mismatches


def run(check_determinism: bool = False) -> int:
    with open(os.path.join(AUDIO, "manifest.json"), encoding="utf-8") as f:
        manifest = json.load(f)
    entries = manifest["sounds"]
    results = [check_sound(e) for e in entries if e.get("file")]
    on_disk = set()
    for folder, _, files in os.walk(AUDIO):
        for name in files:
            if name.endswith(".ogg"):
                on_disk.add(os.path.relpath(os.path.join(folder, name), AUDIO).replace(os.sep, "/"))
    listed = {e["file"] for e in entries if e.get("file")}
    orphans = sorted(on_disk - listed)
    total = sum(r.get("bytes", 0) for r in results)
    seconds = sum(r.get("duration", 0) for r in results)
    failures = [r for r in results if not r["ok"]]
    report = {
        "sounds": len(results),
        "robloxAssets": len([e for e in entries if not e.get("file")]),
        "totalBytes": total,
        "totalSeconds": round(seconds, 1),
        "orphanFiles": orphans,
        "worstSeamRatio": max((r.get("seamRatio", 0) for r in results if r["loop"]), default=0),
        "worstPeakDb": max(r.get("peakDb", -99) for r in results),
        "worstCodecSnrDb": min(r.get("codecSnrDb", 99) for r in results),
        "failures": [{"id": r["id"], "problems": r["problems"]} for r in failures],
        "results": results,
    }
    if check_determinism:
        report["nonDeterministic"] = determinism(entries)
    with open(REPORT, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)

    ok = not failures and not orphans and total < TOTAL_BUDGET_BYTES and total < MAX_TOTAL_BYTES
    if check_determinism and report["nonDeterministic"]:
        ok = False
    print(
        f"verify: {len(results)} files, {total / 1024 / 1024:.2f} MB, {seconds:.1f} s, "
        f"worst seam ratio {report['worstSeamRatio']:.3f}, worst peak {report['worstPeakDb']:.2f} dBFS, "
        f"worst codec SNR {report['worstCodecSnrDb']:.1f} dB, "
        f"{len(failures)} failing, {len(orphans)} orphan files"
        + (f", {len(report['nonDeterministic'])} non-deterministic" if check_determinism else "")
    )
    for r in failures:
        print(f"  FAIL {r['id']}: {'; '.join(r['problems'])}")
    for o in orphans:
        print(f"  ORPHAN {o}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(run("--determinism" in sys.argv))
