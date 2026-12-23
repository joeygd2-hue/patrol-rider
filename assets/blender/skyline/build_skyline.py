"""Background buildings for behind the highway walls, modelled to true scale (1 stud = 0.28 m). Original work.

    blender -b --factory-startup -P assets/blender/skyline/build_skyline.py

Writes skyline.blend next to this file. Origin on the ground at the middle of the footprint, Z up.
Four buildings, each in three versions and with its windows as separate meshes:

    TowerA   glass office tower on a podium, 64 x 64, 34 floors, 432 to the top of its crown
    TowerB   pale residential tower, 76 x 46, 28 floors, with a slab line every fourth floor
    TowerC   stepped tower in three tiers, 90 x 70 at the foot, 300 high
    SlabA    long housing block, 190 x 44, 9 floors

    <Name>          near: floor by floor                          <Name>LensA / LensB / LensC
    <Name>Mid       middle: two floors to a window, fewer bays    <Name>MidLensA / MidLensB / MidLensC
    <Name>Far       far: plain boxes                               <Name>FarLens (a few large panes)

The windows are white panes just proud of the walls, shared out evenly between the three lens meshes
by a fixed pattern. The game colours each lens part: dark glass by day, and at night for example A
warm, C cool and dim, B dark, so about a third of the windows burn. A floor is 12 studs (3.36 m).
"""
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from meshbuilder import Builder, material  # noqa: E402


def srgb(r, g, b):
    out = []
    for c in (r, g, b):
        c /= 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1)


WHITE = (1, 1, 1, 1)
DARK = srgb(44, 46, 52)
FLOOR = 12.0

# name: body colour, accent colour, seed, tiers (half x, half y, floors) from the ground up,
#       bays on the x-facing and y-facing walls, podium (half x, half y, height) or None, slab line every n floors
SPECS = {
    "TowerA": dict(body=srgb(118, 128, 142), accent=srgb(84, 92, 104), seed=3, tiers=[(32, 32, 34)], bays=(4, 4), podium=(44, 44, 24), lines=0),
    "TowerB": dict(body=srgb(196, 190, 178), accent=srgb(150, 144, 134), seed=11, tiers=[(38, 23, 28)], bays=(3, 5), podium=None, lines=4),
    "TowerC": dict(body=srgb(150, 152, 156), accent=srgb(108, 110, 116), seed=23, tiers=[(45, 35, 10), (35, 27, 8), (25, 20, 6)], bays=(4, 5), podium=None, lines=0),
    "SlabA": dict(body=srgb(186, 178, 164), accent=srgb(140, 132, 120), seed=37, tiers=[(95, 22, 9)], bays=(3, 12), podium=None, lines=1),
}


def wall_quad(b, face, a0, a1, z0, z1, at, color):
    """A pane on one wall, wound to face outward. face: 0 = +X, 1 = -X, 2 = +Y, 3 = -Y; `at` = the wall's plane."""
    if face == 0:
        b.poly([(at, a0, z0), (at, a1, z0), (at, a1, z1), (at, a0, z1)], color)
    elif face == 1:
        b.poly([(-at, a1, z0), (-at, a0, z0), (-at, a0, z1), (-at, a1, z1)], color)
    elif face == 2:
        b.poly([(a1, at, z0), (a0, at, z0), (a0, at, z1), (a1, at, z1)], color)
    else:
        b.poly([(a0, -at, z0), (a1, -at, z0), (a1, -at, z1), (a0, -at, z1)], color)


def tiers_of(spec):
    """(half x, half y, z0, z1) of every tier, the podium first when there is one."""
    z = 0.0
    out = []
    if spec["podium"]:
        px, py, ph = spec["podium"]
        out.append((px, py, 0.0, ph, True))
        z = ph
    for hx, hy, floors in spec["tiers"]:
        out.append((hx, hy, z, z + floors * FLOOR, False))
        z += floors * FLOOR
    return out


def body(b, spec, level):
    tiers = tiers_of(spec)
    for hx, hy, z0, z1, podium in tiers:
        b.box((hx * 2, hy * 2, z1 - z0), (0, 0, (z0 + z1) / 2), spec["accent"] if podium else spec["body"], 0.0)
    hx, hy, z0, top, _ = tiers[-1]
    if level == "far":
        return
    # crown: a parapet band, a plant room set back, a mast on the towers
    b.box((hx * 2 + 1.2, hy * 2 + 1.2, 3.0), (0, 0, top + 1.5), spec["accent"], 0.0)
    b.box((hx * 1.1, hy * 1.1, 10.0), (0, 0, top + 8.0), DARK, 0.0)
    if top > 200:
        b.cylinder(0.9, 26.0, (hx * 0.25, 0, top + 26.0), "Z", DARK, 6)
    if level != "near":
        return
    # near only: corner piers and the slab lines that give the walls some depth
    for _, (thx, thy, tz0, tz1, podium) in enumerate(tiers):
        if podium:
            continue
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.box((3.0, 3.0, tz1 - tz0), (sx * (thx - 1.0), sy * (thy - 1.0), (tz0 + tz1) / 2), spec["accent"], 0.0)
        if spec["lines"]:
            floors = int(round((tz1 - tz0) / FLOOR))
            for f in range(spec["lines"], floors, spec["lines"]):
                b.box((thx * 2 + 1.6, thy * 2 + 1.6, 0.8), (0, 0, tz0 + f * FLOOR), spec["accent"], 0.0)


