"""Long pieces of the motor pool yard as a mesh pack (tools/vehicle/meshpack.py): plain numpy.

    python assets/blender/yardkit/yard.py [--out DIR]

StallRow: one parking row beside an island, 200 studs long (`MODULES` modules of 25). Origin on the
asphalt at the middle of the island, Y up; the aisle is on -X, the row runs along Z. Between the stalls
stand long loops with a round end toward the aisle (the marking of the owner's recording); each stall
has a rubber wheel stop.
KerbRow, CarParkFront, CarParkTubes: the road kit's KerbIsland, CarParkLevel and CarParkLens
(src/shared/CarMeshes/kit_road) joined into one piece each: a row of 8, and a front of 10 x 4 decks.
One long piece costs the game one part instead of forty. Run again after the road kit changes.
"""
import argparse
import os
import sys
from pathlib import Path

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "vehicle"))
import meshpack  # noqa: E402

LENGTH = 25.0
MODULES = 8  # Config/YardConfig.row.modules
DECKS, LEVELS = 10, 4  # Config/YardConfig.carpark.modules, .levels
ROAD_KIT = meshpack.read_pack(Path(ROOT) / "src" / "shared" / "CarMeshes" / "kit_road")["parts"]
STALL = 12.5
ISLAND = 3.0  # half an island's width
FAR = 23.4  # where the loops end, studs from the island's middle
PAINT = (212, 212, 204)
PAINT_WORN = (176, 176, 168)
RUBBER = (30, 30, 32)
RUBBER_MARK = (196, 160, 40)
LIFT = 0.05  # paint over the asphalt


class Mesh:
    def __init__(self):
        self.p, self.n, self.c = [], [], []

    def quad(self, a, b, c, d, colour, colour2=None):
        """Corners counter-clockwise seen from outside."""
        a, b, c, d = (np.asarray(v, float) for v in (a, b, c, d))
        n = np.cross(b - a, c - a)
        n = n / np.linalg.norm(n)
        other = colour2 or colour
        self.p += [a, b, c, a, c, d]
        self.n += [n] * 6
        self.c += [colour, colour, other, colour, other, other]

    def part(self, name):
        return meshpack.from_corners(name, np.array(self.p), np.array(self.n), np.array(self.c, dtype=np.int64))


def flat(mesh, x0, x1, z0, z1, near, far):
    """Paint from x0 (island) to x1 (aisle), facing up; `near`/`far` colours at the two ends."""
    y = LIFT
    lo, hi = min(x0, x1), max(x0, x1)
    first, second = (far, near) if x1 < x0 else (near, far)
    # (lo -> hi) x (z1 -> z0) looks up
    mesh.p += [np.array(v, float) for v in ((lo, y, z1), (hi, y, z1), (hi, y, z0), (lo, y, z1), (hi, y, z0), (lo, y, z0))]
    mesh.n += [np.array([0, 1.0, 0])] * 6
    mesh.c += [first, second, second, first, second, first]


def loop(mesh, z, half=1.15, width=0.62, segments=8):
    start, end = -(ISLAND + 1.2), -(FAR - half - width / 2)
    for side in (-1, 1):
        flat(mesh, start, end, z + side * half - width / 2, z + side * half + width / 2, PAINT_WORN, PAINT)
    inner, outer = half - width / 2, half + width / 2
    for k in range(segments):
        a0, a1 = (np.pi * (0.5 + t / segments) for t in (k, k + 1))
        def at(r, a):
            return (end + r * np.cos(a), LIFT, z + r * np.sin(a))
        ring = [at(inner, a0), at(outer, a0), at(outer, a1), at(inner, a1)]
        n = np.cross(np.subtract(ring[1], ring[0]), np.subtract(ring[2], ring[0]))
        mesh.quad(*(ring if n[1] > 0 else ring[::-1]), PAINT)


def stop(mesh, z0, z1):
    """Wheel stop: a low wedge-sided bar with a yellow band at its middle."""
    foot, top, high, x = 0.62, 0.36, 0.5, -(ISLAND + 1.75)
    cuts = [z0, z1]
    for a, b, colour in ((cuts[0], cuts[1], RUBBER),):
        mesh.quad((x - foot, 0, a), (x - foot, 0, b), (x - top, high, b), (x - top, high, a), colour)
        mesh.quad((x - top, high, a), (x - top, high, b), (x + top, high, b), (x + top, high, a), colour)
        mesh.quad((x + top, high, a), (x + top, high, b), (x + foot, 0, b), (x + foot, 0, a), colour)
        mesh.quad((x - foot, 0, a), (x - top, high, a), (x + top, high, a), (x + foot, 0, a), colour)
        mesh.quad((x - foot, 0, b), (x + foot, 0, b), (x + top, high, b), (x - top, high, b), colour)
    middle, band = (z0 + z1) / 2, 0.35
    mesh.quad(
        (x - top, high + 0.01, middle - band),
        (x - top, high + 0.01, middle + band),
        (x + top, high + 0.01, middle + band),
        (x + top, high + 0.01, middle - band),
        RUBBER_MARK,
    )


def stall_row():
    mesh = Mesh()
    half = MODULES * LENGTH / 2
    for k in range(MODULES * 2):
        loop(mesh, -half + (k + 0.5) * STALL)
    for k in range(1, MODULES * 2):
        z = -half + k * STALL
        stop(mesh, z - 3.0, z + 3.0)
    return mesh.part("StallRow")


def joined(name, piece, places):
    """Copies of a road kit piece at `places` (x, y, z) as one part."""
    q = ROAD_KIT[piece]
    verts, tris = np.asarray(q["verts"], float), np.asarray(q["tris"]).reshape(-1, 3)
    count = len(verts)
    return meshpack.part(
        name,
        np.vstack([verts + np.asarray(p, float) for p in places]),
        np.vstack([tris + i * count for i in range(len(places))]),
        np.vstack([np.asarray(q["normals"], float).reshape(-1, 3)] * len(places)),
        colors=np.vstack([np.asarray(q["colors"]).reshape(count, -1)[:, :3]] * len(places)),
    )


def build():
    along = [(0, 0, (k - (MODULES - 1) / 2) * LENGTH) for k in range(MODULES)]
    decks = [(0, level * 12.0, (k - (DECKS - 1) / 2) * LENGTH) for level in range(LEVELS) for k in range(DECKS)]
    return [
        stall_row(),
        joined("KerbRow", "KerbIsland", along),
        joined("CarParkFront", "CarParkLevel", decks),
        joined("CarParkTubes", "CarParkLens", decks),
    ]


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "src", "shared", "CarMeshes", "kit_yard"))
    result = meshpack.write_pack(ap.parse_args().out, build(), {})
    print("YARD", result["triangles"], "triangles", result["bytes"], "bytes")
