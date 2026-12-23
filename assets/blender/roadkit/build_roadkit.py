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

City pieces for the buildings beside the road. A facade module is 25 wide (along Y) and one 12-stud
floor high, its wall face is the plane x = 0 with the street on -X, origin at the floor line:
CarParkLevel + CarParkLens (open parking deck: spandrel, columns, lit ceiling tubes), BalconyBay +
BalconyBayLens (flats: balcony slab, railing, privacy fins, AC unit; the lens is the window glass, so
the game lights or darkens each bay), Billboard + BillboardLens (40 x 14 face on a steel frame with a
catwalk), TowerCrown + TowerCrownLens (parapet, set-back plant room, mast, red beacons; 40 x 40
footprint), RoofPlant (chillers, tank, stair head for flat roofs).

Yard pieces for the spawn hub (a lit motor-pool yard): YardLamp + YardLampLens (62-stud mast, two
flood heads), Cladding (ribbed metal wall, 25 wide, 12 high, street on -X), BayPortal + BayPortalLens
(44 wide garage opening with copper returns and a light strip under the lintel), KerbIsland (25 long
kerb with pavers), DisplayPlinth (white platform with a yellow edge), CarCover (cloth draped over a
car), Storefront + StorefrontLens (showroom glazing, 25 wide, 16 high), TwoPostLift, Bollard,
GateArch + GateArchLens (90-stud entrance sign).

Highway furniture asked for by the cloud session: CrashCushion (impact attenuator for an exit gore,
24 long, nose at -Y), BarrierEnd (the barrier's profile running down to the ground over 12.5 studs,
low end at -Y), GoreSign + GoreSignLens (exit number sign on two posts, faces -Y), PhoneBox +
PhoneBoxLens (emergency phone on a post, faces -X), LaneSignal + LaneSignalLens (variable speed
sign head that hangs on the Gantry beam, faces -Y), ExpansionJoint (steel finger joint, 25 long;
turn it to lie across the road), DrainCover (kerb grate, 3.2 x 1.6).

