"""Expressway road kit, original pieces modelled to real dimensions (1 stud = 0.28 m).

    blender -b --factory-startup -P assets/blender/roadkit/build_roadkit.py

Every piece runs along +Y (25 studs for the repeating ones), X is across the road, Z is up, origin on
the road surface at the middle of the piece. Writes roadkit.blend next to this file.

Pieces: Barrier (F-shape concrete), ParapetRail (steel rail for the outer walls), GlareScreen (green
anti-glare blades for the median), LightPole + LightPoleLens (double arm), Gantry (sign truss, 100
studs wide), NoiseWall + NoiseGlass, Pier (hammerhead, hangs below the deck).

Pieces sized to the Beltway's own numbers (CorridorConfig.Deck, WorldConfig.Tunnel):
DeckSpan (box girder for the raised roads, 50 long, 34 wide, parapets and rail), DeckPierCap (flared
head, 19 wide, top at the girder soffit), DeckPierShaft (8 x 9 column, 10 tall, stretch it in height),
DeckPierBase (footing), GuardRail (W-beam for the right road edge, road on -X), TunnelWall (kerb, ribbed
cladding to 16 studs, cable tray; road on -X), TunnelLamp + TunnelLampLens (8 long), TunnelSign +
TunnelSignLens (lit exit marker).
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

PIECE = 25.0
CONC = (0.50, 0.49, 0.46, 1)
CONC_DARK = (0.30, 0.295, 0.28, 1)
CONC_TOP = (0.56, 0.55, 0.52, 1)
STEEL = (0.20, 0.21, 0.22, 1)
STEEL_LIGHT = (0.36, 0.37, 0.39, 1)
GALV = (0.42, 0.44, 0.45, 1)
GREEN = (0.012, 0.070, 0.045, 1)
AMBER = (0.95, 0.45, 0.04, 1)
WHITE = (1, 1, 1, 1)
PANEL_A = (0.16, 0.19, 0.20, 1)
PANEL_B = (0.12, 0.145, 0.155, 1)
GLASS = (0.25, 0.40, 0.42, 1)


def extrude(b, profile, y0, y1, colors=None, caps=True, default=CONC):
    """profile: closed loop of (x, z), counter-clockwise seen from -Y. colors: one per edge."""
    n = len(profile)
    faces = []
    for k in range(n):
        (xa, za), (xb, zb) = profile[k], profile[(k + 1) % n]
        f = b.poly([(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], colors[k] if colors else default)
        if f:
            faces.append(f)
    if caps:
        b.poly([(x, y0, z) for x, z in reversed(profile)], default)
        b.poly([(x, y1, z) for x, z in profile], default)
    return faces


def tube(b, pts, radius, color, segs=6, r_end=None):
    """Sweeps a circle along a polyline of points."""
    rings = []
    for i, p in enumerate(pts):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        u = d.cross(Vector((0, 1, 0)))
        if u.length < 1e-4:
            u = d.cross(Vector((1, 0, 0)))
        u.normalize()
        v = d.cross(u).normalized()
        r = radius if r_end is None else radius + (r_end - radius) * i / (len(pts) - 1)
        rings.append([p + (u * math.cos(2 * math.pi * k / segs) + v * math.sin(2 * math.pi * k / segs)) * r for k in range(segs)])
    for a, c in zip(rings, rings[1:]):
        for k in range(segs):
            b.poly([a[k], a[(k + 1) % segs], c[(k + 1) % segs], c[k]], color)
    b.poly(list(reversed(rings[0])), color)
    b.poly(rings[-1], color)


def member(b, p0, p1, w, color):
    """A square bar between two points."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    b.box((w, w, d.length), (p0 + p1) / 2, color, 0.0, rot=rot)


