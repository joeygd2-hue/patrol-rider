#!/usr/bin/env python3
"""meshpack: writes car mesh packs as Luau ModuleScripts (docs/briefs/round3-contracts.md, C3).

The Blender kit imports this file (numpy only, no bpy), models a car and calls

    import meshpack
    meshpack.write_pack(
        "src/shared/CarMeshes/sentinel",
        parts=[
            meshpack.part("Body", verts, tris, normals, mirror=True),
            meshpack.part("Trim", verts, tris, normals, colors=rgb),
            meshpack.part("HeadL", verts, tris, normals),
            ...
        ],
        empties={
            "EyeDriver": (-1.3, 4.1, 0.4),
            "SteeringWheel": (-1.3, 3.2, -1.2, 0.0, 0.35, 0.94),   # x y z + axis
            ...
        },
    )

Space: studs, ground y = 0, origin at the centre of the wheelbase, forward -Z,
right +X. Triangles counter-clockwise seen from outside. Normals per vertex:
split a vertex where the shading has a hard edge (`from_corners` does it for
per-corner data such as Blender loops). Colours are sRGB, 0..255 integers or
0..1 floats (`linear_to_srgb` converts Blender's linear values).

`mirror=True` stores only the right half (x >= 0); the game adds the other one.

Command line:
    python3 tools/vehicle/meshpack.py check src/shared/CarMeshes/sentinel
prints the parts, triangle counts, sizes, and everything missing or wrong.
"""

from __future__ import annotations

import base64
import re
import struct
import sys
from pathlib import Path

import numpy as np

VERSION = 1
FLAG_COLOR = 1
FLAG_MIRROR = 2
FLAG_RED = 4  # a turn signal behind a red lens (American rear lamps): set part["red"] = True
CHUNK_CHARS = 176_000  # contract: under 180,000; a multiple of 4
MAX_VERTS = 65_535  # u16 indices
# One Roblox EditableMesh holds 60,000 vertices / 20,000 triangles. The loader splits larger parts.
MESH_TRIS = 20_000

LAMPS = [
    "HeadL", "HeadR", "TailL", "TailR", "BrakeL", "BrakeR", "ReverseL", "ReverseR",
    "IndicatorFL", "IndicatorFR", "IndicatorRL", "IndicatorRR",
]  # fmt: skip
PANELS = ["door", "roof", "hood", "trunk", "fascia", "front", "rear", "mirror", "spoiler"]
SHELL = ["Body", "Trim", "Metal", "Glass", "Interior"]
QUADS = ["PlateFront", "PlateRear", "ClusterScreen", "DashScreen"]
# Rear* parts are optional: without them the rear axle uses the Wheel* ones.
WHEELS = [
    "WheelRim", "WheelTire", "WheelDisc", "WheelCaliper",
    "RearRim", "RearTire", "RearDisc", "RearCaliper",
]  # fmt: skip
MOVING = ["SteeringWheel", "Shifter", "PedalThrottle", "PedalBrake", "NeedleRpm", "NeedleSpeed"]
# Optional extension: seat / dash / door-card surfaces the loadout recolours (white, like Body).
INTERIOR = ["Interior_seat", "Interior_dash", "Interior_panel"]
PART_NAMES = set(SHELL + QUADS + WHEELS + MOVING + INTERIOR + LAMPS + ["Body_" + p for p in PANELS])
REQUIRED = SHELL[:1] + ["Glass", "WheelRim", "WheelTire"] + LAMPS + QUADS
COLORED = {"Trim", "Metal", "Interior"}
REQUIRED_EMPTIES = ["SeatDriver", "LightbarMount", "WheelFL", "WheelFR", "WheelRL", "WheelRR", "EyeDriver"]
# Optional empties the game also understands (it finds the surface itself without them).
EMPTIES = REQUIRED_EMPTIES + MOVING + ["ExhaustL", "ExhaustR", "PushbarMount", "SpoilerMount", "UnitNumber"]


class PackError(ValueError):
    """The mesh data breaks the contract."""


