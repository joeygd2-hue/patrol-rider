"""Large traffic vehicles: python big.py <van | boxtruck | bus | semi> [--cache file.pkl]

No police car to start from here, so these are built from their outlines (solid.py) and published sizes, straight in the light
version for traffic: closed windows, no cabin. Writes src/shared/CarMeshes/civ_<body>, like civ.py. Millimetres; x right, y up,
z to the rear, origin on the ground under the front axle; the right half is modelled.
"""
import argparse, pickle, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from civ import MM, crush, relight, seen, write
from kit import AXES, Builder, rgb
from solid import both, either, front, nets, side, sym, top
from surf import Mesh, box, cut, facet, join, rounded, wall

BLACK, DARK, GREY, SILVER, WHITE = (24, 25, 27), (12, 12, 13), (62, 64, 68), (176, 180, 186), (228, 230, 232)
AMBER, RED = (222, 120, 24), (170, 18, 18)
ERROR = {'Body': 8.0, 'Trim': 20.0, 'Glass': 3.0}; COARSE = {'semi': 3.0}   # the semi has ten wheels and a trailer to pay for


class Big(Builder):
    """The kit's builder with the few steps these bodies need."""
    def paint(self, view, poly, zone, color, depth=0.0, part='Trim', size=60, wall_color=DARK):
        """Takes an outline out of the body and gives it another colour; depth > 0 sets it back behind a step, < 0 lifts it."""
        a, ea, b, eb = self.take(self.region(view, poly), zone, size)
        if not len(a): raise SystemExit(f'nothing cut: {part} {poly[0]}')
        if depth > 0: self.put('Trim', wall(b, eb, depth), color=wall_color)
        if depth < 0: self.put(part, wall(a.inset(depth), ea, -depth), color=color)
        self.put(part, a.inset(depth) if depth else a, color=color if part == 'Trim' else None); return a

    def glass(self, view, poly, zone, depth=9.0, frame=0.0, size=60):
        if frame: self.paint(view, grow(poly, frame), zone, BLACK, 0, size=size); self.shell_glass(view, poly, zone, depth, size); return
        self.paint(view, poly, zone, None, depth, 'Glass', size)

    def shell_glass(self, view, poly, zone, depth, size):
        """Glass cut out of the black frame that was painted last."""
        frame = self.parts['Trim'].pop(); a, b, ea, eb = cut(frame, self.region(view, poly), size=size, where=zone); self.parts['Trim'].append(b); a.C = None
        self.put('Trim', wall(b, eb, depth), color=DARK); self.put('Glass', a.inset(depth))

    def gap(self, view, pts, zone, width=9.0, depth=10.0): self.seam(view, pts, width, zone, depth, size=80)

    def arch(self, z, r, y, depth=330, flat=None, lip=None):
        """Round wheel opening with its housing."""
        a = np.radians(np.linspace(-25, 205, 24)); P = np.stack([z + r * np.cos(a), y + r * np.sin(a)], 1); P = np.concatenate([P, [(P[-1, 0], -300), (P[0, 0], -300)]]); zone = self.zone((1, 0, 0), .3, (500, 3000, -100, y + r + 60, z - r - 80, z + r + 80))
        if lip: self.paint('side', np.concatenate([[(z + r * np.cos(t) * k, y + r * np.sin(t) * k) for t in a] for k in (1 + lip / r,)] + [[(P[-2, 0] - lip, -300), (P[-1, 0] + lip, -300)]]), zone, BLACK)
        target = self.parts['Trim'].pop() if lip else None
        if lip:
                _, b, _, eb = cut(target, self.region('side', P), size=40, where=zone); self.parts['Trim'].append(b); self.put('Trim', wall(b, eb, depth, direction=(-1, 0, 0)), color=DARK)
        else: self.opening(self.region('side', P), zone, depth, size=40, direction=(-1, 0, 0))

    def lamp(self, name, view, poly, zone, depth=0.0, size=40):
        """A lamp on the right and its twin on the left."""
        a = self.paint(view, poly, zone, None, depth, name + 'R', size); self.parts[name + 'L'] = [m.mirrored() for m in self.parts[name + 'R']]; return a

    def bar(self, size, at, color, bevel=0.0, part='Trim'): self.put(part, box(size, at, bevel), color=color)

    def both_sides(self, *meshes, color): self.put('Trim', *meshes, color=color)

    def plate(self, name, y, z, turn):
        w, h = 152, 76; V = np.array([(-w, y - h, z), (w, y - h, z), (w, y + h, z), (-w, y + h, z)], float); F = [(0, 1, 2), (0, 2, 3)] if turn > 0 else [(0, 2, 1), (0, 3, 2)]; self.whole[name] = Mesh(V, F, np.tile((0, 0, float(turn)), (4, 1)))


def grow(poly, by):
    """Outline moved out by `by` (corner by corner, along the middle of its two edges)."""
    P = np.asarray(poly, float); a = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]); e = np.roll(P, -1, 0) - P; n = np.stack([e[:, 1], -e[:, 0]], 1) * np.sign(a); n /= np.linalg.norm(n, axis=1)[:, None]; m = n + np.roll(n, 1, 0); m /= np.maximum((m * n).sum(1), .35)[:, None]; return P + m * by


