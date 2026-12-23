"""Highway pieces for the highway-only map, modelled to true scale (1 stud = 0.28 m). Original work.

    blender -b --factory-startup -P assets/blender/highway/build_highway.py

Writes highway.blend next to this file. As in the road kit: a piece runs along +Y, X is across the
road, Z is up. Sizes follow docs/studio/2026-12-22-scale-check and the Ghost Driver notes beside it.

DeckEdge        25 long. The edge of a raised road: concrete wall 3.5 high with a steel rail to 4.5, the
                slab edge and its fascia below. Road on -X; origin on the road surface at the wall's foot.
PierSingle      The flared head of a single-column pier, 30 wide, 9 deep, 7 tall. Origin at the middle of
                its top (the underside of the deck). PierSingleShaft: 9 x 9 column, 10 tall, origin at its
                top, stretch it in height. PierSingleBase: plinth and footing, origin on the ground.
WallLamp        A lamp that stands on the wall: pole and arm, the light 30 above the wall's top and 8.5 out
                over the road. Road on -X; origin on the middle of the wall's top. WallLampLens: its glass.
                WallLampTall (+Lens): the same with the light 41.5 above the wall, for the bay road.
NoiseWall18     25 long noise wall that stands on the wall (origin on the middle of the wall's top, road
                on -X) and ends 18 above the road: steel posts every 6.25, louvred panels to 6.5, a clear
                band to 11.5 (NoiseWall18Glass), a top that leans 2.5 in over the road.
SignBridge      Sign bridge for a 3 to 4 lane road: 60 clear between the legs, truss from 19.5 to 24.
                Faces -Y; origin on the road surface in the middle. SignBridgeLens: two green panels
                23 x 10 with a white edge, bottom at 18.5, and the strip of a light bar over each.
TunnelTile      25 long tunnel wall: walkway kerb, cream tiles to 14 with a blue course, dark band to
                18.5, a cable tray and one 12.5-long light. Road on -X; origin on the road surface at
                the kerb's edge. TunnelTileLens: the light. TunnelCeiling: 25 long, 36 wide slab with
                ribs, origin on the road centre line, underside at 18.5. TunnelPortal: the mouth for a
                30-wide road (36 between the walls), faces -Y.
BridgeTower     Portal tower of a suspension bridge for a 90-wide deck: two tapering legs 104 apart,
                three cross beams, 450 from foot to top. Origin at deck level in the middle, 180 above
                the foot. BridgeTowerLens: red lights on top. BridgeCable: 25 long main cable, 1.2 radius.
                BridgeHanger: 10 long hanger rope, origin at its top, stretch it.
Asked for by the cloud session after the first run of the new map:
TunnelPortal70, TunnelPortal106   the mouth of one tube, 70 wide (Inner Loop) and 106 wide (Bay Route), 18.5 high.
SignBridgeSingle (+Lens)          36 clear between the legs, one panel 23 x 10, for the two-lane roads.
DeckEdgeFar, NoiseWall18Far (+Glass)   100 long, the same outlines as plain strips, for far away.

RampNose        The nose where a ramp leaves or joins: a concrete wedge 12 long that rises to wall
                height, three crash barrels in front, a chevron board on top. The point faces -Y;
                origin on the road surface at the point. RampNoseLens: the amber lamp.

Loose faces are wound by hand; nothing here calls recalc_face_normals (it flips single flat faces).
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


CONC = srgb(150, 148, 142)
CONC_DARK = srgb(100, 98, 94)
CONC_LIGHT = srgb(172, 170, 164)
STEEL = srgb(96, 100, 104)
GALV = srgb(158, 162, 166)
DARK = srgb(30, 32, 36)
TILE = srgb(214, 212, 200)
TILE_LINE = srgb(150, 148, 138)
TILE_BAND = srgb(30, 70, 160)
TUNNEL_DARK = srgb(34, 34, 36)
SIGN_GREEN = srgb(8, 92, 58)
WHITE = srgb(240, 240, 236)
YELLOW = srgb(232, 190, 30)
BLACK = srgb(16, 16, 18)
LIGHT = srgb(255, 236, 200)
AMBER = srgb(255, 170, 40)
RED = srgb(255, 40, 30)
TOWER = srgb(196, 198, 200)
TOWER_DARK = srgb(150, 153, 158)

PIECE = 25.0


def extrude(b, profile, y0, y1, color, caps=True):
    """profile: closed loop of (x, z), counter-clockwise seen from -Y."""
    n = len(profile)
    for k in range(n):
        (xa, za), (xb, zb) = profile[k], profile[(k + 1) % n]
        b.poly([(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], color)
    if caps:
        b.poly([(x, y0, z) for x, z in reversed(profile)], color)
        b.poly([(x, y1, z) for x, z in profile], color)


def prism(b, outline, z0, z1, color, caps=True):
    """outline: closed loop of (x, y), counter-clockwise seen from above."""
    n = len(outline)
    for k in range(n):
        (xa, ya), (xb, yb) = outline[k], outline[(k + 1) % n]
        b.poly([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], color)
    if caps:
        b.poly([(x, y, z0) for x, y in reversed(outline)], color)
        b.poly([(x, y, z1) for x, y in outline], color)


def frustum(b, cx, cy, z0, z1, h0, h1, color, caps=True):
    """A box that tapers: half sizes (x, y) h0 at z0 and h1 at z1."""
    lo = [(cx - h0[0], cy - h0[1], z0), (cx + h0[0], cy - h0[1], z0), (cx + h0[0], cy + h0[1], z0), (cx - h0[0], cy + h0[1], z0)]
    hi = [(cx - h1[0], cy - h1[1], z1), (cx + h1[0], cy - h1[1], z1), (cx + h1[0], cy + h1[1], z1), (cx - h1[0], cy + h1[1], z1)]
    for k in range(4):
        b.poly([lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]], color)
    if caps:
        b.poly(list(reversed(lo)), color)
        b.poly(hi, color)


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
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    b.box((w, w, d.length), (p0 + p1) / 2, color, 0.0, rot=rot)


def octagon(half, chamfer):
    h, c = half, chamfer
    return [(-h + c, -h), (h - c, -h), (h, -h + c), (h, h - c), (h - c, h), (-h + c, h), (-h, h - c), (-h, -h + c)]


# ---------------------------------------------------------------------------------------------
WALL_H, RAIL_TOP = 3.5, 4.5


def deck_edge(b):
    half = PIECE / 2
    # the wall: a 0.5 toe, a short slope, then a plain face to 3.5; 0.9 wide on top
    wall = [(0.0, 0.0), (1.3, 0.0), (1.3, WALL_H), (0.4, WALL_H), (0.4, 1.2), (0.0, 0.5)]
    extrude(b, wall, -half, half, CONC)
    b.box((0.06, PIECE, 0.5), (-0.02, 0, 0.25), CONC_DARK, 0.0)  # the grime line along the foot
    for y in (-half + 0.03, 0.0, half - 0.03):  # joints between cast lengths
        b.box((0.06, 0.06, WALL_H - 1.2), (0.39, y, (WALL_H + 1.2) / 2), CONC_DARK, 0.0)
    # slab edge with a fascia panel and a drip under it
    b.box((1.65, PIECE, 2.0), (0.625, 0, -1.0), CONC, 0.0)
    b.box((0.18, PIECE, 2.7), (1.54, 0, -0.95), CONC_LIGHT, 0.0)
    b.box((0.5, PIECE, 0.25), (1.2, 0, -2.125), CONC_DARK, 0.0)
    for y in (-half + 0.03, half - 0.03):
        b.box((0.2, 0.06, 2.7), (1.55, y, -0.95), CONC_DARK, 0.0)
    # steel rail: four posts, a round top rail to 4.5, a thin lower rail
    for k in range(4):
        y = -half + 3.125 + k * 6.25
        b.box((0.24, 0.24, 0.72), (0.85, y, WALL_H + 0.36), GALV, 0.0)
        b.box((0.5, 0.4, 0.06), (0.85, y, WALL_H + 0.03), STEEL, 0.0)
    b.cylinder(0.16, PIECE, (0.85, 0, RAIL_TOP - 0.16), "Y", GALV, 8)
    b.cylinder(0.08, PIECE, (0.85, 0, WALL_H + 0.42), "Y", GALV, 6)
    # two drain slots at the foot
    for y in (-6.25, 6.25):
        b.box((0.08, 1.4, 0.3), (0.0, y, 0.18), BLACK, 0.0)


def pier_single(b):
    cap = [(-4.5, -7.0), (4.5, -7.0), (15.0, -2.2), (15.0, 0.0), (-15.0, 0.0), (-15.0, -2.2)]
    extrude(b, cap, -4.5, 4.5, CONC)
    for side in (-1, 1):  # a shadow joint under the head's ends and a drip stain down each face
        b.box((0.3, 9.06, 0.12), (side * 14.9, 0, -2.2), CONC_DARK, 0.0)
    for x in (-10.0, -3.4, 3.4, 10.0):  # bearing plinths, half let into the head
        b.box((2.6, 2.6, 0.3), (x, 0, -0.1), CONC_DARK, 0.0)


def pier_single_shaft(b):
    prism(b, octagon(4.5, 1.3), -10.0, 0.0, CONC)


def pier_single_base(b):
    b.box((18.0, 18.0, 1.2), (0, 0, 0.6), CONC_DARK, 0.0)
    prism(b, octagon(6.2, 1.6), 1.2, 2.7, CONC)
    prism(b, octagon(4.5, 1.3), 2.7, 3.0, CONC)


def lamp_shape(b, top):
    """Stands on the wall's top (origin), arm over the road on -X; `top` = height of the arm's end."""
    b.box((1.5, 1.1, 0.12), (0, 0, 0.06), STEEL, 0.0)
    b.box((0.2, 1.1, 1.0), (-0.55, 0, -0.5), STEEL, 0.0)  # the clamp plates down both faces of the wall
    b.box((0.2, 1.1, 1.0), (0.55, 0, -0.5), STEEL, 0.0)
    b.cylinder(0.42, 2.0, (0, 0, 1.1), "Z", STEEL, 8)
    pole = top - 4.7 - 2.0
    b.cylinder(0.34 + (pole - 24.0) * 0.004, pole, (0, 0, 2.0 + pole / 2), "Z", GALV, 8, radius2=0.22)
    b.box((0.5, 0.36, 0.9), (0.3, 0, 3.0), STEEL, 0.0)  # the door of the gear tray
    arm = [(0, 0, top - 4.7), (-0.3, 0, top - 2.7), (-1.6, 0, top - 1.1), (-4.0, 0, top - 0.2), (-7.0, 0, top)]
    tube(b, arm, 0.2, GALV, 6, r_end=0.15)
    tilt = Matrix.Rotation(math.radians(-6), 4, "Y")
    b.box((3.4, 1.3, 0.42), (-8.5, 0, top - 0.1), STEEL, 0.0, rot=tilt)
    b.box((1.0, 0.9, 0.3), (-7.2, 0, top + 0.16), DARK, 0.0, rot=tilt)


def lamp_lens_shape(b, top):
    tilt = Matrix.Rotation(math.radians(-6), 4, "Y")
    b.box((2.9, 1.0, 0.06), (-8.52, 0, top - 0.34), LIGHT, 0.0, rot=tilt)


LAMP_TOP, LAMP_TALL_TOP = 30.7, 42.2


def wall_lamp(b):
    lamp_shape(b, LAMP_TOP)


def wall_lamp_lens(b):
    lamp_lens_shape(b, LAMP_TOP)


def wall_lamp_tall(b):
    lamp_shape(b, LAMP_TALL_TOP)


def wall_lamp_tall_lens(b):
    lamp_lens_shape(b, LAMP_TALL_TOP)


NOISE_PANEL = srgb(166, 170, 164)
NOISE_LOUVRE = srgb(118, 122, 118)
NOISE_TOP = srgb(148, 153, 150)
GLASS = srgb(190, 214, 226)
NOISE_H = 18.0 - WALL_H  # height above the wall's top


def noise_wall_18(b):
    half = PIECE / 2
    low, clear = 6.5, 11.5
    for k in range(4):
        y = -half + 3.125 + k * 6.25
        b.box((0.5, 0.6, clear + 0.6), (0.35, y, (clear - 0.6) / 2), STEEL, 0.0)  # post, clamped a little down the wall
        b.box((0.9, 0.9, 0.12), (0.35, y, 0.06), STEEL, 0.0)
        member(b, (0.35, y, clear), (-2.15, y, NOISE_H - 0.15), 0.5, STEEL)  # the leaning top of the post
    # louvred lower panels
    b.box((0.4, PIECE, low), (-0.05, 0, low / 2), NOISE_PANEL, 0.0)
    for k in range(1, 10):
        b.box((0.06, PIECE, 0.14), (-0.27, 0, k * 0.65), NOISE_LOUVRE, 0.0)
    b.box((0.5, PIECE, 0.25), (-0.05, 0, low + 0.02), STEEL, 0.0)
    b.box((0.5, PIECE, 0.25), (-0.05, 0, clear - 0.02), STEEL, 0.0)
    for k in range(5):  # slim frames round the clear panes
        b.box((0.3, 0.2, clear - low), (-0.05, -half + k * 6.25, (clear + low) / 2), STEEL, 0.0)
    # the leaning top panel and its round edge
    lean = math.atan2(2.5, NOISE_H - clear - 0.15)
    rot = Matrix.Rotation(-lean, 4, "Y")
    mid = Vector((0.1 - 1.25, 0, (clear + NOISE_H - 0.15) / 2))
    b.box((0.3, PIECE, math.hypot(2.5, NOISE_H - clear - 0.15)), mid, NOISE_TOP, 0.0, rot=rot)
    b.cylinder(0.24, PIECE, (-2.4, 0, NOISE_H - 0.1), "Y", STEEL, 8)


def noise_wall_18_glass(b):
    half = PIECE / 2
    for k in range(4):
        b.box((0.1, 6.05, 11.5 - 6.5 - 0.25), (-0.05, -half + 3.125 + k * 6.25, 9.0), GLASS, 0.0)


SIGN_HALF = 32.0  # legs stand 2 outside the 60 clear width
TRUSS_Z0, TRUSS_Z1 = 19.5, 24.0
PANEL_W, PANEL_H, PANEL_Z0 = 23.0, 10.0, 18.5
PANEL_X = (-13.5, 13.5)
PANEL_Y = -2.1


def sign_shape(b, sign_half, panel_xs):
    for side in (-1, 1):
        x = side * sign_half
        b.box((4.4, 4.4, 2.6), (x, 0, 1.3), CONC, 0.0)
        b.box((2.6, 2.6, 0.2), (x, 0, 2.7), STEEL, 0.0)
        frustum(b, x, 0, 2.8, TRUSS_Z1 + 0.6, (1.05, 1.05), (0.8, 0.8), STEEL)
        b.box((1.9, 1.9, 0.3), (x, 0, TRUSS_Z1 + 0.75), DARK, 0.0)
        for bx in (-1, 1):
            for by in (-1, 1):
                b.cylinder(0.12, 0.3, (x + bx * 1.05, by * 1.05, 2.9), "Z", GALV, 6)
    # the box truss: four chords, posts and one diagonal a bay on the front and back, ties across
    half = sign_half - 0.8
    for z in (TRUSS_Z0, TRUSS_Z1):
        for y in (-1.3, 1.3):
            member(b, (-half, y, z), (half, y, z), 0.42, STEEL)
    bays = max(4, int(round(sign_half * 12 / 32.0)))
    for k in range(bays + 1):
        x = -half + 2 * half * k / bays
        for y in (-1.3, 1.3):
            member(b, (x, y, TRUSS_Z0), (x, y, TRUSS_Z1), 0.22, STEEL)
        member(b, (x, -1.3, TRUSS_Z1), (x, 1.3, TRUSS_Z1), 0.18, STEEL)
        member(b, (x, -1.3, TRUSS_Z0), (x, 1.3, TRUSS_Z0), 0.18, STEEL)
        if k < bays:
            xn = -half + 2 * half * (k + 1) / bays
            up = k % 2 == 0
            for y in (-1.3, 1.3):
                member(b, (x, y, TRUSS_Z0 if up else TRUSS_Z1), (xn, y, TRUSS_Z1 if up else TRUSS_Z0), 0.18, STEEL)
    # each panel: a backing sheet on three uprights, clipped to the truss
    for px in panel_xs:
        b.box((PANEL_W + 0.3, 0.2, PANEL_H + 0.3), (px, PANEL_Y + 0.18, PANEL_Z0 + PANEL_H / 2), GALV, 0.0)
        for dx in (-8.0, 0.0, 8.0):
            b.box((0.36, 0.5, PANEL_H + 0.8), (px + dx, PANEL_Y + 0.5, PANEL_Z0 + PANEL_H / 2), STEEL, 0.0)
            for z in (TRUSS_Z0, TRUSS_Z1):
                member(b, (px + dx, PANEL_Y + 0.6, z), (px + dx, -1.3, z), 0.2, STEEL)
            # an arm out to the light bar that shines back on the face
            member(b, (px + dx, PANEL_Y + 0.4, PANEL_Z0 + PANEL_H + 0.3), (px + dx, PANEL_Y - 2.2, PANEL_Z0 + PANEL_H + 1.1), 0.16, STEEL)
        b.box((PANEL_W - 1.0, 0.6, 0.36), (px, PANEL_Y - 2.3, PANEL_Z0 + PANEL_H + 1.1), DARK, 0.0)


def sign_bridge(b):
    sign_shape(b, SIGN_HALF, PANEL_X)


def sign_bridge_single(b):
    sign_shape(b, 20.0, (0.0,))


def sign_bridge_lens(b):
    sign_lens_shape(b, PANEL_X)


def sign_bridge_single_lens(b):
    sign_lens_shape(b, (0.0,))


def sign_lens_shape(b, panel_xs):
    """The green faces with their white edges; the game writes on them."""
    for px in panel_xs:
        zc = PANEL_Z0 + PANEL_H / 2
        b.box((PANEL_W, 0.04, PANEL_H), (px, PANEL_Y, zc), SIGN_GREEN, 0.0)
        for z in (PANEL_Z0 + 0.45, PANEL_Z0 + PANEL_H - 0.45):
            b.box((PANEL_W - 0.6, 0.03, 0.22), (px, PANEL_Y - 0.03, z), WHITE, 0.0)
        for side in (-1, 1):
            b.box((0.22, 0.03, PANEL_H - 0.9), (px + side * (PANEL_W / 2 - 0.41), PANEL_Y - 0.03, zc), WHITE, 0.0)
        b.box((PANEL_W - 1.6, 0.3, 0.05), (px, PANEL_Y - 2.2, PANEL_Z0 + PANEL_H + 0.9), LIGHT, 0.0)


TUNNEL_CLEAR = 18.5
TILE_TOP = 14.0
KERB_W, KERB_H = 2.4, 0.9


def tunnel_tile(b):
    half = PIECE / 2
    # walkway kerb with a darker edge strip
    b.box((KERB_W, PIECE, KERB_H), (KERB_W / 2, 0, KERB_H / 2), CONC, 0.0)
    b.box((0.1, PIECE, 0.36), (-0.02, 0, KERB_H - 0.18), YELLOW, 0.0)
    # tiled wall with its joints and one blue course
    face = KERB_W
    b.box((1.0, PIECE, TILE_TOP - KERB_H), (face + 0.5, 0, (TILE_TOP + KERB_H) / 2), TILE, 0.0)
    rows = 10
    step = (TILE_TOP - KERB_H) / rows
    for k in range(1, rows):
        b.box((0.05, PIECE, 0.07), (face - 0.01, 0, KERB_H + k * step), TILE_LINE, 0.0)
    for k in range(11):
        b.box((0.05, 0.07, TILE_TOP - KERB_H), (face - 0.01, -half + k * 2.5, (TILE_TOP + KERB_H) / 2), TILE_LINE, 0.0)
    b.box((0.06, PIECE, step - 0.1), (face - 0.015, 0, KERB_H + 4.5 * step), TILE_BAND, 0.0)
    # dark band above, a cable tray, the light's housing on its bracket
    b.box((1.0, PIECE, TUNNEL_CLEAR - TILE_TOP), (face + 0.5, 0, (TUNNEL_CLEAR + TILE_TOP) / 2), TUNNEL_DARK, 0.0)
    b.box((0.12, PIECE, 0.2), (face - 0.04, 0, TILE_TOP + 0.05), STEEL, 0.0)
    b.box((1.0, PIECE, 0.14), (face - 0.5, 0, 15.3), STEEL, 0.0)
    b.box((0.08, PIECE, 0.5), (face - 0.98, 0, 15.5), STEEL, 0.0)
    for y in (-8.0, 0.0, 8.0):
        b.box((1.0, 0.16, 0.5), (face - 0.5, y, 15.1), DARK, 0.0)
    tilt = Matrix.Rotation(math.radians(38), 4, "Y")
    b.box((0.9, 12.5, 0.55), (face - 0.55, 0, 17.3), DARK, 0.0, rot=tilt)
    for y in (-5.0, 5.0):
        b.box((0.7, 0.2, 0.9), (face - 0.2, y, 17.6), STEEL, 0.0)


def tunnel_tile_lens(b):
    tilt = Matrix.Rotation(math.radians(38), 4, "Y")
    off = Matrix.Rotation(math.radians(38), 3, "Y") @ Vector((0, 0, -0.3))
    b.box((0.7, 12.1, 0.05), (KERB_W - 0.55 + off.x, 0, 17.3 + off.z), LIGHT, 0.0, rot=tilt)


def tunnel_ceiling(b):
    """25 long, 36 wide: the slab over a 30-wide road and its two walkways, a rib every 6.25."""
    b.box((38.0, PIECE, 1.2), (0, 0, TUNNEL_CLEAR + 0.6), TUNNEL_DARK, 0.0)
    for k in range(4):
        y = -PIECE / 2 + 3.125 + k * 6.25
        b.box((36.0, 0.9, 0.7), (0, y, TUNNEL_CLEAR + 0.35 - 0.7), CONC_DARK, 0.0)


def portal_shape(b, inner):
    """The mouth, faces -Y: `inner` = half the clear opening, 18.5 high, a hooded concrete headwall."""
    outer, top = inner + 13.0, 27.0
    for side in (-1, 1):
        b.box((outer - inner, 5.0, top), (side * (outer + inner) / 2, 2.5, top / 2), CONC, 0.0)
        b.box((1.2, 5.6, TUNNEL_CLEAR), (side * (inner + 0.6), 2.2, TUNNEL_CLEAR / 2), CONC_LIGHT, 0.0)
        # wing wall stepping down beside the road
        wing = [(side * outer, 0.0), (side * (outer + 14.0), 0.0), (side * (outer + 14.0), 6.0), (side * outer, top - 4.0)]
        extrude(b, wing if side == 1 else list(reversed(wing)), 1.0, 4.0, CONC)
    b.box((2 * inner, 5.0, top - TUNNEL_CLEAR), (0, 2.5, (top + TUNNEL_CLEAR) / 2), CONC, 0.0)
    b.box((2 * inner + 2.4, 6.2, 1.4), (0, 1.9, TUNNEL_CLEAR + 0.7), CONC_LIGHT, 0.0)  # the hood's lip
    b.box((2 * outer + 1.0, 5.6, 1.0), (0, 2.5, top + 0.5), CONC_DARK, 0.0)  # coping
    b.box((min(60.0, inner * 1.6), 0.3, 4.2), (0, -0.15, top - 3.6), DARK, 0.0)  # the name board


def tunnel_portal(b):
    portal_shape(b, 18.0)


def tunnel_portal_70(b):
    portal_shape(b, 35.0)


def tunnel_portal_106(b):
    portal_shape(b, 53.0)


FAR = 100.0


def deck_edge_far(b):
    """DeckEdge as three plain boxes, 100 long: wall, slab edge, rail."""
    b.box((1.3, FAR, WALL_H), (0.65, 0, WALL_H / 2), CONC, 0.0)
    b.box((1.65, FAR, 2.3), (0.72, 0, -1.15), CONC_LIGHT, 0.0)
    b.box((0.3, FAR, 0.3), (0.85, 0, RAIL_TOP - 0.15), GALV, 0.0)


def noise_wall_18_far(b):
    """NoiseWall18 as plain boxes, 100 long: louvred panel, a frame line above the clear band, the leaning top."""
    b.box((0.4, FAR, 6.5), (-0.05, 0, 3.25), NOISE_PANEL, 0.0)
    b.box((0.5, FAR, 0.3), (-0.05, 0, 11.5), STEEL, 0.0)
    lean = math.atan2(2.5, NOISE_H - 11.5 - 0.15)
    b.box((0.3, FAR, math.hypot(2.5, NOISE_H - 11.5 - 0.15)), (0.1 - 1.25, 0, (11.5 + NOISE_H - 0.15) / 2), NOISE_TOP, 0.0, rot=Matrix.Rotation(-lean, 4, "Y"))


def noise_wall_18_far_glass(b):
    b.box((0.1, FAR, 11.5 - 6.5 - 0.25), (-0.05, 0, 9.0), GLASS, 0.0)


TOWER_FOOT, TOWER_TOP, LEG_X = -180.0, 270.0, 52.0


def bridge_tower(b):
    """Two legs that taper from 12 x 15 half-size at the foot to 7 x 9 at the top, three cross beams."""
    def half_at(z):
        t = (z - TOWER_FOOT) / (TOWER_TOP - TOWER_FOOT)
        return (12.0 + (7.0 - 12.0) * t, 15.0 + (9.0 - 15.0) * t)

    for side in (-1, 1):
        x = side * LEG_X
        b.box((34.0, 44.0, 10.0), (x, 0, TOWER_FOOT + 5.0), CONC, 0.0)  # pier in the water
        frustum(b, x, 0, TOWER_FOOT + 10.0, TOWER_TOP, half_at(TOWER_FOOT + 10.0), half_at(TOWER_TOP), TOWER)
        # a recessed strip up the two faces seen from the road
        for z0, z1 in ((TOWER_FOOT + 24.0, -30.0), (14.0, 120.0), (146.0, 236.0)):
            h0, h1 = half_at(z0), half_at(z1)
            for face in (-1, 1):
                lo = [(x - h0[0] * 0.42, face * (h0[1] + 0.12), z0), (x + h0[0] * 0.42, face * (h0[1] + 0.12), z0)]
                hi = [(x + h1[0] * 0.42, face * (h1[1] + 0.12), z1), (x - h1[0] * 0.42, face * (h1[1] + 0.12), z1)]
                quad = lo + hi
                b.poly(quad if face == -1 else list(reversed(quad)), TOWER_DARK)
        # saddle housing where the main cable crosses the top
        b.box((18.0, 26.0, 7.0), (x, 0, TOWER_TOP + 3.5), TOWER_DARK, 0.0)
        b.box((20.0, 28.0, 1.2), (x, 0, TOWER_TOP + 7.6), TOWER, 0.0)
    for z, depth, thick in ((-12.0, 16.0, 20.0), (132.0, 12.0, 13.0), (TOWER_TOP - 10.0, 14.0, 11.0)):
        inner = LEG_X - half_at(z)[0] + 0.5
        b.box((2 * inner, thick, depth), (0, 0, z), TOWER, 0.0)
        b.box((2 * inner - 6.0, thick + 0.3, depth * 0.44), (0, 0, z), TOWER_DARK, 0.0)


def bridge_tower_lens(b):
    for side in (-1, 1):
        for y in (-10.0, 10.0):
            b.box((1.6, 1.6, 1.8), (side * LEG_X, y, TOWER_TOP + 9.1), RED, 0.0)


def bridge_cable(b):
    b.cylinder(1.2, PIECE, (0, 0, 0), "Y", TOWER, 10)
    for y in (-PIECE / 2 + 0.4, 0.0, PIECE / 2 - 0.4):  # cable bands
        b.cylinder(1.34, 0.5, (0, y, 0), "Y", TOWER_DARK, 10)


def bridge_hanger(b):
    b.cylinder(0.26, 10.0, (0, 0, -5.0), "Z", TOWER_DARK, 6)
    b.box((1.0, 1.6, 0.9), (0, 0, -0.35), TOWER_DARK, 0.0)


def ramp_nose(b):
    """Point at y = 0 facing -Y. A wedge 12 long that widens to 6 and rises to wall height."""
    length, half_w = 12.0, 3.0
    tip_h = 1.4
    hi = [(-0.4, 0.3, tip_h), (0.4, 0.3, tip_h), (half_w - 0.2, 5.0, WALL_H), (half_w - 0.2, length, WALL_H), (-half_w + 0.2, length, WALL_H), (-half_w + 0.2, 5.0, WALL_H)]
    lo = [(-0.5, 0.0, 0.0), (0.5, 0.0, 0.0), (half_w, 5.0, 0.0), (half_w, length, 0.0), (-half_w, length, 0.0), (-half_w, 5.0, 0.0)]
    n = 6
    for k in range(n):
        b.poly([lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k]], CONC)
    b.poly([hi[0], hi[1], hi[2], hi[5]], CONC)  # the sloped lead-in
    b.poly([hi[5], hi[2], hi[3], hi[4]], CONC_LIGHT)  # the flat top
    # yellow and black on the two faces that meet the traffic
    for side in (-1, 1):
        for k in range(3):
            t0, t1 = 0.12 + k * 0.3, 0.26 + k * 0.3
            x0 = side * (0.5 + (half_w - 0.5) * t0) + side * 0.03
            x1 = side * (0.5 + (half_w - 0.5) * t1) + side * 0.03
            y0, y1 = 5.0 * t0, 5.0 * t1
            quad = [(x0, y0 - 0.03, 0.15), (x1, y1 - 0.03, 0.15), (x1, y1 - 0.03, 1.2 + 1.6 * t1), (x0, y0 - 0.03, 1.2 + 1.6 * t0)]
            b.poly(quad if side == 1 else list(reversed(quad)), YELLOW)
    # three crash barrels in front
    for x, y in ((0.0, -2.2), (-1.7, -5.2), (1.7, -5.2)):
        b.cylinder(1.5, 3.0, (x, y, 1.5), "Z", YELLOW, 12)
        b.cylinder(1.56, 0.3, (x, y, 3.15), "Z", BLACK, 12)
        b.cylinder(1.53, 0.35, (x, y, 1.5), "Z", BLACK, 12)
    # chevron board on a post, with a lamp on top
    b.cylinder(0.22, 5.0, (0, 6.0, WALL_H + 2.5), "Z", GALV, 6)
    b.box((5.2, 0.2, 5.2), (0, 5.8, WALL_H + 5.8), BLACK, 0.0)
    for side in (-1, 1):
        for k in range(2):
            rot = Matrix.Rotation(math.radians(side * 40), 4, "Y")
            b.box((2.9, 0.06, 0.7), (side * 1.15, 5.68, WALL_H + 4.7 + k * 1.9), YELLOW, 0.0, rot=rot)
    b.box((0.9, 0.5, 0.5), (0, 5.8, WALL_H + 8.65), DARK, 0.0)


def ramp_nose_lens(b):
    b.cylinder(0.5, 0.12, (0, 5.5, WALL_H + 8.65), "Y", AMBER, 10)


def make(name, build, sharp=30.0):
    b = Builder()
    build(b)
    return b.finish(name, sharp)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    mats = {
        "concrete": material("HighwayConcrete", roughness=0.8),
        "steel": material("HighwaySteel", roughness=0.45, metallic=0.5),
        "lens": material("HighwayLens", roughness=0.2, emission=(1, 0.9, 0.7, 1)),
        "glass": material("HighwayGlass", roughness=0.08, alpha=0.35),
    }
    pieces = [
        ("DeckEdge", deck_edge, "concrete"),
        ("PierSingle", pier_single, "concrete"), ("PierSingleShaft", pier_single_shaft, "concrete"), ("PierSingleBase", pier_single_base, "concrete"),
        ("WallLamp", wall_lamp, "steel"), ("WallLampLens", wall_lamp_lens, "lens"),
        ("WallLampTall", wall_lamp_tall, "steel"), ("WallLampTallLens", wall_lamp_tall_lens, "lens"),
        ("NoiseWall18", noise_wall_18, "steel"), ("NoiseWall18Glass", noise_wall_18_glass, "glass"),
        ("SignBridge", sign_bridge, "steel"), ("SignBridgeLens", sign_bridge_lens, "lens"),
        ("TunnelTile", tunnel_tile, "concrete"), ("TunnelTileLens", tunnel_tile_lens, "lens"),
        ("TunnelCeiling", tunnel_ceiling, "concrete"), ("TunnelPortal", tunnel_portal, "concrete"),
        ("TunnelPortal70", tunnel_portal_70, "concrete"), ("TunnelPortal106", tunnel_portal_106, "concrete"),
        ("SignBridgeSingle", sign_bridge_single, "steel"), ("SignBridgeSingleLens", sign_bridge_single_lens, "lens"),
        ("DeckEdgeFar", deck_edge_far, "concrete"), ("NoiseWall18Far", noise_wall_18_far, "steel"),
        ("NoiseWall18FarGlass", noise_wall_18_far_glass, "glass"),
        ("BridgeTower", bridge_tower, "steel"), ("BridgeTowerLens", bridge_tower_lens, "lens"),
        ("BridgeCable", bridge_cable, "steel"), ("BridgeHanger", bridge_hanger, "steel"),
        ("RampNose", ramp_nose, "concrete"), ("RampNoseLens", ramp_nose_lens, "lens"),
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
    print("HIGHWAY tris", report, "total", sum(report.values()))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "highway.blend"))
    print("HIGHWAY saved")


main()
