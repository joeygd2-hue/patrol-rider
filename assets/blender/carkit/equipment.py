"""Police equipment as meshes: roof bars, visor bar, beacon, push bars, small light heads, spoilers.

    python3 equipment.py [--cache out.pkl]      writes src/shared/CarMeshes/kit_equipment

Every item has its own origin; the game moves it to the car (src/client/CarMesh/Equipment.luau):
  roof bars, beacon   middle of the roof under the bar          push bars   on the ground, z = 0 at the front of the bumper
  visor               middle between the two halves             lamp        middle of the head, facing -z (forward)
  spoilers            middle of the boot edge, on the surface
Parts are called <item>.<piece>. Pieces L1 L2 R1 R2 W1 B1 Lamp light up; Lens is clear; Paint takes the body colour; the rest keeps its colours.
Lengths in mm; the roof bars and spoilers are stretched to the width of the car by the game (WIDTH below).
"""
import argparse, os, pickle, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..', '..'); sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'vehicle')]
from interior import grid, plate, rrect  # noqa: E402
from kit import rgb  # noqa: E402
from surf import box, facet, join, lathe, rot, rounded, spline, sweep  # noqa: E402

WIDTH = {'led': 1240, 'classic': 1240, 'lip': 1240, 'ducktail': 1300, 'wing': 1480, 'roof': 1000}   # design widths
BLACK, SATIN, ALU, CHROME, RUBBER = (15, 15, 17), (30, 31, 34), (128, 131, 136), (205, 208, 212), (20, 20, 21)
UP, BACK = rot('x', -90), rot('y', 180)
both = lambda *m: join(*m, *(q.mirrored() for q in m))


def axial(profile, seg=16):
    """Turned part around z, front towards +z."""
    m = lathe(profile, seg).transform(rot('y', -90)); return m if m.V[np.argmax(m.V[:, 2])] @ (0, 0, 1) > 0 else m.transform(np.diag([1., 1, -1]))


def head(w, h, yaw, at, n=6, rows=1):
    """LED head: black housing and the lit lens with its optics. `yaw` 0 faces forward (-z), 90 to the right."""
    M = rot('y', 180 - yaw); s = [plate(rrect(w, h, 5, 2), 26, (0, 0, 0), None, BLACK, 2)]; px = (w - 12) / n; py = (h - 10) / rows; l = [plate(rrect(w - 9, h - 9, 3, 1), 4, (0, 0, 2.5), None, (255, 255, 255), 1)]; r = min(px, py) * .47
    for i in range(n):
        for j in range(rows): l.append(axial([(0, r), (3, r * .92), (6, r * .62), (7, r * .2), (7, .4)], 10).moved((-w / 2 + 6 + px * (i + .5), -h / 2 + 5 + py * (j + .5), 2)))
    f = lambda m: m.transform(M).moved(at); return f(join(*s)), f(join(*l))


def ring(outline, levels, color=None, close=None):
    """Side wall through a list of (height, grow) levels around an x/z outline, optionally closed at the top."""
    P = np.asarray(outline, float); P = np.vstack([P, P[:1]]); c = P.mean(0); size = np.abs(P).max(0)
    g = grid(np.stack([np.c_[P[:, 0] * (1 + d / size[0]), np.full(len(P), y), P[:, 1] * (1 + d / size[1])] for y, d in levels]), color, hard=32); m = g.V[g.F].mean(1); a, b, q = (g.V[g.F[:, i]] for i in range(3))
    return g if (np.cross(b - a, q - a) * (m - (0, m[:, 1].mean(), 0)) * (1, 0, 1)).sum() > 0 else g.flipped()


def feet(x, w=300):
    """Mounting foot with rubber pad and the strap that hooks over the roof edge side."""
    return [box((58, 30, w * .82), (x, -8, 0), 3).color(rgb(RUBBER)), box((46, 24, w * .62), (x, 17, 0), 4).color(rgb(SATIN)), box((30, 6, w * .9), (x, 26, 0), 2).color(rgb(SATIN))]


