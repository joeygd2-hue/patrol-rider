"""`warden_srx`: widebody version of the `warden` (2020 to 2023): wide arches, own front bumper, bonnet with extractors, 20 x 11 wheels."""
import numpy as np
from warden_body import *
from warden_body import cage as body_cage, shape
from warden import CORNER, FRONT as SCAT, bonnet_scoop, rear, scoop
from kit import brake, cast_wheel, tyre

SLIM = dict(SLIM, Body=1.6, Trim=1.7, Interior=2.1, Body_hood=1.4, Body_door=1.05)
PHOTOS = 'warden'   # shared photos and cameras: X front left, W rear left
AXLES = {'F': (833, 361, 0), 'R': (833, 361, WB)}
FRONT = [list(r) for r in SCAT]
FRONT[5] = [(0, 540, -922), (240, 548, -908), (478, 563, -858), (712, 590, -768)]
CORNER = {**CORNER, 5: {-600: (858, 620), -490: (910, 640)}}
WIDE = 992   # half width at the lips of the arches
# side view (z, y): lips and outer edges of the arches
LIPS = (([(420, 120), (418, 250), (414, 340), (400, 448), (362, 553), (300, 630), (225, 694), (120, 740), (-15, 762), (-150, 744), (-245, 700), (-300, 652), (-349, 590), (-404, 476), (-430, 351), (-441, 230), (-445, 120)], 0),
        ([(2630, 120), (2630, 298), (2632, 397), (2636, 489), (2655, 560), (2690, 620), (2745, 680), (2822, 728), (2910, 756), (3000, 768), (3089, 768), (3166, 757), (3250, 730), (3340, 670), (3402, 604), (3482, 497), (3520, 385), (3532, 298), (3538, 120)], 3085))
EDGES = ([(585, 100), (575, 214), (555, 329), (520, 449), (474, 583), (405, 687), (316, 766), (232, 814), (118, 853), (27, 869), (-62, 872), (-180, 858), (-278, 815), (-342, 748), (-406, 688), (-449, 624), (-492, 521), (-512, 455), (-532, 243), (-536, 100)],
         [(2490, 100), (2508, 292), (2532, 451), (2582, 606), (2680, 746), (2842, 854), (3047, 905), (3180, 897), (3300, 870), (3410, 820), (3500, 752), (3560, 680), (3608, 595), (3642, 500), (3675, 400), (3700, 300), (3720, 200), (3730, 100)])
g = crop(215, 350, 4)
# photo outlines: X front left
MASK = [(262, 457.5), (280, 462.5), (300, 468), (320, 472.5), (340, 476), (360, 478.5), (380, 479.5), (402, 480), (430, 478.5), (452, 476.5), (480, 474.5), (502, 472.8), (525, 472.8), (537.5, 475.5), (550, 481), (559, 488), (565.5, 496), (558, 503.5), (545, 510.5), (525, 516.5), (505, 520.8), (480, 522), (440, 523), (402.5, 524), (396, 526.5), (389, 527), (383, 524.5), (377, 519.5), (370, 513.5), (361, 508), (340, 505.5), (315, 498.5), (290, 493), (277, 488), (262, 480.5)]
SLOT = [(262, 494), (277.5, 500), (300, 506), (320, 510), (336, 513), (343, 515.5), (346.5, 520), (346, 525), (343, 527.5), (335, 526), (320, 522.5), (300, 517), (280, 511), (262, 504)]
LOW = [(245, 541), (262, 548), (275, 554), (290, 560), (305, 567), (317.5, 571.5), (330, 575), (345, 577.5), (358, 579), (365, 582), (370, 588), (376, 597), (381, 607), (385, 618), (386.5, 628), (385, 636), (381, 639.5), (375, 639), (360, 636), (340, 630.5), (315, 621), (290, 611), (265, 595), (245, 575)]
MESH = [(245, 530), (400, 560), (395, 622), (386, 624.5), (375, 621.5), (355, 618.5), (335, 615), (315, 608), (300, 601), (287, 594), (275, 586), (262, 573), (245, 555)]
VENT = g([(735, 905), (760, 903), (900, 906), (1035, 914), (1068, 935), (1110, 1000), (1140, 1060), (1152, 1110), (1142, 1153), (1060, 1160), (930, 1153), (890, 1130), (820, 1050), (780, 990), (742, 925)])
GRID = g([(888, 1015), (1130, 1010), (1165, 1110), (1140, 1148), (980, 1140), (950, 1105)])
WING = g([(640, 842), (740, 795), (830, 775), (960, 762), (1130, 758), (1125, 800), (1062, 888), (980, 885), (820, 868)])


