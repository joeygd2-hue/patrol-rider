"""Measures what the cockpit view needs from every police car's mesh pack: the
windscreen (rain drops, wipers), the glass of the three mirrors, and the lines on
the dashboard and the doors where the ambient light strips lie.

    python3 tools/vehicle/cockpit_fit.py            writes src/shared/Config/CockpitFit.luau

Run it again whenever a car pack is added or exported again. Mirror glass is
found by its vertex colour (the car kit paints it), the windscreen as the glass
the driver looks through. Build space: studs, ground y = 0, forward -Z.
"""
import sys
from pathlib import Path

import numpy as np

import meshpack

ROOT = Path(__file__).resolve().parents[2]
PACKS = ROOT / "src/shared/CarMeshes"
OUT = ROOT / "src/shared/Config/CockpitFit.luau"
DOOR, INNER = ("Metal", (120, 134, 150)), ("Interior", (126, 138, 150))


def whole(p):
    v, t, c = p["verts"], p["tris"], p["colors"]
    if p["mirror"]:
        v, t = np.vstack([v, v * [-1, 1, 1]]), np.vstack([t, t[:, ::-1] + len(v)])
        c = None if c is None else np.vstack([c, c])
    return v, t, c


def faces(v, t):
    q = v[t]
    n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
    area = np.linalg.norm(n, axis=1)
    return q, n / np.maximum(area, 1e-12)[:, None], area / 2


def basis(normal):
    """Right and up on a surface whose outward side is `normal`, seen from that side."""
    right = np.cross([0, 1, 0], normal)
    right /= np.linalg.norm(right)
    return right, np.cross(normal, right)


def mirror(pack, which, side):
    """Centre, normal, width, height of the glass on `side` (-1 left, 0 inside, 1 right)."""
    name, colour = which
    v, t, c = whole(pack["parts"][name])
    q, n, area = faces(v, t)
    keep = (np.abs(c[t].astype(int) - colour).max(axis=(1, 2)) <= 1) & (n[:, 2] > 0.5)
    if side:
        keep &= np.sign(q.mean(axis=1)[:, 0]) == side
    if not keep.any():
        return None
    normal = (n[keep] * area[keep][:, None]).sum(axis=0)
    normal /= np.linalg.norm(normal)
    right, up = basis(normal)
    p = q[keep].reshape(-1, 3)
    a, b, d = p @ right, p @ up, p @ normal
    centre = right * (a.min() + a.max()) / 2 + up * (b.min() + b.max()) / 2 + normal * d.max()
    return [*centre, *normal, np.ptp(a), np.ptp(b)]


def windscreen(pack):
    """Plane through the glass ahead of the driver: centre, normal (outward), height, width at the foot and at the top."""
    eye = np.array(pack["empties"]["EyeDriver"][:3])
    v, t, _ = whole(pack["parts"]["Glass"])
    q, n, area = faces(v, t)
    m = q.mean(axis=1)
    ahead = (m[:, 2] < eye[2] - 0.2) & (n[:, 2] < -0.25) & (n[:, 1] > 0.1) & (np.abs(m[:, 0]) < 3.2) & (m[:, 1] > eye[1] - 2.2)
    if not ahead.any():
        return None
    # the middle strip decides the slope; the corners bend back
    middle = ahead & (np.abs(m[:, 0]) < 1.9)
    if not middle.any():
        middle = ahead
    normal = (n[middle] * area[middle][:, None]).sum(axis=0) * [0, 1, 1]
    normal /= np.linalg.norm(normal)
    right, up = basis(normal)
    p = q[ahead].reshape(-1, 3)
    b = p @ up
    foot, top = b.min(), b.max()
    # half width at a height: where the outline of the glass crosses it
    e = np.vstack([q[ahead][:, [0, 1]], q[ahead][:, [1, 2]], q[ahead][:, [2, 0]]])

    def half(level):
        lo, hi = e[:, 0] @ up, e[:, 1] @ up
        cross = (lo - level) * (hi - level) < 0
        s = ((level - lo) / np.where(cross, hi - lo, 1))[cross][:, None]
        x = (e[cross, 0] + (e[cross, 1] - e[cross, 0]) * s) @ right
        return np.abs(x).max()

    height = top - foot
    low, high = half(foot + 0.2 * height), half(foot + 0.85 * height)
    # straight sides through the two measured widths
    slope = (high - low) / 0.65
    depth = np.median(q[middle].reshape(-1, 3) @ normal)
    centre = up * (foot + top) / 2 + normal * depth
    return [*centre, *normal, height, 2 * (low - 0.2 * slope), 2 * (low + 0.8 * slope)]


def cast(q, origin, direction):
    """Distance along a ray to the first of the triangles `q`, inf when it misses."""
    a, e1, e2 = q[:, 0], q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
    p = np.cross(direction, e2)
    det = (e1 * p).sum(axis=1)
    hit = np.abs(det) > 1e-9
    inv = 1 / np.where(hit, det, 1)
    s = origin - a
    u = (s * p).sum(axis=1) * inv
    r = np.cross(s, e1)
    v, t = (r @ direction) * inv, (e2 * r).sum(axis=1) * inv
    hit &= (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 1e-3)
    return t[hit].min() if hit.any() else np.inf


