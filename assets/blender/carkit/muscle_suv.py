"""Cockpit of a wide muscle utility: gloss panel from the round dials across the centre screen, soft pad swelling out on the
passenger side over a metal strip, stitched roll below, climate panel, T-lever on a high console. Used through `Cabin(kit=muscle_suv, ...)`.
Outlines are pixels of one interior photo, put on the dash surface through its solved camera (`px`), so the proportions are the real ones."""
import numpy as np
import muscle
from interior import LOW, PIANO, facing, grid, plate, quad, rrect
from kit import rgb
from surf import box, join, lathe, rot, rounded, spline, sweep

SOFT, SATIN, LINE, KEY = (43, 43, 45), (118, 113, 108), (186, 184, 182), (52, 52, 55)
EYE, F, YAW, PITCH, ROLL = np.array([-128., 1446, 2035]), 992., .087, .268, -.014
i1, i2 = (lambda *L: [(x / 2.2, 150 + y / 2.2) for x, y in L]), (lambda *L: [(480 + x / 2, 150 + y / 2) for x, y in L])
step = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)); cv = lambda L, u: np.interp(u, *np.array(L, float).T)


def px(u, v, z):
    """Point under photo pixel (u, v): z is a depth or a function z(x, y) of the surface."""
    u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); a, b = (u - 640) / F, (360 - v) / F; c, s = np.cos(ROLL), np.sin(ROLL); a, b = c * a + s * b, c * b - s * a
    c, s = np.cos(PITCH), np.sin(PITCH); y, z0 = b * c - s, -c - b * s; c, s = np.cos(YAW), np.sin(YAW); d = np.stack([c * a - s * z0, y, s * a + c * z0], -1); w = 900.
    for _ in range(12): X = EYE + d * ((w - EYE[2]) / d[..., 2])[..., None]; w = z(X[..., 0], X[..., 1]) if callable(z) else z
    return X


face = lambda x, y: 907 - .25 * (y - 1177) - 46 * step((np.abs(x) - 470) / 290)      # plane of the gloss panel
UP = np.degrees(np.arctan(.25)); b = lambda d: (lambda x, y: face(x, y) + d)
CREST = [(61, 291), (91, 281), (130, 268), (165, 250), (190, 234), (215, 220), (250, 210), (300, 204), (345, 204), (386, 207), (420, 215), (455, 227), (500, 242), (560, 246), (660, 246), (760, 247), (830, 250), (852, 250), (900, 250), (980, 251), (1105, 261), (1180, 272), (1202, 284)]
TOP_ = [(182, 325), (183.5, 300), (191, 264), (205, 243), (222, 230), (245, 221), (291, 213), (345, 213), (400, 218), (445, 231), (477, 247), (500, 250.5), (559, 251), (630, 248), (730, 250), (805, 254), (830, 258), (844, 270), (848.5, 290)]
LOW_ = [(182, 325), (184, 335), (195, 341), (273, 350), (364, 350), (455, 345), (482, 346), (500, 354), (530, 375), (565, 389), (630, 395.5), (730, 396.5), (775, 391.5), (800, 377), (825, 354), (842, 325), (848.5, 290)]


def knob(at, M, r, h, color=(40, 40, 43), ring=LINE):
    k = lambda p, c: (lambda m: m if m.N[:, 2].mean() > 0 else m.flipped())(lathe(p, 12).transform(rot('y', -90))).transform(M).moved(at).color(rgb(c)); return [k([(0, r + 2.5), (3, r + 1), (3, r - 1)], ring), k([(0, r - .5), (h, r - 3), (h - 1, .5)], color)]