def cage(): return body_cage(front=FRONT, rows=CORNER, crease=[(2, 'F', 4, 3.0), (1, 'F', 4, 2.0), (3, 'F', 3, .8), (5, 'F', 4, 1.6)])


def arches(B):
    """Wide arches: a crisp step on the body, a sloping face, a crease and an upright band at the lip."""
    for edge, (lip, zc) in zip(EDGES, LIPS):
        o, l = ref(edge, 16), ref(lip, 16); a, ea, _, _ = B.take(B.region('side', o), B.zone((1, 0, 0), -.2, (640, 1200, 130, 960, zc - 700, zc + 760)), 22); a = refine(a, lambda m: np.zeros(len(m.V)), 24)
        def rise(V): p = V[:, [2, 1]]; d, e = np.maximum(-sd_poly(p, o), 0), np.maximum(sd_poly(p, l), 0); return d / (d + e + 1e-6)
        def push(m): V = m.V.copy(); V[:, 0] += step((V[:, 1] - 140) / 130) * (13 + np.maximum(WIDE - 13 - V[:, 0], 0) * (1 - (1 - np.minimum(rise(V) / .62, 1)) ** 1.35)); return Mesh(V, m.F)
        w = wall(push(a), ea, 15, direction=(-1, 0, 0)); B.put('Body', w); band, face, _, _ = cut(a, lambda m: 60 * (.62 - rise(m.V)), size=24); B.shell = join(B.shell, push(face), push(band))     # cut along the crease keeps it crisp


def front(B):
    """Lamps and mesh grille in one opening, slot under it, wide lower opening, side vents with a blade, dark splitter."""
    fz = B.zone((.3, 0, -1), .0, (-1, 960, 530, 830, -1000, -330)); a, _ = B.opening(B.region('X', ref(MASK, 3)), fz, 30, size=26, wall_color=GLOSS); lamp, mesh, _, em = cut(a.inset(4), B.region('B', ref(LAMP, 3)), size=26, where=B.zone(None, box=(330, 1000, 500, 900, -1000, -300))); headlamp(B, lamp); B.put('Trim', wall(mesh, em, 30), color=GLOSS)
    B.keep('Trim', shaded(comb(mesh.inset(14), 60, 5.5, 18, color=(20, 20, 22), where=lambda X: X[:, 0] < 560))); B.put('Trim', shaded(mesh.inset(44)), color=(4, 4, 5))
    a, _ = B.opening(B.region('X', ref(SLOT, 2)), B.zone((0, .3, -1), .0, (-1, 520, 540, 680, -1000, -760)), 55, size=18, wall_color=DARK); B.put('Trim', shaded(a.inset(54)), color=(4, 4, 5))
    a, _ = B.opening(B.region('X', ref(LOW, 3)), B.zone((0, 0, -1), .0, (-1, 620, 200, 470, -1000, -700)), 85, size=26, wall_color=GLOSS); net, sill, _, es = cut(a, B.region('X', ref(MESH, 3)), size=24); B.keep('Trim', comb(net.inset(40), 70, 6, 18, color=(26, 26, 28))); B.put('Trim', net.inset(66), color=(5, 5, 6)); B.put('Trim', sill.inset(20), wall(sill.inset(20), es, 40), color=GLOSS)
    side = B.zone((.3, 0, -1), -.3, (470, 940, 200, 640, -900, -480)); X = B.cam['X']; q = ref(WING, 4)
    def lid(V): p = X(V); d = np.maximum(-sd_poly(p, q), 0); y = np.interp(p[:, 0], [375, 440, 480], [560, 569, 572]) - p[:, 1]; return 34 * np.clip(y / 9, 0, 1) * step(d / 9) * step((p[:, 0] - 372) / 60) * step((484 - p[:, 0]) / 48)
    B.recess(B.region('X', q), side, lid, size=18, fine=12)
    a, _ = B.opening(B.region('X', ref(VENT, 2)), side, 75, size=18, wall_color=GLOSS); bar, rest, eb, _ = strip(a, X, g([(700, 992), (900, 996), (1130, 1000)]), 3.4, 16); bar = bar.inset(-2); B.put('Trim', bar, wall(bar, eb, 40), color=(74, 75, 80))
    net, wallp, _, _ = cut(rest, B.region('X', ref(GRID, 2)), size=16); B.put('Trim', wallp.inset(38), color=(16, 16, 18)); B.keep('Trim', comb(net.inset(34), 44, 5, 12, color=(28, 28, 30))); B.put('Trim', net.inset(52), color=(4, 4, 5))