def fix_normals(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(obj.data)
    bm.free()


def make(name, build, sharp=30.0):
    b = Builder()
    build(b)
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    return b.finish(name, sharp)


def barrier(b):
    prof = [(1.2, 0), (1.2, 0.28), (0.62, 1.15), (0.42, 3.5), (0.36, 3.6), (-0.36, 3.6), (-0.42, 3.5), (-0.62, 1.15), (-1.2, 0.28), (-1.2, 0)]
    cols = [CONC_DARK, CONC_DARK, CONC, CONC_TOP, CONC_TOP, CONC_TOP, CONC, CONC_DARK, CONC_DARK, CONC_DARK]
    extrude(b, prof, -PIECE / 2, PIECE / 2, cols)
    for y in (-PIECE / 4, PIECE / 4):  # reflectors
        for side in (-1, 1):
            b.box((0.07, 0.55, 0.28), (side * 0.47, y, 2.85), AMBER, 0.0)
    for side in (-1, 1):  # drainage slots at the base
        for y in (-9.0, 0.0, 9.0):
            b.box((0.06, 1.4, 0.16), (side * 1.2, y, 0.12), (0.02, 0.02, 0.02, 1), 0.0)


def parapet_rail(b):
    for y in (-PIECE / 2 + 0.2, -PIECE / 4, 0.0, PIECE / 4, PIECE / 2 - 0.2):
        b.box((0.26, 0.26, 1.15), (0, y, 0.575), GALV, 0.0)
    for z in (0.62, 1.08):
        tube(b, [(0, -PIECE / 2, z), (0, PIECE / 2, z)], 0.11, GALV, 4)


def glare_screen(b):
    b.box((0.22, PIECE, 0.14), (0, 0, 0.07), STEEL, 0.0)
    rot = Matrix.Rotation(math.radians(20), 4, "Z")
    for k in range(4):
        y = -PIECE / 2 + PIECE * (k + 0.5) / 4
        b.box((0.30, 3.3, 2.05), (0, y, 1.25), GREEN, 0.0, rot=rot)
        b.box((0.16, 0.16, 0.5), (0, y, 0.25), STEEL, 0.0)


def light_pole(b):
    b.box((2.2, 2.2, 0.22), (0, 0, 0.11), STEEL, 0.04)
    for sx in (-0.8, 0.8):
        for sy in (-0.8, 0.8):
            b.cylinder(0.11, 0.2, (sx, sy, 0.3), "Z", GALV, 6)
    b.cylinder(0.56, 27.0, (0, 0, 13.7), "Z", STEEL_LIGHT, 8, radius2=0.30)
    b.cylinder(0.62, 1.1, (0, 0, 0.75), "Z", STEEL, 8, radius2=0.58)
    for side in (-1, 1):
        pts = []
        for i in range(9):
            t = i / 8
            pts.append((side * (0.2 + 9.0 * t), 0, 26.4 + 3.4 * math.sin(math.pi * t / 2) ** 0.8))
        tube(b, pts, 0.24, STEEL_LIGHT, 6, r_end=0.17)
        end = Vector(pts[-1])
        # cobra-head lamp housing
        b.box((3.7, 1.35, 0.42), end + Vector((side * 1.6, 0, 0.02)), STEEL, 0.14, segments=2)
        b.box((1.0, 0.9, 0.5), end + Vector((side * 0.3, 0, 0.0)), STEEL, 0.1)


def light_pole_lens(b):
    for side in (-1, 1):
        x = side * (0.2 + 9.0 + 1.75)
        z = 26.4 + 3.4 - 0.2
        b.box((2.9, 0.95, 0.10), (x, 0, z), WHITE, 0.0)


def gantry(b):
    span, top, depth, tall = 100.0, 27.4, 2.0, 2.6
    half = span / 2
    for side in (-1, 1):  # legs: four chords and bracing
        x0 = side * half
        for dx in (-0.9, 0.9):
            for dy in (-depth / 2, depth / 2):
                member(b, (x0 + dx, dy, 0), (x0 + dx, dy, top), 0.32, GALV)
        for k in range(6):
            z0, z1 = top * k / 6, top * (k + 1) / 6
            for dy in (-depth / 2, depth / 2):
                a, c = (x0 - 0.9, dy, z0), (x0 + 0.9, dy, z1)
                member(b, a if k % 2 == 0 else (x0 + 0.9, dy, z0), c if k % 2 == 0 else (x0 - 0.9, dy, z1), 0.18, GALV)
            for dx in (-0.9, 0.9):
                member(b, (x0 + dx, -depth / 2, z1), (x0 + dx, depth / 2, z1), 0.16, GALV)
        b.box((3.2, 3.2, 0.3), (x0, 0, 0.15), STEEL, 0.04)
    z0, z1 = top - tall, top
    for dy in (-depth / 2, depth / 2):  # beam chords
        for z in (z0, z1):
            member(b, (-half - 0.9, dy, z), (half + 0.9, dy, z), 0.30, GALV)
    bays = 20
    for k in range(bays + 1):
        x = -half + span * k / bays
        for dy in (-depth / 2, depth / 2):
            member(b, (x, dy, z0), (x, dy, z1), 0.16, GALV)
        member(b, (x, -depth / 2, z1), (x, depth / 2, z1), 0.14, GALV)
        member(b, (x, -depth / 2, z0), (x, depth / 2, z0), 0.14, GALV)
        if k < bays:
            xn = -half + span * (k + 1) / bays
            for dy in (-depth / 2, depth / 2):
                member(b, (x, dy, z0 if k % 2 == 0 else z1), (xn, dy, z1 if k % 2 == 0 else z0), 0.14, GALV)
    # maintenance walkway rail on top
    for dy in (-depth / 2,):
        tube(b, [(-half, dy, z1 + 1.2), (half, dy, z1 + 1.2)], 0.07, GALV, 5)
        for k in range(0, bays + 1, 2):
            x = -half + span * k / bays
            member(b, (x, dy, z1), (x, dy, z1 + 1.2), 0.1, GALV)


def noise_wall(b):
    # posts
    for y in (-PIECE / 2 + 0.3, 0.0, PIECE / 2 - 0.3):
        b.box((0.55, 0.6, 10.6), (0, y, 5.3), STEEL, 0.0)
    # ribbed panels between the posts
    for bay in (-1, 1):
        y = bay * PIECE / 4
        for row in range(6):
            z = 0.85 + row * 1.6
            b.box((0.28, PIECE / 2 - 0.7, 1.5), (0.0, y, z), PANEL_A if row % 2 == 0 else PANEL_B, 0.0)
            b.box((0.36, PIECE / 2 - 0.7, 0.12), (0.0, y, z + 0.78), STEEL, 0.0)
    b.box((0.7, PIECE, 0.25), (0, 0, 10.5), STEEL, 0.0)


def noise_glass(b):
    rot = Matrix.Rotation(math.radians(-28), 4, "Y")
    b.box((0.14, PIECE - 0.3, 2.8), (-0.62, 0, 11.8), GLASS, 0.0, rot=rot)


def pier(b):
    prof = [(-36, 0), (-36, -3.2), (-9, -12.5), (9, -12.5), (36, -3.2), (36, 0)]
    cols = [CONC, CONC_DARK, CONC_DARK, CONC_DARK, CONC, CONC_TOP]
    extrude(b, prof, -6, 6, cols)
    b.box((17, 11, 48), (0, 0, -12.5 - 24), CONC, 1.4, segments=2)
    b.box((22, 15, 2.5), (0, 0, -12.5 - 48 - 1.25), CONC_DARK, 0.4)
    for x in (-24, -12, 0, 12, 24):  # bearing pads
        b.box((3, 8, 0.5), (x, 0, 0.25), CONC_DARK, 0.0)


def srgb(r, g, b):
    """A colour given as 0..255 sRGB (the way WorldConfig writes them) as linear RGBA."""
    out = []
    for c in (r, g, b):
        c /= 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1)