def led():
    """Low-profile bar: heads all round behind one clear lens, black tray and cover."""
    o = rounded([(-428, -146), (428, -146), (566, -112), (620, -46), (620, 46), (566, 112), (428, 146), (-428, 146), (-566, 112), (-620, 46), (-620, -46), (-566, -112)], 26, 3); s, lit = [], {'R1': [], 'R2': [], 'W1': [], 'Rear': []}
    s += [plate(o, 17, (0, 45, 0), UP, SATIN, 3), plate(o * (.93, .8), 10, (0, 30, 0), UP, BLACK, 2), plate(o * (.985, .965), 6, (0, 101, 0), UP, BLACK, 3), plate(o * (.93, .62), 4, (0, 104, 0), UP, (22, 22, 24), 2), box((1080, 46, 150), (0, 70, 0), 3).color(rgb(BLACK))]
    s += [q for x in (-452, 452) for q in feet(x)] + [box((3, 5, 140), (x, 103, 0), 1).color(rgb((34, 34, 37))) for x in np.linspace(-500, 500, 11)]
    for z, yaw in ((-1, 0), (1, 180)):
        for x, g in ((71, 'W1' if z < 0 else 'Rear'), (213, 'R2'), (355, 'R2')): a, b = head(134, 40, yaw, (x, 71, z * 128)); s.append(a); lit[g].append(b)
        for x, zz, turn, w in ((490, 116, 14, 128), (585, 74, 46, 84)): a, b = head(w, 40, turn if z < 0 else 180 - turn, (x, 71, z * zz), 6 if w > 100 else 4); s.append(a); lit['R1'].append(b)
    a, b = head(58, 40, 90, (608, 71, 0), 2); s.append(a); lit['R1'].append(b)
    # centre section and its rear heads belong to both halves; only the right half of the heads was built above
    half = join(*[m for m in s if m.V[:, 0].min() > 0]); whole = join(*[m for m in s if m.V[:, 0].min() <= 0]); r = {k: join(*v) for k, v in lit.items()}
    lens = join(ring(o, [(47, -2), (52, -1), (92, -3), (99, -8)]), )
    return {'Base': join(whole, half, half.mirrored()), 'R1': r['R1'], 'L1': r['R1'].mirrored(), 'R2': join(r['R2'], r['Rear']), 'L2': join(r['R2'], r['Rear']).mirrored(), 'W1': both(r['W1']), 'Lens': lens}