def splitter(B, base):
    """Dark underside of the bumper and a thin blade standing out all round, its tip ahead of the wheel."""
    a, ea, _, _ = B.take(lambda m: m.V[:, 1] - np.interp(m.V[:, 0], [0, 480, 640, 900], [246, 240, 236, 214]), B.zone(None, box=(-1, 1000, 100, 300, -1100, -540)), 30); B.put('Trim', a, wall(a, ea, 6), color=(17, 17, 18))
    V = base.V[(base.V[:, 2] < -480) & (np.abs(base.V[:, 1] - 226) < 22) & (base.V[:, 0] > -1)]; w = np.arctan2(V[:, 0], -V[:, 2] - 300); t = np.linspace(0, np.arctan2(880, 255), 40); r = np.array([np.hypot(V[:, 0], V[:, 2] + 300)[np.argsort(np.abs(w - k))[:5]].mean() for k in t]); r = np.convolve(np.pad(r, 2, 'edge'), np.ones(5) / 5, 'valid')
    P = np.stack([np.sin(t) * r, -300 - np.cos(t) * r], 1); P[0, 0] = 0; n = np.stack([np.sin(t), -np.cos(t)], 1); n[0, 0] = 0; out = np.interp(P[:, 0], [0, 420, 560, 700, 860, 900], [28, 28, 42, 44, 36, 14]); y = np.interp(P[:, 0], [0, 420, 560, 900], [226, 224, 214, 208]); row = lambda k, h: np.stack([P[:, 0] + n[:, 0] * k, y + h, P[:, 1] + n[:, 1] * k], 1)
    B.put('Trim', grid(np.stack([row(-24, 13), row(out - 3, 6), row(out, 2), row(out, -7), row(-24, -13)], 1), hard=30, toward=(0, 220, -9000)), color=(22, 22, 24))


def skirts(B):
    """Blades on the sills that widen towards the wheels."""
    for z0, z1, out, top, low in ((1540, 2550, (912, 956), (258, 264), (250, 246)), (790, 485, (912, 956), (248, 232), (240, 216))):
        t = np.linspace(0, 1, 9); mix = lambda p, k=1: p[0] + (p[1] - p[0]) * t ** k; x, a, b, z = mix(out, 1.3), mix(top), mix(low), z0 + (z1 - z0) * t; q = np.full(9, 880.)
        B.put('Body', grid(np.stack([np.stack([u, v, z], 1) for u, v in ((q, a + 8), (x - 8, a + 1), (x, a - 6), (x - 3, b), (q, b - 6))], 1), hard=30, toward=(3000, 260, 1500)))


POCKET = [(495, -395), (512, -250), (530, -130), (556, 10), (585, 100), (640, 118), (690, 95), (700, 0), (686, -150), (645, -285), (575, -372)]   # x, z