ASPHALT = srgb(46, 46, 50)
SOFFIT = srgb(96, 94, 88)
FASCIA = srgb(150, 150, 146)  # WorldConfig.Bridge.fasciaColor
STAIN = srgb(70, 68, 62)
TILE = srgb(24, 92, 80)  # WorldConfig.Tunnel.tileColor
TILE_DARK = srgb(14, 58, 50)
RIB = srgb(34, 124, 106)  # WorldConfig.Tunnel.ribColor
TUNNEL_WALL = srgb(26, 44, 42)  # WorldConfig.Tunnel.wallColor
KERB = srgb(120, 118, 110)
KERB_EDGE = srgb(190, 150, 30)
BLACK = srgb(12, 12, 13)
CREAM = srgb(255, 232, 196)  # WorldConfig.Tunnel.lampColor
EXIT_GREEN = srgb(40, 200, 120)

DECK_W = 34.0  # CorridorConfig.Deck.width
DECK_GIRDER_W = 19.0  # girderWidth
DECK_DEPTH = 6.6  # road surface to girder soffit (slab 1.6 + girder 5)
DECK_LEN = 50.0  # bendSegment; two make one straight segment


def prism(b, outline, z0, z1, color, caps=True):
    """Extrudes a closed (x, y) outline upward from z0 to z1."""
    n = len(outline)
    for k in range(n):
        (xa, ya), (xb, yb) = outline[k], outline[(k + 1) % n]
        b.poly([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], color)
    if caps:
        b.poly([(x, y, z0) for x, y in reversed(outline)], color)
        b.poly([(x, y, z1) for x, y in outline], color)