def linear_to_srgb(rgb) -> np.ndarray:
    """Linear 0..1 colours (Blender) to sRGB 0..1 (Roblox Color3)."""
    c = np.clip(np.asarray(rgb, dtype=np.float64), 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def _colors_u8(colors, count: int, name: str) -> np.ndarray:
    c = np.asarray(colors)
    if c.shape == (3,) or c.shape == (4,):
        c = np.tile(c, (count, 1))
    if c.ndim != 2 or c.shape[0] != count or c.shape[1] < 3:
        raise PackError(f"{name}: colors must be (3,) or ({count}, 3), got {c.shape}")
    c = c[:, :3]
    if np.issubdtype(c.dtype, np.floating):
        if c.size and c.max() > 1.0 + 1e-6:
            raise PackError(f"{name}: float colors must be 0..1 (use integers for 0..255)")
        c = np.round(np.clip(c, 0, 1) * 255)
    return np.clip(c, 0, 255).astype(np.uint8)


def face_normals(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    """Area-weighted smooth normals per vertex."""
    a, b, c = verts[tris[:, 0]], verts[tris[:, 1]], verts[tris[:, 2]]
    face = np.cross(b - a, c - a)
    normals = np.zeros_like(verts)
    for i in range(3):
        np.add.at(normals, tris[:, i], face)
    return normals


def part(name: str, verts, tris, normals=None, colors=None, mirror: bool = False) -> dict:
    """One named part, checked and ready for write_pack.

    verts (N, 3) studs; tris (M, 3) vertex indices; normals (N, 3), smooth when
    left out; colors (N, 3) or one (3,) colour; mirror: verts are the right half.
    """
    v = np.asarray(verts, dtype=np.float64).reshape(-1, 3)
    t = np.asarray(tris, dtype=np.int64).reshape(-1, 3)
    if len(v) == 0 or len(t) == 0:
        raise PackError(f"{name}: empty mesh")
    if not np.isfinite(v).all():
        raise PackError(f"{name}: non-finite vertex")
    if t.min() < 0 or t.max() >= len(v):
        raise PackError(f"{name}: triangle index out of range")
    n = face_normals(v, t) if normals is None else np.asarray(normals, dtype=np.float64).reshape(-1, 3)
    if len(n) != len(v):
        raise PackError(f"{name}: {len(n)} normals for {len(v)} vertices")
    length = np.linalg.norm(n, axis=1)
    bad = ~(length > 1e-9)
    n = np.where(bad[:, None], (0.0, 1.0, 0.0), n / np.where(bad, 1.0, length)[:, None])
    c = None if colors is None else _colors_u8(colors, len(v), name)
    # drop degenerate triangles and unused vertices
    keep = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    t = t[keep]
    used = np.unique(t)
    if len(used) < len(v):
        remap = np.zeros(len(v), dtype=np.int64)
        remap[used] = np.arange(len(used))
        v, n, t = v[used], n[used], remap[t]
        c = None if c is None else c[used]
    if mirror:
        if v[:, 0].min() < -1e-3:
            low = v[:, 0].min()
            raise PackError(f"{name}: mirror=True stores the right half, but x goes down to {low:.3f} (see right_half)")
        v[:, 0] = np.maximum(v[:, 0], 0.0)
    if len(v) > MAX_VERTS:
        raise PackError(f"{name}: {len(v)} vertices (max {MAX_VERTS}); split the part or decimate")
    return {"name": name, "verts": v, "tris": t, "normals": n, "colors": c, "mirror": bool(mirror)}


def from_corners(name: str, positions, normals, colors=None, mirror: bool = False, digits: int = 4) -> dict:
    """A part from per-corner data: (3 * M, 3) positions and normals (and colours),
    three rows per triangle, as Blender's evaluated loop triangles give them.
    Corners that agree in position, normal and colour share a vertex."""
    p = np.asarray(positions, dtype=np.float64).reshape(-1, 3)
    n = np.asarray(normals, dtype=np.float64).reshape(-1, 3)
    if len(p) % 3 or len(n) != len(p):
        raise PackError(f"{name}: from_corners needs three rows per triangle and one normal per row")
    c = None if colors is None else _colors_u8(colors, len(p), name)
    key = [np.round(p, digits), np.round(n, 3)]
    if c is not None:
        key.append(c.astype(np.float64))
    _, first, inverse = np.unique(np.hstack(key), axis=0, return_index=True, return_inverse=True)
    inverse = np.asarray(inverse).reshape(-1)
    return part(name, p[first], inverse.reshape(-1, 3), n[first], None if c is None else c[first], mirror)


def right_half(name: str, verts, tris, normals=None, colors=None, eps: float = 1e-4) -> dict:
    """A mirror part cut from a whole symmetric mesh: keeps x >= 0. Triangles that
    cross x = 0 (a roof fin, a centred badge, a bumper without a middle edge loop)
    are cut there. Also right for a half model with a few pieces over the centre."""
    v = np.asarray(verts, dtype=np.float64).reshape(-1, 3).copy()
    t = np.asarray(tris, dtype=np.int64).reshape(-1, 3)
    n = face_normals(v, t) if normals is None else np.asarray(normals, dtype=np.float64).reshape(-1, 3)
    c = None if colors is None else _colors_u8(colors, len(v), name)
    v[np.abs(v[:, 0]) <= eps, 0] = 0.0
    x = v[:, 0][t]
    crossing = (x.min(axis=1) < 0) & (x.max(axis=1) > 0)
    # a triangle lying in the centre plane belongs to neither side
    keep = [t[(x.min(axis=1) >= 0) & (x.max(axis=1) > 0)]]
    rows = [np.hstack([v, n] + ([c.astype(np.float64)] if c is not None else []))]
    count = len(v)
    for tri in t[crossing]:
        ring = []
        for i in range(3):
            a, b = rows[0][tri[i]], rows[0][tri[(i + 1) % 3]]
            if a[0] >= 0:
                ring.append(a)
            if a[0] * b[0] < 0:
                cut = a + (b - a) * (a[0] / (a[0] - b[0]))
                cut[0] = 0.0
                ring.append(cut)
        rows.append(np.array(ring))
        keep.append(np.array([[count, count + i, count + i + 1] for i in range(1, len(ring) - 1)]))
        count += len(ring)
    row = np.vstack(rows)
    return part(name, row[:, :3], np.vstack(keep), row[:, 3:6], None if c is None else np.round(row[:, 6:]).astype(int), True)


def encode(p: dict) -> bytes:
    """The binary blob of one part (see C3)."""
    v, t, n, c = p["verts"], p["tris"], p["normals"], p["colors"]
    lo, hi = v.min(axis=0).astype("<f4"), v.max(axis=0).astype("<f4")
    lo64, span = lo.astype(np.float64), hi.astype(np.float64) - lo.astype(np.float64)
    q = np.round((v - lo64) / np.where(span > 0, span, 1.0) * 65535)
    fields = [("p", "<u2", 3), ("n", "<i2", 3)] + ([("c", "u1", 3)] if c is not None else [])
    rows = np.zeros(len(v), dtype=np.dtype(fields))
    rows["p"] = np.clip(q, 0, 65535)
    rows["n"] = np.clip(np.round(n * 32767), -32767, 32767)
    if c is not None:
        rows["c"] = c
    return struct.pack("<6f", *lo, *hi) + rows.tobytes() + t.astype("<u2").tobytes()


def decode(blob: bytes, verts: int, tris: int, flags: int) -> dict:
    """Reads a blob back (tests and `check`); a mirror part stays the right half."""
    lo = np.frombuffer(blob, "<f4", 3, 0).astype(np.float64)
    hi = np.frombuffer(blob, "<f4", 3, 12).astype(np.float64)
    fields = [("p", "<u2", 3), ("n", "<i2", 3)] + ([("c", "u1", 3)] if flags & FLAG_COLOR else [])
    dtype = np.dtype(fields)
    if len(blob) != 24 + verts * dtype.itemsize + tris * 6:
        raise PackError(f"blob is {len(blob)} bytes, expected {24 + verts * dtype.itemsize + tris * 6}")
    rows = np.frombuffer(blob, dtype, verts, 24)
    return {
        "verts": lo + rows["p"] / 65535.0 * (hi - lo),
        "normals": rows["n"] / 32767.0,
        "colors": rows["c"].copy() if flags & FLAG_COLOR else None,
        "tris": np.frombuffer(blob, "<u2", tris * 3, 24 + verts * dtype.itemsize).reshape(-1, 3).astype(np.int64),
        "mirror": bool(flags & FLAG_MIRROR),
    }


def _number(x: float) -> str:
    text = f"{float(x):.5f}".rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def write_pack(path, parts, empties) -> dict:
    """Writes the pack folder `path` (its name is the car id): init.luau plus one
    D<n>.luau per chunk; stale chunks of an earlier export are removed.

    parts: list of `part(...)` results (or dicts with the same keys: name, verts,
    tris, and optional normals, colors, mirror). empties: name -> (x, y, z) or
    (x, y, z, ax, ay, az). Returns {"triangles", "bytes", "chunks", "problems"};
    `problems` lists what the game will miss (nothing is written on a PackError).
    """
    folder = Path(path)
    ready = []
    for p in parts:
        if not isinstance(p.get("verts"), np.ndarray) or p.get("normals") is None or "mirror" not in p:
            p = part(p["name"], p["verts"], p["tris"], p.get("normals"), p.get("colors"), p.get("mirror", False))
        ready.append(p)
    names = [p["name"] for p in ready]
    for name in names:
        if names.count(name) > 1:
            raise PackError(f"two parts are called {name}: join them")
    spots = {}
    for name, value in empties.items():
        numbers = [float(x) for x in value]
        if len(numbers) == 3:
            numbers += [0.0, 0.0, 0.0]
        if len(numbers) != 6 or not np.isfinite(numbers).all():
            raise PackError(f"empty {name}: need 3 or 6 finite numbers")
        axis = np.array(numbers[3:])
        length = float(np.linalg.norm(axis))
        spots[name] = numbers[:3] + (list(axis / length) if length > 1e-6 else [0.0, 0.0, 0.0])

    chunks: list[str] = []
    entries = []
    triangles = 0
    for p in ready:
        text = base64.b64encode(encode(p)).decode("ascii")
        own = []
        for at in range(0, len(text), CHUNK_CHARS):
            chunks.append(text[at : at + CHUNK_CHARS])
            own.append(f'"D{len(chunks)}"')
        flags = (FLAG_COLOR if p["colors"] is not None else 0) | (FLAG_MIRROR if p["mirror"] else 0) | (FLAG_RED if p.get("red") else 0)
        triangles += len(p["tris"]) * (2 if p["mirror"] else 1)
        entries.append(
            f'\t\t{{ name = "{p["name"]}", verts = {len(p["verts"])}, tris = {len(p["tris"])}, '
            f"flags = {flags}, chunks = {{ {', '.join(own)} }} }},"
        )
    lines = [
        "--!strict",
        "-- Generated by tools/vehicle/meshpack.py (round 3 contract C3). Do not edit.",
        "return {",
        f"\tversion = {VERSION},",
        f"\ttriangles = {triangles},",
        "\tparts = {",
        *entries,
        "\t},",
        "\tempties = {",
        *[f"\t\t{name} = {{ {', '.join(_number(x) for x in spots[name])} }}," for name in sorted(spots)],
        "\t},",
        "}",
        "",
    ]
    folder.mkdir(parents=True, exist_ok=True)
    for stale in folder.glob("D*.luau"):
        if re.fullmatch(r"D\d+\.luau", stale.name):
            stale.unlink()
    for index, text in enumerate(chunks, 1):
        (folder / f"D{index}.luau").write_text(f'--!strict\nreturn "{text}"\n', encoding="ascii")
    (folder / "init.luau").write_text("\n".join(lines), encoding="ascii")
    pack = {"triangles": triangles, "parts": {p["name"]: p for p in ready}, "empties": spots}
    return {
        "triangles": triangles,
        "bytes": sum(len(c) for c in chunks),
        "chunks": len(chunks),
        "problems": problems(pack, folder.name),
    }


def read_pack(path) -> dict:
    """Reads a pack written by write_pack back into numpy arrays."""
    folder = Path(path)
    text = (folder / "init.luau").read_text(encoding="ascii")
    out = {"triangles": int(re.search(r"triangles = (\d+)", text).group(1)), "parts": {}, "empties": {}}
    pattern = r'name = "(\w+)", verts = (\d+), tris = (\d+), flags = (\d+), chunks = \{ ([^}]*) \}'
    for name, verts, tris, flags, chunks in re.findall(pattern, text):
        joined = ""
        for chunk in re.findall(r'"(\w+)"', chunks):
            joined += re.search(r'"([^"]*)"', (folder / f"{chunk}.luau").read_text(encoding="ascii")).group(1)
        out["parts"][name] = {"name": name, **decode(base64.b64decode(joined), int(verts), int(tris), int(flags))}
    for name, numbers in re.findall(r"^\t\t(\w+) = \{ ([^}]*) \},$", text, re.M):
        out["empties"][name] = [float(x) for x in numbers.split(",")]
    return out


def bounds(pack: dict, names=None) -> tuple[np.ndarray, np.ndarray]:
    """Min and max corner of the named parts (default: every shell part), mirror included."""
    lo, hi = np.full(3, np.inf), np.full(3, -np.inf)
    for name, p in pack["parts"].items():
        wanted = name in names if names else (name in SHELL or name.startswith("Body_"))
        if wanted:
            v = p["verts"]
            lo, hi = np.minimum(lo, v.min(axis=0)), np.maximum(hi, v.max(axis=0))
            if p["mirror"]:
                lo[0] = min(lo[0], -v[:, 0].max())
    return lo, hi


def problems(pack: dict, car_id: str = "") -> list[str]:
    """What the game would miss or misread in a pack (empty when it is complete).
    Traffic packs (`civ_<bodyId>`) need no interior, cluster or seat; their origin is the middle of the body."""
    found = []
    parts, empties = pack["parts"], pack["empties"]
    civilian = car_id.startswith("civ_")
    for name in parts:
        if name not in PART_NAMES:
            found.append(f"unknown part {name}")
    required = [n for n in REQUIRED if n not in QUADS] + ["PlateRear"] if civilian else REQUIRED
    for name in required:
        if name not in parts:
            found.append(f"missing part {name}")
    for name in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"] if civilian else REQUIRED_EMPTIES:
        if name not in empties:
            found.append(f"missing empty {name}")
    for name in empties:
        if name not in EMPTIES:
            found.append(f"unknown empty {name}")
    for name in MOVING:
        if name in parts and name not in empties:
            found.append(f"{name} has no pivot empty of the same name")
    for name in ("SteeringWheel", "Shifter", "NeedleRpm", "NeedleSpeed"):
        if name in parts and name in empties and not any(empties[name][3:]):
            found.append(f"empty {name} has no axis")
    for name in COLORED:
        if name in parts and parts[name]["colors"] is None:
            found.append(f"{name} has no vertex colors")
    for name, p in parts.items():
        # winding: most faces must agree with their vertex normals
        v, t, n = p["verts"], p["tris"], p["normals"]
        face = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        agree = np.einsum("ij,ij->i", face, n[t].sum(axis=1)) >= 0
        if len(t) and agree.mean() < 0.9:
            found.append(f"{name}: {100 * (1 - agree.mean()):.0f} % of the triangles wind against their normals")
    if "Body" in parts and all(k in empties for k in ("WheelFL", "WheelFR", "WheelRL", "WheelRR")):
        lo, hi = bounds(pack)
        if empties["WheelFL"][2] >= empties["WheelRL"][2]:
            found.append("front wheels are not toward -Z")
        if empties["WheelFL"][0] >= empties["WheelFR"][0]:
            found.append("left wheels are not toward -X")
        if lo[1] < -0.2:
            found.append(f"the body goes {-lo[1]:.2f} studs below the ground")
        middle = (empties["WheelFL"][2] + empties["WheelRL"][2]) / 2
        if abs(middle) > 0.15 and not civilian:  # traffic turns about the middle of the body
            found.append(f"origin is {middle:.2f} studs off the centre of the wheelbase")
        if abs(lo[0] + hi[0]) > 0.3:
            found.append(f"the body is not centred: x {lo[0]:.2f} .. {hi[0]:.2f}")
    return found


def report(path) -> tuple[str, list[str]]:
    """Text summary of a written pack and its problems."""
    pack = read_pack(path)
    lines = [f"{Path(path).name}: {pack['triangles']} triangles, {len(pack['parts'])} parts"]
    for name, p in pack["parts"].items():
        size = p["verts"].max(axis=0) - p["verts"].min(axis=0)
        if p["mirror"]:
            size[0] = 2 * p["verts"][:, 0].max()
        drawn = len(p["tris"]) * (2 if p["mirror"] else 1)
        notes = ("mirror " if p["mirror"] else "") + ("colours " if p["colors"] is not None else "")
        if drawn > MESH_TRIS:
            notes += f"split into {-(-drawn // MESH_TRIS)} meshes"
        lines.append(f"  {name:<16}{drawn:>7} tris  {size[0]:6.2f} x {size[1]:5.2f} x {size[2]:6.2f}  {notes}".rstrip())
    lo, hi = bounds(pack)
    lines.append(f"  shell: width {hi[0] - lo[0]:.2f}, height {hi[1]:.2f}, length {hi[2] - lo[2]:.2f} studs")
    return "\n".join(lines), problems(pack, Path(path).name)


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] != "check":
        print(__doc__)
        return 2
    status = 0
    for path in argv[1:]:
        text, found = report(path)
        print(text)
        for line in found:
            print("  PROBLEM: " + line)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
