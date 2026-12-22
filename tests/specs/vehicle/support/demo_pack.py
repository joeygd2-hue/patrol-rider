#!/usr/bin/env python3
"""Writes small synthetic mesh packs for the specs (never into src).

    python3 tests/specs/vehicle/support/demo_pack.py <out folder>

makes <out>/demo (a player car: every C3 part as boxes, a mirrored body with a
raked windscreen) and <out>/civ_sedan (a traffic car), plus <out>/expect.luau:
the source numbers the round-trip spec compares with.
"""

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "tools" / "vehicle"))
import meshpack  # noqa: E402

# Matches ArtHelpers.SPECS.sedan
LENGTH, WIDTH, HEIGHT, WHEELBASE, TRACK, RADIUS, RIDE = 18.6, 6.8, 5.2, 10.6, 5.7, 1.2, 0.75


def box(name, centre, size, colors=None, mirror=False):
    """A sharp-edged box: 24 vertices, 12 triangles."""
    c, h = np.array(centre, float), np.array(size, float) / 2
    corners, normals, tris = [], [], []
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        for sign in (1, -1):
            base = len(corners)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3)
                p[axis], p[u], p[w] = sign, a, b
                corners.append(c + p * h)
                n = np.zeros(3)
                n[axis] = sign
                normals.append(n)
            quad = [0, 1, 2, 3] if sign > 0 else [3, 2, 1, 0]
            tris += [[base + quad[0], base + quad[1], base + quad[2]], [base + quad[0], base + quad[2], base + quad[3]]]
    return meshpack.part(name, corners, tris, normals, colors, mirror)


def wheel(name, radius, width, colors=None, sides=12):
    """A closed cylinder along X with smooth sides."""
    corners, normals = [], []
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    rows = []
    for i in range(sides):
        j = (i + 1) % sides
        p = [np.array([x, radius * np.cos(a[k]), radius * np.sin(a[k])]) for k in (i, j) for x in (-width / 2, width / 2)]
        n = [np.array([0, np.cos(a[k]), np.sin(a[k])]) for k in (i, j)]
        rows += [(p[1], n[0]), (p[0], n[0]), (p[2], n[1]), (p[1], n[0]), (p[2], n[1]), (p[3], n[1])]
        for x in (1, -1):
            hub = np.array([x * width / 2, 0, 0])
            ends = (p[1], p[3]) if x > 0 else (p[2], p[0])
            rows += [(hub, np.array([x, 0, 0]))] + [(e, np.array([x, 0, 0])) for e in ends]
    for p, n in rows:
        corners.append(p)
        normals.append(n)
    return meshpack.from_corners(name, corners, normals, None if colors is None else np.tile(colors, (len(corners), 1)))


def quad(name, centre, width, height, back):
    """A flat quad facing +Z (back) or -Z, seen counter-clockwise from its front."""
    x, y, z = centre
    w, h, s = width / 2, height / 2, 1 if back else -1
    corners = [[x - s * w, y - h, z], [x + s * w, y - h, z], [x + s * w, y + h, z], [x - s * w, y + h, z]]
    return meshpack.part(name, corners, [[0, 1, 2], [0, 2, 3]], [[0, 0, s]] * 4)


def shell():
    """Right half of a body with a raked windscreen and rear glass gap (closed at x = 0 by the mirror)."""
    w = WIDTH / 2
    side = [(-9.3, RIDE), (9.3, RIDE), (9.3, 3.2), (-9.3, 3.2)]
    pts, tris = [], []
    # right side wall, nose, tail, hood/deck lid as separate sharp quads
    def add(a, b, c, d):
        base = len(pts)
        pts.extend([a, b, c, d])
        tris.extend([[base, base + 1, base + 2], [base, base + 2, base + 3]])
    add(*[(w, y, z) for z, y in reversed(side)])
    add((0, RIDE, -9.3), (0, 3.2, -9.3), (w, 3.2, -9.3), (w, RIDE, -9.3))
    add((0, RIDE, 9.3), (w, RIDE, 9.3), (w, 3.2, 9.3), (0, 3.2, 9.3))
    add((0, 3.2, -9.3), (0, 3.2, 9.3), (w, 3.2, 9.3), (w, 3.2, -9.3))
    return pts, tris