def disc_wheel(rim, tyre, width, deep, holes=10, hub=110, out=60, n=30):
    """Commercial wheel: steel or aluminium disc with hand holes. deep: how far the disc lies inside, out: how far the hub stands out of it."""
    w = width / 2; R = [(rim - 6, w - 6), (rim - 26, w - 12), (rim - 38, w - 30), (rim * .70, w - deep - 10), (rim * .52, w - deep), (hub + 6, w - deep + 4), (hub, w - deep + out), (hub * .55, w - deep + out * 1.15), (1, w - deep + out * 1.15)]
    prof = np.array(R); t = np.arange(n) * 2 * np.pi / n; V = np.stack([np.repeat(prof[:, 1], n), np.outer(prof[:, 0], np.cos(t)).ravel(), np.outer(prof[:, 0], np.sin(t)).ravel()], 1); F = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n) for i in range(len(prof) - 1) for j in range(n)] + [(i * n + j, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(prof) - 1) for j in range(n)]
    m = Mesh(V, F); fn = np.cross(V[m.F[:, 1]] - V[m.F[:, 0]], V[m.F[:, 2]] - V[m.F[:, 0]]); m = facet(m if fn[:, 0].sum() > 0 else m.flipped(), 32); dark = []
    for k in range(holes):
        a = 2 * np.pi * k / holes; q = rim * .61; x = w - deep + 1; r = rim * .075; c = np.array([x, q * np.cos(a), q * np.sin(a)]); u, v = np.array([0, np.cos(a), np.sin(a)]), np.array([0, -np.sin(a), np.cos(a)]); s = np.linspace(0, 2 * np.pi, 9)[:-1]
        P = np.array([c + (u * np.cos(b) + v * np.sin(b)) * r + (4, 0, 0) for b in s]); f = [(0, i, i + 1) for i in range(1, 7)]; h = Mesh(P, f); dark.append(h if h.N[0, 0] > 0 else h.flipped())
    r = tyre; prof = np.array([(-w * .9, r - 30), (-w * .84, r), (w * .84, r), (w * .97, r - 22), (w, r - 60), (w * .96, rim + 16), (w - 8, rim - 8)]); t = np.arange(n) * 2 * np.pi / n; V = np.stack([np.repeat(prof[:, 0], n), np.outer(prof[:, 1], np.cos(t)).ravel(), np.outer(prof[:, 1], np.sin(t)).ravel()], 1); F = []
    for i in range(len(prof) - 1):
        for j in range(n): p, q = i * n + j, i * n + (j + 1) % n; F += [(p, p + n, q), (q, p + n, q + n)]
    T = Mesh(V, F); fn = np.cross(V[T.F[:, 1]] - V[T.F[:, 0]], V[T.F[:, 2]] - V[T.F[:, 0]]); T = facet(T if (fn * (T.centers() * (0, 1, 1))).sum() > 0 else T.flipped(), 50).color(rgb((26, 26, 28))); T = join(T, *[d.color(rgb((10, 10, 11))) for d in dark]); return m, T