def vent(P, z):
    """Air vent with the outline P (photo pixels): thin bright frame, slats, bright slider."""
    c = np.array(P, float); m = c.mean(0); g = lambda k, d: px(*(m + (rounded(c, 5, 2) - m) * k).T, b(z + d)); L = g(1, 1); o = [sweep(np.concatenate([L, L[:2]]), [(-1.5, -1.5), (1.5, -1.5), (1.5, 1.5), (-1.5, 1.5)], up=(0, .3, 1)).color(rgb((112, 111, 110)))]
    q = g(.97, 2); n = np.array([q.mean(0), *q]); o.append(grid(np.stack([q, np.repeat(n[:1], len(q), 0)]), (9, 9, 10), hard=80, toward=(0, 1500, 2500)))
    lo, hi = c[:, 1].min(), c[:, 1].max(); r = rounded(c, 5, 2)
    for t in (.18, .33, .63, .78):
        v = lo + (hi - lo) * t; e = np.concatenate([r, r[:1]]); k = [(p[0] + (s[0] - p[0]) * (v - p[1]) / (s[1] - p[1])) for p, s in zip(e, e[1:]) if (p[1] - v) * (s[1] - v) < 0]
        if len(k) > 1: x0, x1 = min(k) + 2, max(k) - 2; o.append(sweep(px(np.array([x0, (x0 + x1) / 2, x1]), v, b(z + 5)), [(-1.4, -7), (1.4, -7), (1.4, 6), (-1.4, 6)], up=(0, 0, 1)).color(rgb((34, 34, 37))))
    v = lo + (hi - lo) * .48; e = np.concatenate([r, r[:1]]); k = [(p[0] + (s[0] - p[0]) * (v - p[1]) / (s[1] - p[1])) for p, s in zip(e, e[1:]) if (p[1] - v) * (s[1] - v) < 0]; x0, x1, h = min(k) + 1, max(k) - 1, (hi - lo) * .1
    w = rounded([(x0, v - h), (x1, v - h), (x1, v + h), (x0, v + h)], 3, 2); L = px(*w.T, b(z + 11)); o.append(sweep(np.concatenate([L, L[:2]]), [(-1.4, -1.4), (1.4, -1.4), (1.4, 1.4), (-1.4, 1.4)], up=(0, .3, 1)).color(rgb(LINE))); o.append(grid(np.stack([L, np.repeat(L.mean(0)[None], len(L), 0)]), (15, 15, 17), hard=80, toward=(0, 1500, 2500))); return o