def classic():
    """Full-size bar with coloured domes, a speaker section in the middle and turning reflectors inside."""
    o = rounded([(-620, -140), (620, -140), (620, 140), (-620, 140)], 40, 4); s = [plate(o, 20, (0, 48, 0), UP, ALU, 3), plate(o * (.96, .86), 12, (0, 30, 0), UP, SATIN, 2)] + [q for x in (-452, 452) for q in feet(x)]
    sec = np.array([(-138, 48), (-137, 84), (-130, 118), (-112, 143), (-80, 156), (-40, 161), (0, 162), (40, 161), (80, 156), (112, 143), (130, 118), (137, 84), (138, 48)], float)

    def dome(x0, x1, end=False, color=None):
        n = max(int(abs(x1 - x0) / 9), 4); xs = np.linspace(x0, x1, n); rows = []
        for i, x in enumerate(xs):
            k = 1 - (.0 if not end else max((x - (x1 - 60)) / 60, 0) ** 2.4 * .34); f = 1 + (.007 if i % 2 else 0); rows.append(np.stack([np.full(len(sec), x), 48 + (sec[:, 1] - 48) * k * f, sec[:, 0] * (.35 + .65 * k) * f], 1))
        if end: r = rows[-1]; rows += [np.stack([r[:, 0] + 5, 48 + (r[:, 1] - 48) * .9, r[:, 2] * .93], 1), np.stack([r[:, 0] + 7, 48 + (r[:, 1] - 48) * .02, r[:, 2] * .02], 1)]
        return grid(np.array(rows), color, hard=20, toward=(0, 900, 0) if not end else (400, 900, 0))
    r2, r1 = dome(118, 352), dome(358, 613, True)
    for x in (115, 355): s += [grid(np.stack([np.stack([np.full(13, x + d), 48 + (sec[:, 1] - 48) * 1.02, sec[:, 0] * 1.015], 1) for d in (-3.5, 3.5)]), ALU, hard=30, toward=(0, 900, 0))]
    mid = [dome(-112, 112, color=(26, 26, 28))]; mid += [box((200, 3, 4), (0, y, z * 1.02 * (136 - max(y - 100, 0) * .35)), 1).color(rgb((58, 59, 63))) for z in (-1, 1) for y in range(62, 128, 9)]
    for x in (175, 295, 430, 545):   # turning lamps: bright reflector, bulb, base
        M = rot('y', {175: 25, 295: -160, 430: 70, 545: -35}[x]); c = grid(np.stack([np.stack([44 * np.sin(np.linspace(-1.15, 1.15, 9)), np.full(9, y), 30 - 44 * np.cos(np.linspace(-1.15, 1.15, 9)) * k], 1) for y, k in ((66, .75), (84, 1), (118, 1), (134, .75))]), CHROME, hard=40, toward=(0, 100, 400)); q = join(c, c.flipped().inset(-1.5), lathe([(0, 26), (10, 26), (10, .5)], 16).transform(rot('z', 90)).moved((0, 52, 0)).color(rgb(SATIN)), box((14, 34, 14), (0, 96, 12), 6).color(rgb((250, 236, 200)))); s.append(q.transform(M).moved((x, 0, 0)))
    half = join(*[m for m in s if m.V[:, 0].min() > 0]); whole = join(*[m for m in s if m.V[:, 0].min() <= 0], *mid)
    return {'Base': join(whole, half, half.mirrored()), 'R1': r1, 'L1': r1.mirrored(), 'R2': r2, 'L2': r2.mirrored()}


def beacon():
    t = lambda p, seg=28: lathe(p, seg).transform(rot('z', 90)); base = join(t([(0, 96), (12, 96), (16, 90), (34, 88), (40, 84), (40, .5)]).color(rgb(CHROME)), t([(0, 104), (6, 104), (8, 97)]).color(rgb(RUBBER)))
    c = grid(np.stack([np.stack([50 * np.sin(np.linspace(-1.2, 1.2, 9)), np.full(9, y), 30 - 50 * np.cos(np.linspace(-1.2, 1.2, 9)) * k], 1) for y, k in ((58, .75), (80, 1), (120, 1), (142, .7))]), CHROME, hard=40, toward=(0, 100, 400)); dome = t([(40, 82), (60, 83), (110, 80), (146, 70), (170, 50), (181, 24), (183, .5)])
    return {'Base': join(base, c, c.flipped().inset(-1.5)), 'B1': dome}


def visor():
    """Two slim halves under the top edge of the windscreen."""
    s, l = [], []
    for i in range(3): a, b = head(84, 26, 0, (50 + 90 * i, -4, -8), 5); s.append(a); l.append(b)
    s += [box((284, 40, 62), (140, 2, 24), 7).color(rgb(BLACK)), box((284, 5, 70), (140, 18, 4), 2).color(rgb(SATIN))]
    return {'Base': both(*s), 'R1': join(*l), 'L1': join(*l).mirrored()}


def lamp():
    a, b = head(128, 38, 0, (0, 0, -4), 6); return {'Base': join(a, box((96, 22, 16), (0, 0, 26), 3).color(rgb(SATIN))), 'Lamp': b}


def tube(pts, r, color=BLACK, per=6, seg=10):
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False); return sweep(spline(pts, per) if per else pts, np.stack([np.cos(a), np.sin(a)], 1) * r, up=(.3, .8, .52)).color(rgb(color))