def deck_span(b):
    half, web_top, web_bottom = DECK_W / 2, DECK_GIRDER_W / 2, DECK_GIRDER_W / 2 - 1.9
    y0, y1 = -DECK_LEN / 2, DECK_LEN / 2
    top = -0.12  # the game's own road surface lies on top of this
    prof = [
        (half, top), (half, -0.95), (half - 0.55, -1.05), (web_top, -1.9), (web_bottom, -DECK_DEPTH),
        (-web_bottom, -DECK_DEPTH), (-web_top, -1.9), (-half + 0.55, -1.05), (-half, -0.95), (-half, top),
    ]
    cols = [FASCIA, STAIN, SOFFIT, CONC, SOFFIT, CONC, SOFFIT, STAIN, FASCIA, ASPHALT]
    extrude(b, prof, y0, y1, cols, default=CONC_DARK)
    for side in (-1, 1):
        # parapet: small F-shape on the deck edge, traffic face inward
        par = [
            (side * half, top), (side * half, 3.0), (side * (half - 0.45), 3.0), (side * (half - 0.55), 2.9),
            (side * (half - 0.8), 1.0), (side * (half - 1.1), 0.25), (side * (half - 1.1), top),
        ]
        pcols = [FASCIA, CONC_TOP, CONC_TOP, CONC, CONC_DARK, CONC_DARK, CONC_DARK]
        if side < 0:
            par, pcols = list(reversed(par)), list(reversed(pcols[:-1])) + [pcols[-1]]
        extrude(b, par, y0, y1, pcols, default=CONC)
        # steel top rail on short posts
        x = side * (half - 0.22)
        for k in range(5):
            y = y0 + DECK_LEN * (k + 0.5) / 5
            b.box((0.2, 0.2, 0.75), (x, y, 3.37), GALV, 0.0)
        tube(b, [(x, y0, 3.75), (x, y1, 3.75)], 0.12, GALV, 5)
        # joint cover on the fascia at both ends and a drain pipe down the web at mid span
        for y in (y0 + 0.2, y1 - 0.2):
            b.box((0.12, 0.4, 3.9), (side * (half + 0.03), y, 1.0), STAIN, 0.0)
        tube(b, [(side * (web_top + 0.5), 6.0, -1.75), (side * (web_top + 0.1), 6.0, -2.4), (side * (web_bottom + 0.3), 6.0, -DECK_DEPTH - 0.6)], 0.2, STEEL, 5)
    # diaphragm ribs across the soffit at the ends (where a pier sits)
    for y in (y0 + 0.7, y1 - 0.7):
        b.box((DECK_GIRDER_W - 4.6, 1.4, 0.35), (0, y, -DECK_DEPTH - 0.17), CONC_DARK, 0.0)


def deck_pier_cap(b):
    """Flared head: 8 wide at the column, 19 at the soffit. Top (z = 0) meets the girder soffit."""
    half_col, half_top, depth, pad = 4.0, DECK_GIRDER_W / 2, 7.0, 0.5
    right = []
    steps = 6
    for k in range(steps + 1):
        a = math.pi / 2 * k / steps
        right.append((half_col + (half_top - half_col) * (1 - math.cos(a)), -depth + (depth - pad - 1.3) * math.sin(a)))
    loop = [(half_top, -pad)] + list(reversed(right)) + [(-x, z) for x, z in right] + [(-half_top, -pad)]
    extrude(b, loop, -4.5, 4.5, None, default=CONC)
    for x in (-6.2, 0.0, 6.2):  # bearing plinths between the cap and the girder
        b.box((2.6, 5.0, pad), (x, 0, -pad / 2), CONC_DARK, 0.0)


def column_outline(hx, hy, chamfer, notch_w, notch_d):
    """Rectangle with chamfered corners and one recessed groove in each face."""
    # counter-clockwise, starting on the +x face
    c, w, d = chamfer, notch_w / 2, notch_d
    return [
        (hx, -hy + c), (hx, -w), (hx - d, -w), (hx - d, w), (hx, w), (hx, hy - c),
        (hx - c, hy), (w, hy), (w, hy - d), (-w, hy - d), (-w, hy), (-hx + c, hy),
        (-hx, hy - c), (-hx, w), (-hx + d, w), (-hx + d, -w), (-hx, -w), (-hx, -hy + c),
        (-hx + c, -hy), (-w, -hy), (-w, -hy + d), (w, -hy + d), (w, -hy), (hx - c, -hy),
    ]


