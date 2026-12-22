#!/usr/bin/env python3
"""Make every sound in catalog.py into assets/audio/ and regenerate
src/shared/Config/AudioManifest.luau, assets/audio/manifest.json,
assets/audio/upload_list.csv, assets/audio/SOURCES.md and
src/shared/Config/AudioCredits.luau, then run verify.py.

    python3 tools/audio/build.py                  # build + verify
    python3 tools/audio/build.py --only engine_v8_sedan_low
    python3 tools/audio/build.py --manifest-only  # no synthesis: re-derive the manifest
                                                  # and upload list from the files on disk

Deterministic: fixed seeds per id and bit-exact OGG muxing, so a rebuild
produces identical files (verify.py --determinism checks it).

Uploaded asset ids (written into AudioManifest.luau by apply_ids.py) are kept
only while the file still has the content that was uploaded: the sha256 in
assets/audio/uploads.json (written by apply_ids.py), or for ids uploaded
before that ledger existed, the sha256 of the first published files
(tools/audio/legacy_hashes.json). A regenerated sound gets asset 0 again and
status "upload" in upload_list.csv, so an old upload can never play with new
runtime settings (an engine loop with a different refRpm, say).

After merging a branch that changed sounds with one that wrote ids: keep the
manifest that has the ids, then run `build.py --manifest-only`.
"""

import argparse
import csv
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import catalog  # noqa: E402
import dsp  # noqa: E402
import sourcesdoc  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
MANIFEST_LUAU = os.path.join(ROOT, "src", "shared", "Config", "AudioManifest.luau")
MANIFEST_JSON = os.path.join(AUDIO, "manifest.json")
UPLOAD_CSV = os.path.join(AUDIO, "upload_list.csv")
UPLOADS_LEDGER = os.path.join(AUDIO, "uploads.json")
LEGACY_HASHES = os.path.join(HERE, "legacy_hashes.json")
OGG_QUALITY = "4"
ENGINE_QUALITY = "7"  # recordings: the rasp lives above 2 kHz and between the harmonics


def sha256(path: str) -> str:
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def uploaded_hashes() -> dict:
    """id -> sha256 of the file each uploaded id was made from (ledger first,
    then the hashes of the first published files)."""
    known = {}
    if os.path.exists(LEGACY_HASHES):
        with open(LEGACY_HASHES, encoding="utf-8") as f:
            known.update(json.load(f)["files"])
    if os.path.exists(UPLOADS_LEDGER):
        with open(UPLOADS_LEDGER, encoding="utf-8") as f:
            for sound_id, record in json.load(f).items():
                known[sound_id] = record["sha256"]
    return known


def keep_asset(sound_id: str, asset: int, file_hash, known: dict) -> bool:
    """An uploaded id stays only while the file is the one that was uploaded
    (ids of 0 are trivially kept)."""
    if asset <= 0:
        return True
    return file_hash is not None and known.get(sound_id) == file_hash


def render(sound_id: str, spec: dict) -> np.ndarray:
    x = np.asarray(spec["recipe"](sound_id), dtype=np.float64)
    if spec["loop"]:
        return dsp.level(x, spec["rms"], catalog.TARGET_PEAK_DBFS)
    x = dsp.level(x, None, catalog.ONESHOT_PEAK_DBFS)
    tail = int(dsp.SR * 0.01)
    x[-tail:] *= np.linspace(1, 0, tail)
    # 30 ms of true silence so the sound ends cleanly whatever the decoder pads
    return np.concatenate([x, np.zeros(int(dsp.SR * 0.03))])


def write_wav(path: str, x: np.ndarray):
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(dsp.SR)
        w.writeframes(pcm.tobytes())


def encode(wav: str, ogg: str, quality: str = OGG_QUALITY):
    os.makedirs(os.path.dirname(ogg), exist_ok=True)
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-i", wav,
            "-map_metadata", "-1",
            "-fflags", "+bitexact", "-flags:a", "+bitexact",
            "-c:a", "libvorbis", "-q:a", quality, "-ac", "1", "-ar", str(dsp.SR),
            ogg,
        ],
        check=True,
    )