def van(left):
    """Low cargo van: 5585 long, 2059 wide, 2120 high, wheelbase 3300, front overhang 1023."""
    low = side(rounded([(-955, 215), (-1005, 300), (-1023, 470), (-1018, 660), (-985, 830), (-925, 985), (-800, 1078), (-330, 1262), (-60, 1330), (900, 1400), (4552, 1400), (4562, 1200), (4562, 380), (4520, 300), (3900, 290), (900, 270)], [30, 50, 60, 80, 60, 70, 120, 200, 90, 1, 1, 10, 40, 30, 10, 10]))
    plan = top([(0, -1024), (380, -1008), (640, -950), (800, -850), (895, -690), (955, -450), (1000, -120), (1024, 300), (1030, 900), (1030, 4100), (1018, 4430), (985, 4562), (0, 4563)])
    cross = front([(0, 210), (930, 230), (985, 330), (1012, 560), (1030, 860), (1028, 1120), (1000, 1420), (905, 1960), (868, 2050), (760, 2100), (400, 2122), (0, 2128)])
    ws = lambda y: np.interp(y, [1200, 1300, 1700, 1960, 2050, 2110, 2130], [-420, -290, 130, 412, 560, 850, 1500])
    up = both(35, side([(-900, 1150), (-900, 2600), (4490, 2600), (4500, 2060), (4540, 1900), (4562, 1300), (4562, 1150)]), top([(0, 0), (420, 22), (700, 80), (850, 170), (930, 300), (1040, 620), (1040, 6000), (0, 6000)], ws), cross, side([(-900, 1100), (4600, 1100), (4600, 1900), (4470, 2098), (3000, 2122), (1500, 2122), (800, 2100), (-900, 2060)]))
    B = Big(nets(either(45, both(55, low, plan, cross), up), (0, 150, -1100), (1100, 2200, 4650), 34)); Z = B.zone
    F, S, R = (0, .2, -1), (1, 0, 0), (0, 0, 1)
    B.arch(0, 418, 356, lip=34); B.arch(3300, 418, 356, lip=34)
    # front: windscreen, grille, bumper, lamps
    B.glass('front', rounded(sym([(0, 1345), (640, 1350), (842, 1385), (812, 1700), (752, 1985), (400, 2022), (0, 2030)]), 40), Z((0, .5, -1), .25, (-1, 1100, 1290, 2100, -500, 900)), 8, frame=26)
    B.paint('front', rounded(sym([(0, 655), (455, 672), (545, 965), (500, 1000), (0, 1010)]), 25), Z(F, .3, (-1, 700, 600, 1050, -1100, -700)), DARK, 40, wall_color=BLACK)
    for y, h, w in ((735, 26, 470), (822, 26, 500), (908, 26, 525)): B.bar((w, h, 22), (w / 2, y, -1000 + (y - 700) * .16), GREY if y != 822 else SILVER, 5)
    B.paint('front', sym([(0, 200), (1100, 200), (1100, 545), (700, 575), (560, 610), (0, 610)]), Z(None, box=(-1, 1100, 100, 700, -1100, -420)), BLACK); bumper = B.parts['Trim'].pop(); hole, bumper, _, e = cut(bumper, B.region('front', rounded(sym([(0, 330), (560, 335), (640, 480), (0, 490)]), 20)), size=50, where=Z(F, .3))
    B.put('Trim', bumper); B.put('Trim', wall(bumper, e, 35), hole.inset(35), color=DARK); B.bar((560, 14, 16), (280, 385, -1002), GREY); B.bar((590, 14, 16), (295, 435, -1002), GREY)
    head = [(568, 700), (770, 690), (905, 760), (948, 930), (935, 1130), (880, 1140), (760, 1010), (610, 960)]
    B.paint('front', rounded(head, 20), Z((.5, .1, -1), .1, (500, 1100, 640, 1200, -1100, -200)), (120, 124, 130), 10); lamp = B.parts['Trim'][-1]
    for name, poly in (('Head', [(610, 735), (775, 725), (795, 905), (640, 890)]), ('IndicatorF', [(815, 760), (905, 800), (928, 1010), (850, 950)])):
        a, lamp, _, _ = cut(lamp, B.region('front', rounded(poly, 15)), size=40); a.C = None; a = a.inset(-3); B.put(name + 'R', a); B.put(name + 'L', a.mirrored())
    B.parts['Trim'][-1] = lamp
    # sides: windows, doors, rail, moulding
    belt = [(60, 1290), (-95, 1378), (330, 1788), (430, 1838), (1015, 1848), (1030, 1268), (330, 1262)]
    B.glass('side', rounded(belt, 40), Z(S, .3, (700, 1100, 1200, 1950, -300, 1100)), 7, frame=20)
    B.gap('side', [(-20, 480), (-60, 900), (-120, 1330)], Z(S, .3)); B.gap('side', [(1075, 330), (1075, 1905), (600, 1905)], Z(S, .3)); B.gap('side', [(-20, 480), (300, 330), (1075, 330)], Z(S, .3))
    if not left: B.gap('side', [(1160, 335), (1160, 1935), (2420, 1935), (2420, 335), (1160, 335)], Z(S, .3)); B.gap('side', [(2420, 1180), (4300, 1180)], Z(S, .3), 22, 14)
    else: B.gap('side', [(2700, 330), (2700, 1960)], Z(S, .3), 6)
    B.paint('side', [(520, 545), (2780, 545), (2780, 640), (520, 640)], Z(S, .5, (900, 1100, 500, 700, 440, 2860)), BLACK, -14); B.paint('side', [(3830, 545), (4480, 545), (4480, 640), (3830, 640)], Z(S, .5, (900, 1100, 500, 700, 3780, 4520)), BLACK, -14)
    for z, y in ((930, 1090),) if left else ((930, 1090), (1290, 1090)): B.bar((26, 44, 190), (1036, y, z), BLACK, 8)
    for x, y, z in ((1130, 1410, 120),): B.put('Trim', box((190, 330, 120), (x, y, z), 40), box((150, 60, 70), (1010, 1330, 110), 15), color=BLACK)
    B.put('Trim', box((160, 290, 6), (1130, 1412, 184), 2), color=(150, 160, 172))
    # rear: doors with windows, lamps, bumper
    B.glass('rear', rounded([(70, 1330), (800, 1330), (760, 1880), (70, 1890)], 50), Z(R, .5, (0, 1000, 1200, 2000, 4400, 4700)), 7, frame=20)
    B.gap('rear', [(0, 420), (0, 2010)], Z(R, .4), 14); B.gap('rear', [(-5, 1990), (800, 1985), (895, 1500), (905, 430)], Z(R, .3))
    a = [(918, 850), (1010, 850), (1000, 1420), (915, 1430)]
    for name, y0, y1 in (('Brake', 1190, 1420), ('IndicatorR', 1060, 1190), ('Reverse', 960, 1060), ('Tail', 800, 960)): B.lamp(name, 'rear', [(918, y0), (1060, y0), (1060, y1), (918, y1)], Z(None, box=(880, 1100, 700, 1500, 4380, 4600)), 0)
    B.paint('rear', [(-9, 200), (1100, 200), (1100, 455), (-9, 455)], Z(None, box=(-1, 1100, 100, 520, 4330, 4650)), BLACK, -30); B.bar((60, 200, 40), (90, 1080, 4568), BLACK, 8)
    B.bar((820, 520, 4300), (410, 560, 1900), DARK); B.plate('PlateRear', 700, 4568, 1); B.plate('PlateFront', 500, -1045, -1)
    w, t = disc_wheel(203, 356, 235, 34, 16, 62, 14); return B, {'Wheel': (w, t)}, dict(F=(866, 356, 0), R=(866, 356, 3300)), None