def pocket(x, z):
    """Extractor beside the scoop: steep inner side with louvres, floor rising outwards."""
    d = -sd_poly(np.stack([x, z], -1).reshape(-1, 2), ref(POCKET, 14)).reshape(np.shape(x)); xi = np.interp(z, [-395, -250, -130, 10, 100], [495, 512, 530, 556, 585]); return 24 * step((x - xi) / 34) * np.clip(1.15 - (x - xi) / 160, 0, 1) * step(d / 26)


RIBS = [(-395, 495), (-250, 512), (-130, 530), (10, 556), (100, 585)]   # inner edge of the extractor: z, x


def louvre(B, m):
    """Dark slot with slats along the steep side of the extractor."""
    e = lambda z: np.interp(z, *np.array(RIBS, float).T); a, b, _, eb = cut(m, lambda q: np.maximum(np.abs(q.V[:, 0] - e(q.V[:, 2]) - 25) - 17, np.abs(q.V[:, 2] + 100) - 165), size=16); B.put('Trim', wall(b, eb, 14), color=DARK); B.put('Trim', a.inset(13), color=(5, 5, 6)); C = a.centers()
    for z in np.linspace(-252, 52, 13):
        X = e(z) + np.array([6., 25, 44]); y = np.array([a.V[np.argmin(np.hypot(a.V[:, 0] - x, a.V[:, 2] - z)), 1] for x in X]); f = lambda dz, dy: np.stack([X, y + dy, 0 * X + z + dz], 1); B.put('Trim', grid(np.stack([f(8, -11), f(-7, -1.5), f(-9, -3)], 0), hard=30, toward=(600, 9000, 0)), color=(34, 34, 36))
    return b


INSERT = [(-20, 334), (258, 334), (276, 431), (-20, 431)], [(-20, 357), (236, 357), (249, 416), (-20, 416)]   # x, y


def diffuser(B):
    """Framed insert in the middle of the valance."""
    def f(m):
        a, b, _, eb = cut(m, B.region('rear', INSERT[0]), size=20); a = press(a, lambda V: 0 * V[:, 0] - 11); hole, frame, _, ef = cut(a, B.region('rear', INSERT[1]), size=20); B.put('Trim', wall(b, eb, -11), wall(frame, ef, 30), color=(30, 30, 32)); B.put('Trim', hole.inset(30), color=(12, 12, 13)); B.put('Trim', frame, color=(44, 45, 48)); return b
    return f


def build(levels=2):
    B = start(cage(), levels); base = B.shell.copy()
    arches(B); sides(B, arches=LIPS); glassy = screens(B); rear_lamps(B); front(B); splitter(B, base); skirts(B); rear(B, diffuser(B)); bonnet_scoop(B, lambda x, z, fade: scoop(x, z, fade) + pocket(x, z) * fade(x, z), lambda m: louvre(B, m)); shut_lines(B); mirrors(B); details(B)
    furnish(B, base, glassy, ((0, 484, -930), 5), rear_plate(B, 601), (531, 316, 4084)); B.wheels = wheels() if levels > 1 else {}; return B


def wheels():
    """Five pairs of parallel spokes with bright edges, deep dish, wide tyres."""
    sy = lambda c, P: [(r, c - t) for r, t in P[::-1]] + [(r, c + t) for r, t in P if t]
    W = [sy(180, [(.24, 0), (.245, 6), (.27, 11.5), (.34, 17), (.5, 20.6), (.7, 21.8), (.85, 23.6), (.955, 24.6), (.957, 10)]) + [(.957, 180)], sy(0, [(.33, 0), (.335, 6), (.36, 9.8), (.5, 10.6), (.7, 10.0), (.82, 8.6), (.87, 7), (.885, 4)]) + [(.89, 0)]]
    ri, cap = cast_wheel(280, 285, W, 5, profile=[(1, 7), (.93, 14), (.62, 58), (.38, 90), (.2, 98), (.01, 98)], lug=.175, cap=.115, bevel=(.013, 5), bright=(222, 224, 230), thick=46, turn=14); ty = tyre(361, 305, 280); d, c = brake(280, color=(150, 22, 20), inset=140); s = 305 / 2; m = lambda x: x.moved((s, 0, 0)); return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}