def upright(x, top=860, foot=330):
    """Steel upright with its thick rubber strip and the bracket to the frame."""
    side = np.array([(-6, foot), (-34, foot + 40), (-44, foot + 200), (-44, top - 150), (-22, top - 30), (4, top), (30, top - 6), (22, top - 60), (14, top - 170), (14, foot + 60), (22, foot)], float)
    P = lambda dx, k=0.: np.c_[np.full(len(side), dx), side[:, 1], side[:, 0]]; g = plate(np.c_[-side[:, 0], side[:, 1]], 9, (x + 4.5, 0, 0), rot('y', 90), SATIN, 1); out = [g, plate(np.c_[side[:, 0], side[:, 1]], 1, (x - 4.5, 0, 0), rot('y', -90), SATIN, 0)]
    line = [(x, foot + 44, -40), (x, foot + 200, -52), (x, top - 150, -52), (x, top - 34, -30), (x, top - 4, -4)]; out.append(sweep(spline(line, 4), rounded([(-22, -9), (22, -9), (22, 9), (-22, 9)], 6, 2), up=(0, 0, -1)).color(rgb(RUBBER)))
    out += [box((10, 90, 190), (x - np.sign(x) * 12, foot + 60, 100), 2).color(rgb(SATIN)), box((10, 60, 120), (x - np.sign(x) * 12, foot + 250, 70), 2).color(rgb(SATIN))]; return out


def pushbar(wings=False):
    """Centre section: two uprights, cross plates, light plate; `guard` adds the tubes that wrap the lamps."""
    s = upright(208) + upright(-208); f = BACK
    for y, h, z in ((790, 54, -30), (640, 40, -34), (400, 62, -34)): s.append(plate(rrect(410, h, 6, 2), 6, (0, y, z), f, BLACK, 1))
    s.append(plate(rrect(380, 74, 6, 2), 5, (0, 540, -30), f, SATIN, 1))
    s += [tube([(-205, y, -20), (205, y, -20)], 13, BLACK, 0) for y in (720, 470)]
    if wings:
        loop = [(208, 800, -14), (360, 806, -10), (560, 800, 26), (720, 780, 92), (800, 730, 150), (806, 640, 170), (760, 540, 140), (620, 486, 60), (420, 462, 2), (208, 458, -14)]; bar = [(208, 630, -16), (420, 634, -8), (610, 638, 36), (740, 640, 104), (804, 642, 168)]
        w = [tube(loop, 17, BLACK, 5), tube(bar, 12, BLACK, 5)]; s += w + [q.mirrored() for q in w]
    return {'Base': join(*s)}


def ram():
    """Heavy steel bar: wide hoop, lower beam and skid plate, bright finish."""
    hoop = [(-330, 318, 60), (-332, 400, -6), (-330, 600, -58), (-318, 790, -58), (-270, 862, -40), (-180, 880, -30), (0, 884, -28), (180, 880, -30), (270, 862, -40), (318, 790, -58), (330, 600, -58), (332, 400, -6), (330, 318, 60)]
    s = [tube(hoop, 31, CHROME, 5, 14), tube([(-326, 640, -58), (326, 640, -58)], 24, CHROME, 0, 14), tube([(-560, 455, 40), (-430, 452, -22), (-300, 450, -40), (0, 450, -46), (300, 450, -40), (430, 452, -22), (560, 455, 40)], 31, CHROME, 5, 14)]
    plate_rows = [[(x * 300, y, z) for x in np.linspace(-1, 1, 9)] for y, z in ((452, -46), (400, -40), (340, -8), (300, 40), (285, 90))]; g = grid(np.array(plate_rows, float), ALU, hard=25, toward=(0, 300, -900)); s += [g, g.flipped().inset(3)]
    s += [q for sx in (-1, 1) for q in (box((14, 150, 200), (sx * 300, 420, 90), 3).color(rgb(SATIN)),)]; return {'Base': join(*s)}