def boxtruck(left):
    """Cab-over truck with an 18-foot box: 7280 long, box 2438 wide, 3350 high, wheelbase 4475."""
    lean = lambda y: np.interp(y, [400, 560, 1000, 1200, 1330, 2060, 2180, 2262, 2275], [20, 0, 0, 22, 55, 300, 390, 600, 900])
    cab = both(45, top([(0, -1110), (450, -1098), (760, -1055), (920, -975), (995, -850), (1028, -640), (1030, 0), (1030, 2000), (0, 2000)], lean), front([(0, 400), (950, 410), (1005, 480), (1028, 850), (1030, 1250), (990, 1700), (915, 2130), (850, 2215), (500, 2255), (0, 2266)]),
               side(rounded([(-1300, 300), (-1300, 2600), (100, 2290), (500, 2215), (560, 2120), (610, 1200), (610, 640), (430, 640), (430, 380)], [1, 1, 200, 60, 60, 20, 20, 30, 20])))
    B = Big(nets(cab, (0, 330, -1180), (1100, 2350, 700), 30)); Z = B.zone; S = (1, 0, 0)
    B.arch(0, 470, 420, 300, lip=38)
    ws = Z((0, .3, -1), .3, (-1, 1100, 1250, 2150, -1200, -500)); fr = Z(None, box=(-1, 1100, 380, 1250, -1200, -480))
    B.glass('front', rounded(sym([(0, 1300), (700, 1305), (925, 1345), (900, 1650), (838, 2040), (400, 2075), (0, 2080)]), 50), ws, 8, frame=24)
    B.paint('front', rounded(sym([(0, 905), (640, 905), (690, 960), (690, 1075), (640, 1130), (0, 1130)]), 25), fr, DARK, 25, wall_color=BLACK)
    for y in (965, 1018, 1071): B.bar((670, 20, 20), (335, y, -1103), GREY, 5)
    B.gap('front', sym([(0, 845), (1100, 845)])[:2], fr, 9); B.paint('front', rounded([(-60, 520), (560, 520), (560, 640), (-60, 640)], 25), fr, DARK, 30, wall_color=BLACK); B.bar((540, 14, 16), (270, 580, -1096), GREY)
    B.paint('front', rounded([(600, 655), (960, 655), (1010, 700), (1010, 815), (960, 835), (600, 820)], 25), fr, (120, 124, 130), 14); lamp = B.parts['Trim'].pop()
    for name, poly in (('Head', [(625, 675), (830, 675), (830, 805), (625, 800)]), ('IndicatorF', [(860, 675), (995, 690), (995, 810), (860, 810)])):
        a, lamp, _, _ = cut(lamp, B.region('front', rounded(poly, 20)), size=40); a.C = None; a = a.inset(-4); B.put(name + 'R', a); B.put(name + 'L', a.mirrored())
    B.put('Trim', lamp); B.bar((90, 36, 14), (560, 2248, -735), AMBER, 5); B.bar((60, 36, 14), (30, 2262, -742), AMBER, 5)
    B.glass('side', rounded([(-585, 1255), (-640, 1400), (-420, 2010), (330, 2030), (330, 1275)], 45), Z(S, .3, (700, 1100, 1150, 2120, -800, 450)), 7, frame=20)
    B.gap('side', [(-690, 560), (-705, 1300), (-440, 2075), (395, 2085), (420, 1200), (420, 660)], Z(S, .3)); B.bar((26, 44, 180), (1036, 1130, 290), BLACK, 8)
    B.put('Trim', box((36, 40, 330), (1090, 1960, -640), 8), box((36, 40, 330), (1090, 1400, -640), 8), box((150, 40, 30), (1010, 1960, -500), 8), box((230, 470, 90), (1170, 1690, -800), 30), color=BLACK); B.put('Trim', box((200, 420, 6), (1170, 1690, -752), 2), color=(150, 160, 172))
    B.bar((40, 120, 420), (1000, 470, -560), BLACK, 10)
    cargo(B, 830, 6120, 1000, 3350, 1219, 'roll'); B.bar((430, 210, 5300), (215, 860, 3480), DARK); B.bar((330, 260, 900), (840, 760, 1700), GREY, 20); B.bar((700, 260, 5000), (350, 640, 3400), DARK)
    for y in (560, 760): B.bar((1120, 60, 50), (560, y, 6130), BLACK, 8)
    for x in (300, 900): B.bar((60, 300, 40), (x, 760, 6110), BLACK, 8)
    B.bar((470, 420, 14), (900, 560, 5000), DARK); B.plate('PlateRear', 700, 6165, 1); B.plate('PlateFront', 740, -1122, -1)
    f, r = disc_wheel(248, 405, 225, 24, 10, 85, 40), disc_wheel(248, 405, 500, 130, 10, 85, 95); return B, {'Wheel': f, 'Rear': r}, dict(F=(850, 405, 0), R=(770, 405, 4475)), None


