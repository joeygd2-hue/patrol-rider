"""The two buildings of the spawn lot, modelled to true scale (1 stud = 0.28 m). Original work.

    blender -b --factory-startup -P assets/blender/spawn/build_spawn.py

Writes spawn.blend next to this file. A building's front is the plane x = 0 with the lot on -X; it is
wide along Y and Z is up; the origin is on the ground at the middle of the front. Each building comes
as three meshes: the structure, `...Glass` (the panes, for a transparent material) and `...Lens`
(everything that is lit: ceiling strips, edge lights, the blue line).

Dealer (police dealership): 150 wide, 72 deep, 22.6 to the top of the fascia (42 x 20 x 6.3 m). Glass
front on slim mullions every 12.5, a 25-wide drive-in opening in the middle (12 clear), a canopy 8
deep on seven round columns, white panel walls on a dark base, six display pads inside (a car is 8 x
19.5), a desk in front of a navy wall. DealerPylon: the sign totem, 40 high, stands by the road.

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


PANEL = srgb(232, 234, 236)
JOINT = srgb(188, 192, 197)
DARK = srgb(30, 32, 36)
DARK_SOFT = srgb(54, 57, 62)
FLOOR = srgb(186, 188, 191)
PAD = srgb(38, 40, 44)
NAVY = srgb(18, 30, 62)
BLUE = srgb(40, 104, 232)
CEILING = srgb(238, 238, 236)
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
        ("Dealer", dealer, "body"), ("DealerGlass", dealer_glass, "glass"), ("DealerLens", dealer_lens, "lens"),
        ("DealerPylon", dealer_pylon, "body"), ("DealerPylonLens", dealer_pylon_lens, "lens"),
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