def dashboard(c):
    o = []; u = np.array([61, 75, 91, 130, 165, 184, 200, 222, 250, 291, 345, 400, 445, 477, 500, 530, 565, 630, 690, 750, 800, 830, 846, 858, 880, 920, 980, 1040, 1072, 1105, 1150, 1185, 1202], float); H, T = c.dash_half + 32, c.dash_top + 40; mid = (u > 183) & (u < 848)
    x0 = np.interp(u, [61, 353, 660, 1202], [-H, -395, 0, H]); e = x0 / H; hood = np.exp(-((x0 + 395) / 235) ** 6); wing = step((x0 - 130) / 90) * (1 - step((x0 - 480) / 110)); mix = lambda A, B: np.where(mid[:, None], A, B)
    base = np.stack([x0 * .985, T + 4 - 16 * e ** 2, c.cowl[0] + 34 + (c.cowl[1] - c.cowl[0]) * e ** 2], 1); r1 = np.stack([x0, T + 14 - 24 * e ** 2, 700 + 70 * e ** 4], 1); crest = cv(CREST, u); r3 = px(u, crest, b(-4 + 46 * hood)); r2 = (r1 + r3) / 2 + np.outer(9 + 10 * hood, (0, 1, 0))
    t = np.where(mid, cv(TOP_, u), crest + np.interp(u, [61, 182, 858, 1202], [16, 24, 26, 20])); l = np.where(mid, cv(LOW_, u), cv([(61, 362), (182, 352), (849, 366), (870, 357), (960, 352), (1050, 347), (1105, 357), (1202, 358)], u)); roll = cv([(61, 380), (182, 392), (400, 404), (510, 411), (580, 420), (680, 422), (775, 419), (820, 402), (850, 387), (905, 383), (1030, 372), (1180, 365), (1202, 361)], u)
    r4 = mix(px(u, t - 1, b(0)), px(u, t, b(4 + 24 * wing))); r5 = mix(px(u, (t + l) / 2, b(-5)), px(u, (t + l) / 2, b(2 + 30 * wing))); r6 = mix(px(u, l + 1, b(0)), px(u, l, b(-4 + 10 * wing))); r7 = px(u, (l + roll) / 2 + 2, b(12 + 6 * wing)); r8 = px(u, roll, b(17)); r9 = px(u, roll + 22, b(4)); r10 = px(u, roll + 46, b(-34)); r11 = px(u, np.maximum(roll + 130, 540), 850); r12 = r11 + (0, -60, -120)
    G = np.array([base, r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12]); G[:, 0, 0], G[:, -1, 0] = -H, H; col = np.array([SOFT] * 10 + [LOW] * 3, float)[:, None].repeat(len(u), 1); o.append(grid(G, col, hard=36, toward=(0, 1600, 1600)))
    # gloss panel with its bright edge
    w = np.unique(np.r_[np.linspace(182.3, 848.3, 44), 191, 205, 222, 830, 844]); t, l = cv(TOP_, w), cv(LOW_, w); o.append(grid(np.array([px(w, t + (l - t) * k, b(3 + 3 * np.sin(np.pi * k))) for k in np.linspace(0, 1, 5)]), PIANO, hard=60, toward=(0, 1500, 1800)))
    R = rounded(np.array(TOP_ + LOW_[::-1][1:-1], float), 5, 1); L = px(*R.T, b(5)); o.append(sweep(np.concatenate([L, L[:2]]), [(-2, -2), (2, -2), (2, 2), (-2, 2)], up=(0, .3, 1)).color(rgb((74, 74, 77))))
    # dials: sunk lens with three bright rings, red scale on the outer two
    lens = rounded([(198, 328), (200, 300), (211, 266), (236, 243), (282, 231), (353, 227), (423, 233), (462, 253), (478, 284), (481, 316), (476, 334), (353, 342)], 6, 2); M = facing(UP); o.append(grid(np.stack([px(*lens.T, b(7)), np.repeat(px(353, 290, b(7))[None], len(lens), 0)]), (14, 14, 16), hard=80, toward=(0, 1500, 2500))); L = px(*lens.T, b(8)); o.append(sweep(np.concatenate([L, L[:2]]), [(-2, -2), (2, -2), (2, 2), (-2, 2)], up=(0, .3, 1)).color(rgb((112, 111, 111))))
    for s in (-1, 1):
        q = px(353.5 + s * 84, 300, b(9)); arc = lambda r, a0, a1, n: q + np.stack([r * np.cos(np.radians(np.linspace(a0, a1, n))), r * np.sin(np.radians(np.linspace(a0, a1, n))), np.zeros(n)], 1) @ M.T; o.append(sweep(arc(43, -40, 220, 14), [(-1.6, -1), (1.6, -1), (0, 1.6)], up=(0, .3, 1)).color(rgb((150, 149, 148)))); o.append(sweep(arc(38, 90, 178, 6), [(-2.2, -1), (2.2, -1), (0, 1.4)], up=(0, .3, 1)).color(rgb((186, 24, 26))))
    # vents beside the screen and at both ends, screen frame, start button, lamp switch
    va = i2((26, 258), (40, 236), (148, 232), (152, 462), (112, 432), (50, 372), (30, 340)); o += vent(va, 6); o += vent([(1324.5 - x, y + 1) for x, y in va], 6); ve = i2((1212, 276), (1412, 280), (1434, 304), (1432, 388), (1298, 392), (1262, 372), (1222, 326)); o += vent(ve, 14); o += vent([(p[0], p[1]) for p in i1((152, 352), (178, 338), (345, 330), (352, 420), (318, 468), (290, 480), (160, 482))], 14)
    W, H2 = c.screen; q = px(662, 324, b(5)); o.append(plate(rrect(W + 14, H2 + 12, 6, 2), 14, q + M @ (0, 0, 3), M, (8, 8, 9), 2)); o += knob(px(489, 400, b(20)), facing(12), 21, 7, (20, 20, 22)); o += knob(px(148, 440, b(-6)), facing(8), 22, 11, (24, 24, 26), (70, 70, 73))
    # metal strip of the passenger side, seams of the roll and the glove box, latch
    s0, s1 = i2((700, 466), (780, 417), (960, 406), (1140, 396), (1186, 401), (1268, 424)), i2((712, 470), (840, 456), (1000, 441), (1150, 432), (1210, 429), (1274, 426)); w = np.linspace(832, 1112, 15); a, d = cv(s0, w), cv(s1, w); o.append(grid(np.array([px(w, a, b(12)), px(w, a + 1.5, b(24)), px(w, (a + d) / 2, b(27)), px(w, np.maximum(d, a + 2), b(24))]), SATIN, hard=50, toward=(0, 1500, 2500)))
    w = np.linspace(500, 1200, 24); o.append(sweep(px(w, cv([(500, 409), (580, 419), (680, 421), (775, 418), (820, 401), (850, 386), (905, 382), (1030, 371), (1180, 364), (1202, 360)], w) + 1, b(20)), [(-1.6, -1.6), (1.6, -1.6), (0, 1.6)], up=(0, .3, 1)).color(rgb((84, 82, 80))))
    w = np.linspace(790, 1185, 12); o.append(sweep(px(w, cv([(790, 456), (1000, 449), (1185, 440)], w), b(-22)), [(-3, -2), (3, -2), (3, 2), (-3, 2)], up=(0, .3, 1)).color(rgb((10, 10, 11)))); o.append(plate(rounded([(-52, -11), (52, -11), (58, 10), (-58, 10)], 5, 2), 10, px(932, 489, 878), facing(10), (20, 20, 22), 2))
    # climate panel: three ringed knobs, keys, toggle row over a bright line; sockets below
    N = facing(12); q = px(662, 486, 936); m = lambda x, y, z=0: q + N @ np.array([x, y, z], float); o.append(plate(rounded([(-116, 44), (116, 44), (116, -30), (100, -44), (-100, -44), (-116, -30)], 7, 2), 90, m(0, 0), N, (22, 22, 24), 3)); o.append(sweep([m(-110, -30, 2), m(-98, -39, 2), m(98, -39, 2), m(110, -30, 2)], [(-1.4, -1.4), (1.4, -1.4), (1.4, 1.4), (-1.4, 1.4)], up=(0, .3, 1)).color(rgb(LINE)))
    for x, r in ((-97, 15), (0, 13), (97, 15)): o += knob(m(x, 2, 1), N, r, 14)
    for x in (-66, -40, 38, 64): o += [box((20, 14, 3), m(x, y, 1.5), 0, N).color(rgb(KEY)) for y in (12, -8)]
    for i, x in enumerate((-80, -54, -28, 0, 28, 54, 80)): o.append(box((23, 9, 6), m(x, -30, 3), 1, N).color(rgb((150, 30, 24) if i == 3 else KEY)))
    q2 = px(612, 547, 926); o.append(plate(rrect(74, 30, 4, 2), 60, q2, N, (12, 12, 13), 2)); o += [plate(rrect(24, 20, 3, 2), 3, q2 + N @ np.array([x, 0, 2.]), N, (44, 44, 47), 1) for x in (-19, 19)]
    # speakers in the sail panels
    for s in (-1, 1): D = facing(6, -s * 62); at = np.array([s * (H + 6), 1236, 790.]); o += [plate(rrect(74, 74, 36, 5), 8, at, D, (58, 59, 62), 2), plate(rrect(60, 60, 29, 5), 3, at + D @ np.array([0, 0, 1.6]), D, (84, 86, 90), 1)]
    return o


