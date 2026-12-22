#!/usr/bin/env python3
"""Write uploaded Roblox asset ids into src/shared/Config/AudioManifest.luau.

The local session uploads assets/audio (with the owner's approval) and records
the results in a CSV or JSON file, then runs:

    python3 tools/audio/apply_ids.py uploads.csv          # id,asset
    python3 tools/audio/apply_ids.py uploads.json         # {"siren_wail": 1234567890, ...}
    python3 tools/audio/apply_ids.py uploads.csv --dry-run

Ids may be bare numbers or "rbxassetid://<n>". Unknown sound ids are reported
and nothing is written. Only the `asset = <n>` field of matching lines
changes. The sha256 of each uploaded file is recorded in
assets/audio/uploads.json; build.py keeps an id only while the file still has
that content (a regenerated sound returns to asset 0 and the upload list).
Upload the files listed with status "upload" in assets/audio/upload_list.csv.
"""

import csv
import datetime
import hashlib
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
MANIFEST = os.path.join(ROOT, "src", "shared", "Config", "AudioManifest.luau")
AUDIO = os.path.join(ROOT, "assets", "audio")
LEDGER = os.path.join(AUDIO, "uploads.json")
FILE_FIELD = re.compile(r'file = "([^"]+)"')
LINE = re.compile(r'^(\s*\["(?P<id>[\w]+)"\]\s*=\s*\{\s*asset\s*=\s*)(?P<asset>\d+)(.*)$')


def parse_asset(value) -> int:
    text = str(value).strip()
    m = re.fullmatch(r"(?:rbxassetid://)?(\d+)", text)
    if not m:
        raise ValueError(f"not an asset id: {value!r}")
    return int(m.group(1))


def load(path: str) -> dict:
    if path.endswith(".json"):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        return {k: parse_asset(v) for k, v in data.items()}
    ids = {}
    with open(path, newline="", encoding="utf-8") as f:
        for row in csv.reader(f):
            if not row or row[0].strip().lower() in ("id", "#") or row[0].startswith("#"):
                continue
            ids[row[0].strip()] = parse_asset(row[1])
    return ids


def apply(text: str, ids: dict):
    """Returns (new text, applied ids, unknown ids)."""
    applied = []
    out = []
    for line in text.splitlines(keepends=True):
        m = LINE.match(line.rstrip("\n"))
        if m and m.group("id") in ids:
            new = f"{m.group(1)}{ids[m.group('id')]}{m.group(4)}"
            out.append(new + ("\n" if line.endswith("\n") else ""))
            applied.append(m.group("id"))
        else:
            out.append(line)
    unknown = sorted(set(ids) - set(applied))
    return "".join(out), applied, unknown


def files_of(text: str) -> dict:
    """id -> source file (relative to assets/audio) from the manifest text."""
    found = {}
    for line in text.splitlines():
        m = LINE.match(line)
        f = FILE_FIELD.search(line)
        if m and f:
            found[m.group("id")] = f.group(1)
    return found


def record(ledger: dict, text: str, ids: dict, applied: list, today: str) -> dict:
    """Adds { asset, sha256, file, date } for every applied id that has a file."""
    files = files_of(text)
    for sound_id in applied:
        rel = files.get(sound_id)
        if not rel:
            continue
        with open(os.path.join(AUDIO, rel), "rb") as f:
            digest = hashlib.sha256(f.read()).hexdigest()
        ledger[sound_id] = {"asset": ids[sound_id], "sha256": digest, "file": rel, "date": today}
    return ledger


def main(argv) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    ids = load(argv[1])
    with open(MANIFEST, encoding="utf-8") as f:
        text = f.read()
    new, applied, unknown = apply(text, ids)
    if unknown:
        print("unknown sound ids (nothing written): " + ", ".join(unknown))
        return 1
    print(f"{len(applied)} asset ids applied")
    if "--dry-run" not in argv:
        with open(MANIFEST, "w", encoding="utf-8") as f:
            f.write(new)
        ledger = {}
        if os.path.exists(LEDGER):
            with open(LEDGER, encoding="utf-8") as f:
                ledger = json.load(f)
        record(ledger, text, ids, applied, datetime.date.today().isoformat())
        with open(LEDGER, "w", encoding="utf-8") as f:
            json.dump(ledger, f, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
