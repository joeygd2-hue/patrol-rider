#!/usr/bin/env python3
"""Cut the passes and clips listed in enginesources.py out of the original recordings
into tools/audio/sources/<name>.ogg (mono, high quality), so that the loops can
be rebuilt from the repository alone.

    python3 tools/audio/cutsources.py <folder with <freesound id>.ogg files>

The originals are the public previews of the freesound.org pages listed in
assets/audio/SOURCES.md. A file starts at its t0 and is only trimmed and
folded to mono: no filter, no level change.
"""

import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import enginesources  # noqa: E402


def main(folder: str):
    out = os.path.join(HERE, "sources")
    os.makedirs(out, exist_ok=True)
    cuts = {name: (p["src"], p["t0"], p["t1"]) for name, p in enginesources.PASSES.items()}
    cuts.update(enginesources.CLIPS)
    wanted = {name + ".ogg" for name in cuts}
    for name in os.listdir(out):
        if name.endswith(".ogg") and name not in wanted:
            os.remove(os.path.join(out, name))
    total = 0
    for name, (src, t0, t1) in cuts.items():
        path = os.path.join(out, name + ".ogg")
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-ss", str(t0), "-to", str(t1), "-i", os.path.join(folder, src + ".ogg"),
             "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
             "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "7", path],
            check=True,
        )
        total += os.path.getsize(path)
    print(f"{len(cuts)} clips, {total / 1e6:.2f} MB")


if __name__ == "__main__":
    main(sys.argv[1])