def cargo(B, z0, z1, y0, y1, w, door):
    """Box body or trailer: smooth white panels between aluminium rails, rivet lines, lamps and the rear door (the box is open to nobody, so only its skin exists)."""
    L, H, m = z1 - z0, y1 - y0, (z0 + z1) / 2; B.put('Trim', box((w, H, L), (w / 2, (y0 + y1) / 2, m), 0), color=WHITE)
    for y, h in ((y0 + 60, 120), (y1 - 45, 90)): B.bar((14, h, L), (w + 4, y, m), SILVER)
    for z in (z0 + 43, z1 - 43): B.bar((14, H - 4, 90), (w + 6, (y0 + y1) / 2, z), SILVER)
    n = round(L / 1220)
    for i in range(1, n): B.bar((5, H - 210, 12), (w + 1, (y0 + y1) / 2 + 15, z0 + L * i / n), (188, 191, 196))
    for i in range(int(L // 1100)): z = z0 + 330 + i * 1100; B.bar((8, 46, 300), (w + 9, y0 + 60, z), RED); B.bar((8, 46, 150), (w + 9, y0 + 60, z + 225), WHITE)
    for z in (z0 + 60, z1 - 60): B.bar((16, 36, 80), (w + 12, y1 - 40 if z < m else y0 + 90, z), AMBER if z < m else RED, 5)
    f = z1 + 4   # rear: frame, door, lamps
    B.bar((w, 130, 24), (w / 2, y0 + 65, f), SILVER); B.bar((w, 170, 24), (w / 2, y1 - 86, f), SILVER); B.bar((92, H - 8, 24), (w - 42, (y0 + y1) / 2, f + 3), SILVER); top_y, low_y = y1 - 170, y0 + 130
    if door == 'roll':
        for i in range(1, 7): B.bar((w - 90, 12, 8), ((w - 90) / 2, low_y + (top_y - low_y) * i / 7, f - 3), (150, 153, 158))
        B.bar((180, 60, 20), (90, low_y + 80, f + 6), SILVER, 6)
    else:
        B.bar((6, top_y - low_y, 8), (3, (top_y + low_y) / 2, f - 2), DARK)
        for x in (260, w - 330):
            B.bar((34, top_y - low_y + 160, 34), (x, (top_y + low_y) / 2, f + 22), SILVER, 8)
            for y in (low_y + 60, low_y + 900, top_y - 80): B.bar((90, 60, 24), (x, y, f + 14), GREY, 6)
            B.bar((330, 30, 20), (x + 130, low_y + 520, f + 34), SILVER, 6)
        for x in (w - 105,):
            for y in np.linspace(low_y + 200, top_y - 200, 4): B.bar((150, 70, 14), (x, y, f + 14), SILVER, 5)
    for x in (0, 150, w - 160): B.bar((90, 34, 12), (x + (22 if x == 0 else 0), y1 - 60, f + 14), RED, 5)
    x = w - 330
    for i, name in enumerate(('Tail', 'Brake', 'IndicatorR')): a = box((112, 88, 14), (x + 124 * i, y0 + 66, f + 17), 6); B.put(name + 'R', a); B.put(name + 'L', a.mirrored())
    a = box((112, 88, 14), (x - 124, y0 + 66, f + 17), 6); B.put('ReverseR', a); B.put('ReverseL', a.mirrored())
    for i in range(3): B.bar((230, 44, 6), (120 + 235 * i, y0 + 160, f + 14), RED if i % 2 == 0 else WHITE)


def bus(left):
    """City bus: 12500 long, 2590 wide, 3200 high, wheelbase 7190, front overhang 2200. The doors are on the right only."""
    lean = lambda y: np.interp(y, [330, 700, 1000, 1180, 2600, 2950, 3100, 3180, 3210], [30, 0, 8, 25, 190, 260, 340, 520, 900])
    shell = both(60, top([(0, -2170), (450, -2155), (800, -2105), (1040, -2010), (1180, -1870), (1262, -1650), (1295, -1300), (1295, 9900), (1270, 10120), (1190, 10270), (900, 10300), (0, 10305)], lean), front([(0, 300), (1200, 305), (1275, 360), (1295, 700), (1295, 2350), (1262, 2750), (1200, 2960), (1080, 3090), (800, 3165), (0, 3200)]), side([(-2500, 200), (-2500, 3300), (10050, 3300), (10230, 3050), (10310, 2600), (10330, 200)]))
    B = Big(nets(shell, (0, 250, -2260), (1360, 3280, 10400), 46)); Z = B.zone; S = (1, 0, 0)
    for z in (0, 7190): B.arch(z, 590, 490, 420, lip=45)
    fr = Z((0, .1, -1), .12, (-1, 1300, 250, 3150, -2300, -1300))
    a = B.paint('front', rounded(sym([(0, 1130), (900, 1165), (1215, 1230), (1240, 1700), (1205, 2900), (1120, 3010), (0, 3045)]), 60), fr, BLACK); face = B.parts['Trim'].pop()
    for poly, part in (([(14, 1330), (800, 1345), (1130, 1390), (1150, 1800), (1128, 2520), (14, 2560)], 'Glass'), ([(-40, 2640), (1010, 2620), (1000, 2925), (-40, 2945)], 'Trim')):
        g, face, _, e = cut(face, B.region('front', rounded(poly, 45 if part == 'Glass' else 20)), size=60); B.put('Trim', wall(face, e, 7), color=DARK); g = g.inset(7); g.C = None; B.put(part, g, color=(14, 15, 17) if part == 'Trim' else None)
    B.put('Trim', face); [B.bar((62, h, 6), (30 + 78 * i, 2784, -1990), (226, 150, 40)) for i, h in enumerate((96, 96, 40, 96, 0, 96, 96)) if h]
    B.paint('front', rounded([(690, 880), (1000, 840), (1215, 870), (1262, 960), (1262, 1075), (1130, 1085), (760, 985)], 30), fr, (130, 134, 140), 16); lamp = B.parts['Trim'].pop()
    for name, poly in (('Head', [(800, 895), (1010, 875), (1040, 1020), (850, 985)]), ('IndicatorF', [(1080, 890), (1200, 890), (1235, 960), (1235, 1055), (1110, 1050)])):
        g, lamp, _, _ = cut(lamp, B.region('front', rounded(poly, 25)), size=45); g.C = None; g = g.inset(-5); B.put(name + 'R', g); B.put(name + 'L', g.mirrored())
    B.put('Trim', lamp); B.gap('front', [(-10, 850), (520, 850), (640, 905)], fr, 14, 12); B.paint('front', [(-20, 200), (1400, 200), (1400, 700), (-20, 700)], Z(None, box=(-1, 1400, 200, 760, -2300, -700)), BLACK, -45, size=80)
    for x in (0, 130, 1010): B.bar((95, 40, 30), (x + (24 if x == 0 else 0), 3118 if x < 500 else 3050, -1820 if x < 500 else -1770), AMBER, 8)
    # sides: one dark band of windows with narrow frames, doors on the right
    z0, z1 = -1120, 9350; band = rounded([(z0, 1330), (z1, 1330), (z1, 2500), (z0, 2500)], 60); q = Z(S, .3); doors = [] if left else [(3180, 4420)]; [door(B, *d) for d in ([] if left else [(-1660, -720), *doors])]; B.paint('side', band, q, BLACK, size=150); skin = B.parts['Trim'].pop(); cols = [-1080, *np.linspace(120, 3080, 3), *([3750] if left else []), *np.linspace(4520, 9300, 5)]; cols = sorted(cols)
    for a0, a1 in zip(cols[:-1], cols[1:]):
        if any(a0 < d[1] and a1 > d[0] for d in doors): continue
        g, skin, _, e = cut(skin, B.region('side', rounded([(a0 + 28, 1385), (a1 - 28, 1385), (a1 - 28, 2450), (a0 + 28, 2450)], 40)), size=150); B.put('Trim', wall(skin, e, 7), color=DARK); g = g.inset(7); g.C = None; B.put('Glass', g); B.bar((10, 18, a1 - a0 - 60), (1296, 2130, (a0 + a1) / 2), BLACK)
    B.put('Trim', skin)
    if left: B.glass('side', rounded([(-1700, 1330), (-1230, 1330), (-1230, 2450), (-1560, 2450)], 50), Z(S, .3, (900, 1400, 1200, 2600, -2000, -1150)), 7, frame=26)
    B.gap('side', [(-700 if not left else -1200, 980), (9900, 980)], Z(S, .4), 8, 6); [B.gap('side', [(z, 420), (z, 980)], Z(S, .4), 8, 6) for z in (1200, 2300, 5400, 8300, 9300)]
    B.put('Trim', box((420, 45, 45), (1230, 2570, -1800), 10), box((210, 480, 110), (1470, 2300, -1860), 35), color=BLACK); B.put('Trim', box((180, 430, 6), (1470, 2300, -1802), 2), color=(150, 160, 172))
    # roof: air conditioning and hatches; tail: grilles, lamp stacks, bumper
    B.bar((900, 170, 2400), (450, 3235, 7700), WHITE, 45); B.bar((700, 20, 1800), (350, 3322, 7700), GREY, 8); [B.bar((330, 50, 700), (165, 3205, z), (205, 208, 212), 18) for z in (900, 5000)]
    R = Z((0, 0, 1), .4, (-1, 1300, 300, 3100, 9900, 10500)); B.paint('rear', rounded(sym([(0, 780), (820, 780), (820, 1500), (0, 1500)]), 40), R, DARK, 30, wall_color=BLACK); [B.bar((800, 22, 20), (400, y, 10288), GREY, 5) for y in range(840, 1480, 80)]
    B.paint('rear', rounded(sym([(0, 2280), (900, 2280), (900, 2700), (0, 2700)]), 40), R, BLACK, 20); [B.bar((880, 18, 16), (440, y, 10260), GREY, 4) for y in range(2330, 2690, 70)]; B.gap('rear', [(0, 1600), (960, 1600), (960, 700)], R, 9)
    for name, y in (('Brake', 1500), ('IndicatorR', 1340), ('Tail', 1180), ('Reverse', 1020)): a = box((128, 128, 40), (1050, y, 10312), 18, None); B.put(name + 'R', a); B.put(name + 'L', a.mirrored())
    B.bar((170, 660, 60), (1050, 1260, 10284), BLACK, 10); B.paint('rear', [(-20, 200), (1400, 200), (1400, 640), (-20, 640)], Z(None, box=(-1, 1400, 200, 700, 9500, 10500)), BLACK, -45, size=80); B.bar((1050, 60, 30), (0 + 525, 2990, 10170), GREY, 8); B.bar((200, 34, 14), (100, 3060, 10160), RED, 5)
    B.bar((1100, 330, 11800), (550, 520, 4050), DARK); B.plate('PlateRear', 700, 10312, 1); B.plate('PlateFront', 560, -2228, -1)
    f, r = disc_wheel(286, 490, 300, 24, 10, 110, 60), disc_wheel(286, 490, 580, 150, 10, 110, 105); return B, {'Wheel': f, 'Rear': r}, dict(F=(1110, 490, 0), R=(980, 490, 7190)), None


def door(B, z0, z1):
    """Two glass door leaves in a black frame."""
    m = (z0 + z1) / 2; zone = B.zone((1, 0, 0), .2, (700, 1400, 300, 2700, z0 - 80, z1 + 80)); B.paint('side', rounded([(z0, 400), (z1, 400), (z1, 2560), (z0, 2560)], 40), zone, BLACK, 16, size=120); leaf = B.parts['Trim'].pop()
    for a, b in ((z0 + 45, m - 30), (m + 30, z1 - 45)):
        g, leaf, _, e = cut(leaf, B.region('side', rounded([(a, 520), (b, 520), (b, 2440), (a, 2440)], 45)), size=120); B.put('Trim', wall(leaf, e, 7), color=DARK); g = g.inset(7); g.C = None; B.put('Glass', g)
    B.put('Trim', leaf)


def semi(left):
    """Day-cab tractor with a 40-foot refrigerated trailer: 16.5 m long, 4115 high. Axles at 0, 3400, 4720, 12330 and 13650."""
    nose = [(0, -1225), (380, -1212), (640, -1165), (880, -1050), (1060, -840), (1160, -560), (1200, -200), (1215, 300), (1215, 700), (0, 700)]
    fender = both(90, top(nose), side(rounded([(-1300, 320), (-1300, 1180), (-1180, 1330), (-900, 1470), (-300, 1560), (300, 1540), (700, 1470), (700, 320)], [1, 1, 100, 150, 300, 300, 1, 1])))
    hood = both(110, top([(0, -1170), (420, -1160), (520, -1110), (600, -900), (760, -300), (900, 350), (960, 760), (0, 760)]), side(rounded([(-1400, 700), (-1400, 1600), (-1160, 1690), (-1040, 1770), (-500, 1880), (200, 1985), (760, 2060), (760, 700)], [1, 1, 60, 150, 200, 200, 1, 1])))
    ws = lambda y: np.interp(y, [1700, 1980, 2800, 2920, 2990], [-140, 0, 470, 590, 760])
    cab = both(60, top([(0, 520), (500, 555), (820, 660), (980, 800), (1060, 1000), (1085, 1200), (1085, 1960), (0, 1965)], ws), front([(0, 700), (1040, 705), (1082, 800), (1085, 2000), (1050, 2700), (1000, 2880), (900, 2960), (0, 2990)]), side([(300, 760), (300, 3100), (1965, 3100), (1965, 760)]))
    low = both(50, top([(0, 0), (1085, 0), (1085, 1960), (0, 1960)]), side([(640, 700), (640, 2150), (1955, 2150), (1955, 700)]))
    fair = both(80, top([(0, 0), (520, 35), (800, 150), (960, 340), (1060, 700), (1130, 1010), (1130, 1300), (0, 1300)], lambda y: np.interp(y, [2800, 2960, 3500, 3850, 3960, 4010], [960, 1040, 1320, 1530, 1680, 1950])), side([(700, 2800), (700, 4020), (1965, 4020), (1965, 2800)]))
    B = Big(nets(either(40, either(260, fender, hood), either(30, cab, low), fair), (0, 280, -1290), (1290, 4080, 2030), 38)); Z = B.zone; S = (1, 0, 0); fr = Z(None, box=(-1, 1300, 280, 1800, -1300, -120))
    B.arch(0, 610, 510, 380)
    grille = rounded(sym([(0, 850), (370, 850), (455, 1640), (400, 1700), (0, 1715)]), 40); gz = Z((0, .2, -1), .35, (-1, 700, 700, 1800, -1300, -900))
    B.paint('front', grow(grille, 42), gz, SILVER, size=50); chrome = B.parts['Trim'].pop(); g, chrome, _, e = cut(chrome, B.region('front', grille), size=50); B.put('Trim', chrome); B.put('Trim', wall(chrome, e, 60), g.inset(60), color=DARK)
    for i, y in enumerate((990, 1130, 1270, 1410, 1550)): B.bar((385 + i * 15, 36, 50), ((385 + i * 15) / 2, y, g.V[np.argmin(np.hypot(g.V[:, 0] - 150, g.V[:, 1] - y)), 2] + 24), SILVER, 12)
    B.paint('front', [(-20, 200), (1400, 200), (1400, 800), (560, 800), (430, 830), (-20, 830)], Z(None, box=(-1, 1400, 200, 900, -1320, -250)), GREY, -18, size=80); bumper = B.parts['Trim'].pop()
    for poly in ([(-20, 560), (360, 560), (370, 760), (-20, 760)], [(700, 440), (940, 440), (960, 600), (720, 610)]): g, bumper, _, e = cut(bumper, B.region('front', rounded(poly, 30)), size=50, where=Z((0, 0, -1), .2)); B.put('Trim', wall(bumper, e, 40), g.inset(40), color=DARK)
    B.put('Trim', bumper); B.bar((90, 60, 20), (830, 525, -1040), (215, 218, 222), 10)
    head = rounded([(610, 985), (960, 960), (1120, 1010), (1150, 1160), (1100, 1330), (1010, 1330), (700, 1130)], 25); B.paint('front', head, Z((.4, .1, -1), .05, (550, 1250, 900, 1420, -1250, -350)), (104, 108, 114), 12); lamp = B.parts['Trim'].pop()
    for name, poly in (('Head', [(690, 1010), (930, 995), (950, 1190), (760, 1125)]), ('IndicatorF', [(985, 1000), (1095, 1030), (1115, 1160), (1070, 1290), (1010, 1270)])):
        g, lamp, _, _ = cut(lamp, B.region('front', rounded(poly, 20)), size=40); g.C = None; g = g.inset(-4); B.put(name + 'R', g); B.put(name + 'L', g.mirrored())
    B.put('Trim', lamp); B.glass('front', rounded(sym([(0, 2075), (600, 2090), (925, 2150), (905, 2450), (850, 2760), (500, 2800), (0, 2808)]), 50), Z((0, .4, -1), .25, (-1, 1100, 2020, 2900, 300, 1500)), 8, frame=26); B.gap('front', [(0, 2060), (0, 2830)], Z((0, .4, -1), .25, (-1, 60, 2060, 2830, 300, 1500)), 16, 2)
    for x in (0, 150, 640): B.bar((95, 40, 60), (x + (24 if x == 0 else 0), 3030 if x < 500 else 3010, 1030 if x < 500 else 1130), AMBER, 10)
    B.glass('side', rounded([(1010, 2020), (1010, 2160), (1230, 2700), (1780, 2700), (1780, 2020)], 45), Z(S, .3, (900, 1200, 1950, 2800, 900, 1900)), 7, frame=22); B.gap('side', [(880, 760), (890, 2050), (1150, 2760), (1850, 2770), (1860, 760)], Z(S, .3), 10); B.gap('side', [(700, 700), (640, 1500), (640, 2030)], Z((1, .3, 0), .2, (700, 1300, 600, 2100, 500, 800)), 12)
    B.paint('side', rounded([(60, 1640), (560, 1700), (560, 1810), (20, 1740)], 20), Z(S, .2, (600, 1200, 1500, 1950, -100, 640)), DARK, 14, wall_color=BLACK); B.bar((26, 46, 190), (1094, 1900, 1700), BLACK, 8)
    B.bar((60, 90, 560), (1100, 740, 1500), GREY, 14); B.bar((60, 60, 480), (1130, 480, 1300), GREY, 12); B.put('Trim', box((300, 40, 40), (1190, 2560, 900), 10), box((300, 40, 40), (1190, 2060, 920), 10), box((230, 640, 120), (1330, 2310, 890), 36), box((180, 210, 130), (1180, 2020, -760), 40), box((70, 480, 60), (1105, 1770, -730), 18, None), color=BLACK); B.put('Trim', box((190, 580, 6), (1330, 2310, 953), 2), color=(150, 160, 172))
    # chassis: tank, frame, rear fenders, fifth wheel
    a = np.linspace(0, 2 * np.pi, 17)[:-1]; tank = sweep_z([(900 + 330 * np.cos(t), 690 + 330 * np.sin(t)) for t in a], 1230, 2540); B.put('Trim', tank, color=SILVER); [B.put('Trim', sweep_z([(900 + 336 * np.cos(t), 690 + 336 * np.sin(t)) for t in a], z, z + 60), color=GREY) for z in (1500, 2200)]
    B.bar((450, 300, 6100), (225, 850, 2350), DARK); B.bar((560, 60, 900), (280, 1090, 4000), GREY, 10); B.bar((760, 24, 420), (380, 1020, 2300), SILVER, 5); B.bar((620, 620, 20), (900, 520, 5380), DARK); B.bar((620, 560, 20), (900, 470, 14330), DARK)
    # trailer
    cargo(B, 3100, 15280, 1200, 4115, 1295, 'swing'); B.bar((940, 1750, 420), (470, 2950, 2900), WHITE, 60); B.bar((760, 620, 20), (380, 2700, 2688), GREY, 10); [B.bar((740, 16, 16), (370, y, 2676), BLACK) for y in range(2440, 2990, 70)]; B.bar((700, 330, 20), (350, 3500, 2690), DARK, 10)
    B.bar((40, 760, 5600), (1230, 800, 8700), WHITE, 12); B.bar((110, 900, 110), (930, 700, 5900), GREY, 14); B.bar((260, 40, 260), (930, 250, 5900), GREY, 8); B.bar((1000, 220, 3100), (500, 1050, 13000), DARK)
    for y in (560,): B.bar((1150, 90, 90), (575, y, 15230), WHITE, 10); [B.bar((190, 60, 8), (110 + 380 * i, y, 15279), RED) for i in range(3)]
    for x in (420, 900): B.bar((80, 640, 70), (x, 880, 15210), GREY, 10)
    B.plate('PlateRear', 1090, 15300, 1); B.plate('PlateFront', 700, -1262, -1); f, r = disc_wheel(286, 510, 280, 24, 10, 110, 75), disc_wheel(286, 510, 600, 160, 10, 110, 120); extra = []; plain = disc_wheel(286, 510, 600, 160, 0, 110, 120, n=20)
    for z in (3400, 4720, 12330):
        for m in (plain[0].color(rgb((150, 152, 156))), plain[1]): m = m.moved((985, 510, z)); extra += [m, m.transform(np.diag([-1., 1, 1]))]
    return B, {'Wheel': f, 'Rear': r}, dict(F=(1040, 510, 0), R=(985, 510, 13650)), join(*extra)


def sweep_z(ring, z0, z1):
    """Closed cylinder along z over an (x, y) outline."""
    P = np.asarray(ring, float); n = len(P); V = np.concatenate([np.c_[P, np.full(n, z0)], np.c_[P, np.full(n, z1)]]); F = [f for i in range(n) for f in ((i, (i + 1) % n, n + (i + 1) % n), (i, n + (i + 1) % n, n + i))] + [(0, i + 1, i) for i in range(1, n - 1)] + [(n, n + i, n + i + 1) for i in range(1, n - 1)]; return facet(Mesh(V, F), 30)


BODIES = {'van': van, 'boxtruck': boxtruck, 'bus': bus, 'semi': semi}
UNEQUAL = ('van', 'bus')   # the left side differs from the right one


def reduce(a):
    n, m, e = a; return n, crush(m, e) if n == 'Trim' else relight(crush(m, e), m)


def build(body, slim=True):
    B, wheels, hubs, more = BODIES[body](False); P = B.finish(); mirror = body not in UNEQUAL; Q = P if mirror else BODIES[body](True)[0].finish(); names = list(P); whole = [join(P[n], Q[n].mirrored()) if n in ('Body', 'Trim', 'Glass') else P[n] for n in names]
    vis = seen(whole, count=90); out = {}
    for n, m in zip(names, vis): out[n] = (m.keep(m.V[m.F][:, :, 0].max(1) > 1), True) if mirror and n in ('Body', 'Glass') else (m, False)
    if slim:
        with ProcessPoolExecutor(2) as ex: out.update({n: (m, out[n][1]) for n, m in ex.map(reduce, [(n, m, ERROR.get(n, 6.0) * COARSE.get(body, 1)) for n, (m, _) in out.items()])})
    if more is not None: out['Trim'] = (join(out['Trim'][0], more), False)
    for n, m in B.whole.items(): out[n] = (m, False)
    for ax, (rim, tyre) in wheels.items(): out[ax + 'Rim'] = (rim, False); out[ax + 'Tire'] = (tyre, False)
    E = {'Wheel' + a + s: ((1 if s == 'R' else -1) * h[0] / MM, h[1] / MM, h[2] / MM) for a, h in hubs.items() for s in 'LR'}; return out, E


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('body', choices=BODIES); p.add_argument('--cache'); p.add_argument('--raw', action='store_true', help='no reduction, nothing written: a quick look at the shape'); a = p.parse_args(); t = time.time(); P, E = build(a.body, not a.raw)
    drawn = {n: len(m) * (2 if mirror else 4 if n.startswith('Wheel') and 'RearRim' not in P else 2 if n.startswith(('Wheel', 'Rear')) else 1) for n, (m, mirror) in P.items()}; print(a.body, 'in', round(time.time() - t), 's,', sum(drawn.values()), 'triangles', drawn)
    V = np.concatenate([m.V for m, _ in P.values() if len(m)][:2]); print('size', *np.round(np.ptp(np.concatenate([m.V for n, (m, _) in P.items() if not n.startswith(('Wheel', 'Rear'))]), axis=0) / MM, 2), 'studs')
    if not a.raw: r = write(a.body, P, E); print(r['bytes'] // 1024, 'KB, problems:', r['problems'])
    if a.cache:
        Q = {n: (m, 'half' if mirror else 'local' if n.startswith(('Wheel', 'Rear')) else 'whole') for n, (m, mirror) in P.items()}; pickle.dump((Q, {}, {ax: tuple(np.array(E['Wheel' + ax + 'R']) * MM) for ax in 'FR'}), open(a.cache, 'wb'))