def deck_pier_shaft(b):
    """10 studs of column (8 across, 9 along the road); stretch it to the height needed."""
    prism(b, column_outline(4.0, 4.5, 0.7, 1.8, 0.28), -10.0, 0.0, CONC, caps=False)


def deck_pier_base(b):
    """Footing with a sloped top and a dark splash band; origin on the ground."""
    b.box((11.0, 12.0, 1.0), (0, 0, 0.5), CONC_DARK, 0.0)
    lower = [(5.5, -6.0), (5.5, 6.0), (-5.5, 6.0), (-5.5, -6.0)]
    upper = [(4.1, -4.6), (4.1, 4.6), (-4.1, 4.6), (-4.1, -4.6)]
    for k in range(4):
        a, c = lower[k], lower[(k + 1) % 4]
        ua, uc = upper[k], upper[(k + 1) % 4]
        b.poly([(a[0], a[1], 1.0), (c[0], c[1], 1.0), (uc[0], uc[1], 2.2), (ua[0], ua[1], 2.2)], CONC)
    b.poly([(x, y, 2.2) for x, y in upper], CONC)
    prism(b, column_outline(4.06, 4.56, 0.7, 1.8, 0.28), 2.2, 4.0, STAIN, caps=False)


def guard_rail(b):
    """W-beam guard rail, 25 long. The road is on the -X side; posts stand at x = 0."""
    y0, y1 = -PIECE / 2, PIECE / 2
    face = [(-0.42, 1.55), (-0.50, 1.63), (-0.66, 1.78), (-0.66, 1.94), (-0.50, 2.08), (-0.50, 2.13), (-0.66, 2.27), (-0.66, 2.43), (-0.50, 2.58), (-0.42, 2.66)]
    loop = face + [(x + 0.06, z) for x, z in reversed(face)]
    cols = [GALV, STEEL_LIGHT, GALV, STEEL, GALV, STEEL_LIGHT, GALV, STEEL, GALV] + [STEEL] * 11
    extrude(b, loop, y0, y1, cols, default=GALV)
    for k in range(4):
        y = y0 + PIECE * (k + 0.5) / 4
        b.box((0.42, 0.30, 3.0), (0.0, y, 1.2), STEEL, 0.0)  # post, 0.3 into the ground
        b.box((0.36, 0.46, 1.15), (-0.28, y, 2.1), STAIN, 0.0)  # blockout
        if k % 2 == 0:
            b.box((0.05, 0.34, 0.34), (-0.69, y, 2.105), WHITE, 0.0)  # reflector in the valley


def tunnel_wall(b):
    """Tunnel side, 25 long. Kerb face at x = 0, road on -X, wall behind at x = 2.4, cladding to 16 studs."""
    y0, y1 = -PIECE / 2, PIECE / 2
    wall_x, crest_x = 2.4, 2.12
    # kerb and walkway
    kerb = [(0.0, 0.0), (0.0, 0.85), (0.12, 0.95), (wall_x, 0.95), (wall_x, 0.0)]
    extrude(b, kerb, y0, y1, [KERB, KERB_EDGE, KERB, TUNNEL_WALL, TUNNEL_WALL], default=KERB)
    # plinth band under the cladding
    b.poly([(wall_x - 0.05, y0, 0.95), (wall_x - 0.05, y1, 0.95), (wall_x - 0.05, y1, 1.6), (wall_x - 0.05, y0, 1.6)], TILE_DARK)
    # ribbed cladding: trapezoid ribs running along the tunnel
    z, pitch, flat, top_z = 1.6, 1.2, 0.62, 16.0
    prof, cols = [(wall_x, z)], []
    while z + pitch <= top_z + 1e-6:
        slope = (pitch - flat) / 2 * 0.5
        valley = pitch - flat - 2 * slope
        prof += [(wall_x, z + valley), (crest_x, z + valley + slope), (crest_x, z + valley + slope + flat), (wall_x, z + pitch)]
        cols += [TILE_DARK, RIB, TILE, TILE_DARK]
        z += pitch
    for k in range(len(prof) - 1):
        (xa, za), (xb, zb) = prof[k], prof[k + 1]
        b.poly([(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)], cols[k])
    # upper wall, cable tray and conduit
    b.poly([(wall_x, y0, z), (wall_x, y1, z), (wall_x, y1, 17.6), (wall_x, y0, 17.6)], TUNNEL_WALL)
    b.box((0.9, PIECE, 0.16), (wall_x - 0.45, 0, 16.6), BLACK, 0.0)
    for x in (wall_x - 0.25, wall_x - 0.55):
        tube(b, [(x, y0, 16.8), (x, y1, 16.8)], 0.11, STEEL, 4)
    for y in (-8.0, 0.0, 8.0):
        b.box((0.12, 0.2, 0.7), (wall_x - 0.06, y, 16.3), STEEL, 0.0)
    # a steel joint cover where two cladding sheets meet, once per piece
    b.box((0.10, 0.36, 14.4), (crest_x - 0.03, 0.0, 8.8), TILE_DARK, 0.0)