def half(name, quads):
    pts, tris = [], []
    for q in quads:
        base = len(pts)
        pts.extend(q)
        tris.extend([[base, base + 1, base + 2], [base, base + 2, base + 3]])
    return meshpack.part(name, pts, tris, None, None, True)


def roof():
    w = 2.6
    return half("Body_roof", [[(0, HEIGHT, -1.6), (0, HEIGHT, 3.4), (w, HEIGHT, 3.4), (w, HEIGHT, -1.6)]])


def door():
    x = WIDTH / 2 + 0.02
    return half("Body_door", [[(x, 1.0, 2.5), (x, 1.0, -2.5), (x, 3.1, -2.5), (x, 3.1, 2.5)]])


def lamps():
    out = []
    for side, x in (("L", -2.4), ("R", 2.4)):
        out.append(box("Head" + side, (x, 2.6, -9.3), (1.2, 0.3, 0.2)))
        out.append(box("Tail" + side, (x, 2.6, 9.3), (1.2, 0.3, 0.2)))
        out.append(box("Brake" + side, (x * 0.6, 2.6, 9.3), (0.5, 0.3, 0.2)))
        out.append(box("Reverse" + side, (x * 0.6, 2.2, 9.3), (0.4, 0.2, 0.2)))
        out.append(box("IndicatorF" + side, (x, 2.2, -9.3), (0.4, 0.2, 0.2)))
        out.append(box("IndicatorR" + side, (x, 2.2, 9.3), (0.4, 0.2, 0.2)) | {"red": True})
    return out


def wheel_empties():
    half_track, axle = TRACK / 2, WHEELBASE / 2
    return {
        "WheelFL": (-half_track, RADIUS, -axle),
        "WheelFR": (half_track, RADIUS, -axle),
        "WheelRL": (-half_track, RADIUS, axle),
        "WheelRR": (half_track, RADIUS, axle),
    }


def car():
    pts, tris = shell()
    grey = np.array([40, 42, 46])
    parts = [
        meshpack.part("Body", pts, tris, None, None, True),
        roof(),
        door(),
        box("Trim", (0, 0.9, 0), (WIDTH - 0.4, 0.3, 17.0), grey),
        box("Metal", (1.8, 0.8, 9.2), (0.4, 0.3, 0.5), np.array([0.75, 0.75, 0.8])),
        box("Glass", (0, 4.2, 0.9), (5.0, 1.8, 6.8)),
        box("Interior", (0, 2.2, 0.5), (4.8, 0.8, 4.5), grey),
        *lamps(),
        quad("PlateFront", (0, 1.6, -9.36), 1.2, 0.6, False),
        quad("PlateRear", (0, 1.8, 9.36), 1.2, 0.6, True),
        quad("ClusterScreen", (-1.4, 3.3, -1.9), 1.0, 0.36, True),
        quad("DashScreen", (0.1, 3.1, -1.9), 0.8, 0.5, True),
        wheel("WheelTire", RADIUS, 0.9, grey),
        wheel("WheelRim", RADIUS * 0.72, 0.94),
        wheel("WheelDisc", 0.6, 0.1, np.array([140, 140, 146])),
        box("WheelCaliper", (0.05, 0.1, 0.55), (0.25, 0.5, 0.25), np.array([200, 30, 30])),
        wheel("RearTire", RADIUS, 1.1, grey),
        wheel("RearRim", RADIUS * 0.72, 1.14),
        box("SteeringWheel", (0, 0, 0), (1.2, 1.2, 0.12), grey),
        box("Shifter", (0, 0.25, 0), (0.12, 0.5, 0.12), grey),
        box("PedalThrottle", (0, -0.2, 0), (0.16, 0.4, 0.05), grey),
        box("PedalBrake", (0, -0.2, 0), (0.26, 0.3, 0.05), grey),
        box("NeedleRpm", (0, 0.07, 0), (0.012, 0.14, 0.01), np.array([255, 90, 20])),
        box("NeedleSpeed", (0, 0.07, 0), (0.012, 0.14, 0.01), np.array([255, 90, 20])),
    ]
    tilt = np.radians(20)
    empties = {
        **wheel_empties(),
        "SeatDriver": (-1.4, 1.7, 0.6),
        "LightbarMount": (0, HEIGHT, 0.2),
        "EyeDriver": (-1.4, 4.1, 0.5),
        "ExhaustL": (-1.8, 0.8, 9.4, 0, 0, 1),
        "ExhaustR": (1.8, 0.8, 9.4, 0, 0, 1),
        "SteeringWheel": (-1.4, 2.9, -1.2, 0, np.sin(tilt), np.cos(tilt)),
        "Shifter": (0, 2.2, -0.4, 1, 0, 0),
        "PedalThrottle": (-1.0, 1.6, -2.4, 1, 0, 0),
        "PedalBrake": (-1.4, 1.6, -2.4, 1, 0, 0),
        "NeedleRpm": (-1.65, 3.3, -1.88, 0, 0, 1),
        "NeedleSpeed": (-1.15, 3.3, -1.88, 0, 0, 1),
    }
    return parts, empties