def windows(b, spec, level, group):
    """The panes of one lens group. Near: one pane per bay and floor. Middle: per two floors, fewer bays."""
    step = 1 if level == "near" else 2
    for ti, (hx, hy, z0, z1, podium) in enumerate(tiers_of(spec)):
        if podium:
            continue
        floors = int(round((z1 - z0) / FLOOR))
        for face in range(4):
            half = hy if face < 2 else hx  # the wall's own half width
            at = (hx if face < 2 else hy) + 0.2
            bays = spec["bays"][0] if face < 2 else spec["bays"][1]
            if level == "mid":
                bays = max(2, (bays + 1) // 2)
            usable = half * 2 - 8.0  # 4 studs of pier at each end
            width = usable / bays
            # near: two panes to a bay, each lit on its own; seen from the road a whole bay as one lit
            # slab read as a block of colour
            subs = 2 if level == "near" else 1
            for f in range(0, floors, step):
                for k in range(bays * subs):
                    if (face * 7 + f * 13 + k * 31 + ti * 5 + spec["seed"] + (f * k) % 5) % 3 != group:
                        continue
                    a0 = -usable / 2 + k * width / subs + (1.0 if k % subs == 0 else 0.35)
                    a1 = -usable / 2 + (k + 1) * width / subs - (1.0 if k % subs == subs - 1 else 0.35)
                    wz0 = z0 + f * FLOOR + 3.2
                    wz1 = z0 + min(floors, f + step) * FLOOR - 1.8
                    wall_quad(b, face, a0, a1, wz0, wz1, at, WHITE)


def far_windows(b, spec):
    """A handful of large panes, so a far tower still shows light at night."""
    for ti, (hx, hy, z0, z1, podium) in enumerate(tiers_of(spec)):
        if podium:
            continue
        height = z1 - z0
        for face in range(4):
            half = hy if face < 2 else hx
            at = (hx if face < 2 else hy) + 0.3
            for k in range(3):
                pick = (face * 5 + k * 3 + spec["seed"] + ti) % 7
                a0 = -half + 4.0 + (pick % 3) * (half * 2 - 8.0) / 3.0
                a1 = a0 + (half * 2 - 8.0) / 3.0 - 2.0
                wz0 = z0 + height * (0.08 + 0.28 * k) + (pick % 2) * height * 0.05
                wall_quad(b, face, a0, a1, wz0, wz0 + height * 0.16, at, WHITE)


def make(name, build):
    b = Builder()
    build(b)
    return b.finish(name, 30.0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    mats = {
        "body": material("SkylineBody", roughness=0.7),
        "lens": material("SkylineLens", roughness=0.2, emission=(1, 0.84, 0.6, 1)),
    }
    report = {}

    def add(name, fn, mat):
        obj = make(name, fn)
        obj.data.materials.append(mats[mat])
        report[name] = len(obj.data.polygons)

    for name, spec in SPECS.items():
        for level, suffix in (("near", ""), ("mid", "Mid"), ("far", "Far")):
            add(name + suffix, lambda b, s=spec, lv=level: body(b, s, lv), "body")
            if level == "far":
                add(name + "FarLens", lambda b, s=spec: far_windows(b, s), "lens")
            else:
                for g, letter in enumerate("ABC"):
                    add(name + suffix + "Lens" + letter, lambda b, s=spec, lv=level, gg=g: windows(b, s, lv, gg), "lens")
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.data.color_attributes:
            obj.data.color_attributes.active_color = obj.data.color_attributes[0]
            obj.data.color_attributes.render_color_index = 0
    totals = {}
    for name, n in report.items():
        base = name
        for cut in ("LensA", "LensB", "LensC", "FarLens"):
            base = base.replace(cut, "Far" if cut == "FarLens" else "")
        totals[base] = totals.get(base, 0) + n
    print("SKYLINE with windows", totals, "meshes", len(report), "total", sum(report.values()))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "skyline.blend"))
    print("SKYLINE saved")


main()