def screens(c):
    """Digital dials in the lens, screen between the two middle vents."""
    M = facing(UP); w, h = c.cluster; W, H = c.screen; return [box((60, 30, 20), px(662, 330, 860), 4).color(rgb(LOW))], quad(w, h, px(353.5, 291, b(8)) + M @ (0, 0, 3.2), M), quad(W, H, px(662, 324, b(5)) + M @ (0, 0, 5.4), M)


def console(c):
    """High console: tray under the sockets, lever on the driver's side, two cup holders beside it, wide armrest."""
    y, o, flat = c.console_y, [], rot('x', -90); up = lambda p, at, color, t=6, bv=2: plate(p, t, at, flat, color, bv)
    zs, ry = [905, 985, 1050, 1090, 1300, 1372], [y + 26, y + 20, y + 10, y + 4, y, y]; rows = [[(-140, c.floor, z), (-134, t - 40, z), (-128, t + 6, z), (-118, t + 12, z), (-106, t + 6, z), (-100, t - 8 - 40 * (z < 1060), z), (100, t - 8 - 40 * (z < 1060), z), (106, t + 6, z), (118, t + 12, z), (128, t + 6, z), (134, t - 40, z), (140, c.floor, z)] for z, t in zip(zs, ry)]
    C = np.ones((len(zs), 12, 1)) * np.array(SOFT, float); C[:, 5:7] = (13, 13, 14); o.append(grid(np.array(rows, float), C, hard=34, toward=(0, 1900, 1500)))
    o += [up(rounded([(-24, -72), (40, -72), (36, 72), (-20, 72)], 14, 3), (-82, y - 2, 1190), (92, 90, 88)), up(rounded([(-20, -68), (36, -68), (32, 68), (-16, 68)], 12, 3), (-82, y - 1, 1190), (18, 18, 20), 5, 1)]
    for z in (1150, 1246): r = lathe([(0, 43), (4, 42), (4, 38.5), (-1, 38), (-1, .5)], 20).transform(rot('z', 90)).moved((26, y - 2, z)); r = r if r.N[:, 1].mean() > 0 else r.flipped(); r.color(rgb((10, 10, 11))); r.C[np.hypot(r.V[:, 0] - 26, r.V[:, 2] - z) > 38.6] = rgb((172, 170, 168)); o.append(r)
    A = [(1330, y - 40), (1332, y + 82), (1350, y + 104), (1420, y + 112), (1690, y + 112), (1722, y + 98), (1728, y - 60)]; g = [[(-124, t - 16, z), (-110, t, z), (0, t + 5, z), (110, t, z), (124, t - 16, z)] for z, t in A]; o.append(grid(np.array(g, float), c.seat_color, hard=60, toward=(0, 1900, 1500)))
    for s in (-1, 1): o.append(grid([[(s * 124, t - 16, z), (s * 128, c.floor, z)] for z, t in A[1:]], LOW, toward=(s * 900, y, 1600)))
    o.append(grid([[(-128, c.floor, 1728), (128, c.floor, 1728)], [(-124, y + 80, 1728), (124, y + 80, 1728)]], LOW, toward=(0, y, 3000))); return o


def shifter(c): return muscle.shifter(c).transform(np.diag([.8, .95, .8]))


def steering_wheel(c):
    """The muscle wheel with a flattened lower rim."""
    m = muscle.steering_wheel(c); y = m.V[:, 1]; k = c.wheel_r * .8; m.V[:, 1] = np.where(y < -k, -k + (y + k) * .52, y); return m