Start-area and sign pieces: SignBoard + SignBoardLens (36 x 11 board for the Gantry, origin at its
lower chord, faces -Y, four sign lamps on arms), StationHut + StationHutLens (patrol station, 40 wide,
24 deep, flat roof with canopy; front on -X; the lens is the window and door glass and a blue door
lamp), WheelStop (7-stud concrete bay stop with two yellow bands), FloodMast + FloodMastLens (34-stud
mast with four heads aimed at -X, low enough that its light lands inside the engine's 120-stud range).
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
SLATS = 10  # of the glare screen in one piece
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


# The flat's glass sits half a stud behind its wall. Both are moved forward so the glass is just in
# front of x = 0, the face of whatever building body the game puts behind the module.
SHIFT = {"BalconyBay": (-0.55, 0, 0), "BalconyBayLens": (-0.55, 0, 0)}
# Flat lit faces must point at the street (-X), or the engine culls them.
FACE_STREET = {"BalconyBayLens", "BillboardLens", "StorefrontLens", "GateArchLens", "Cladding"}
# Soft pieces get smooth shading across larger angles.
SHARP = {"CarCover": 75.0, "Planter": 60.0}
# Pieces whose loose faces are wound by hand. The automatic pass below flips single flat faces at
# random (seen in the engine as missing triangles on the leaderboard's crest), so these skip it.
HAND_WOUND = {"LeaderBoard", "LeaderBoardLens", "RaceGate", "RaceGateLens", "Planter"}


def make(name, build, sharp=30.0):
    b = Builder()
    build(b)
    if name not in HAND_WOUND:
        bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    if name in FACE_STREET:
        for f in b.bm.faces:
            f.normal_update()
            if f.normal.x > 0:
                f.normal_flip()
    if name in SHIFT:
        bmesh.ops.translate(b.bm, verts=b.bm.verts[:], vec=SHIFT[name])
    return b.finish(name, SHARP.get(name, sharp))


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
    """Slats across the median, 0.7 m apart, turned 20 degrees: they hide the headlights of the other side
    at the flat angle they come from and leave the view open to the side."""
    b.box((0.30, PIECE, 0.14), (0, 0, 0.07), STEEL, 0.0)
    rot = Matrix.Rotation(math.radians(20), 4, "Z")
    for k in range(SLATS):
        y = -PIECE / 2 + PIECE * (k + 0.5) / SLATS
        b.box((0.86, 0.14, 2.1), (0, y, 1.2), GREEN, 0.0, rot=rot)


def arrow_board_frame(b):
    """The steel behind a curve arrow board (the game's board is 3.4 x 3.4, its centre 1.9 above the top of
    the barrier or wall, which the game takes as 3.5 over the road). Origin = the centre of the board, the
    board's back faces -Y, X runs across the barrier. Everything that touches the barrier stays within 0.35
    of its middle, because the top of the barrier is under a stud wide: one post on a foot plate, and one
    stay running back along the barrier. A rim and two rails carry the sheet."""
    back = -0.33  # the middle of the rim, behind the game's back sheet
    for z in (-1.66, 1.66):
        b.box((3.5, 0.18, 0.18), (0, back, z), GALV, 0.0)
    for x in (-1.66, 1.66):
        b.box((0.18, 0.18, 3.14), (x, back, 0), GALV, 0.0)
    for z in (-0.6, 0.6):
        b.box((3.14, 0.12, 0.12), (0, back, z), STEEL_LIGHT, 0.0)
    post_y = back - 0.23
    b.box((0.28, 0.28, 3.56), (0, post_y, -0.12), STEEL, 0.0)  # from the barrier top to the top rim
    # foot plates 0.2 thick from 1.9 under the centre: 0.1 shows on the kit barrier (3.6), 0.2 on a 3.5 wall
    b.box((0.7, 0.6, 0.2), (0, post_y, -1.8), STEEL, 0.0)
    run, rise = 1.5, 2.3  # the stay: from the post at 0.5 over the centre back down to the barrier
    lean = math.atan2(run, rise)
    b.box((0.14, 0.14, math.hypot(run, rise)), (0, post_y - run / 2, 0.5 - rise / 2), STEEL_LIGHT, 0.0,
          rot=Matrix.Rotation(-lean, 4, "X"))
    b.box((0.5, 0.5, 0.2), (0, post_y - run, -1.8), STEEL, 0.0)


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


FLOOR = 12.0  # one storey: 3.36 m
BAY = 25.0
PARK_CONC = srgb(150, 148, 140)
PARK_DARK = srgb(52, 52, 54)
PARK_BACK = srgb(96, 98, 100)
TUBE_WHITE = srgb(232, 240, 255)
FLAT_WALL = srgb(150, 143, 128)  # CorridorConfig.FlatsWalls[1]
FLAT_SLAB = srgb(176, 172, 162)
FLAT_PANEL = srgb(92, 112, 108)
FRAME_DARK = srgb(38, 40, 44)
PANE = srgb(255, 214, 150)
UNIT_GREY = srgb(168, 170, 170)
UNIT_DARK = srgb(70, 74, 78)
ROOF_DARK = srgb(44, 44, 48)
BEACON = srgb(255, 40, 30)
BOARD = srgb(240, 240, 235)


def car_park_level(b):
    """One open parking deck. Stack them every 12 studs; the next one up closes the ceiling."""
    y0, y1 = -BAY / 2, BAY / 2
    # floor slab with a drip edge, and the solid spandrel cars park behind
    extrude(b, [(-0.25, -1.0), (6.5, -1.0), (6.5, 0.0), (-0.25, 0.0)], y0, y1, [PARK_DARK, PARK_DARK, PARK_DARK, PARK_CONC], default=PARK_CONC)
    extrude(b, [(-0.25, 0.0), (0.35, 0.0), (0.35, 3.5), (0.15, 3.7), (-0.25, 3.7)], y0, y1, [PARK_CONC, PARK_DARK, PARK_CONC, PARK_CONC, PARK_CONC], default=PARK_CONC)
    # rain streaks under the two drain spouts
    for y in (-6.0, 7.5):
        b.box((0.05, 0.9, 2.6), (-0.27, y, 1.4), STAIN, 0.0)
        tube(b, [(-0.2, y, 0.1), (-0.75, y, 0.0)], 0.12, STEEL, 4)
    # columns: half ones at the ends so neighbours close them, one in the middle
    for y, w in ((y0 + 0.45, 0.9), (0.0, 1.4), (y1 - 0.45, 0.9)):
        b.box((1.6, w, FLOOR - 1.0), (1.3, y, (FLOOR - 1.0) / 2), PARK_CONC, 0.0)
    # steel cable rail above the spandrel
    for z in (4.3, 4.9):
        tube(b, [(0.05, y0, z), (0.05, y1, z)], 0.05, GALV, 4)
    # the inside: back wall, ramp stripe and a ceiling beam, all set back
    b.poly([(6.5, y0, 0.0), (6.5, y1, 0.0), (6.5, y1, FLOOR - 1.0), (6.5, y0, FLOOR - 1.0)], PARK_BACK)
    b.box((0.06, BAY, 0.7), (6.46, 0, 3.0), KERB_EDGE, 0.0)
    b.box((1.0, BAY, 1.1), (3.6, 0, FLOOR - 1.55), PARK_DARK, 0.0)


def car_park_lens(b):
    """Ceiling light tubes of one deck."""
    for y in (-6.25, 6.25):
        b.box((0.3, 9.0, 0.14), (5.0, y, FLOOR - 1.15), TUBE_WHITE, 0.0)
        b.box((0.3, 9.0, 0.14), (2.4, y, FLOOR - 1.15), TUBE_WHITE, 0.0)


WINDOWS = ((-7.6, 6.6, 6.4, 3.0), (5.2, 4.2, 8.6, 0.6))  # y centre, width, height, sill


def balcony_bay(b):
    """One flat's front: wall with two recessed openings, balcony, railing, privacy fins, AC unit."""
    y0, y1 = -BAY / 2, BAY / 2
    depth = 3.4
    # wall, built round the openings so the glass can sit back in a reveal
    cuts = sorted(WINDOWS)
    edges = [y0]
    for yc, w, h, sill in cuts:
        edges += [yc - w / 2, yc + w / 2]
    edges.append(y1)
    for k in range(0, len(edges), 2):  # full-height piers between openings
        a, c = edges[k], edges[k + 1]
        b.poly([(0, a, 0), (0, c, 0), (0, c, FLOOR), (0, a, FLOOR)], FLAT_WALL)
    for yc, w, h, sill in cuts:
        a, c = yc - w / 2, yc + w / 2
        if sill > 0:
            b.poly([(0, a, 0), (0, c, 0), (0, c, sill), (0, a, sill)], FLAT_WALL)
        b.poly([(0, a, sill + h), (0, c, sill + h), (0, c, FLOOR), (0, a, FLOOR)], FLAT_WALL)
        # reveal: sides, head and sill, 0.5 deep
        r = 0.5
        b.poly([(0, a, sill), (r, a, sill), (r, a, sill + h), (0, a, sill + h)], FRAME_DARK)
        b.poly([(0, c, sill), (0, c, sill + h), (r, c, sill + h), (r, c, sill)], FRAME_DARK)
        b.poly([(0, a, sill + h), (r, a, sill + h), (r, c, sill + h), (0, c, sill + h)], FRAME_DARK)
        b.poly([(0, a, sill), (0, c, sill), (r, c, sill), (r, a, sill)], FLAT_SLAB)
        # frame bars in front of the glass
        b.box((0.12, 0.16, h), (r - 0.08, yc, sill + h / 2), FRAME_DARK, 0.0)
        b.box((0.12, w, 0.16), (r - 0.08, yc, sill + h * 0.62), FRAME_DARK, 0.0)
    # balcony slab with a drip edge, and the fins that divide one flat from the next
    extrude(b, [(-depth, 0.0), (0.0, 0.0), (0.0, 0.55), (-depth, 0.55)], y0, y1, [PARK_DARK, FLAT_SLAB, FLAT_SLAB, FLAT_SLAB], default=FLAT_SLAB)
    for y in (y0 + 0.2, y1 - 0.2):
        b.box((depth, 0.4, FLOOR - 0.55), (-depth / 2, y, 0.55 + (FLOOR - 0.55) / 2), FLAT_WALL, 0.0)
    # railing: posts, top rail, coloured infill panels with a gap under them
    x = -depth + 0.15
    for k in range(6):
        y = y0 + 0.6 + (BAY - 1.2) * k / 5
        b.box((0.14, 0.14, 3.3), (x, y, 0.55 + 1.65), FRAME_DARK, 0.0)
    b.box((0.2, BAY - 0.8, 0.16), (x, 0, 3.9), FRAME_DARK, 0.0)
    for k in range(5):
        y = y0 + 0.6 + (BAY - 1.2) * (k + 0.5) / 5
        b.box((0.06, (BAY - 1.2) / 5 - 0.35, 2.5), (x, y, 2.25), FLAT_PANEL, 0.0)
    # outdoor AC unit and its pipe up the wall
    b.box((1.1, 2.6, 1.9), (-0.75, 10.0, 0.55 + 0.95), UNIT_GREY, 0.05)
    b.cylinder(0.62, 0.06, (-1.32, 10.0, 1.55), "X", UNIT_DARK, 10)
    tube(b, [(-0.2, 11.2, 2.3), (-0.08, 11.2, 2.6), (-0.08, 11.2, FLOOR)], 0.08, UNIT_GREY, 4)


def balcony_bay_lens(b):
    """The glass of both openings. Neon for a lit flat, dark SmoothPlastic for one that is out."""
    for yc, w, h, sill in WINDOWS:
        a, c = yc - w / 2, yc + w / 2
        b.poly([(0.5, a, sill), (0.5, c, sill), (0.5, c, sill + h), (0.5, a, sill + h)], PANE)


def billboard(b):
    """Steel billboard: 40 x 14 face 14 studs up, faces -X. Origin on the roof or ground under its centre."""
    w, h, up = 40.0, 14.0, 14.0
    for y in (-11.0, 11.0):  # two box columns with base plates and a kicker brace each
        b.box((1.3, 1.3, up + h), (1.2, y, (up + h) / 2), STEEL, 0.0)
        b.box((3.0, 3.0, 0.3), (1.2, y, 0.15), STEEL, 0.0)
        member(b, (1.2, y, up * 0.55), (7.0, y, 0.2), 0.5, STEEL)
    for z in (up + 0.6, up + h / 2, up + h - 0.6):  # horizontal girts behind the face
        member(b, (0.45, -w / 2 + 0.4, z), (0.45, w / 2 - 0.4, z), 0.4, GALV)
    for k in range(9):  # vertical stringers
        y = -w / 2 + 0.6 + (w - 1.2) * k / 8
        member(b, (0.3, y, up), (0.3, y, up + h), 0.22, GALV)
    b.box((0.16, w, h), (0.02, 0, up + h / 2), FRAME_DARK, 0.0)  # backing sheet and trim
    # catwalk under the face with a rail
    b.box((2.6, w, 0.16), (-1.2, 0, up - 0.5), GALV, 0.0)
    for k in range(9):
        y = -w / 2 + 0.3 + (w - 0.6) * k / 8
        member(b, (-2.4, y, up - 0.5), (-2.4, y, up + 2.6), 0.12, GALV)
        member(b, (-0.1, y, up - 1.3), (-2.4, y, up - 0.5), 0.14, STEEL)
    tube(b, [(-2.4, -w / 2 + 0.3, up + 2.6), (-2.4, w / 2 - 0.3, up + 2.6)], 0.07, GALV, 4)
    tube(b, [(-2.4, -w / 2 + 0.3, up + 1.1), (-2.4, w / 2 - 0.3, up + 1.1)], 0.05, GALV, 4)
    # four lamp arms reaching out from the catwalk
    for k in range(4):
        y = -w / 2 + w * (k + 0.5) / 4
        tube(b, [(-2.4, y, up - 0.4), (-4.6, y, up - 0.1), (-5.6, y, up + 0.5)], 0.1, STEEL, 4)
        b.box((1.1, 1.6, 0.5), (-5.7, y, up + 0.75), STEEL, 0.06, rot=Matrix.Rotation(math.radians(35), 4, "Y"))


def billboard_lens(b):
    w, h, up = 40.0, 14.0, 14.0
    b.poly([(-0.07, -w / 2 + 0.5, up + 0.5), (-0.07, -w / 2 + 0.5, up + h - 0.5), (-0.07, w / 2 - 0.5, up + h - 0.5), (-0.07, w / 2 - 0.5, up + 0.5)], BOARD)


def tower_crown(b):
    """Top of a tower, 40 x 40: parapet, set-back plant room with louvres, coolers, lattice mast."""
    half = 20.0
    ring = [(half, -half), (half, half), (-half, half), (-half, -half)]
    inner = [(half - 0.9, -half + 0.9), (half - 0.9, half - 0.9), (-half + 0.9, half - 0.9), (-half + 0.9, -half + 0.9)]
    for k in range(4):  # parapet: outer face, coping, inner face
        a, c = ring[k], ring[(k + 1) % 4]
        ia, ic = inner[k], inner[(k + 1) % 4]
        b.poly([(a[0], a[1], 0), (c[0], c[1], 0), (c[0], c[1], 3.2), (a[0], a[1], 3.2)], CONC_DARK)
        b.poly([(a[0], a[1], 3.2), (c[0], c[1], 3.2), (ic[0], ic[1], 3.2), (ia[0], ia[1], 3.2)], CONC_TOP)
        b.poly([(ic[0], ic[1], 0.2), (ia[0], ia[1], 0.2), (ia[0], ia[1], 3.2), (ic[0], ic[1], 3.2)], CONC_DARK)
    b.poly([(x, y, 0.2) for x, y in inner], ROOF_DARK)
    # plant room, set back, with three louvre bands on each face
    b.box((24, 24, 9), (-2, 0, 4.7), CONC, 0.0)
    b.box((25, 25, 0.5), (-2, 0, 9.45), CONC_DARK, 0.0)
    for z in (3.0, 5.0, 7.0):
        b.box((24.3, 16, 0.9), (-2, 0, z), UNIT_DARK, 0.0)
        b.box((16, 24.3, 0.9), (-2, 0, z), UNIT_DARK, 0.0)
    # coolers with fan rings along one side
    for y in (-12.0, 0.0, 12.0):
        b.box((5.0, 7.0, 3.4), (14.0, y, 1.9), UNIT_GREY, 0.08)
        b.cylinder(1.9, 0.5, (14.0, y, 3.85), "Z", UNIT_DARK, 10)
    # lattice mast on the plant room
    base, top, r0, r1 = 9.7, 44.0, 1.6, 0.35
    legs = []
    for k in range(3):
        a = 2 * math.pi * k / 3
        legs.append(((-2 + r0 * math.cos(a), r0 * math.sin(a), base), (-2 + r1 * math.cos(a), r1 * math.sin(a), top)))
    for p0, p1 in legs:
        member(b, p0, p1, 0.22, STEEL_LIGHT)
    levels = 7
    for i in range(levels):
        t0, t1 = i / levels, (i + 1) / levels
        for k in range(3):
            a0, a1 = Vector(legs[k][0]).lerp(Vector(legs[k][1]), t0), Vector(legs[(k + 1) % 3][0]).lerp(Vector(legs[(k + 1) % 3][1]), t1)
            member(b, a0, a1, 0.1, STEEL_LIGHT)
            h0, h1 = Vector(legs[k][0]).lerp(Vector(legs[k][1]), t1), Vector(legs[(k + 1) % 3][0]).lerp(Vector(legs[(k + 1) % 3][1]), t1)
            member(b, h0, h1, 0.1, STEEL_LIGHT)
    tube(b, [(-2, 0, top), (-2, 0, top + 9)], 0.1, STEEL_LIGHT, 4)
    for k in range(2):  # dish antennas
        b.cylinder(1.3, 0.4, (-2 + 1.6 * (1 if k else -1), 0, 26 + 6 * k), "X", UNIT_GREY, 10, radius2=0.5)


def tower_crown_lens(b):
    """Red aviation beacons: one on the mast, one on each parapet corner."""
    b.box((0.9, 0.9, 1.1), (-2, 0, 44.6), BEACON, 0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((0.6, 0.6, 0.7), (sx * 19.5, sy * 19.5, 3.55), BEACON, 0.0)


def roof_plant(b):
    """Plant on a flat roof, about 26 x 18: two chillers, duct, water tank on legs, stair head."""
    for y in (-6.0, 1.5):
        b.box((9.0, 5.2, 4.0), (-6.0, y, 2.3), UNIT_GREY, 0.08)
        b.box((9.2, 5.4, 0.3), (-6.0, y, 0.15), UNIT_DARK, 0.0)
        for x in (-8.3, -3.7):
            b.cylinder(1.7, 0.45, (x, y, 4.5), "Z", UNIT_DARK, 10)
    b.box((2.2, 12.0, 1.8), (0.4, -2.2, 3.0), GALV, 0.0)  # duct across to the riser
    b.box((2.2, 2.2, 3.0), (0.4, -8.0, 1.5), GALV, 0.0)
    # water tank on a steel frame
    b.cylinder(3.2, 6.4, (8.0, -4.5, 6.4), "Z", UNIT_GREY, 12)
    b.cylinder(3.3, 0.3, (8.0, -4.5, 9.75), "Z", UNIT_DARK, 12, radius2=0.6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            member(b, (8.0 + sx * 2.3, -4.5 + sy * 2.3, 0), (8.0 + sx * 2.3, -4.5 + sy * 2.3, 3.2), 0.3, STEEL)
    member(b, (5.7, -6.8, 1.6), (10.3, -2.2, 1.6), 0.16, STEEL)
    member(b, (5.7, -2.2, 1.6), (10.3, -6.8, 1.6), 0.16, STEEL)
    tube(b, [(8.0, -1.3, 4.0), (8.0, 1.2, 4.0), (8.0, 1.2, 0.2)], 0.22, STEEL, 5)
    # stair head with a door and a lamp bracket
    b.box((7.0, 5.5, 8.0), (7.5, 6.0, 4.0), CONC, 0.0)
    b.box((7.4, 5.9, 0.4), (7.5, 6.0, 8.2), CONC_DARK, 0.0)
    b.box((0.12, 2.6, 6.2), (3.96, 6.0, 3.1), FRAME_DARK, 0.0)
    b.box((0.5, 0.9, 0.35), (3.8, 6.0, 6.9), STEEL, 0.0)


CLAD = srgb(40, 42, 47)
CLAD_DARK = srgb(24, 25, 29)
COPPER = srgb(150, 72, 46)
COPPER_DARK = srgb(96, 44, 30)
PLINTH_WHITE = srgb(226, 226, 220)
EDGE_YELLOW = srgb(232, 196, 40)
CLOTH = srgb(196, 26, 30)
CLOTH_DARK = srgb(150, 16, 22)
PAVER_A = srgb(150, 146, 136)
PAVER_B = srgb(126, 122, 114)
GLASS_PANE = srgb(190, 214, 226)
LIFT_RED = srgb(176, 30, 30)
SIGN_NAVY = srgb(18, 30, 62)


def yard_lamp(b):
    """Tall thin mast for the yard: 62 studs, a short cross arm, two flood heads aimed down and out."""
    b.box((2.4, 2.4, 0.3), (0, 0, 0.15), STEEL, 0.0)
    b.cylinder(0.75, 1.6, (0, 0, 1.1), "Z", STEEL, 8, radius2=0.62)
    b.cylinder(0.6, 60.0, (0, 0, 31.9), "Z", STEEL_LIGHT, 8, radius2=0.26)
    b.box((7.0, 0.3, 0.3), (0, 0, 61.6), STEEL, 0.0)
    for side in (-1, 1):
        rot = Matrix.Rotation(math.radians(side * 22), 4, "Y")
        b.box((2.6, 1.7, 0.5), (side * 3.4, 0, 61.3), STEEL, 0.06, rot=rot)
        member(b, (side * 1.6, 0, 61.6), (side * 2.6, 0, 61.45), 0.18, STEEL)


def yard_lamp_lens(b):
    for side in (-1, 1):
        rot = Matrix.Rotation(math.radians(side * 22), 4, "Y")
        off = Matrix.Rotation(math.radians(side * 22), 3, "Y") @ Vector((0, 0, -0.28))
        b.box((2.2, 1.4, 0.06), (side * 3.4 + off.x, 0, 61.3 + off.z), WHITE, 0.0, rot=rot)


def cladding(b):
    """Ribbed metal wall sheet: 25 wide, 12 high, ribs run up. Wall plane x = 0, street on -X."""
    y0, pitch, flat, depth = -BAY / 2, 1.25, 0.55, 0.3
    y = y0
    pts, cols = [(0.0, y)], []
    while y + pitch <= BAY / 2 + 1e-6:
        slope = (pitch - flat) / 4
        valley = pitch - flat - 2 * slope
        pts += [(0.0, y + valley), (-depth, y + valley + slope), (-depth, y + valley + slope + flat), (0.0, y + pitch)]
        cols += [CLAD_DARK, CLAD, CLAD, CLAD_DARK]
        y += pitch
    for k in range(len(pts) - 1):
        (xa, ya), (xb, yb) = pts[k], pts[k + 1]
        b.poly([(xa, ya, 0), (xa, ya, FLOOR), (xb, yb, FLOOR), (xb, yb, 0)], cols[k])
    b.box((0.36, BAY, 0.22), (-0.16, 0, 0.11), CLAD_DARK, 0.0)  # base flashing


def bay_portal(b):
    """Garage opening 40 wide and 22 high in a 44 x 24 frame: copper returns 7 deep, lintel, threshold."""
    half, jamb, high, deep = 20.0, 2.0, 22.0, 7.0
    for side in (-1, 1):
        y = side * (half + jamb / 2)
        b.box((0.5, jamb, 24.0), (-0.25, y, 12.0), COPPER_DARK, 0.0)  # face of the jamb
        # the return, ribbed like the cladding but copper
        for k in range(7):
            x = 0.25 + k * 1.0
            b.box((0.62, 0.34, high), (x + 0.2, side * half - side * 0.17, high / 2), COPPER if k % 2 == 0 else COPPER_DARK, 0.0)
        b.box((deep, 0.2, high), (deep / 2, side * half + side * 0.1 - side * 0.2, high / 2), COPPER_DARK, 0.0)
    b.box((0.5, 44.0, 2.0), (-0.25, 0, 23.0), COPPER_DARK, 0.0)  # lintel face
    b.box((deep, 40.0, 0.5), (deep / 2, 0, high + 0.25), CLAD_DARK, 0.0)  # soffit
    b.box((0.9, 40.0, 0.12), (0.2, 0, 0.06), EDGE_YELLOW, 0.0)  # threshold line
    for side in (-1, 1):  # corner guards
        b.box((0.5, 0.5, 4.0), (-0.3, side * (half - 0.25), 2.0), EDGE_YELLOW, 0.0)


def bay_portal_lens(b):
    b.box((0.5, 36.0, 0.14), (1.2, 0, 21.92), CREAM, 0.0)


def kerb_island(b):
    """Raised kerb with a paved top, 25 long and 6 wide; origin on the asphalt at its middle."""
    y0, y1 = -PIECE / 2, PIECE / 2
    prof = [(3.0, 0.0), (3.0, 0.5), (2.8, 0.7), (-2.8, 0.7), (-3.0, 0.5), (-3.0, 0.0)]
    extrude(b, prof, y0, y1, [KERB, KERB, KERB, KERB, KERB, KERB], default=KERB)
    rows, cols_n = 10, 2
    for i in range(rows):
        for j in range(cols_n):
            ya, yb = y0 + PIECE * i / rows, y0 + PIECE * (i + 1) / rows
            xa, xb = -2.8 + 5.6 * j / cols_n, -2.8 + 5.6 * (j + 1) / cols_n
            b.poly([(xa + 0.04, ya + 0.04, 0.71), (xb - 0.04, ya + 0.04, 0.71), (xb - 0.04, yb - 0.04, 0.71), (xa + 0.04, yb - 0.04, 0.71)], PAVER_A if (i + j) % 2 == 0 else PAVER_B)


def display_plinth(b):
    """Show platform for one car: 14 x 26, white deck, yellow edge, corner markers."""
    b.box((14.6, 26.6, 0.35), (0, 0, 0.175), EDGE_YELLOW, 0.0)
    b.box((14.0, 26.0, 0.5), (0, 0, 0.6), PLINTH_WHITE, 0.05)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cylinder(0.32, 0.5, (sx * 6.4, sy * 12.4, 1.1), "Z", STEEL, 8)
    # lectern with a slanted card at the front
    b.box((0.3, 0.3, 3.2), (0, -14.6, 1.6), STEEL, 0.0)
    b.box((2.6, 0.2, 1.6), (0, -14.7, 3.5), FRAME_DARK, 0.0, rot=Matrix.Rotation(math.radians(-25), 4, "X"))


def car_cover(b):
    """A cloth sheet draped over a saloon car: taut over roof and bonnet, hanging in folds to the ground."""
    length, half_w = 19.4, 3.75
    stations = 19
    def top(y):  # height of the car under the cloth along its length (nose at +Y)
        t = (y + length / 2) / length
        pts = [(0.0, 2.3), (0.06, 3.55), (0.20, 3.85), (0.34, 5.25), (0.60, 5.3), (0.74, 4.0), (0.94, 3.75), (1.0, 2.4)]
        for (ta, ha), (tb, hb) in zip(pts, pts[1:]):
            if ta <= t <= tb:
                u = (t - ta) / (tb - ta)
                u = u * u * (3 - 2 * u)
                return ha + (hb - ha) * u
        return 2.3
    def width(y):
        t = abs(y) / (length / 2)
        return half_w * (1 - 0.10 * t ** 3)
    rings = []
    ys = [-length / 2 - 0.9] + [-length / 2 + length * i / (stations - 1) for i in range(stations)] + [length / 2 + 0.9]
    for i, y in enumerate(ys):
        end = i == 0 or i == len(ys) - 1
        h, w = (0.9, half_w * 0.84) if end else (top(max(-length / 2, min(length / 2, y))), width(y))
        ring = []
        for sign in (-1, 1):
            side = []
            for k, (fx, fz) in enumerate([(0.0, 1.0), (0.42, 0.995), (0.78, 0.94), (0.98, 0.74), (1.03, 0.42)]):
                side.append((sign * w * fx, y, h * fz))
            fold = 0.34 + 0.26 * math.sin(i * 1.9 + (0.0 if sign > 0 else 1.3))
            side.append((sign * (w * 1.06 + fold), y + (0.5 * (-1 if i == 0 else 1) if end else 0.0), 0.04))
            ring.append(side)
        # order: left hem ... top ... right hem
        rings.append(list(reversed(ring[0])) + ring[1][1:])
    for a, c in zip(rings, rings[1:]):
        for k in range(len(a) - 1):
            shade = CLOTH if (k in (3, 4, 5, 6)) else CLOTH_DARK
            b.poly([a[k], a[k + 1], c[k + 1], c[k]], shade)
    # close both ends with a fan down to the ground
    for ring, sgn in ((rings[0], -1), (rings[-1], 1)):
        mid = (0.0, ring[0][1] + sgn * 0.5, 0.04)
        for k in range(len(ring) - 1):
            b.poly([ring[k], ring[k + 1], mid], CLOTH_DARK)


def storefront(b):
    """Showroom glazing: 25 wide, 16 high. Kerb, mullions, canopy and a fascia band for the sign."""
    y0, y1 = -BAY / 2, BAY / 2
    b.box((0.7, BAY, 0.7), (0.0, 0, 0.35), CLAD_DARK, 0.0)
    b.box((0.7, BAY, 3.0), (0.0, 0, 14.5), CLAD_DARK, 0.0)  # fascia
    b.box((0.76, BAY, 0.18), (0.0, 0, 13.0), STEEL_LIGHT, 0.0)
    for k in range(5):
        y = y0 + BAY * k / 4
        w = 0.5 if k in (0, 4) else 0.26
        b.box((0.4, w, 12.3), (0.0, y + (w / 2 if k == 0 else (-w / 2 if k == 4 else 0)), 6.85), FRAME_DARK, 0.0)
    b.box((0.3, BAY, 0.2), (0.0, 0, 8.6), FRAME_DARK, 0.0)  # transom
    # canopy with a downlight slot
    b.box((4.2, BAY, 0.45), (-2.3, 0, 13.3), CLAD, 0.0)
    b.box((0.5, BAY - 2.0, 0.08), (-2.6, 0, 13.04), CREAM, 0.0)
    for y in (y0 + 0.4, y1 - 0.4):
        member(b, (-0.2, y, 15.6), (-4.2, y, 13.5), 0.14, STEEL)


def storefront_lens(b):
    b.poly([(0.05, -BAY / 2 + 0.3, 0.7), (0.05, -BAY / 2 + 0.3, 13.0), (0.05, BAY / 2 - 0.3, 13.0), (0.05, BAY / 2 - 0.3, 0.7)], GLASS_PANE)


def two_post_lift(b):
    """Workshop lift: two posts 14 apart across the car, four swing arms; origin on the floor between them."""
    for side in (-1, 1):
        x = side * 7.0
        b.box((1.6, 2.0, 0.25), (x, 0, 0.125), STEEL, 0.0)
        b.box((1.0, 1.3, 13.0), (x, 0, 6.5), LIFT_RED, 0.0)
        b.box((0.5, 1.5, 12.0), (x - side * 0.55, 0, 6.6), STEEL, 0.0)
        for sy in (-1, 1):
            member(b, (x - side * 0.8, 0, 1.3), (x - side * 4.3, sy * 3.6, 1.3), 0.36, STEEL)
            b.cylinder(0.5, 0.3, (x - side * 4.3, sy * 3.6, 1.6), "Z", BLACK, 8)
    member(b, (-7.0, 0, 13.2), (7.0, 0, 13.2), 0.5, LIFT_RED)


def bollard(b):
    b.cylinder(0.55, 3.4, (0, 0, 1.7), "Z", STEEL_LIGHT, 10)
    b.cylinder(0.57, 0.7, (0, 0, 2.6), "Z", EDGE_YELLOW, 10)
    b.cylinder(0.8, 0.2, (0, 0, 0.1), "Z", STEEL, 10)


def gate_arch(b):
    """Entrance sign over the yard road: two pylons 90 apart (along Y), a truss beam and a sign band."""
    span, top = 90.0, 26.0
    for side in (-1, 1):
        y = side * span / 2
        b.box((3.4, 3.4, 0.5), (0, y, 0.25), CONC_DARK, 0.0)
        prism(b, [(1.2, y - 1.2), (1.2, y + 1.2), (-1.2, y + 1.2), (-1.2, y - 1.2)], 0.5, top + 3.0, CLAD)
        b.box((2.7, 2.7, 0.4), (0, y, top + 3.2), CLAD_DARK, 0.0)
        b.box((0.2, 1.0, 10.0), (-1.3, y, 10.0), EDGE_YELLOW, 0.0)
    for z in (top - 3.4, top + 1.4):
        for x in (-0.8, 0.8):
            member(b, (x, -span / 2, z), (x, span / 2, z), 0.3, STEEL)
    bays = 18
    for k in range(bays + 1):
        y = -span / 2 + span * k / bays
        member(b, (-0.8, y, top - 3.4), (-0.8, y, top + 1.4), 0.16, STEEL)
        member(b, (0.8, y, top - 3.4), (0.8, y, top + 1.4), 0.16, STEEL)
        if k < bays:
            yn = -span / 2 + span * (k + 1) / bays
            member(b, (-0.8, y, top - 3.4 if k % 2 == 0 else top + 1.4), (-0.8, yn, top + 1.4 if k % 2 == 0 else top - 3.4), 0.14, STEEL)
    b.box((0.3, 70.0, 5.6), (-1.15, 0, top - 1.0), SIGN_NAVY, 0.0)


def gate_arch_lens(b):
    b.poly([(-1.32, -34.5, 22.5), (-1.32, -34.5, 27.5), (-1.32, 34.5, 27.5), (-1.32, 34.5, 22.5)], SIGN_NAVY)


HAZARD = srgb(236, 190, 28)
HAZARD_BLACK = srgb(18, 18, 20)
SIGN_GREEN = srgb(8, 92, 58)
SIGN_BACK = srgb(96, 100, 104)
PHONE_ORANGE = srgb(228, 108, 22)
LED_BLACK = srgb(10, 10, 12)
RUBBER = srgb(16, 16, 18)


def crash_cushion(b):
    """Impact attenuator in front of a barrier end: six crushable bays between steel diaphragms, side
    fender panels that telescope, a striped nose. 24 long, nose at -Y, back plate at +Y."""
    length, bays = 24.0, 6
    y0 = -length / 2
    for k in range(bays + 1):
        y = y0 + 2.0 + (length - 2.6) * k / bays
        w = 2.2 + 0.9 * k / bays  # widens toward the barrier
        b.box((w, 0.16, 2.7), (0, y, 1.55), STEEL, 0.0)
        b.box((w + 0.5, 0.5, 0.2), (0, y, 0.1), STEEL, 0.0)  # skid shoe
    for k in range(bays):
        ya = y0 + 2.0 + (length - 2.6) * k / bays
        yb = y0 + 2.0 + (length - 2.6) * (k + 1) / bays
        wa, wb = 2.2 + 0.9 * k / bays, 2.2 + 0.9 * (k + 1) / bays
        mid = (ya + yb) / 2
        b.box(((wa + wb) / 2 - 0.5, yb - ya - 0.3, 2.0), (0, mid, 1.45), HAZARD_BLACK, 0.0)  # the cartridge
        for side in (-1, 1):  # overlapping fender panels with two ribs
            xa, xb = side * (wa / 2 + 0.08), side * (wb / 2 + 0.16)
            b.poly([(xa, ya - 0.5, 0.55), (xb, yb, 0.55), (xb, yb, 2.75), (xa, ya - 0.5, 2.75)], GALV)
            b.poly([(xb, yb, 0.55), (xa, ya - 0.5, 0.55), (xa, ya - 0.5, 2.75), (xb, yb, 2.75)], STEEL)
            for z in (1.15, 2.15):
                member(b, (xa + side * 0.07, ya - 0.5, z), (xb + side * 0.07, yb, z), 0.16, STEEL_LIGHT)
    # nose: a rounded cap in hazard stripes
    for i in range(5):
        a0, a1 = math.pi * i / 5, math.pi * (i + 1) / 5
        p0 = (-1.1 * math.cos(a0), y0 + 2.0 - 1.9 * math.sin(a0))
        p1 = (-1.1 * math.cos(a1), y0 + 2.0 - 1.9 * math.sin(a1))
        b.poly([(p0[0], p0[1], 0.45), (p1[0], p1[1], 0.45), (p1[0], p1[1], 2.85), (p0[0], p0[1], 2.85)], HAZARD if i % 2 == 0 else HAZARD_BLACK)
    b.poly([(-1.1 * math.cos(math.pi * i / 5), y0 + 2.0 - 1.9 * math.sin(math.pi * i / 5), 2.85) for i in range(6)], HAZARD)
    # anchor rail along the ground and the back plate bolted to the barrier
    b.box((0.5, length - 1.0, 0.22), (0, 0.3, 0.11), STEEL, 0.0)
    b.box((3.3, 0.3, 3.3), (0, length / 2 - 0.15, 1.65), STEEL, 0.0)


def barrier_end(b):
    """The F-shape barrier sloping down to nothing over 12.5 studs; the low end is at -Y."""
    prof = [(1.2, 0), (1.2, 0.28), (0.62, 1.15), (0.42, 3.5), (0.36, 3.6), (-0.36, 3.6), (-0.42, 3.5), (-0.62, 1.15), (-1.2, 0.28), (-1.2, 0)]
    y0, y1 = -6.25, 6.25
    low = [(x * (0.55 if abs(x) < 1.0 else 1.0), min(z, 0.3)) for x, z in prof]
    n = len(prof)
    cols = [CONC_DARK, CONC_DARK, CONC, CONC_TOP, CONC_TOP, CONC_TOP, CONC, CONC_DARK, CONC_DARK, CONC_DARK]
    for k in range(n):
        (xa, za), (xb, zb) = prof[k], prof[(k + 1) % n]
        (la, lza), (lb, lzb) = low[k], low[(k + 1) % n]
        b.poly([(la, y0, lza), (lb, y0, lzb), (xb, y1, zb), (xa, y1, za)], cols[k])
    b.poly([(x, y0, z) for x, z in reversed(low)], CONC_DARK)
    b.poly([(x, y1, z) for x, z in prof], CONC)
    for side in (-1, 1):  # hazard chevron plates on the high end
        b.box((0.06, 2.4, 1.4), (side * 0.5, 4.6, 2.5), HAZARD, 0.0)


def gore_sign(b):
    """Exit number sign for the gore: a 9 x 7 board on two posts, facing traffic coming from -Y."""
    for x in (-3.0, 3.0):
        b.box((0.34, 0.34, 12.5), (x, 0.25, 6.25), GALV, 0.0)
        b.box((1.0, 1.0, 0.2), (x, 0.25, 0.1), STEEL, 0.0)
    b.box((9.0, 0.22, 7.0), (0, 0, 9.0), SIGN_BACK, 0.0)
    for z in (6.6, 11.4):
        member(b, (-4.3, 0.16, z), (4.3, 0.16, z), 0.2, GALV)
    # object marker under it: a yellow panel with black bars
    b.box((2.2, 0.16, 4.4), (0, -0.05, 3.0), HAZARD, 0.0)
    for k in range(4):
        b.box((2.2, 0.03, 0.42), (0, -0.14, 1.3 + k * 1.1), HAZARD_BLACK, 0.0, rot=Matrix.Rotation(math.radians(38), 4, "Y"))


def gore_sign_lens(b):
    b.box((8.7, 0.03, 6.7), (0, -0.125, 9.0), SIGN_GREEN, 0.0)


def phone_box(b):
    """Emergency roadside phone: post, orange cabinet with a hood, sign blade on top. Faces -X."""
    b.box((0.9, 0.9, 0.2), (0.3, 0, 0.1), CONC_DARK, 0.0)
    b.box((0.36, 0.36, 9.2), (0.3, 0, 4.6), GALV, 0.0)
    b.box((1.1, 1.7, 2.6), (-0.3, 0, 4.9), PHONE_ORANGE, 0.08)
    b.box((1.5, 2.0, 0.16), (-0.45, 0, 6.3), PHONE_ORANGE, 0.0, rot=Matrix.Rotation(math.radians(12), 4, "Y"))
    b.box((0.08, 1.1, 1.5), (-0.87, 0, 4.9), LED_BLACK, 0.0)  # door recess
    b.box((0.1, 0.16, 0.5), (-0.92, 0.38, 4.8), STEEL_LIGHT, 0.0)  # handle
    b.box((0.12, 2.6, 2.6), (0.3, 0, 8.4), SIGN_BACK, 0.0)
    tube(b, [(0.1, -0.6, 3.6), (0.1, -0.6, 0.3)], 0.07, STEEL, 4)  # cable duct


def phone_box_lens(b):
    """The sign face (takes a SurfaceGui, face Left) and a small beacon on the hood."""
    b.box((0.03, 2.4, 2.4), (0.225, 0, 8.4), PHONE_ORANGE, 0.0)
    b.box((0.3, 0.3, 0.3), (-0.3, 0, 6.6), HAZARD, 0.0)


def lane_signal(b):
    """Variable speed sign head, one per lane: a 7 x 7 LED cabinet with a hood, hanging from the
    Gantry's lower chord. Origin at the chord (top of the hanger); the face looks toward -Y."""
    for x in (-2.2, 2.2):
        b.box((0.3, 0.3, 1.4), (x, 0, -0.7), GALV, 0.0)
    b.box((7.0, 1.3, 7.0), (0, 0, -4.9), LED_BLACK, 0.05)
    b.box((7.4, 1.6, 0.18), (0, -0.55, -1.32), STEEL, 0.0, rot=Matrix.Rotation(math.radians(-8), 4, "X"))  # hood
    for x in (-3.56, 3.56):
        b.box((0.1, 1.3, 6.6), (x, -0.5, -4.9), STEEL, 0.0)  # side visors
    b.box((6.0, 0.2, 0.6), (0, 0.7, -2.2), SIGN_BACK, 0.0)  # service door rail
    b.box((1.0, 0.5, 1.2), (2.4, 0.9, -5.2), SIGN_BACK, 0.0)  # junction box


def lane_signal_lens(b):
    b.box((6.6, 0.03, 6.6), (0, -0.665, -4.9), LED_BLACK, 0.0)


def expansion_joint(b):
    """Steel finger joint, 25 long and 1.7 wide, 0.06 proud of the surface. Turn it across the road."""
    y0, y1 = -PIECE / 2, PIECE / 2
    for side in (-1, 1):
        b.box((0.42, PIECE, 0.08), (side * 0.62, 0, 0.04), STEEL_LIGHT, 0.0)
        for k in range(25):  # fingers reaching into the gap, alternating sides
            y = y0 + 0.5 + k * 1.0
            if (k % 2 == 0) == (side > 0):
                b.box((0.62, 0.34, 0.07), (side * 0.2, y, 0.035), STEEL, 0.0)
        for k in range(5):  # anchor bolt heads
            b.box((0.14, 0.14, 0.04), (side * 0.68, y0 + 2.5 + k * 5.0, 0.1), STEEL, 0.0)
    b.box((0.9, PIECE, 0.02), (0, 0, 0.011), RUBBER, 0.0)


def drain_cover(b):
    """Kerb-side drain grate: a cast frame with nine bars; 3.2 x 1.6, set 0.04 above the surface."""
    b.box((3.2, 1.6, 0.04), (0, 0, 0.02), STEEL, 0.0)
    b.box((2.8, 1.2, 0.01), (0, 0, 0.046), RUBBER, 0.0)
    for k in range(9):
        b.box((0.16, 1.2, 0.05), (-1.2 + k * 0.3, 0, 0.055), STEEL_LIGHT, 0.0)
    b.box((2.8, 0.12, 0.05), (0, 0, 0.056), STEEL_LIGHT, 0.0)


HUT_WALL = srgb(196, 194, 186)
HUT_BASE = srgb(84, 86, 90)
HUT_TRIM = srgb(22, 34, 68)
HUT_ROOF = srgb(40, 42, 46)
LAMP_BLUE = srgb(60, 120, 255)


def sign_board(b):
    """Guide sign for the Gantry: 36 x 11, hung on the truss face. Origin at the truss's lower chord,
    face toward -Y. Z-bar stiffeners behind, four brackets, four lamp arms under the bottom edge."""
    w, h, face_y, zc = 36.0, 11.0, -1.35, 1.3
    b.box((w, 0.22, h), (0, face_y, zc), SIGN_BACK, 0.0)
    b.box((w + 0.5, 0.3, 0.3), (0, face_y, zc + h / 2 + 0.1), GALV, 0.0)  # top edge trim
    for k in range(5):
        z = zc - h / 2 + 1.0 + k * (h - 2.0) / 4
        b.box((w - 1.0, 0.35, 0.3), (0, face_y + 0.28, z), GALV, 0.0)
    for x in (-13.5, -4.5, 4.5, 13.5):
        b.box((0.3, 0.3, h - 0.6), (x, face_y + 0.5, zc), GALV, 0.0)
        member(b, (x, face_y + 0.5, 0.0), (x, -0.95, 0.0), 0.26, STEEL)
        member(b, (x, face_y + 0.5, 2.6), (x, -0.95, 2.6), 0.26, STEEL)
    for x in (-13.0, -4.3, 4.3, 13.0):
        tube(b, [(x, face_y - 0.1, zc - h / 2 - 0.2), (x, face_y - 2.6, zc - h / 2 - 0.9), (x, face_y - 3.4, zc - h / 2 - 0.5)], 0.11, STEEL, 4)
        b.box((1.6, 0.9, 0.42), (x, face_y - 3.5, zc - h / 2 - 0.3), STEEL, 0.0, rot=Matrix.Rotation(math.radians(-40), 4, "X"))


def sign_board_lens(b):
    b.box((35.4, 0.03, 10.4), (0, -1.475, 1.3), SIGN_GREEN, 0.0)


HUT_OPENINGS = ((-13.0, 8.0, 5.2, 3.6), (-3.0, 8.0, 5.2, 3.6), (8.2, 4.6, 8.6, 0.5), (15.4, 5.0, 5.2, 3.6))  # y, width, height, sill


def station_hut(b):
    """Patrol station: 40 wide (Y), 24 deep (+X), 12.4 to the roof edge. Front wall on x = 0 with three
    windows and a door in reveals, a canopy over the door, dark plinth, roof plant and a mast."""
    half, deep, high = 20.0, 24.0, 12.0
    cuts = sorted(HUT_OPENINGS)
    edges = [-half]
    for yc, w, h, sill in cuts:
        edges += [yc - w / 2, yc + w / 2]
    edges.append(half)
    for k in range(0, len(edges), 2):
        a, c = edges[k], edges[k + 1]
        b.poly([(0, a, 1.2), (0, c, 1.2), (0, c, high), (0, a, high)], HUT_WALL)
    r = 0.45
    for yc, w, h, sill in cuts:
        a, c = yc - w / 2, yc + w / 2
        if sill > 1.2:
            b.poly([(0, a, 1.2), (0, c, 1.2), (0, c, sill), (0, a, sill)], HUT_WALL)
        b.poly([(0, a, sill + h), (0, c, sill + h), (0, c, high), (0, a, high)], HUT_WALL)
        low = max(sill, 1.2)
        b.poly([(0, a, low), (r, a, low), (r, a, sill + h), (0, a, sill + h)], FRAME_DARK)
        b.poly([(0, c, low), (0, c, sill + h), (r, c, sill + h), (r, c, low)], FRAME_DARK)
        b.poly([(0, a, sill + h), (r, a, sill + h), (r, c, sill + h), (0, c, sill + h)], FRAME_DARK)
        b.poly([(0, a, low), (0, c, low), (r, c, low), (r, a, low)], HUT_BASE)
        bars = 2 if w > 6 else 1
        for i in range(1, bars + 1):
            b.box((0.12, 0.16, h), (r - 0.08, a + w * i / (bars + 1), sill + h / 2), FRAME_DARK, 0.0)
        b.box((0.16, w + 0.5, 0.2), (-0.06, yc, sill - 0.1 if sill > 1.2 else sill + h + 0.1), HUT_BASE, 0.0)
    # plinth, the other three walls, a navy band under the roof edge
    b.box((0.3, 40.3, 1.2), (-0.05, 0, 0.6), HUT_BASE, 0.0)
    b.poly([(deep, half, 0), (deep, -half, 0), (deep, -half, high), (deep, half, high)], HUT_WALL)
    for side in (-1, 1):
        b.poly([(0, side * half, 0), (deep, side * half, 0), (deep, side * half, high), (0, side * half, high)], HUT_WALL)
        b.box((deep, 0.24, 1.2), (deep / 2, side * (half + 0.02), 0.6), HUT_BASE, 0.0)
    b.box((0.2, 40.2, 1.3), (-0.06, 0, high - 0.75), HUT_TRIM, 0.0)
    # roof slab with an overhang at the front, parapet edge, plant and mast
    b.box((deep + 2.4, 41.6, 0.5), (deep / 2 - 0.6, 0, high + 0.25), HUT_ROOF, 0.0)
    b.box((deep + 2.6, 41.8, 0.3), (deep / 2 - 0.6, 0, high + 0.6), HUT_BASE, 0.0)
    b.box((4.6, 3.2, 2.4), (15.0, -9.0, high + 1.9), UNIT_GREY, 0.06)
    b.cylinder(1.1, 0.3, (15.0, -9.0, high + 3.2), "Z", UNIT_DARK, 10)
    tube(b, [(8.0, 12.0, high + 0.7), (8.0, 12.0, high + 9.5)], 0.14, STEEL_LIGHT, 5)
    b.cylinder(0.9, 0.3, (8.0, 11.3, high + 7.0), "Y", UNIT_GREY, 10, radius2=0.35)
    # canopy over the door on two tie rods, a step, a lamp bracket
    b.box((4.6, 7.4, 0.3), (-2.3, 8.2, 9.75), HUT_TRIM, 0.0)
    for y in (5.0, 11.4):
        member(b, (-0.1, y, 11.6), (-4.3, y, 9.9), 0.1, STEEL)
    b.box((3.0, 6.4, 0.4), (-1.5, 8.2, 0.2), HUT_BASE, 0.0)
    b.box((0.4, 0.3, 0.3), (-0.2, 11.6, 7.6), STEEL, 0.0)
    # bench and a notice case beside the door
    b.box((1.4, 6.0, 0.25), (-1.0, -8.0, 1.6), HUT_BASE, 0.0)
    for y in (-10.6, -5.4):
        b.box((1.2, 0.25, 1.5), (-1.0, y, 0.75), HUT_BASE, 0.0)
    b.box((0.2, 2.6, 3.4), (-0.1, 12.6, 5.6), FRAME_DARK, 0.0)


def station_hut_lens(b):
    """Window and door glass (lit rooms) and the blue lamp by the door."""
    for yc, w, h, sill in HUT_OPENINGS:
        low = max(sill, 1.2)
        b.box((0.03, w, sill + h - low), (0.44, yc, (low + sill + h) / 2), PANE, 0.0)
    b.box((0.5, 0.5, 0.7), (-0.55, 11.6, 7.6), LAMP_BLUE, 0.0)


def wheel_stop(b):
    """Concrete bay stop: 7 long, chamfered, two yellow bands, two pin heads."""
    prof = [(0.36, 0.0), (0.36, 0.34), (0.2, 0.56), (-0.2, 0.56), (-0.36, 0.34), (-0.36, 0.0)]
    extrude(b, prof, -3.5, 3.5, None, default=CONC)
    for y in (-2.1, 2.1):
        extrude(b, [(x * 1.03, z * 1.02 if z > 0 else z) for x, z in prof], y - 0.55, y + 0.55, None, caps=False, default=HAZARD)
        b.cylinder(0.11, 0.06, (0, y * 0.45, 0.59), "Z", STEEL, 6)


def flood_mast(b):
    """Low floodlight mast: 34 studs, a head frame with four lamps in a row aimed at -X and down."""
    b.box((2.6, 2.6, 0.35), (0, 0, 0.175), CONC_DARK, 0.0)
    b.cylinder(0.62, 1.4, (0, 0, 1.05), "Z", STEEL, 8, radius2=0.5)
    b.cylinder(0.48, 32.0, (0, 0, 17.7), "Z", STEEL_LIGHT, 8, radius2=0.26)
    b.box((1.0, 0.7, 1.6), (0.55, 0, 4.2), STEEL, 0.0)  # gear box
    for k in range(9):  # climbing pegs
        b.box((0.08, 0.9, 0.08), (0, 0, 7.0 + k * 2.6), STEEL, 0.0)
    b.box((0.3, 9.4, 0.3), (0, 0, 33.6), STEEL, 0.0)
    member(b, (0, 0, 32.4), (0, -3.6, 33.6), 0.16, STEEL)
    member(b, (0, 0, 32.4), (0, 3.6, 33.6), 0.16, STEEL)
    rot = Matrix.Rotation(math.radians(38), 4, "Y")
    for k in range(4):
        y = -3.6 + k * 2.4
        b.box((0.5, 1.9, 1.5), (-0.5, y, 33.1), STEEL, 0.0, rot=rot)
        b.box((0.25, 0.3, 0.6), (-0.05, y, 33.5), STEEL, 0.0)


def flood_mast_lens(b):
    rot = Matrix.Rotation(math.radians(38), 4, "Y")
    off = Matrix.Rotation(math.radians(38), 3, "Y") @ Vector((-0.27, 0, 0))
    for k in range(4):
        y = -3.6 + k * 2.4
        b.box((0.04, 1.6, 1.2), (-0.5 + off.x, y, 33.1 + off.z), WHITE, 0.0, rot=rot)


BOARD_FACE = srgb(15, 17, 25)
BOARD_ROW = srgb(23, 26, 37)
BOARD_LINE = srgb(58, 62, 78)
BOARD_GOLD = srgb(214, 168, 62)
BOARD_W, BOARD_H, BOARD_LIFT = 34.0, 20.0, 3.4  # panel width, height, clear height under it
BOARD_HEAD, BOARD_FOOT, BOARD_ROWS = 3.2, 2.2, 10  # header band, footer band, rows between them
HEDGE = srgb(38, 70, 40)
HEDGE_DARK = srgb(26, 50, 30)
SOIL = srgb(40, 32, 26)


def plate_x(b, outline, x0, x1, color):
    """A flat plate in the Y-Z plane, outline of (y, z) points, from x0 (the front, toward -X) to x1.
    Faces are wound by hand: loose faces keep the winding they are given."""
    seen = [(-y, z) for y, z in outline]  # from the front, right is -Y
    n = len(outline)
    area = sum(seen[k][0] * seen[(k + 1) % n][1] - seen[(k + 1) % n][0] * seen[k][1] for k in range(n))
    if area < 0:
        outline = list(reversed(outline))
    cy = sum(p[0] for p in outline) / n
    cz = sum(p[1] for p in outline) / n
    for k in range(n):
        (ya, za), (yb, zb) = outline[k], outline[(k + 1) % n]
        b.poly([(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)], color)
        b.poly([(x0, cy, cz), (x0, ya, za), (x0, yb, zb)], color)
        b.poly([(x1, cy, cz), (x1, yb, zb), (x1, ya, za)], color)


def board_rows():
    """(z low, z high) of each row on the leaderboard, first row at the top."""
    z1 = BOARD_LIFT + BOARD_H - 0.7 - BOARD_HEAD
    step = (BOARD_H - 1.4 - BOARD_HEAD - BOARD_FOOT) / BOARD_ROWS
    return [(z1 - (k + 1) * step, z1 - k * step) for k in range(BOARD_ROWS)]


def leader_board(b):
    """Standing leaderboard for the lobby: a 34 x 20 panel lifted 3.4 off the ground on two H-columns
    with raking struts behind. Front on -X (panel face at x = -0.5), wide along Y. Raised frame, header
    band, ten row plates with dividers (gold tabs on the first three), footer band, a hood with a light
    trough along the top and a shield crest. The game writes the text on a SurfaceGui over the face."""
    w, h, z0 = BOARD_W, BOARD_H, BOARD_LIFT
    top = z0 + h
    for side in (-1, 1):
        y = side * 13.0
        b.box((3.2, 3.2, 0.5), (0.6, y, 0.25), CONC_DARK, 0.0)
        b.box((1.8, 1.8, 0.12), (0.6, y, 0.56), STEEL, 0.0)
        for fx in (0.15, 1.05):  # H-column: two flanges and a web
            b.box((0.14, 1.1, top - 0.6), (fx, y, 0.6 + (top - 0.6) / 2), STEEL, 0.0)
        b.box((0.9, 0.12, top - 0.6), (0.6, y, 0.6 + (top - 0.6) / 2), STEEL, 0.0)
        for bx in (-0.1, 1.3):
            for by in (-0.6, 0.6):
                b.cylinder(0.09, 0.14, (bx, y + by, 0.69), "Z", GALV, 6)
        b.box((2.6, 2.6, 0.5), (8.4, y, 0.25), CONC_DARK, 0.0)  # strut footing
        member(b, (1.1, y, top - 5.0), (8.4, y, 0.5), 0.5, STEEL)
        member(b, (1.1, y, 7.0), (5.6, y, 7.0), 0.3, STEEL)
        b.box((0.5, 1.5, 0.5), (1.15, y, top - 5.0), STEEL, 0.0)
    member(b, (5.6, -13.0, 7.0), (5.6, 13.0, 7.0), 0.3, STEEL)  # tie between the struts
    member(b, (4.0, -13.0, top - 10.6), (4.0, 13.0, 3.9), 0.2, STEEL)  # cross brace
    for z in (z0 + 1.6, z0 + h / 2, top - 1.6):  # rails that carry the panel
        b.box((0.3, w - 1.0, 0.45), (0.15, 0, z), STEEL, 0.0)
    # panel and its raised frame
    b.box((0.5, w, h), (-0.25, 0, z0 + h / 2), BOARD_FACE, 0.0)
    for z in (z0 + 0.35, top - 0.35):
        b.box((0.3, w + 0.5, 0.7), (-0.6, 0, z), CLAD_DARK, 0.0)
    for side in (-1, 1):
        b.box((0.3, 0.7, h - 1.4), (-0.6, side * (w / 2 - 0.1), z0 + h / 2), CLAD_DARK, 0.0)
    half = w / 2 - 0.7
    head_z0 = top - 0.7 - BOARD_HEAD
    b.box((0.08, half * 2, BOARD_HEAD), (-0.54, 0, head_z0 + BOARD_HEAD / 2), SIGN_NAVY, 0.0)
    b.box((0.08, half * 2, BOARD_FOOT), (-0.54, 0, z0 + 0.7 + BOARD_FOOT / 2), SIGN_NAVY, 0.0)
    for k, (za, zb) in enumerate(board_rows()):
        if k % 2 == 0:
            b.box((0.04, half * 2, zb - za), (-0.52, 0, (za + zb) / 2), BOARD_ROW, 0.0)
        b.box((0.07, half * 2, 0.06), (-0.535, 0, za), BOARD_LINE, 0.0)
        if k < 3:  # rank tab at the left end (seen from the front, left is +Y)
            b.box((0.1, 0.5, zb - za - 0.3), (-0.55, half - 0.25, (za + zb) / 2), BOARD_GOLD, 0.0)
    b.box((0.07, 0.06, board_rows()[0][1] - board_rows()[-1][0]), (-0.535, half - 3.2, (board_rows()[0][1] + board_rows()[-1][0]) / 2), BOARD_LINE, 0.0)
    # hood with end cheeks, three brackets back to the frame
    b.box((2.4, w + 1.4, 0.3), (-1.3, 0, top + 0.35), CLAD_DARK, 0.0)
    b.box((0.3, w + 1.4, 0.7), (-2.4, 0, top + 0.05), CLAD_DARK, 0.0)
    for side in (-1, 1):
        b.box((2.4, 0.3, 0.8), (-1.3, side * (w / 2 + 0.55), top + 0.0), CLAD_DARK, 0.0)
    for y in (-13.0, 0.0, 13.0):
        member(b, (0.1, y, top + 1.5), (-2.2, y, top + 0.5), 0.16, STEEL)
        b.box((0.3, 0.3, 1.6), (0.1, y, top + 0.75), STEEL, 0.0)
    # shield crest on a mount
    cz = top + 3.6
    shield = [(0, cz + 2.7), (-2.4, cz + 2.0), (-2.4, cz - 0.1), (-1.9, cz - 1.4), (-1.0, cz - 2.3), (0, cz - 2.8),
              (1.0, cz - 2.3), (1.9, cz - 1.4), (2.4, cz - 0.1), (2.4, cz + 2.0)]
    plate_x(b, shield, -0.75, -0.35, BOARD_GOLD)
    plate_x(b, [(y * 0.8, cz + (z - cz) * 0.8) for y, z in shield], -0.83, -0.75, SIGN_NAVY)
    star = []
    for k in range(10):
        r = 1.15 if k % 2 == 0 else 0.48
        a = math.radians(90 + k * 36)
        star.append((r * math.cos(a), cz + 0.15 + r * math.sin(a)))
    plate_x(b, star, -0.9, -0.83, BOARD_GOLD)
    b.box((0.5, 1.8, 0.7), (-0.55, 0, top + 0.75), STEEL, 0.0)


def leader_board_lens(b):
    """The light trough under the hood and a gold line under the header."""
    top = BOARD_LIFT + BOARD_H
    b.box((1.5, BOARD_W - 0.4, 0.06), (-1.35, 0, top + 0.17), CREAM, 0.0)
    b.box((0.04, BOARD_W - 1.4, 0.14), (-0.6, 0, top - 0.7 - BOARD_HEAD), BOARD_GOLD, 0.0)


GATE_SPAN, GATE_TOP = 40.0, 19.0


def race_gate(b):
    """Start gate for a timed run: two tapered yellow posts 40 apart (along Y) with black bands, a truss
    beam, a sign panel with a raised yellow border, a clock housing on top and a row of five start lamps
    hanging under the beam. The road passes through along X; the front is -X."""
    span, top = GATE_SPAN, GATE_TOP
    for side in (-1, 1):
        y = side * span / 2
        b.box((4.2, 4.2, 0.6), (0, y, 0.3), CONC_DARK, 0.0)
        b.box((2.9, 2.9, 0.16), (0, y, 0.68), STEEL, 0.0)
        r0, r1, zt = 1.15, 0.8, top + 1.4
        lo = [(-r0, y - r0, 0.76), (r0, y - r0, 0.76), (r0, y + r0, 0.76), (-r0, y + r0, 0.76)]
        hi = [(-r1, y - r1, zt), (r1, y - r1, zt), (r1, y + r1, zt), (-r1, y + r1, zt)]
        for k in range(4):
            b.poly([lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]], HAZARD)
        b.box((r1 * 2 + 0.3, r1 * 2 + 0.3, 0.3), (0, y, zt + 0.15), HAZARD_BLACK, 0.0)
        for z in (1.6, 3.4, 5.2):  # black bands round the foot of the post
            r = r0 + (r1 - r0) * (z - 0.76) / (zt - 0.76) + 0.03
            b.box((r * 2, r * 2, 0.8), (0, y, z), HAZARD_BLACK, 0.0)
        b.box((0.14, 0.5, 9.6), (-1.0, y, 11.4), HAZARD_BLACK, 0.0)  # channel for the light strip
        b.box((0.8, 0.7, 1.0), (0, y - side * 1.35, 2.5), LED_BLACK, 0.0)  # timing sensor
        tube(b, [(0.9, y + side * 0.6, 0.8), (1.05, y + side * 0.6, 8.0), (0.95, y + side * 0.5, top - 3.0)], 0.1, STEEL, 5)
    for z in (top - 3.0, top):
        for x in (-0.7, 0.7):
            member(b, (x, -span / 2, z), (x, span / 2, z), 0.3, STEEL)
    bays = 10
    for k in range(bays + 1):
        y = -span / 2 + span * k / bays
        for x in (-0.7, 0.7):
            member(b, (x, y, top - 3.0), (x, y, top), 0.16, STEEL)
        member(b, (-0.7, y, top), (0.7, y, top), 0.14, STEEL)
        if k < bays:
            yn = -span / 2 + span * (k + 1) / bays
            up = k % 2 == 0
            member(b, (0.7, y, top - 3.0 if up else top), (0.7, yn, top if up else top - 3.0), 0.14, STEEL)
    # sign panel with a raised border
    b.box((0.3, 28.0, 3.6), (-1.0, 0, top - 1.5), LED_BLACK, 0.0)
    for z in (top - 3.2, top + 0.2):
        b.box((0.4, 28.4, 0.22), (-1.05, 0, z), HAZARD, 0.0)
    for side in (-1, 1):
        b.box((0.4, 0.22, 3.6), (-1.05, side * 14.1, top - 1.5), HAZARD, 0.0)
    # clock housing with a visor
    b.box((1.5, 11.0, 3.2), (0, 0, top + 1.95), CLAD_DARK, 0.0)
    b.box((0.1, 10.2, 2.5), (-0.78, 0, top + 1.95), LED_BLACK, 0.0)
    b.box((1.3, 11.4, 0.2), (-1.1, 0, top + 3.6), CLAD_DARK, 0.0)
    for side in (-1, 1):
        b.box((1.3, 0.2, 1.4), (-1.1, side * 5.6, top + 2.9), CLAD_DARK, 0.0)
    # start lamps: a housing on two hangers, five cowls
    b.box((0.9, 13.6, 2.3), (0, 0, top - 5.1), LED_BLACK, 0.0)
    for y in (-5.2, 5.2):
        member(b, (0, y, top - 3.0), (0, y, top - 4.0), 0.22, STEEL)
    for k in range(5):
        y = -5.2 + k * 2.6
        b.cylinder(0.9, 0.55, (-0.7, y, top - 5.1), "X", HAZARD_BLACK, 12, caps=False)
        b.box((0.7, 1.9, 0.1), (-0.85, y, top - 4.15), HAZARD_BLACK, 0.0)


def race_gate_lens(b):
    """Five red start lamps, a light strip up the front of each post, the two timing sensor eyes."""
    span, top = GATE_SPAN, GATE_TOP
    for k in range(5):
        b.cylinder(0.72, 0.06, (-0.5, -5.2 + k * 2.6, top - 5.1), "X", BEACON, 12)
    for side in (-1, 1):
        y = side * span / 2
        b.box((0.05, 0.26, 9.2), (-1.09, y, 11.4), HAZARD, 0.0)
        b.box((0.3, 0.05, 0.3), (0, y - side * 1.72, 2.5), BEACON, 0.0)


def planter(b):
    """Concrete planter for the lobby paving: 10 long (Y), 3.4 wide, 2.2 high, with a clipped hedge
    in four slightly different blocks."""
    prof = [(1.5, 0.0), (1.7, 2.0), (1.7, 2.2), (-1.7, 2.2), (-1.7, 2.0), (-1.5, 0.0)]
    extrude(b, prof, -5.0, 5.0, None, default=CONC)
    b.box((3.6, 10.2, 0.14), (0, 0, 2.13), CONC_TOP, 0.0)
    b.box((3.0, 9.6, 0.1), (0, 0, 2.25), SOIL, 0.0)
    ring = [(1.3, 0.0), (1.42, 1.4), (1.1, 2.25), (0.4, 2.65), (-0.4, 2.65), (-1.1, 2.25), (-1.42, 1.4), (-1.3, 0.0)]  # x, height over the soil
    stations = [(-4.75, 0.55, 0.7), (-4.4, 0.9, 0.92), (-3.0, 1.0, 1.0), (-1.6, 0.96, 0.93), (-0.2, 1.02, 1.04),
                (1.3, 0.97, 0.95), (2.9, 1.01, 1.0), (4.4, 0.9, 0.9), (4.75, 0.55, 0.7)]  # y, width scale, height scale
    rings = [[(x * sw, y, 2.3 + z * sh) for x, z in ring] for y, sw, sh in stations]
    for a, c in zip(rings, rings[1:]):
        for k in range(len(ring) - 1):
            b.poly([a[k], c[k], c[k + 1], a[k + 1]], HEDGE if 1 <= k <= 5 else HEDGE_DARK)
    b.poly(rings[0], HEDGE_DARK)
    b.poly(list(reversed(rings[-1])), HEDGE_DARK)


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
        ("ArrowBoardFrame", arrow_board_frame, "steel"),
        ("LightPole", light_pole, "steel"), ("LightPoleLens", light_pole_lens, "lens"), ("Gantry", gantry, "steel"),
        ("NoiseWall", noise_wall, "steel"), ("NoiseGlass", noise_glass, "glass"), ("Pier", pier, "concrete"),
        ("DeckSpan", deck_span, "concrete"), ("DeckPierCap", deck_pier_cap, "concrete"), ("DeckPierShaft", deck_pier_shaft, "concrete"),
        ("DeckPierBase", deck_pier_base, "concrete"), ("GuardRail", guard_rail, "steel"), ("TunnelWall", tunnel_wall, "concrete"),
        ("TunnelLamp", tunnel_lamp, "steel"), ("TunnelLampLens", tunnel_lamp_lens, "lens"), ("TunnelSign", tunnel_sign, "steel"),
        ("TunnelSignLens", tunnel_sign_lens, "lens"),
        ("CarParkLevel", car_park_level, "concrete"), ("CarParkLens", car_park_lens, "lens"),
        ("BalconyBay", balcony_bay, "concrete"), ("BalconyBayLens", balcony_bay_lens, "lens"),
        ("Billboard", billboard, "steel"), ("BillboardLens", billboard_lens, "lens"),
        ("TowerCrown", tower_crown, "concrete"), ("TowerCrownLens", tower_crown_lens, "lens"),
        ("RoofPlant", roof_plant, "steel"),
        ("YardLamp", yard_lamp, "steel"), ("YardLampLens", yard_lamp_lens, "lens"), ("Cladding", cladding, "steel"),
        ("BayPortal", bay_portal, "steel"), ("BayPortalLens", bay_portal_lens, "lens"), ("KerbIsland", kerb_island, "concrete"),
        ("DisplayPlinth", display_plinth, "concrete"), ("CarCover", car_cover, "concrete"), ("Storefront", storefront, "steel"),
        ("StorefrontLens", storefront_lens, "glass"), ("TwoPostLift", two_post_lift, "steel"), ("Bollard", bollard, "steel"),
        ("GateArch", gate_arch, "steel"), ("GateArchLens", gate_arch_lens, "lens"),
        ("CrashCushion", crash_cushion, "steel"), ("BarrierEnd", barrier_end, "concrete"), ("GoreSign", gore_sign, "steel"),
        ("GoreSignLens", gore_sign_lens, "lens"), ("PhoneBox", phone_box, "steel"), ("PhoneBoxLens", phone_box_lens, "lens"),
        ("LaneSignal", lane_signal, "steel"), ("LaneSignalLens", lane_signal_lens, "lens"), ("ExpansionJoint", expansion_joint, "steel"),
        ("DrainCover", drain_cover, "steel"),
        ("SignBoard", sign_board, "steel"), ("SignBoardLens", sign_board_lens, "lens"), ("StationHut", station_hut, "concrete"),
        ("StationHutLens", station_hut_lens, "lens"), ("WheelStop", wheel_stop, "concrete"), ("FloodMast", flood_mast, "steel"),
        ("FloodMastLens", flood_mast_lens, "lens"),
        ("LeaderBoard", leader_board, "steel"), ("LeaderBoardLens", leader_board_lens, "lens"),
        ("RaceGate", race_gate, "steel"), ("RaceGateLens", race_gate_lens, "lens"), ("Planter", planter, "concrete"),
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