def quality_of(spec: dict) -> str:
    return ENGINE_QUALITY if spec["origin"] != "synthetic" else OGG_QUALITY


def probe_samples(path: str) -> int:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=duration_ts", "-of", "csv=p=0", path],
        check=True, capture_output=True, text=True,
    ).stdout.strip()
    return int(out or 0)


def existing_assets() -> dict:
    """Asset ids already present in AudioManifest.luau (kept across rebuilds)."""
    found = {}
    if os.path.exists(MANIFEST_LUAU):
        pattern = re.compile(r'^\s*\["?([\w]+)"?\]\s*=\s*\{\s*asset\s*=\s*(\d+)')
        with open(MANIFEST_LUAU, encoding="utf-8") as f:
            for line in f:
                m = pattern.match(line)
                if m:
                    found[m.group(1)] = int(m.group(2))
    return found


def luau_entry(sound_id: str, asset: int, bus: str, loop: bool, volume: float, ref_rpm, file, origin=None) -> str:
    parts = [f"asset = {asset}", f'bus = "{bus}"', f"loop = {'true' if loop else 'false'}", f"baseVolume = {volume}"]
    if ref_rpm is not None:
        parts.append(f"refRpm = {ref_rpm}")
    if file:
        parts.append(f'file = "{file}"')
    if origin and origin != "synthetic":
        parts.append(f'origin = "{origin}"')
    return f'\t["{sound_id}"] = {{ {", ".join(parts)} }},'


