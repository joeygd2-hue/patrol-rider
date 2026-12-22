"""Sentinel patrol sedan, original design, to "Vehicle mesh contract v1.1" (split paint panels).

    blender -b --factory-startup -P assets/blender/sentinel/build_sentinel.py

Units are studs. In Blender the car faces +Y, left is -X, up is +Z, so the standard Y-up
conversion (x, z, -y) gives Roblox forward -Z and left -X. The shape comes from carkit.Car: the
curves below are the side view, the plan view and the cross-section of the car.
Writes sentinel.blend next to this file and sentinel.glb / sentinel.fbx to assets/export/sentinel/.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.dirname(HERE))
import meshbuilder as carkit  # noqa: E402
from meshbuilder import WHITE, Builder, Poly, lerp, material, mirror  # noqa: E402

# target size (VehicleCatalog BODIES.sedan)
L, W, H = 18.6, 6.8, 5.2

# --- colours (linear) -------------------------------------------------------------------------
CLAD = (0.020, 0.020, 0.022, 1)
UNDER = (0.008, 0.008, 0.008, 1)
GAP = (0.004, 0.004, 0.005, 1)
GLOSS = (0.008, 0.008, 0.010, 1)
GRILLE = (0.010, 0.010, 0.012, 1)
HOUSING = (0.030, 0.030, 0.035, 1)
DARK = (0.012, 0.012, 0.014, 1)
SLAT = (0.10, 0.102, 0.108, 1)
CHROME = (0.55, 0.57, 0.60, 1)
GLASS = (0.015, 0.02, 0.025, 1)
TYRE = (0.02, 0.02, 0.02, 1)
RIM = (0.17, 0.175, 0.19, 1)
RIM_DARK = (0.05, 0.05, 0.055, 1)
DISC = (0.20, 0.20, 0.21, 1)
SEAT = (0.035, 0.035, 0.04, 1)
DASH = (0.02, 0.02, 0.022, 1)
FLOOR = (0.012, 0.012, 0.012, 1)
LINER = (0.11, 0.11, 0.12, 1)
CARD = (0.045, 0.045, 0.05, 1)
WELL = (0.010, 0.010, 0.011, 1)

SEAM = {"door_f": 3.62, "door_b": -0.75, "door_r": -3.62, "bump_f": 7.7, "bump_r": -7.9, "hood_r": 4.50, "hood_f": 8.30, "trunk_f": -6.78}
A_BASE, A_TOP, C_TOP, C_BASE = 4.15, 1.05, -3.5, -6.45
WS_TOP, WS_BASE, RG_TOP, RG_BASE, SG_FRONT, SG_REAR = 1.5, 4.0, -3.95, -6.3, 3.45, -5.6
BREAKS = [-8.85, C_BASE, RG_BASE, SG_REAR, RG_TOP, C_TOP, -0.98, -0.52, A_TOP, WS_TOP, SG_FRONT, WS_BASE, A_BASE]


def near(y, key):
    return abs(y - SEAM[key]) < 0.021


class Sentinel(carkit.Car):
    name = "sentinel"
    Ra, flare = 1.36, 0.12
    ledge_h, ledge_w, lean = 0.11, 0.09, 0.36
    ROWX = (0.86, 0.935, 0.962, 0.988)
    TAGS = {
        "body": ("Body", WHITE), "door": ("Body_door", WHITE), "roof": ("Body_roof", WHITE), "hood": ("Body_hood", WHITE),
        "trunk": ("Body_trunk", WHITE), "front": ("Body_front", WHITE), "rear": ("Body_rear", WHITE),
        "clad": ("Trim", CLAD), "under": ("Trim", UNDER), "gap": ("Trim", GAP), "surround": ("Trim", GLOSS),
        "grille": ("Trim", GRILLE), "housing": ("Trim", HOUSING), "glass": ("Glass", GLASS),
    }

    def __init__(self):
        # plan view: half width of the body side
        self.W = Poly([(-9.16, 2.66), (-8.9, 2.95), (-8.3, 3.10), (-6.9, 3.20), (6.9, 3.20), (7.9, 3.08), (8.5, 2.90), (8.9, 2.52)])
        # side view, bottom to top
        self.zb = Poly([(-9.16, 1.12), (-8.7, 0.98), (-7.3, 0.78), (-6.8, 0.75), (6.8, 0.75), (7.5, 0.80), (8.5, 0.95), (8.9, 1.02)])
        self.z3 = Poly([(-9.16, 1.34), (-7.0, 1.25), (7.0, 1.25), (8.9, 1.24)])
        self.z4 = Poly([(-9.16, 1.72), (-7.0, 1.62), (7.0, 1.62), (8.9, 1.60)])
        self.z5 = Poly([(-9.16, 2.22), (-7.5, 2.08), (7.5, 2.05), (8.9, 2.04)])
        self.z6 = Poly([(-9.16, 2.70), (-8.0, 2.56), (-6.0, 2.50), (6.0, 2.46), (8.0, 2.26), (8.9, 2.16)])
        self.zs = Poly([(-9.16, 3.10), (-7.0, 3.10), (-2.0, 3.06), (3.0, 3.00), (6.0, 2.90), (8.0, 2.68), (8.9, 2.56)])
        self.zbelt = Poly([(-9.16, 3.20), (-7.0, 3.34), (-5.0, 3.42), (0.0, 3.40), (3.8, 3.36), (6.0, 3.12), (8.0, 2.80), (8.9, 2.63)])
        self.zt = Poly([(-9.16, 3.40), (-8.95, 3.50, 0.1), (-8.0, 3.47), (-6.75, 3.50, 0.25), (-3.9, 4.99, 0.9), (-0.8, 5.19, 1.4), (1.35, 5.06, 0.8), (4.45, 3.42, 0.3), (5.5, 3.30), (7.0, 3.08), (8.2, 2.82), (8.9, 2.66)])
        self.rail = Poly([(-6.45, 0.30), (-5.8, 0.62), (-3.9, 0.62), (-3.2, 0.26), (4.2, 0.26)])
        # the edge line: hood edge, A-pillar, roof rail, C-pillar, trunk edge
        xs, zs = [], []
        for y in (-9.16, -8.5, -7.5, -6.8):
            xs.append((y, self.xb(y) - 0.14))
            zs.append((y, self.zbelt(y) + 0.05))
        xs += [(C_BASE, self.xb(C_BASE) - 0.14, 0.12), (C_TOP, 2.28, 0.9), (-0.9, 2.33), (A_TOP, 2.26, 0.9), (A_BASE, self.xb(A_BASE) - 0.20, 0.12)]
        zs += [(C_BASE, self.zbelt(C_BASE) + 0.05, 0.12), (C_TOP, 4.86, 0.9), (-0.9, 5.05), (A_TOP, 4.93, 0.9), (A_BASE, self.zbelt(A_BASE) + 0.05, 0.12)]
        for y in (4.8, 5.6, 6.6, 7.6, 8.3, 8.9):
            xs.append((y, self.xb(y) - 0.20))
            zs.append((y, self.zbelt(y) + 0.05))
        self.xe, self.ze = Poly(xs), Poly(zs)
        # side view of the two ends, as y for a given height
        self.nose = Poly([(1.02, 8.55), (1.24, 8.84, 0.1), (1.45, 8.90), (2.04, 8.90, 0.05), (2.16, 8.82), (2.47, 8.72), (2.66, 8.62)])
        self.tail = Poly([(1.12, -8.85), (1.34, -9.10, 0.1), (1.6, -9.16), (2.22, -9.16, 0.05), (2.34, -9.04), (2.70, -9.00), (3.01, -8.98, 0.04), (3.2, -9.06), (3.42, -9.16)])
        self.ys = self.stations()

    def stations(self):
        ys, forced = set(), set(BREAKS)
        for s in SEAM.values():
            forced.update((round(s - 0.02, 4), round(s + 0.02, 4)))

        def span(a, b, step):
            n = max(1, round((b - a) / step))
            for k in range(n + 1):
                ys.add(round(a + (b - a) * k / n, 4))

        span(-9.16, -8.76, 0.10)
        span(-8.76, -6.9, 0.31)
        span(-6.9, -3.7, 0.20)
        span(-3.7, 3.7, 0.57)
        span(3.7, 6.9, 0.20)
        span(6.9, 8.3, 0.28)
        span(8.3, 8.90, 0.10)
        ys = {y for y in ys if all(abs(y - f) > 0.07 for f in forced)} | forced
        return sorted(ys)

    def tag(self, y, j):
        if j == 0:
            return "under"
        if j <= 2:
            return "clad"
        front = y > SEAM["hood_f"] + 0.02
        if j <= 8:
            if near(y, "door_f") or near(y, "door_b") or near(y, "door_r"):
                return "gap"
            if j <= 6 and (near(y, "bump_f") or near(y, "bump_r")):
                return "gap"
            if front or (j <= 6 and y > SEAM["bump_f"]):
                return "front"
            if j <= 6 and y < SEAM["bump_r"]:
                return "rear"
            return "door" if SEAM["door_r"] < y < SEAM["door_f"] else "body"
        if j <= 12:
            if front:
                return "front"
            if not (C_BASE < y < A_BASE):
                return "body"
            if j == 9:
                return "surround"
            if j == 12:
                return "body"
            if -0.98 < y < -0.52 or y > SG_FRONT or y < SG_REAR:
                return "surround"
            return "glass"
        if front:
            return "front"
        if near(y, "hood_f") or near(y, "hood_r") or near(y, "trunk_f"):
            return "gap"
        if y > SEAM["hood_r"]:
            return "gap" if j == 13 else "hood"
        if y > WS_BASE:
            return "surround" if j >= 14 else "body"
        if y > WS_TOP:
            return "glass" if j >= 15 else "body"
        if y > RG_TOP:
            return "roof"
        if y > RG_BASE:
            return "glass" if j >= 15 else "body"
        if y > SEAM["trunk_f"]:
            return "surround" if j >= 14 else "body"
        if y > -8.85:
            return "gap" if j == 13 else "trunk"
        return "trunk"

    def top_extra(self, y, s):
        # raised centre section on the hood (two crease lines running to the nose)
        if y < SEAM["hood_r"] or s <= 0.38:
            return 0.0
        k = min((s - 0.38) / 0.32, 1.0)
        fade = min((y - SEAM["hood_r"]) / 0.6, 1.0) * min(max((8.9 - y) / 1.2, 0.0), 1.0)
        return 0.075 * k * k * (3 - 2 * k) * fade

    def front_tag(self, jj, f):
        if jj <= 2:
            return "clad", 0.0
        if jj == 3 and f < 0.78:
            return "grille", 0.10
        if jj == 6 and f < 0.46:
            return "grille", 0.10
        if jj == 6 and f < 0.96:
            return "housing", 0.05
        return "front", 0.0

    def rear_tag(self, jj, f):
        if jj <= 2:
            return "clad", 0.0
        if jj == 3:
            return ("grille", 0.07) if f < 0.78 else ("rear", 0.0)
        if jj == 4:
            return "rear", (0.05 if f < 0.30 else 0.0)
        if jj == 6:
            return ("housing", 0.05) if f < 0.96 else ("body", 0.0)
        return "trunk", 0.0


def single(name, build, sharp=35.0):
    b = Builder()
    build(b)
    return b.finish(name, sharp)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"

    car = Sentinel()
    builders = car.build_shell()
    F, T = car.front_ring, car.rear_ring
    trim = builders["Trim"]
    R, WB, TRACK = car.R, car.WB, car.TRACK

    # --- trim details ---------------------------------------------------------------------------
    car.liners(trim, WELL)
    # grille slats and badge
    for k in range(1, 4):
        z = lerp(F[3].z, F[4].z, k / 4)
        car.cap_patch(trim, F, 1, car.bow_front, -1.9, 1.9, z - 0.025, z + 0.025, SLAT, depth=0.06, nx=10)
    zg = (F[6].z + F[7].z) / 2
    for dz in (-0.07, 0.07):
        car.cap_patch(trim, F, 1, car.bow_front, -1.08, 1.08, zg + dz - 0.02, zg + dz + 0.02, SLAT, depth=0.06, nx=8)
    car.cap_patch(trim, F, 1, car.bow_front, -0.22, 0.22, zg - 0.07, zg + 0.07, CHROME, depth=0.03, nx=2)
    for z in (F[6].z + 0.012, F[7].z - 0.012):
        car.cap_patch(trim, F, 1, car.bow_front, -1.16, 1.16, z - 0.014, z + 0.014, CHROME, depth=-0.008, nx=8)
    # push bar
    yb = car.cap_point(F, 1, car.bow_front, 0.95, 1.8).y + 0.13
    for sx in (-0.95, 0.95):
        trim.box((0.16, 0.12, 1.25), (sx, yb, 1.80), DARK, 0.035)
        for z in (1.45, 2.05):
            trim.box((0.10, 0.20, 0.10), (sx, yb - 0.12, z), DARK, 0.0)
    for z in (1.32, 2.28):
        trim.cylinder(0.06, 2.9, (0, yb, z), "X", DARK, 10)
    # exhausts, diffuser fins, rear badge
    ze_ = (T[3].z + T[4].z) / 2
    for sx in (-1.55, 1.55):
        y = car.cap_point(T, -1, car.bow_rear, sx, ze_).y
        trim.cylinder(0.15, 0.26, (sx, y + 0.02, ze_), "Y", CHROME, 14)
        trim.cylinder(0.115, 0.28, (sx, y + 0.02, ze_), "Y", GAP, 12)
    for sx in (-0.7, 0.0, 0.7):
        y = car.cap_point(T, -1, car.bow_rear, sx, ze_, 0.07).y
        trim.box((0.05, 0.12, T[4].z - T[3].z - 0.06), (sx, y - 0.04, ze_), DARK, 0.0)
    zb_ = (T[5].z + T[6].z) / 2
    car.cap_patch(trim, T, -1, car.bow_rear, -0.5, 0.5, zb_ - 0.05, zb_ + 0.05, CHROME, depth=-0.012, nx=4)
    # door handles
    for side in (-1, 1):
        for y in (-0.22, -3.10):
            z = car.zs(y) - 0.34
            rows = []
            for dz in (-0.09, 0.09):
                row = []
                for dy in (-0.34, 0.0, 0.34):
                    p, n = car.side_point(y + dy, z + dz, 0.006)
                    row.append(p if side > 0 else mirror(p))
                rows.append(row)
            trim.facing(trim.quad_grid(rows, GAP), direction=(side, 0, 0))
            p, n = car.side_point(y, z, 0.035)
            p = p if side > 0 else mirror(p)
            trim.box((0.06, 0.52, 0.075), p, DARK, 0.02)
    # mirrors (housing is paint, stalk and glass are trim)
    mirrors = Builder()
    for side in (-1, 1):
        zm = car.zbelt(3.5) + 0.20
        mirrors.ellipsoid((0.21, 0.21, 0.155), (side * 3.27, 3.50, zm), WHITE, 12, 7, flat_back=(1, -1, 0.45))
        trim.box((0.30, 0.14, 0.07), (side * 3.07, 3.55, zm - 0.09), DARK, 0.02)
        trim.box((0.30, 0.012, 0.20), (side * 3.27, 3.50 - 0.21 * 0.45 - 0.008, zm), CHROME, 0.0)
    # wipers
    for x0, x1 in ((-2.0, -0.25), (0.15, 1.9)):
        rows = [[car.top_point(3.99 + dy - 0.10 * (x - x0) / (x1 - x0), x, 0.045)[0] for x in (x0, lerp(x0, x1, 0.33), lerp(x0, x1, 0.66), x1)] for dy in (-0.035, 0.035)]
        trim.facing(trim.quad_grid(rows, DARK), direction=(0, 0, 1))
        trim.cylinder(0.06, 0.07, car.top_point(4.02, x0, 0.04)[0], "Z", DARK, 8)
    # antennas
    base, _ = car.top_point(-7.6, 1.7)
    trim.cylinder(0.022, 1.55, base + Vector((0, -0.16, 0.76)), "Z", DARK, 6, rot=Matrix.Rotation(math.radians(12), 4, "X"))
    trim.cylinder(0.07, 0.07, base + Vector((0, 0, 0.03)), "Z", DARK, 8)
    puck, _ = car.top_point(-2.6, 0.0)
    trim.cylinder(0.15, 0.06, puck + Vector((0, 0, 0.03)), "Z", DARK, 12)
    # A-pillar spotlight (driver side)
    sp, _ = car.side_point(3.72, car.zbelt(3.72) + 0.30)
    sp = mirror(sp)
    trim.cylinder(0.15, 0.24, sp + Vector((-0.16, 0.05, 0.10)), "Y", CHROME, 12)
    trim.cylinder(0.03, 0.22, sp + Vector((-0.10, 0.02, 0.0)), "Z", DARK, 6)

    objects = {name: b.finish(name, 35.0) for name, b in builders.items()}
    objects["Body_mirror"] = mirrors.finish("Body_mirror", 40.0)

    # --- lamps ----------------------------------------------------------------------------------
    fz, fh = F[6].z, F[7].z - F[6].z
    tz, th = T[6].z, T[7].z - T[6].z
    lamp_specs = {
        "Head": (F, 1, car.bow_front, (1.30, 2.40), (fz + 0.52 * fh, fz + fh - 0.035), (1, 1, 0.96, 1)),
        "IndicatorF": (F, 1, car.bow_front, (1.30, 2.40), (fz + 0.16 * fh, fz + 0.38 * fh), (1, 0.55, 0.08, 1)),
        "Tail": (T, -1, car.bow_rear, (0.08, 2.34), (tz + 0.58 * th, tz + 0.88 * th), (0.75, 0.02, 0.02, 1)),
        "Brake": (T, -1, car.bow_rear, (1.20, 2.34), (tz + 0.14 * th, tz + 0.46 * th), (0.9, 0.03, 0.03, 1)),
        "Reverse": (T, -1, car.bow_rear, (0.60, 1.10), (tz + 0.14 * th, tz + 0.46 * th), (0.95, 0.95, 0.95, 1)),
        "IndicatorR": (T, -1, car.bow_rear, (2.38, 2.52), (tz + 0.14 * th, tz + 0.88 * th), (1, 0.5, 0.06, 1)),
    }
    lamps = []
    for base_name, (ring, sgn, bow, (x0, x1), (z0, z1), color) in lamp_specs.items():
        for suffix, sign in (("L", -1), ("R", 1)):
            name = {"IndicatorF": "IndicatorF" + suffix, "IndicatorR": "IndicatorR" + suffix}.get(base_name, base_name + suffix)
            xa, xb = (x0, x1) if sign > 0 else (-x1, -x0)
            obj = single(name, lambda b, ring=ring, sgn=sgn, bow=bow, xa=xa, xb=xb, z0=z0, z1=z1, color=color: car.cap_patch(b, ring, sgn, bow, xa, xb, z0, z1, color, depth=0.03, nx=6))
            lamps.append((obj, color))

    # --- plates and screens (flat quads) ----------------------------------------------------------
    def quad(name, centre, width, height, normal_y):
        def make(b):
            cx, cy, cz = centre
            rows = [[(cx - width / 2, cy, cz - height / 2), (cx + width / 2, cy, cz - height / 2)], [(cx - width / 2, cy, cz + height / 2), (cx + width / 2, cy, cz + height / 2)]]
            b.facing(b.quad_grid(rows, (0.9, 0.9, 0.9, 1)), direction=(0, normal_y, 0))
        return single(name, make)

    pz = (F[4].z + F[5].z) / 2
    plate_front = quad("PlateFront", (0, car.cap_point(F, 1, car.bow_front, 0, pz).y + 0.03, pz), 1.60, 0.76, 1)
    rz = (T[4].z + T[5].z) / 2
    plate_rear = quad("PlateRear", (0, car.cap_point(T, -1, car.bow_rear, 0, rz, 0.05).y - 0.02, rz), 1.56, 0.74, -1)
    cluster = quad("ClusterScreen", (-1.45, 2.98, 3.02), 0.92, 0.36, -1)
    dash = quad("DashScreen", (0.0, 2.96, 2.86), 1.05, 0.56, -1)

    # --- interior -------------------------------------------------------------------------------
    def interior(b):
        car.inner_shell(b, LINER, C_BASE - 0.1, A_BASE + 0.25)
        x, y0, y1, z0, z1 = 2.80, -5.55, 3.80, 0.98, 3.22
        b.facing(b.quad_grid([[(-x, y0, z0), (x, y0, z0)], [(-x, y1, z0), (x, y1, z0)]], FLOOR), direction=(0, 0, 1))
        b.facing(b.quad_grid([[(-x, y0, z0), (-x, y1, z0)], [(-x, y0, z1), (-x, y1, z1)]], CARD), direction=(1, 0, 0))
        b.facing(b.quad_grid([[(x, y1, z0), (x, y0, z0)], [(x, y1, z1), (x, y0, z1)]], CARD), direction=(-1, 0, 0))
        b.facing(b.quad_grid([[(-x, y1, z0), (x, y1, z0)], [(-x, y1, z1), (x, y1, z1)]], DASH), direction=(0, -1, 0))
        b.facing(b.quad_grid([[(x, y0, z0), (-x, y0, z0)], [(x, y0, z1), (-x, y0, z1)]], CARD), direction=(0, 1, 0))
        b.box((5.6, 1.0, 0.10), (0, -5.0, 3.24), DASH, 0.03)
        b.box((5.60, 1.35, 0.95), (0, 3.20, 2.62), DASH, 0.16, segments=3)
        b.box((1.50, 0.70, 0.36), (-1.45, 3.05, 3.16), DASH, 0.12, segments=3)
        b.box((1.25, 0.14, 0.72), (0.0, 2.50, 2.86), DARK, 0.04)
        b.box((1.05, 4.6, 0.62), (0, 0.9, 1.50), CARD, 0.08)
        b.box((0.60, 1.3, 0.16), (0, 0.2, 1.90), DASH, 0.05)
        tilt = Matrix.Rotation(math.radians(-68), 4, "X")
        wheel_centre = Vector((-1.45, 2.10, 2.78))
        normal = tilt.to_3x3() @ Vector((0, 0, 1))
        u = Vector((1, 0, 0))
        v = normal.cross(u).normalized()
        segs, minor, grid = 20, 8, []
        for i in range(segs + 1):
            a = 2 * math.pi * i / segs
            radial = u * math.cos(a) + v * math.sin(a)
            centre = wheel_centre + radial * 0.62
            grid.append([centre + (radial * math.cos(2 * math.pi * j / minor) + normal * math.sin(2 * math.pi * j / minor)) * 0.075 for j in range(minor + 1)])
        b.facing(b.quad_grid(grid, DARK), away_from=wheel_centre)
        b.box((1.20, 0.10, 0.14), wheel_centre, DARK, 0.03, rot=tilt)
        b.box((0.34, 0.14, 0.34), wheel_centre + normal * 0.02, CARD, 0.06, rot=tilt)
        b.cylinder(0.10, 0.95, wheel_centre + Vector((0, 0.42, 0.17)), "Y", DARK, 10)
        recline = Matrix.Rotation(math.radians(-14), 4, "X")
        for sx in (-1.45, 1.45):
            b.box((1.75, 2.05, 0.42), (sx, 0.25, 1.52), SEAT, 0.14, segments=3)
            b.box((1.70, 0.44, 2.15), (sx, -1.02, 2.62), SEAT, 0.16, rot=recline, segments=3)
            b.box((0.86, 0.34, 0.50), (sx, -1.36, 3.98), SEAT, 0.13, rot=recline, segments=3)
        b.box((5.30, 1.95, 0.44), (0, -3.25, 1.52), SEAT, 0.14, segments=3)
        b.box((5.30, 0.46, 2.00), (0, -4.42, 2.52), SEAT, 0.16, rot=recline, segments=3)
        b.box((5.5, 0.08, 0.10), (0, -1.62, 3.55), DARK, 0.02)

    interior_obj = single("Interior", interior, 40.0)

    # --- wheel (outer face toward +X) -------------------------------------------------------------
    def wheel(b):
        tyre = [(-0.45, 0.93), (-0.45, 1.06), (-0.40, 1.15), (-0.28, 1.195), (0.28, 1.195), (0.40, 1.15), (0.45, 1.06), (0.45, 0.93)]
        b.revolve_x(tyre, lambda k: TYRE, 24)
        barrel = [(0.45, 0.93), (0.44, 0.89), (0.36, 0.86), (0.20, 0.83), (-0.40, 0.83), (-0.45, 0.93)]
        b.revolve_x(barrel, lambda k: RIM if k < 3 else RIM_DARK, 24)
        b.cylinder(0.70, 0.06, (0.04, 0, 0), "X", DISC, 20)
        b.cylinder(0.21, 0.14, (0.33, 0, 0), "X", RIM, 12)
        b.cylinder(0.83, 0.02, (-0.10, 0, 0), "X", RIM_DARK, 20)
        for i in range(5):
            rot = Matrix.Rotation(2 * math.pi * i / 5, 4, "X")
            for off, lean in ((-0.11, -0.10), (0.11, 0.10)):
                spoke = rot @ Matrix.Translation((0.30, off, 0.52)) @ Matrix.Rotation(lean, 4, "X")
                b.box((0.09, 0.085, 0.70), (0, 0, 0), RIM, 0.0, rot=spoke)

    wheel_obj = single("Wheel", wheel, 30.0)

    # --- empties --------------------------------------------------------------------------------
    def empty(name, loc):
        obj = bpy.data.objects.new(name, None)
        obj.empty_display_type = "PLAIN_AXES"
        obj.empty_display_size = 0.3
        obj.location = loc
        bpy.context.collection.objects.link(obj)

    for name, (x, y) in {"WheelFL": (-TRACK / 2, WB / 2), "WheelFR": (TRACK / 2, WB / 2), "WheelRL": (-TRACK / 2, -WB / 2), "WheelRR": (TRACK / 2, -WB / 2)}.items():
        empty(name, (x, y, R))
    empty("SeatDriver", (-1.25, -0.15, 1.78))
    empty("LightbarMount", (0, -0.9, car.top_point(-0.9, 0.0)[0].z + 0.02))

    # --- materials ------------------------------------------------------------------------------
    paint = material("Paint", metallic=0.0, roughness=0.22, coat=1.0)
    for name, obj in objects.items():
        if name == "Body" or name.startswith("Body_"):
            obj.data.materials.append(paint)
    objects["Glass"].data.materials.append(material("Glass", roughness=0.03, metallic=0.2))
    objects["Trim"].data.materials.append(material("Trim", roughness=0.35, metallic=0.1))
    interior_obj.data.materials.append(material("Interior", roughness=0.75))
    wheel_obj.data.materials.append(material("Wheel", roughness=0.4, metallic=0.3))
    plate = material("Plate", roughness=0.5)
    plate_front.data.materials.append(plate)
    plate_rear.data.materials.append(plate)
    screen = material("Screen", roughness=0.2, emission=(0.2, 0.5, 1, 1))
    cluster.data.materials.append(screen)
    dash.data.materials.append(screen)
    for obj, color in lamps:
        key = "Lamp_%d_%d_%d" % tuple(int(c * 255) for c in color[:3])
        obj.data.materials.append(bpy.data.materials.get(key) or material(key, roughness=0.15, emission=color))

    print("SENTINEL stations", len(car.ys), "roof underside at driver %.2f" % (car.top_point(-0.4, -1.45)[0].z - 0.07))
    carkit.finalize(target="%.1f x %.1f x %.1f (x, y, z)" % (W, L, H), out_dir=os.path.join(ROOT, "assets", "export", "sentinel"), blend_path=os.path.join(HERE, "sentinel.blend"), name="sentinel")


main()