def tunnel_lamp(b):
    """Lamp housing, 8 long (WorldConfig.Tunnel.lampLength). Origin on the wall face, light aims at -X and down."""
    rot = Matrix.Rotation(math.radians(-32), 4, "Y")
    b.box((0.95, 8.0, 0.42), (-0.5, 0, 0.0), BLACK, 0.06, rot=rot)
    for y in (-3.0, 3.0):
        b.box((0.5, 0.25, 0.25), (-0.1, y, 0.12), STEEL, 0.0)


def tunnel_lamp_lens(b):
    rot = Matrix.Rotation(math.radians(-32), 4, "Y")
    c = Matrix.Rotation(math.radians(-32), 3, "Y") @ Vector((0.0, 0.0, -0.23))
    b.box((0.70, 7.6, 0.05), (-0.5 + c.x, 0, c.z), CREAM, 0.0, rot=rot)


def tunnel_sign(b):
    """Lit exit marker box for the tunnel wall; origin on the wall face, sign faces -X."""
    b.box((0.28, 3.0, 1.5), (-0.14, 0, 0), BLACK, 0.03)


def tunnel_sign_lens(b):
    b.box((0.04, 2.76, 1.26), (-0.30, 0, 0), EXIT_GREEN, 0.0)
    # running-figure pictogram as plain blocks, and an arrow
    for dy, dz, w, h in ((-0.85, 0.32, 0.2, 0.2), (-0.85, 0.0, 0.16, 0.42), (-0.85, -0.38, 0.34, 0.12), (0.25, 0.0, 1.0, 0.14), (0.82, 0.0, 0.16, 0.5)):
        b.box((0.03, w, h), (-0.335, dy, dz), WHITE, 0.0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    spacing = 0
    mats = {
        "concrete": material("KitConcrete", roughness=0.8),
        "steel": material("KitSteel", roughness=0.45, metallic=0.6),
        "glass": material("KitGlass", roughness=0.1, alpha=0.5),
        "lens": material("KitLens", roughness=0.2, emission=(1, 0.75, 0.4, 1)),
    }
    pieces = [
        ("Barrier", barrier, "concrete"), ("ParapetRail", parapet_rail, "steel"), ("GlareScreen", glare_screen, "steel"),
        ("LightPole", light_pole, "steel"), ("LightPoleLens", light_pole_lens, "lens"), ("Gantry", gantry, "steel"),
        ("NoiseWall", noise_wall, "steel"), ("NoiseGlass", noise_glass, "glass"), ("Pier", pier, "concrete"),
        ("DeckSpan", deck_span, "concrete"), ("DeckPierCap", deck_pier_cap, "concrete"), ("DeckPierShaft", deck_pier_shaft, "concrete"),
        ("DeckPierBase", deck_pier_base, "concrete"), ("GuardRail", guard_rail, "steel"), ("TunnelWall", tunnel_wall, "concrete"),
        ("TunnelLamp", tunnel_lamp, "steel"), ("TunnelLampLens", tunnel_lamp_lens, "lens"), ("TunnelSign", tunnel_sign, "steel"),
        ("TunnelSignLens", tunnel_sign_lens, "lens"),
    ]
    report = {}
    for name, fn, mat in pieces:
        obj = make(name, fn)
        obj.data.materials.append(mats[mat])
        report[name] = len(obj.data.polygons)
        spacing += 1
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.data.color_attributes:
            obj.data.color_attributes.active_color = obj.data.color_attributes[0]
            obj.data.color_attributes.render_color_index = 0
    print("ROADKIT tris", report, "total", sum(report.values()))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "roadkit.blend"))
    print("ROADKIT saved")


main()