def blade(half, section, arc, sweepback, n=13, taper=.5):
    """Spoiler blade: `section` (z, y) carried along a line that bows by `arc` (height) and `sweepback` (depth) to the ends."""
    x = np.linspace(-1, 1, n); sec = np.asarray(section, float); rows = []
    for t in x: k = 1 - taper * abs(t) ** 7; h = sec[:, 1].min(); rows.append(np.stack([np.full(len(sec), t * half), h + (sec[:, 1] - h) * k - arc * t * t, sec[:, 0] - sweepback * t * t * abs(t)], 1))
    rows = [np.repeat(rows[0].mean(0)[None], len(sec), 0), *rows, np.repeat(rows[-1].mean(0)[None], len(sec), 0)]; m = grid(np.array(rows)[:, list(range(len(sec))) + [0]], None, hard=40); a, b, c = (m.V[m.F[:, i]] for i in range(3)); mid = np.c_[m.V[m.F].mean(1)[:, 0], np.interp(m.V[m.F].mean(1)[:, 0], x * half, [r[:, 1].mean() for r in rows[1:-1]]), np.interp(m.V[m.F].mean(1)[:, 0], x * half, [r[:, 2].mean() for r in rows[1:-1]])]
    return m if (np.cross(b - a, c - a) * (m.V[m.F].mean(1) - mid)).sum() > 0 else m.flipped()


def spoilers():
    lip = blade(620, [(-64, -4), (-30, 8), (4, 24), (20, 34), (24, 30), (14, 8), (4, -10)], 16, 60); duck = blade(650, [(-190, -6), (-120, 14), (-50, 42), (4, 74), (30, 92), (36, 86), (24, 40), (10, -14)], 20, 80); roof = blade(500, [(-110, -4), (-60, 14), (20, 18), (90, 10), (110, 4), (88, -4), (0, -8)], 14, 50)
    wing = blade(740, [(-150, 196), (-140, 210), (-104, 219), (-40, 216), (40, 226), (104, 250), (106, 246), (60, 222), (0, 202), (-80, 190), (-136, 186)], 0, 20, taper=0); flap = blade(720, [(92, 262), (100, 272), (124, 282), (156, 300), (157, 296), (130, 272)], 0, 14, taper=0)
    ends = [plate(rounded([(-170, 170), (165, 170), (175, 320), (60, 300), (-168, 232)], 16, 3), 8, (740 + 4, 0, 0), rot('y', 90), (16, 16, 18), 1)]; e = ends[0]; e = join(e, e.flipped().moved((-8, 0, 0)))
    arm = sweep(spline([(330, -14, 10), (330, 40, 4), (330, 120, -16), (330, 196, -30)], 5), rounded([(-26, -5), (26, -5), (26, 5), (-26, 5)], 3, 1), up=(1, 0, 0)).color(rgb((16, 16, 18)))
    return {'lip': {'Paint': lip}, 'ducktail': {'Paint': duck}, 'roof': {'Paint': roof}, 'wing': {'Paint': join(wing, flap), 'Base': join(both(e), both(arm, box((60, 8, 120), (330, 0, 8), 2).color(rgb((16, 16, 18)))))}}


def items():
    return {'led': led(), 'classic': classic(), 'beacon': beacon(), 'visor': visor(), 'lamp': lamp(), 'bar': pushbar(), 'guard': pushbar(True), 'ram': ram(), **spoilers()}


COLOURED = ('Base',)

if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('--cache'); p.add_argument('--no-pack', action='store_true'); a = p.parse_args(); I = items()
    print({k: {n: len(m) for n, m in v.items()} for k, v in I.items()}, 'triangles', sum(len(m) for v in I.values() for m in v.values()))
    if a.cache: pickle.dump(I, open(a.cache, 'wb'))
    if not a.no_pack:
        import meshpack
        parts = [meshpack.part(f'{k}.{n}', m.V / 280, m.F, m.N, m.C) if n in COLOURED else meshpack.part(f'{k}.{n}', m.V / 280, m.F, m.N) for k, v in I.items() for n, m in v.items()]
        r = meshpack.write_pack(os.path.join(ROOT, 'src', 'shared', 'CarMeshes', 'kit_equipment'), parts, {'Origin': (0, 0, 0)}); print({k: r[k] for k in ('triangles', 'bytes')})