def strip(q, eye, starts, direction, reach):
    """A smooth, visible line across a surface: `starts(y)` are the ray origins at a
    height. Looks from a hand below the top edge of the surface downwards and
    returns the points of the longest unbroken run, or None."""
    direction = np.array(direction, float)
    heights = eye[1] - np.arange(0.2, 1.9, 0.05)
    top, best = None, []
    for y in heights:
        origins = starts(y)
        t = np.array([cast(q, o, direction) for o in origins])
        solid = t < reach
        if top is None:
            if solid.mean() >= 0.7:
                top = y
            continue
        if y > top - 0.25 or y < top - 1.1:
            continue
        points = origins + direction * (np.where(solid, t, 0) - 0.02)[:, None]
        for i, point in enumerate(points):
            if solid[i]:  # nothing between the driver and the strip
                way = point - eye
                far = np.linalg.norm(way)
                solid[i] = cast(q, eye, way / far) > far - 0.08
        run, longest = [], []
        for i, point in enumerate(points):
            if not solid[i] or (run and abs(t[i] - t[i - 1]) > 0.12):
                run = []
            if solid[i]:
                run = run + [point]
            if len(run) > len(longest):
                longest = run
        if len(longest) > len(best):
            best = longest
        if len(best) == len(origins):
            break
    return [x for point in thin(best) for x in point] if len(best) >= 4 else None


def thin(points, tolerance=0.012):
    """Drops the points a straight line through its neighbours already covers."""
    a, b = points[0], points[-1]
    way = (b - a) / np.linalg.norm(b - a)
    off = [np.linalg.norm((p - a) - way * ((p - a) @ way)) for p in points]
    worst = int(np.argmax(off))
    if off[worst] <= tolerance:
        return [a, b]
    return thin(points[: worst + 1], tolerance)[:-1] + thin(points[worst:], tolerance)


def ambient(pack):
    """The strips: across the dash on both sides of the console, along the left door (the right one mirrors it)."""
    eye = np.array(pack["empties"]["EyeDriver"][:3])
    v, t, _ = whole(pack["parts"]["Interior"])
    q = v[t]

    def across(x0, x1):
        return lambda y: np.array([[x, y, eye[2] - 0.4] for x in np.linspace(x0, x1, 9)])

    def along(y):
        return np.array([[-1.5, y, z] for z in np.linspace(eye[2] - 2.0, eye[2] - 0.2, 9)])

    return {
        "dashLeft": strip(q, eye, across(-2.4, -0.5), (0, 0, -1), 4.5),
        "dashRight": strip(q, eye, across(0.5, 2.4), (0, 0, -1), 4.5),
        "door": strip(q, eye, along, (-1, 0, 0), 2.2),
    }


def banner(pack):
    """A flat strip on the outside of the windscreen, near its top: centre, normal, width, height, and how far its ends float."""
    w = windscreen(pack)
    if w is None:
        return None
    normal, height, top = np.array(w[3:6]), w[6], w[8]
    right, up = basis(normal)
    centre = np.array(w[:3])
    v, t, _ = whole(pack["parts"]["Glass"])
    q, n, _ = faces(v, t)
    q = q[(n[:, 2] < -0.1) & (n[:, 1] > 0)]
    tall = min(0.42, 0.17 * height)
    wide = 0.62 * top

    def surface(x, level):
        """The glass at `x` across and `level` up from the middle, or None."""
        origin = centre + right * x + up * level + normal * 2
        far = cast(q, origin, -normal)
        return None if np.isinf(far) else origin - normal * far

    # as high as the glass allows: its top edge bows down toward the corners
    for inset in (0.08, 0.12, 0.16, 0.2, 0.25, 0.3):
        level = height / 2 - inset * height - tall / 2
        rows = [[surface(x * wide / 2, level + side * tall / 2) for x in (-1, 0, 1)] for side in (-1, 1)]
        if all(point is not None for row in rows for point in row):
            break
    else:
        return None
    low, high = np.array(rows[0]), np.array(rows[1])
    along = (high - low).mean(axis=0) * [0, 1, 1]
    along /= np.linalg.norm(along)
    out = np.cross(along, right)
    out *= np.sign(out @ normal)
    depth = np.vstack([low, high]) @ out
    middle = (low + high).mean(axis=0)
    middle[0] = 0
    middle += out * (depth.max() - middle @ out)
    return [*middle, *out, wide, tall, np.ptp(depth)]


def text(row):
    return "nil" if row is None else "{ " + ", ".join(meshpack._number(round(float(x), 3)) for x in row) + " }"


def main():
    lines = []
    for folder in sorted(PACKS.iterdir()):
        if folder.name.startswith(("civ_", "kit_")):
            continue
        pack = meshpack.read_pack(folder)
        rows = {
            "windscreen": windscreen(pack),
            "banner": banner(pack),
            "inner": mirror(pack, INNER, 0),
            "left": mirror(pack, DOOR, -1),
            "right": mirror(pack, DOOR, 1),
            **ambient(pack),
        }
        missing = [k for k, r in rows.items() if r is None]
        if missing:
            print(f"{folder.name}: no {', '.join(missing)}")
        lines.append(f"\t{folder.name} = {{")
        lines += [f"\t\t{k} = {text(r)}," for k, r in rows.items() if r is not None]
        lines.append("\t},")
    OUT.write_text(
        "--!strict\n-- Generated by tools/vehicle/cockpit_fit.py from the car mesh packs. Do not edit.\n"
        "-- Build space (studs, ground y = 0, forward -Z).\n"
        "--   windscreen: centre xyz, outward normal xyz, height, width at the foot, width at the top\n"
        "--   banner (sticker near the top of the windscreen): centre xyz, outward normal xyz, width, height, how far its ends float\n"
        "--   inner, left, right (mirror glass): centre xyz, normal xyz, width, height\n"
        "--   dashLeft, dashRight, door (ambient light strips; the right door mirrors the left): points xyz, xyz, ...\n"
        "return {\n" + "\n".join(lines) + "\n} :: { [string]: { [string]: { number } } }\n"
    )
    print(f"{OUT.relative_to(ROOT)}: {sum(1 for x in lines if x.endswith('= {'))} cars")


if __name__ == "__main__":
    main()
