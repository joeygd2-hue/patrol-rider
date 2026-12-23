"""The two buildings of the spawn lot, modelled to true scale (1 stud = 0.28 m). Original work.

    blender -b --factory-startup -P assets/blender/spawn/build_spawn.py

Writes spawn.blend next to this file. A building's front is the plane x = 0 with the lot on -X; it is
wide along Y and Z is up; the origin is on the ground at the middle of the front. Each building comes
as three meshes: the structure, `...Glass` (the panes, for a transparent material) and `...Lens`
(everything that is lit: ceiling strips, edge lights, the blue line).

Dealership (the cloud session's name for it): 150 wide, 72 deep, 22.6 to the top of the fascia (42 x 20 x 6.3 m). Glass
front on slim mullions every 12.5, a 25-wide drive-in opening in the middle (12 clear), a canopy 8
deep on seven round columns, white panel walls on a dark base, six display pads inside (a car is 8 x
19.5), a desk in front of a navy wall. DealershipPylon: the sign totem, 40 high, stands by the road.

Workshop (the garage): 120 wide, 84 deep, 24 to the roof (34 x 24 x 6.7 m). Three open doors 28 wide
and 16 high, the doors rolled up under their drums. Light grey panel walls with level joints, a dark
band over the doors. Inside: three marked bays, a two-post lift in the outer two, steel runways in
the middle one (where the game's outfitting ring goes), a bench with cabinets and a pegboard along
the back, four tool chests, a tyre rack, a hose reel over each bay, a small glazed office in the
back corner.

Cars drive in: the floor is 0.2 above the lot with a sloped edge. The name goes on the fascia and the
totem as text drawn by the game; the meshes leave those faces plain.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from meshbuilder import Builder, material  # noqa: E402


def srgb(r, g, b):
    out = []
    for c in (r, g, b):
        c /= 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1)


PANEL = srgb(222, 225, 228)
JOINT = srgb(188, 192, 197)
DARK = srgb(30, 32, 36)
DARK_SOFT = srgb(54, 57, 62)
FLOOR = srgb(146, 149, 153)
PAD = srgb(38, 40, 44)
NAVY = srgb(18, 30, 62)
BLUE = srgb(40, 104, 232)
CEILING = srgb(226, 227, 226)
STEEL = srgb(132, 136, 140)
CONC = srgb(150, 150, 146)
GLASS = srgb(190, 214, 226)
LIGHT = srgb(255, 248, 236)

W, D, H = 150.0, 72.0, 20.0  # width, depth, clear height
HALF = W / 2
BAY = 12.5
DOOR_HALF = 12.5  # the drive-in opening is the two middle bays
TRANSOM = 12.0
GLASS_TOP = 18.0
RETURN = 25.0  # the glass turns the corner this far down each side
FLOOR_Z = 0.2
PADS = (  # x, y, turn in degrees: four at the glass, two behind
    (17.0, -56.0, 24.0), (17.0, -30.0, 24.0), (17.0, 30.0, -24.0), (17.0, 56.0, -24.0),
    (46.0, -44.0, 12.0), (46.0, 44.0, -12.0),
)
PAD_SIZE = (26.0, 12.0)


def turn(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


def dealer(b):
    # floor with a sloped front edge, and the edge strips under the side glass
    b.box((D, W, FLOOR_Z), (D / 2, 0, FLOOR_Z / 2), FLOOR, 0.0)
    b.poly([(-1.4, -HALF, 0.0), (0.0, -HALF, FLOOR_Z), (0.0, HALF, FLOOR_Z), (-1.4, HALF, 0.0)], FLOOR)
    # walls: white panels on a dark base, with their joints
    b.box((1.0, W, H), (D - 0.5, 0, H / 2), PANEL, 0.0)
    b.box((0.16, W + 0.2, 2.4), (D + 0.06, 0, 1.2), DARK, 0.0)
    for k in range(1, 12):
        b.box((0.08, 0.14, H - 2.4), (D + 0.03, -HALF + k * BAY, 2.4 + (H - 2.4) / 2), JOINT, 0.0)
    b.box((0.08, W, 0.14), (D + 0.03, 0, 11.0), JOINT, 0.0)
    for side in (-1, 1):
        y = side * (HALF - 0.5)
        b.box((D - RETURN, 1.0, H), ((D + RETURN) / 2, y, H / 2), PANEL, 0.0)
        b.box((D - RETURN + 0.2, 0.16, 2.4), ((D + RETURN) / 2, side * (HALF + 0.06), 1.2), DARK, 0.0)
        for k in range(1, 4):
            b.box((0.14, 0.08, H - 2.4), (RETURN + k * (D - RETURN) / 4, side * (HALF + 0.03), 2.4 + (H - 2.4) / 2), JOINT, 0.0)
        b.box((D - RETURN, 0.08, 0.14), ((D + RETURN) / 2, side * (HALF + 0.03), 11.0), JOINT, 0.0)
    # roof slab that runs out over the front as a canopy, a deep dark fascia all round, white soffits
    b.box((D + 8.0, W + 2.0, 2.0), ((D - 8.0) / 2, 0, H + 1.0), DARK, 0.0)
    b.box((0.6, W + 3.2, 4.6), (-8.3, 0, 20.3), DARK, 0.0)
    b.box((0.6, W + 3.2, 4.6), (D + 0.3, 0, 20.3), DARK, 0.0)
    for side in (-1, 1):
        b.box((D + 8.0, 0.6, 4.6), ((D - 8.0) / 2, side * (HALF + 1.3), 20.3), DARK, 0.0)
    b.box((D - 1.2, W - 2.2, 0.2), (D / 2, 0, H - 0.1), CEILING, 0.0)
    b.box((7.4, W + 2.0, 0.2), (-4.3, 0, H - 0.1), CEILING, 0.0)
    # seven slim columns under the canopy
    for k in range(7):
        y = -HALF + k * 25.0
        b.cylinder(0.45, H - 0.2, (-7.0, y, (H - 0.2) / 2), "Z", STEEL, 12)
        b.cylinder(0.8, 0.12, (-7.0, y, 0.06), "Z", DARK_SOFT, 12)
    # the glass front: mullions, a transom at the door's head, a dark band above the glass
    for k in range(13):
        y = -HALF + k * BAY
        inside_door = abs(y) < DOOR_HALF - 0.1
        z0 = TRANSOM if inside_door else FLOOR_Z
        heavy = abs(abs(y) - DOOR_HALF) < 0.1
        b.box((0.8, 0.8, GLASS_TOP - z0) if heavy else (0.5, 0.3, GLASS_TOP - z0), (0, y, (GLASS_TOP + z0) / 2), DARK, 0.0)
    b.box((0.45, W, 0.3), (0, 0, TRANSOM), DARK, 0.0)
    b.box((0.9, 2 * DOOR_HALF, 0.5), (0, 0, TRANSOM), DARK, 0.0)
    b.box((0.7, W, H - GLASS_TOP), (0, 0, (H + GLASS_TOP) / 2), DARK, 0.0)
    for side in (-1, 1):
        y = side * (HALF - 0.2)
        for x in (BAY, RETURN):
            b.box((0.3, 0.5, GLASS_TOP - FLOOR_Z), (x, y, (GLASS_TOP + FLOOR_Z) / 2), DARK, 0.0)
        b.box((RETURN, 0.45, 0.3), (RETURN / 2, y, TRANSOM), DARK, 0.0)
        b.box((RETURN, 0.7, H - GLASS_TOP), (RETURN / 2, y, (H + GLASS_TOP) / 2), DARK, 0.0)
    # inside: six display pads, a desk in front of a navy wall
    for x, y, deg in PADS:
        b.box((PAD_SIZE[0], PAD_SIZE[1], 0.3), (x, y, FLOOR_Z + 0.15), PAD, 0.0, rot=turn(deg))
    b.box((0.4, 44.0, 13.0), (D - 1.2, 0, 8.5), NAVY, 0.0)
    b.box((4.0, 18.0, 3.4), (D - 9.0, 0, FLOOR_Z + 1.7), PANEL, 0.0)
    b.box((4.5, 18.6, 0.2), (D - 9.0, 0, FLOOR_Z + 3.5), DARK, 0.0)
    # roof plant kept low and to the back
    b.box((10.0, 16.0, 2.2), (D - 12.0, 30.0, H + 3.1), DARK_SOFT, 0.0)


def dealer_glass(b):
    t = 0.12
    for k in range(12):
        y = -HALF + (k + 0.5) * BAY
        if abs(y) > DOOR_HALF:
            b.box((t, BAY - 0.4, TRANSOM - 0.2 - FLOOR_Z), (0, y, (TRANSOM - 0.2 + FLOOR_Z) / 2), GLASS, 0.0)
        b.box((t, BAY - 0.4, GLASS_TOP - TRANSOM - 0.2), (0, y, (GLASS_TOP + TRANSOM + 0.2) / 2), GLASS, 0.0)
    for side in (-1, 1):
        y = side * (HALF - 0.2)
        for x in (BAY / 2, BAY * 1.5):
            b.box((BAY - 0.4, t, TRANSOM - 0.2 - FLOOR_Z), (x, y, (TRANSOM - 0.2 + FLOOR_Z) / 2), GLASS, 0.0)
            b.box((BAY - 0.4, t, GLASS_TOP - TRANSOM - 0.2), (x, y, (GLASS_TOP + TRANSOM + 0.2) / 2), GLASS, 0.0)


def dealer_lens(b):
    """Five ceiling strips, a light edge round each pad, the blue line under the fascia, the wall mark."""
    for x in (8.0, 22.0, 36.0, 50.0, 63.0):
        b.box((1.2, W - 14.0, 0.08), (x, 0, H - 0.24), LIGHT, 0.0)
    for x, y, deg in PADS:
        rot = turn(deg)
        for dx, dy, sx, sy in ((0, PAD_SIZE[1] / 2 + 0.2, PAD_SIZE[0] + 0.8, 0.22), (0, -PAD_SIZE[1] / 2 - 0.2, PAD_SIZE[0] + 0.8, 0.22),
                               (PAD_SIZE[0] / 2 + 0.2, 0, 0.22, PAD_SIZE[1] + 0.2), (-PAD_SIZE[0] / 2 - 0.2, 0, 0.22, PAD_SIZE[1] + 0.2)):
            off = rot @ Vector((dx, dy, 0))
            b.box((sx, sy, 0.06), (x + off.x, y + off.y, FLOOR_Z + 0.05), LIGHT, 0.0, rot=rot)
    b.box((0.12, W + 3.2, 0.28), (-8.62, 0, 18.25), BLUE, 0.0)
    for side in (-1, 1):
        b.box((D + 8.0, 0.12, 0.28), ((D - 8.0) / 2, side * (HALF + 1.62), 18.25), BLUE, 0.0)
    b.box((0.1, 30.0, 0.5), (D - 1.45, 0, 13.2), BLUE, 0.0)
    b.box((0.1, 17.0, 0.18), (D - 11.05, 0, FLOOR_Z + 0.5), LIGHT, 0.0)


def dealer_pylon(b):
    """Sign totem: a dark slab 9 wide and 40 high on a concrete foot, faces toward -X and +X."""
    b.box((4.4, 11.0, 1.0), (0, 0, 0.5), CONC, 0.0)
    b.box((2.2, 9.0, 39.0), (0, 0, 20.5), DARK, 0.0)
    b.box((2.5, 9.3, 0.5), (0, 0, 40.2), DARK_SOFT, 0.0)
    for side in (-1, 1):
        b.box((0.3, 0.2, 39.0), (0, side * 4.6, 20.5), DARK_SOFT, 0.0)


def dealer_pylon_lens(b):
    for side in (-1, 1):
        b.box((0.08, 0.3, 24.0), (side * 1.13, -4.2, 14.0), BLUE, 0.0)
        b.box((0.08, 8.2, 0.3), (side * 1.13, 0, 26.6), BLUE, 0.0)


# ---------------------------------------------------------------------------------------------
# Workshop
# ---------------------------------------------------------------------------------------------
SW, SD, SH = 120.0, 84.0, 22.0  # width, depth, clear height
SHALF = SW / 2
DOORS = (-38.0, 0.0, 38.0)  # door centres
DOOR_W, DOOR_H = 28.0, 16.0
SHOP_PANEL = srgb(206, 210, 214)
SHOP_FLOOR = srgb(112, 115, 120)
YELLOW = srgb(226, 184, 44)
LIFT_BLUE = srgb(32, 84, 178)
CAB_BLUE = srgb(24, 42, 88)
BENCH_TOP = srgb(70, 74, 80)
PEG = srgb(170, 174, 178)
TYRE = srgb(20, 20, 22)
SLAT = srgb(150, 154, 160)
OFFICE = (SD - 18.0, SHALF - 26.0, 18.0, 26.0, 10.0)  # x0, y0, deep, wide, high: back corner on +Y


def lift(b, x, y):
    """Two-post lift: posts 11.2 apart across the bay, four arms, a cross beam overhead."""
    for side in (-1, 1):
        py = y + side * 5.6
        b.box((2.4, 2.0, 0.15), (x, py, FLOOR_Z + 0.075), DARK_SOFT, 0.0)
        b.box((1.5, 1.1, 13.0), (x, py, FLOOR_Z + 6.5), LIFT_BLUE, 0.0)
        b.box((1.1, 0.5, 1.6), (x, py - side * 0.8, FLOOR_Z + 2.2), DARK, 0.0)
        for ax in (-1, 1):
            b.box((4.6, 0.5, 0.35), (x + ax * 2.2, py - side * 2.0, FLOOR_Z + 0.75), DARK, 0.0,
                  rot=Matrix.Rotation(math.radians(ax * side * -24), 4, "Z"))
            b.cylinder(0.45, 0.25, (x + ax * 4.2, py - side * 2.95, FLOOR_Z + 1.0), "Z", DARK_SOFT, 8)
    b.box((0.9, 12.4, 0.7), (x, y, FLOOR_Z + 13.3), LIFT_BLUE, 0.0)
    b.box((1.0, 1.4, 2.0), (x + 1.2, y + 5.6, FLOOR_Z + 5.0), DARK_SOFT, 0.0)


def chest(b, x, y, face):
    """Rolling tool chest 6 wide, 2.6 deep, 4.4 high; `face` = +1 or -1, the side its drawers are on (Y)."""
    b.box((6.0, 2.6, 3.6), (x, y, FLOOR_Z + 0.5 + 1.8), CAB_BLUE, 0.0)
    b.box((6.2, 2.8, 0.2), (x, y, FLOOR_Z + 4.2), BENCH_TOP, 0.0)
    for k in range(5):
        b.box((5.4, 0.08, 0.1), (x, y + face * 1.34, FLOOR_Z + 0.95 + k * 0.68), STEEL, 0.0)
    for dx in (-2.4, 2.4):
        b.cylinder(0.28, 0.3, (x + dx, y, FLOOR_Z + 0.28), "Y", DARK, 8)


def workshop(b):
    b.box((SD, SW, FLOOR_Z), (SD / 2, 0, FLOOR_Z / 2), SHOP_FLOOR, 0.0)
    b.poly([(-1.4, -SHALF, 0.0), (0.0, -SHALF, FLOOR_Z), (0.0, SHALF, FLOOR_Z), (-1.4, SHALF, 0.0)], SHOP_FLOOR)
    # walls: light panels with level joints on a dark base
    b.box((1.0, SW, SH), (SD - 0.5, 0, SH / 2), SHOP_PANEL, 0.0)
    b.box((0.16, SW + 0.2, 2.4), (SD + 0.06, 0, 1.2), DARK, 0.0)
    for side in (-1, 1):
        b.box((SD, 1.0, SH), (SD / 2, side * (SHALF - 0.5), SH / 2), SHOP_PANEL, 0.0)
        b.box((SD + 0.2, 0.16, 2.4), (SD / 2, side * (SHALF + 0.06), 1.2), DARK, 0.0)
    for z in (7.5, 12.5, 17.5):
        b.box((0.08, SW, 0.12), (SD + 0.03, 0, z), JOINT, 0.0)
        for side in (-1, 1):
            b.box((SD, 0.08, 0.12), (SD / 2, side * (SHALF + 0.03), z), JOINT, 0.0)
    # front: piers between the doors, a dark band above them, the doors rolled up under their drums
    edges = [-SHALF]
    for c in DOORS:
        edges += [c - DOOR_W / 2, c + DOOR_W / 2]
    edges.append(SHALF)
    for k in range(0, len(edges), 2):
        a, c = edges[k], edges[k + 1]
        b.box((1.0, c - a, DOOR_H), (0.5, (a + c) / 2, DOOR_H / 2), SHOP_PANEL, 0.0)
        b.box((0.16, c - a + 0.1, 2.4), (-0.06, (a + c) / 2, 1.2), DARK, 0.0)
        for z in (7.5, 12.5):
            b.box((0.08, c - a, 0.12), (-0.03, (a + c) / 2, z), JOINT, 0.0)
    b.box((1.2, SW, SH + 2.0 - DOOR_H), (0.5, 0, (SH + 2.0 + DOOR_H) / 2), DARK, 0.0)
    for c in DOORS:
        for side in (-1, 1):
            b.box((1.3, 0.5, DOOR_H), (0.5, c + side * (DOOR_W / 2 - 0.25), DOOR_H / 2), DARK_SOFT, 0.0)
        b.box((1.8, DOOR_W + 0.6, 1.9), (1.9, c, DOOR_H + 1.3), DARK_SOFT, 0.0)
        b.box((0.3, DOOR_W - 1.0, 1.4), (0.5, c, DOOR_H - 0.7), SLAT, 0.0)
        for k in range(3):
            b.box((0.34, DOOR_W - 1.0, 0.06), (0.5, c, DOOR_H - 1.25 + k * 0.45), DARK_SOFT, 0.0)
        b.box((0.4, DOOR_W - 1.0, 0.25), (0.5, c, DOOR_H - 1.45), YELLOW, 0.0)
    # roof with a fascia, white soffit inside
    b.box((SD + 2.0, SW + 2.0, 2.0), (SD / 2, 0, SH + 1.0), DARK, 0.0)
    for side in (-1, 1):
        b.box((SD + 2.6, 0.5, 2.6), (SD / 2, side * (SHALF + 1.2), SH + 1.1), DARK, 0.0)
    b.box((0.5, SW + 2.9, 2.6), (SD + 1.2, 0, SH + 1.1), DARK, 0.0)
    b.box((SD - 1.4, SW - 2.2, 0.2), (SD / 2 + 0.3, 0, SH - 0.1), CEILING, 0.0)
    # bays: a yellow outline each, lifts in the outer two, steel runways in the middle one
    for c in DOORS:
        for side in (-1, 1):
            b.box((58.0, 0.5, 0.04), (33.0, c + side * 13.0, FLOOR_Z + 0.02), YELLOW, 0.0)
        b.box((0.5, 26.5, 0.04), (62.0, c, FLOOR_Z + 0.02), YELLOW, 0.0)
        # hose reel over the bay
        b.box((0.3, 0.3, 2.2), (14.0, c + 9.0, SH - 1.2), DARK_SOFT, 0.0)
        b.cylinder(1.05, 0.9, (14.0, c + 9.0, SH - 3.0), "Y", YELLOW, 14)
        b.cylinder(1.2, 0.16, (14.0, c + 9.5, SH - 3.0), "Y", DARK, 14)
        b.cylinder(1.2, 0.16, (14.0, c + 8.5, SH - 3.0), "Y", DARK, 14)
        b.cylinder(0.14, 4.0, (14.0, c + 9.0, SH - 6.5), "Z", DARK, 6)
    lift(b, 36.0, DOORS[0])
    lift(b, 36.0, DOORS[2])
    for side in (-1, 1):
        b.box((46.0, 3.2, 0.1), (34.0, DOORS[1] + side * 3.3, FLOOR_Z + 0.05), DARK_SOFT, 0.0)
    # back wall: bench with cabinets, pegboard, a shelf
    y0, y1 = -SHALF + 4.0, OFFICE[1] - 4.0
    mid, run = (y0 + y1) / 2, y1 - y0
    b.box((4.2, run, 3.0), (SD - 3.2, mid, FLOOR_Z + 0.3 + 1.5), CAB_BLUE, 0.0)
    b.box((4.6, run + 0.4, 0.3), (SD - 3.3, mid, FLOOR_Z + 3.45), BENCH_TOP, 0.0)
    n = int(run // 6)
    for k in range(1, n):
        b.box((0.06, 0.12, 2.7), (SD - 5.33, y0 + k * run / n, FLOOR_Z + 1.8), DARK, 0.0)
    b.box((0.06, run, 0.1), (SD - 5.33, mid, FLOOR_Z + 2.4), STEEL, 0.0)
    b.box((0.2, run, 6.0), (SD - 1.15, mid, FLOOR_Z + 7.6), PEG, 0.0)
    b.box((2.0, run, 0.2), (SD - 2.1, mid, FLOOR_Z + 11.2), BENCH_TOP, 0.0)
    for k in range(5):  # a few parts boxes on the shelf, in two sizes
        b.box((1.5, 3.0 if k % 2 == 0 else 2.0, 1.4), (SD - 2.1, y0 + 6.0 + k * 12.0, FLOOR_Z + 12.0), SHOP_PANEL if k % 2 else DARK_SOFT, 0.0)
    # tool chests against the piers inside, a tyre rack on the -Y wall
    chest(b, 8.0, -19.0, 1)
    chest(b, 8.0, 19.0, -1)
    chest(b, 30.0, -SHALF + 2.6, 1)
    chest(b, 40.0, -SHALF + 2.6, 1)
    rx0, ry = 52.0, -SHALF + 2.4
    for z in (FLOOR_Z + 3.0, FLOOR_Z + 6.8):
        for dy in (-0.9, 0.9):
            b.box((16.0, 0.2, 0.2), (rx0 + 8.0, ry + dy, z - 1.0), STEEL, 0.0)
        for k in range(10):
            b.cylinder(1.3, 0.95, (rx0 + 0.9 + k * 1.58, ry, z + 0.25), "X", TYRE, 12)
    for dx in (0.0, 16.0):
        for dy in (-0.9, 0.9):
            b.box((0.25, 0.25, 9.0), (rx0 + dx, ry + dy, FLOOR_Z + 4.5), STEEL, 0.0)
    # office in the back corner: three walls to the ceiling of the room, a flat top, a door frame
    ox, oy, od, ow, oh = OFFICE
    for seg_y0, seg_y1, z0, z1 in ((oy, oy + ow, FLOOR_Z, FLOOR_Z + 3.6), (oy, oy + ow, FLOOR_Z + 7.2, FLOOR_Z + oh),
                                   (oy, oy + 1.0, FLOOR_Z + 3.6, FLOOR_Z + 7.2), (oy + ow - 7.0, oy + ow, FLOOR_Z + 3.6, FLOOR_Z + 7.2)):
        b.box((0.6, seg_y1 - seg_y0, z1 - z0), (ox, (seg_y0 + seg_y1) / 2, (z0 + z1) / 2), SHOP_PANEL, 0.0)
    b.box((od, 0.6, oh), (ox + od / 2, oy, FLOOR_Z + oh / 2), SHOP_PANEL, 0.0)
    b.box((od + 0.8, ow + 0.8, 0.4), (ox + od / 2 - 0.1, oy + ow / 2 - 0.1, FLOOR_Z + oh + 0.2), DARK, 0.0)
    b.box((0.7, 4.4, 7.0), (ox, oy + ow - 3.5, FLOOR_Z + 3.5), DARK_SOFT, 0.0)  # door leaf
    b.box((0.5, ow - 8.0, 0.25), (ox - 0.1, oy + (ow - 7.0) / 2 + 0.5, FLOOR_Z + 3.6), DARK, 0.0)
    b.box((0.5, ow - 8.0, 0.25), (ox - 0.1, oy + (ow - 7.0) / 2 + 0.5, FLOOR_Z + 7.2), DARK, 0.0)


def workshop_glass(b):
    ox, oy, od, ow, oh = OFFICE
    b.box((0.12, ow - 8.0, 3.4), (ox, oy + (ow - 7.0) / 2 + 0.5, FLOOR_Z + 5.4), GLASS, 0.0)


def workshop_lens(b):
    """Two ceiling strips over each bay, the blue line over the doors, the strip under the shelf."""
    for c in DOORS:
        for side in (-1, 1):
            b.box((66.0, 1.0, 0.08), (40.0, c + side * 7.0, SH - 0.24), LIGHT, 0.0)
    b.box((0.12, SW + 0.2, 0.28), (-0.16, 0, DOOR_H + 0.5), BLUE, 0.0)
    y0, y1 = -SHALF + 4.0, OFFICE[1] - 4.0
    b.box((0.3, y1 - y0 - 1.0, 0.1), (SD - 2.6, (y0 + y1) / 2, FLOOR_Z + 11.05), LIGHT, 0.0)


def make(name, build, sharp=30.0):
    b = Builder()
    build(b)
    return b.finish(name, sharp)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    mats = {
        "body": material("SpawnBody", roughness=0.6),
        "glass": material("SpawnGlass", roughness=0.08, alpha=0.35),
        "lens": material("SpawnLens", roughness=0.2, emission=(1, 0.95, 0.85, 1)),
    }
    pieces = [
        ("Dealership", dealer, "body"), ("DealershipGlass", dealer_glass, "glass"), ("DealershipLens", dealer_lens, "lens"),
        ("DealershipPylon", dealer_pylon, "body"), ("DealershipPylonLens", dealer_pylon_lens, "lens"),
        ("Workshop", workshop, "body"), ("WorkshopGlass", workshop_glass, "glass"), ("WorkshopLens", workshop_lens, "lens"),
    ]
    report = {}
    for name, fn, mat in pieces:
        obj = make(name, fn)
        obj.data.materials.append(mats[mat])
        report[name] = len(obj.data.polygons)
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.data.color_attributes:
            obj.data.color_attributes.active_color = obj.data.color_attributes[0]
            obj.data.color_attributes.render_color_index = 0
    print("SPAWN tris", report, "total", sum(report.values()))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "spawn.blend"))
    print("SPAWN saved")


main()