def write_manifest(entries: list, stale: list):
    assets = existing_assets()
    known = uploaded_hashes()
    lines = [
        "--!strict",
        "--[[",
        "\tAudioManifest — every sound id the game plays (GENERATED by",
        "\ttools/audio/build.py; asset ids are written by tools/audio/apply_ids.py).",
        "",
        "\tShape: { [id]: { asset, bus, loop, baseVolume, refRpm?, file?, origin? } }",
        "\t  asset       Roblox asset id (number); 0 = not uploaded yet: skip silently",
        '\t  bus         "engine" | "effects" | "siren" | "radio" | "ambient" | "music" | "ui"',
        "\t  loop        true for loops (seamless by construction, verified)",
        "\t  baseVolume  0..1 starting volume before bus/user volume",
        "\t  refRpm      engine loops: the RPM the loop was recorded at",
        "\t  file        source file under assets/audio (absent for Roblox-owned assets)",
        "\t  origin      where the sound comes from: \"recording\", \"stretched\" (a recording",
        "\t              resampled by more than 20 %) or \"derived\" (from recordings of another",
        "\t              engine); absent = synthesised (sources: assets/audio/SOURCES.md)",
        "\tEngine loops are engine_<bank>_<idle|low|mid|high|top|off_low|off_high>",
        "\t(tools/audio/engineloops.py; runtime: Config/EngineAudio, Audio/EngineModel);",
        "\tsiren sets are in Config/Sirens. An uploaded id is reset to 0 by build.py",
        "\twhen its file is regenerated (see tools/audio/build.py).",
        "]]",
        "",
        "export type Entry = {",
        "\tasset: number,",
        "\tbus: string,",
        "\tloop: boolean,",
        "\tbaseVolume: number,",
        "\trefRpm: number?,",
        "\tfile: string?,",
        "\torigin: string?,",
        "}",
        "",
        "local AudioManifest: { [string]: Entry } = {",
    ]
    for e in entries:
        asset = assets.get(e["id"], e.get("asset", 0))
        if e.get("file") and not keep_asset(e["id"], asset, e.get("sha256"), known):  # regenerated since upload
            stale.append(e["id"])
            asset = 0
        e["asset"] = asset
        lines.append(luau_entry(e["id"], asset, e["bus"], e["loop"], e["volume"], e.get("ref_rpm"), e.get("file"), e.get("origin")))
    lines += ["}", "", "return AudioManifest", ""]
    with open(MANIFEST_LUAU, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", help="build just this id (manifest still lists everything)")
    parser.add_argument("--no-verify", action="store_true")
    parser.add_argument("--manifest-only", action="store_true", help="no synthesis; manifest + upload list from the files")
    args = parser.parse_args()

    entries = []
    with tempfile.TemporaryDirectory() as tmp:
        for sound_id, spec in catalog.CATALOG.items():
            rel = f"{spec['folder']}/{sound_id}.ogg"
            entry = dict(
                id=sound_id, bus=spec["bus"], loop=spec["loop"], volume=spec["volume"], ref_rpm=spec["ref_rpm"],
                file=rel, rms_target=spec["rms"], priority=spec["priority"],
                origin=spec["origin"], sources=spec["sources"],
            )
            if not args.manifest_only and (args.only is None or args.only == sound_id):
                x = render(sound_id, spec)
                wav = os.path.join(tmp, sound_id + ".wav")
                write_wav(wav, x)
                encode(wav, os.path.join(AUDIO, rel), quality_of(spec))
                entry["samples"] = int(len(x))
                print(f"  {sound_id:28s} {len(x) / dsp.SR:6.2f} s  rms {dsp.rms_db(x):6.1f} dBFS  peak {dsp.peak_db(x):5.1f}")
            entries.append(entry)
    for sound_id, (asset, title) in catalog.ROBLOX_UI.items():
        entries.append(dict(id=sound_id, bus="ui", loop=False, volume=0.6, ref_rpm=None, file=None, asset=asset, title=title))

    previous = {}
    if (args.only or args.manifest_only) and os.path.exists(MANIFEST_JSON):
        with open(MANIFEST_JSON, encoding="utf-8") as f:
            previous = {e["id"]: e for e in json.load(f)["sounds"]}
    for e in entries:
        if "samples" not in e and e["id"] in previous and "samples" in previous[e["id"]]:
            e["samples"] = previous[e["id"]]["samples"]
        if e.get("file"):
            path = os.path.join(AUDIO, e["file"])
            e["sha256"] = sha256(path) if os.path.exists(path) else None
            if "samples" not in e and os.path.exists(path):
                e["samples"] = probe_samples(path)

    if not args.only and not args.manifest_only:
        listed = {e["file"] for e in entries if e.get("file")}
        for folder, _, names in os.walk(AUDIO):
            for name in names:
                rel = os.path.relpath(os.path.join(folder, name), AUDIO).replace(os.sep, "/")
                if name.endswith(".ogg") and rel not in listed:
                    os.remove(os.path.join(folder, name))
                    print(f"  removed {rel} (no longer in the catalog)")

    stale = []
    write_manifest(entries, stale)
    sourcesdoc.write()
    # manifest.json describes the files; uploaded ids live only in AudioManifest.luau
    serial = []
    for e in entries:
        serial.append({k: v for k, v in e.items() if k != "recipe" and not (k == "asset" and e.get("file"))})
    with open(MANIFEST_JSON, "w", encoding="utf-8") as f:
        json.dump({"sampleRate": dsp.SR, "sounds": serial}, f, indent=1)
    pending = 0
    with open(UPLOAD_CSV, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "file", "bus", "loop", "seconds", "bytes", "priority", "status", "sha256", "origin"])
        rows = [e for e in entries if e.get("file")]
        rows.sort(key=lambda e: (e["asset"] > 0, e["priority"]))
        for e in rows:
            path = os.path.join(AUDIO, e["file"])
            status = "uploaded" if e["asset"] > 0 else "upload"
            pending += status == "upload"
            w.writerow([
                e["id"], e["file"], e["bus"], e["loop"], round(e.get("samples", 0) / dsp.SR, 3),
                os.path.getsize(path), e["priority"], status, e["sha256"], e["origin"],
            ])
    print(f"wrote {len(entries)} manifest entries; {pending} files to upload")
    if stale:
        print(f"reset {len(stale)} uploaded ids whose file changed since upload: {', '.join(sorted(stale))}")
    if not args.no_verify:
        import verify

        sys.exit(verify.run())


if __name__ == "__main__":
    main()