def civilian():
    pts, tris = shell()
    grey = np.array([40, 42, 46])
    parts = [
        meshpack.part("Body", pts, tris, None, None, True),
        roof(),
        box("Trim", (0, 0.9, 0), (WIDTH - 0.4, 0.3, 17.0), grey),
        box("Glass", (0, 4.2, 0.9), (5.0, 1.8, 6.8)),
        *lamps(),
        quad("PlateRear", (0, 1.8, 9.36), 1.2, 0.6, True),
        wheel("WheelTire", RADIUS, 0.9, grey),
        wheel("WheelRim", RADIUS * 0.72, 0.94),
    ]
    return parts, wheel_empties()


def sheet(name, triangles, lift, colors=None, mirror=False):
    """A bumpy strip with exactly `triangles` triangles over the right half of the car."""
    cells = triangles // 2
    rows = 50
    columns = -(-cells // rows)
    u, w = np.meshgrid(np.arange(columns + 1), np.arange(rows + 1), indexing="ij")
    x, z = w / rows * WIDTH / 2, u / columns * LENGTH - LENGTH / 2
    verts = np.stack([x, lift + 0.1 * np.sin(u * 0.7) * np.cos(w * 0.5), z], axis=-1).reshape(-1, 3)
    a = (u[:-1, :-1] * (rows + 1) + w[:-1, :-1]).reshape(-1)[:cells]
    below = a + rows + 1
    tris = np.concatenate([np.stack([a, below + 1, a + 1], 1), np.stack([a, below, below + 1], 1)])
    return meshpack.part(name, verts, tris, None, colors, mirror)


def detailed():
    """The demo car at the size of a real modelled one: Trim close to one mesh's limit,
    a Body above it, and rear wheels of their own (wider, larger, other brakes)."""
    parts, empties = car()
    dark = np.array([20, 20, 22])
    swap = {
        "Trim": sheet("Trim", 9_980, 1.0, dark, True),  # 19,960 drawn
        "Body": sheet("Body", 10_400, 3.0, None, True),  # 20,800 drawn: two meshes
    }
    parts = [swap.get(p["name"], p) for p in parts if not p["name"].startswith("Rear")]
    parts += [
        wheel("RearTire", RADIUS * 1.05, 1.2, dark, 60),
        wheel("RearRim", RADIUS * 0.8, 1.24, None, 60),
        wheel("RearDisc", 0.7, 0.1, np.array([140, 140, 146])),
        box("RearCaliper", (0.05, 0.1, -0.6), (0.25, 0.5, 0.25), np.array([30, 60, 200])),
    ]
    # a fin modelled whole across the centre line: right_half cuts it
    fin = box("Metal", (0, HEIGHT + 0.1, 3.0), (0.2, 0.2, 0.6), dark)
    parts = [p for p in parts if p["name"] != "Metal"]
    parts.append(meshpack.right_half("Metal", fin["verts"], fin["tris"], fin["normals"], fin["colors"]))
    # a throttle hinged at the floor: origin at its foot, axis to the left
    parts = [p for p in parts if p["name"] != "PedalThrottle"]
    parts.append(box("PedalThrottle", (0, 0.25, 0), (0.18, 0.5, 0.05), dark))
    empties["PedalThrottle"] = (-1.0, 1.1, -2.4, -1, 0, 0)
    return parts, empties


def lua(value):
    if isinstance(value, dict):
        return "{ " + ", ".join(f'["{k}"] = {lua(v)}' for k, v in value.items()) + " }"
    if isinstance(value, (list, tuple, np.ndarray)):
        return "{ " + ", ".join(lua(v) for v in value) + " }"
    if isinstance(value, (bool, np.bool_)):
        return "true" if value else "false"
    if isinstance(value, str):
        return f'"{value}"'
    return f"{float(value):.6g}"


def equipment():
    """Stand-in for the police equipment pack: boxes with the real part names."""
    grey = np.tile([0.1, 0.1, 0.1], (24, 1))
    out = []
    for name, centre, size in (
        ("led.Base", (0, 0.2, 0), (4.4, 0.3, 1)),
        ("led.Lens", (0, 0.25, 0), (4.42, 0.2, 1.02)),
        ("led.L1", (-1.8, 0.25, 0), (0.8, 0.14, 1)),
        ("led.L2", (-0.9, 0.25, 0), (0.8, 0.14, 1)),
        ("led.R2", (0.9, 0.25, 0), (0.8, 0.14, 1)),
        ("led.R1", (1.8, 0.25, 0), (0.8, 0.14, 1)),
        ("led.W1", (0, 0.25, 0), (0.8, 0.14, 1)),
        ("lamp.Base", (0, 0, 0.05), (0.45, 0.13, 0.1)),
        ("lamp.Lamp", (0, 0, -0.02), (0.4, 0.1, 0.02)),
        ("guard.Base", (0, 2, -0.1), (5.6, 2, 0.3)),
        ("wing.Paint", (0, 0.8, 0), (5.2, 0.1, 0.9)),
        ("wing.Base", (0, 0.3, 0), (2.4, 0.6, 0.2)),
    ):
        colored = name.endswith("Base")
        out.append(box(name, centre, size, grey if colored else None))
    return out, {"Origin": (0, 0, 0)}


def expected(parts):
    out = {}
    for p in parts:
        out[p["name"]] = {
            "verts": p["verts"],
            "normals": p["normals"],
            "colors": p["colors"] if p["colors"] is not None else False,
            "tris": p["tris"].reshape(-1),
            "mirror": p["mirror"],
        }
    return out


def main():
    out = Path(sys.argv[1])
    # a bumpy sheet large enough for several chunks and more than one EditableMesh
    side = 151
    u, w = np.meshgrid(np.arange(side), np.arange(side), indexing="ij")
    verts = np.stack([u * 0.05, 1 + 0.2 * np.sin(u * 0.3) * np.cos(w * 0.2), w * 0.05], axis=-1).reshape(-1, 3)
    a = (u[:-1, :-1] * side + w[:-1, :-1]).reshape(-1)
    tris = np.concatenate([np.stack([a, a + 1, a + side + 1], 1), np.stack([a, a + side + 1, a + side], 1)])
    big = meshpack.part("Body", verts, tris, mirror=True)

    parts, empties = car()
    results = {
        "demo": meshpack.write_pack(out / "demo", parts, empties),
        "civ_sedan": meshpack.write_pack(out / "civ_sedan", *civilian()),
        "big": meshpack.write_pack(out / "big", [big], {}),
        "detailed": meshpack.write_pack(out / "detailed", *detailed()),
        "equipment": meshpack.write_pack(out / "equipment", *equipment()),
    }
    text = "return { parts = " + lua(expected(parts)) + ", empties = "
    text += lua({k: list(v) + [0] * (6 - len(v)) for k, v in empties.items()})
    text += ", results = " + lua({k: {n: v[n] for n in v} for k, v in results.items()}) + " }\n"
    (out / "expect.luau").write_text(text)


if __name__ == "__main__":
    main()
