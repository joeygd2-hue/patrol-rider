"""Cockpit of a wide muscle saloon: one metal bezel from the outer vent round the dials and the centre screen, soft dash falling
away on the passenger side, T-lever on a metal console, thick three-spoke wheel. Used through `Cabin(kit=muscle, ...)`.
Outlines are pixels of one interior photo, put on the dash surface through its camera (`px`), so the proportions are the real ones."""
import numpy as np
import interior
from interior import LOW, PIANO, facing, grid, hullp, plate, quad, rrect, torus
from kit import rgb
from surf import box, join, lathe, rot, rounded, spline, sweep

SOFT, SATIN, LINE, KEY = (43, 43, 45), (86, 81, 80), (186, 184, 182), (52, 52, 55)
EYE, F, T = np.array([-26., 1119, 1859]), 805., np.radians(21)
i1, i2 = (lambda L: [(40 + x / 2.5, 120 + y / 2.5) for x, y in L]), (lambda L: [(480 + x / 2, 220 + y / 2) for x, y in L])
step = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))


def px(u, v, z):
    """Point under photo pixel (u, v): z is a depth or a function z(x, y) of the surface."""
    u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); a, b = (u - 640) / F, (360 - v) / F; f, d = np.cos(T) + b * np.sin(T), np.sin(T) - b * np.cos(T); w = 900.
    for _ in range(12): t = (EYE[2] - w) / f; X = EYE[0] + a * t; Y = EYE[1] - d * t; w = z(X, Y) if callable(z) else z
    return np.stack([X, Y, np.broadcast_to(w, np.shape(X))], -1)


face = lambda x, y: 897 + 33 * step((-x - 120) / 200) - .28 * (y - 843)      # plane of the bezel, nearer to the driver at the dials
UP = np.degrees(np.arctan(.28))
TOP_ = [(45, 260), (48, 232), (60, 208), (84, 188), (120, 176), (160, 167), (260, 156), (380, 154), (440, 160), (520, 170), (600, 180), (680, 192), (740, 198), (800, 208), (825, 221), (838, 245), (842, 280)]
LOW_ = [(45, 260), (48, 292), (58, 312), (72, 320), (200, 330), (300, 334), (474, 332), (500, 346), (532, 360), (580, 367), (640, 371), (700, 370), (760, 367), (805, 359), (830, 340), (840, 310), (842, 280)]
cv = lambda L, u: np.interp(u, *np.array(L, float).T)


def vent(at, M, w, h):
    """Upright air vent with a thin bright frame, slats, slider and thumb wheel."""
    at = np.asarray(at, float); q = lambda x, y, z: at + M @ np.array([x, y, z], float)
    o = [plate(rrect(w, h, 13, 2), 26, q(0, 0, 3), M, LINE, 2), plate(rrect(w - 7, h - 7, 11, 2), 4, q(0, 0, 4), M, (12, 12, 13), 0), box((w - 16, 13, 3), q(0, -h / 2 + 14, 5), 0, M).color(rgb((34, 34, 36))), box((w * .4, 7, 7), q(0, -h / 2 + 14, 8), 2, M).color(rgb((66, 66, 69)))]
    for y in np.linspace(-h / 2 + 30, h / 2 - 14, 7): o.append(box((w - 13, 2.8, 9), q(0, y, 6), 0, M @ rot('x', -18)).color(rgb((44, 44, 47))))
    o.append(box((w * .34, 8, 8), q(0, h * .08, 12), 2, M).color(rgb((112, 110, 110)))); return o


def knob(at, M, r, h, color=(40, 40, 43), ring=LINE):
    k = lambda p: (lambda m: m if m.N[:, 2].mean() > 0 else m.flipped())(lathe(p, 16).transform(rot('y', -90))).transform(M).moved(at)
    return [k([(0, r + 2.5), (3, r + 2), (3.5, r - .5)]).color(rgb(ring)), k([(0, r - .5), (h - 3, r - 1.5), (h, r - 4), (h - 1, .5)]).color(rgb(color))]


def dashboard(c):
    o = []; u = np.array([20, 34, 45, 60, 84, 120, 170, 250, 330, 420, 500, 580, 660, 720, 770, 805, 830, 848, 866, 890, 930, 1000, 1080, 1145, 1200, 1236, 1254], float); left = u < 840
    b = lambda d: (lambda x, y: face(x, y) + d); mix = lambda A, k: np.where(left[:, None], A, k); e = np.linspace(-1, 1, len(u))
    x0 = px(u, np.full(len(u), 150), 760)[:, 0]; e = x0 / 770; H = 768
    base = np.stack([x0 * .97, 1004 - 16 * e ** 2, c.cowl[0] + 32 + (c.cowl[1] - c.cowl[0]) * e ** 2], 1); fall = step((x0 - 150) / 330)
    crest = np.where(u < 806, cv(TOP_, u) - 7, np.interp(u, [805, 830, 848, 866, 930, 1000, 1145, 1200, 1254], [202, 205, 208, 211, 218, 228, 236, 240, 252])); zc = np.interp(u, [805, 830, 848, 866, 930, 1254], [885, 872, 852, 836, 812, 806])
    A = px(u, crest, b(21)); C = px(u, crest, zc); r2 = np.where((u < 806)[:, None], A, C); r1 = np.stack([x0, 1012 - 7 * e ** 2 - 46 * fall, 760 + 0 * x0], 1); r1b = (r1 + r2) / 2 + np.stack([0 * u, 9 + 8 * fall, 0 * u], 1)
    p = lambda pts: np.interp(u, *np.array(pts, float).T); r3 = mix(px(u, cv(TOP_, u) + 1, b(0)), px(u, p([(848, 250), (866, 250), (930, 255), (1254, 275)]), p([(848, 868), (866, 862), (930, 858), (1254, 852)])))
    r4 = mix(px(u, (cv(TOP_, u) + cv(LOW_, u)) / 2, b(-4)), px(u, p([(848, 295), (866, 302), (930, 310), (1254, 320)]), p([(848, 885), (866, 886), (1254, 884)]))); low = np.where(left, cv(LOW_, u), p([(848, 338), (866, 350), (890, 356), (930, 361), (1000, 366), (1254, 364)]))
    r5 = mix(px(u, low, b(0)), px(u, low, 892)); r6 = mix(px(u, low + 8, b(13)), px(u, low + 5, 884)); r7 = mix(px(u, np.maximum(low + 26, 385), b(-6)), px(u, low + 14, 872)); r8 = px(u, np.full(len(u), 497), np.where(left, 884, 862)); r9 = r8 + (0, -60, -110)
    G = np.array([base, r1, r1b, r2, r3, r4, r5, r6, r7, r8, r9]); G[:, 0, 0], G[:, -1, 0] = -H, H; G[:, 0, 2] -= 12; col = np.array([SOFT] * 9 + [LOW] * 2, float)[:, None].repeat(len(u), 1); o.append(grid(G, col, hard=34, toward=(0, 1500, 1500)))
    # metal bezel with its bright edge
    w = np.unique(np.r_[np.linspace(45.2, 841.8, 38), 48, 60, 72, 830, 838]); t, l = cv(TOP_, w), cv(LOW_, w); o.append(grid(np.array([px(w, t + (l - t) * k, b(3 + 3 * np.sin(np.pi * k))) for k in np.linspace(0, 1, 5)]), SATIN, hard=60, toward=(0, 1500, 1800)))
    R = np.array(TOP_ + LOW_[::-1][1:-1], float); L = px(*rounded(R, 5, 1).T, b(5)); o.append(sweep(np.concatenate([L, L[:2]]), [(-3, -2.6), (3, -2.6), (3, 2.6), (-3, 2.6)], up=(0, .3, 1)).color(rgb(LINE)))
    M = facing(UP); at = lambda x, y, d=7: px(x, y, b(d))
    for q in ((535, 284.5), (787, 288.5)): o += vent(at(*q), M, 69, 116)
    o += vent(at(111, 262), facing(UP, 6), 74, 106); o += vent(px(1183.5, 294.5, 893), facing(9, -10), 86, 104)
    # dials: dark binnacle with two bright half rings, lettering strip above
    q = at(322, 247); o.append(plate(rounded([(-196, -40), (-170, 58), (-96, 78), (96, 78), (170, 58), (196, -40), (120, -80), (-120, -80)], 34, 4), 14, q, M, (17, 17, 19), 3))
    for s in (-1, 1): a = np.radians(np.linspace(-52, 78, 14)); o.append(sweep(q + np.stack([s * (108 + 78 * np.cos(a)), -4 + 78 * np.sin(a), 0 * a + 3], 1) @ M.T, [(-2, -2), (2, -2), (2, 2), (-2, 2)], up=(0, .3, 1)).color(rgb(LINE)))
    # centre screen frame; start button, lamp switch, small keys
    W, H = (172, 126) if c.layout == 'police' else c.screen; o.append(plate(rrect(W + 9, H + 9, 6, 2), 12, at(661, 288, 5), M, PIANO, 2)); o += knob(px(508, 392, b(4)), facing(12), 23, 6, (24, 24, 26)); o += knob(px(76, 398, b(2)), facing(8), 24, 12, (24, 24, 26), (70, 70, 73)); o.append(plate(rrect(46, 30, 5, 2), 5, px(137, 400, b(2)), facing(8), (18, 18, 20), 1.5)); o += knob(px(174, 401, b(2)), facing(8), 9, 4, (18, 18, 20), (96, 96, 99))
    # audio and climate panel: two bright pill frames, three knobs, keys
    N = facing(19); q = px(657, 437, 934); m = lambda x, y, z=0: q + N @ np.array([x, y, z], float); o.append(plate(rounded([(-141, 66), (141, 66), (124, -68), (-124, -68)], 12, 3), 60, m(0, 0), N, (31, 31, 33), 3))
    up_ = np.array([(-69, 30), (-48, 45), (45, 45), (66, 30), (90, 9), (68, -7), (39, 0), (-39, 0), (-68, -7), (-90, 9)], float); lo_ = np.array([(-95, -19), (-30, -15), (24, -15), (89, -21), (80, -58), (-86, -58)], float)
    for P in (up_, lo_): c0 = P.mean(0); o.append(plate(rounded(P, 6, 2), 5, m(0, 0, 3), N, LINE, 1)); o.append(plate(rounded(c0 + (P - c0) * (1 - 3.4 / np.abs(P - c0).max(0)), 5, 2), 4, m(0, 0, 4), N, (22, 22, 24), .5))
    for x, y, r in ((-80, 11, 20), (75, 9, 20), (-3, -35, 24)): o += knob(m(x, y, 4), N, r, 17)
    for x in (-36, 0, 36): o.append(box((30, 11, 3), m(x, 36, 4.5), 0, N).color(rgb(KEY if x else (150, 30, 24))))
    for x, y in ((-40, 14), (36, 14), (-62, -28), (-62, -47), (50, -28), (50, -47)): o.append(box((26, 11, 3), m(x, y, 4.5), 0, N).color(rgb(KEY)))
    o += [box((86, 1.6, 3), m(0, 24, 4.6), 0, N).color(rgb(LINE)), box((28, 1.6, 3), m(-44, -38, 4.6), 0, N).color(rgb(LINE)), box((28, 1.6, 3), m(38, -38, 4.6), 0, N).color(rgb(LINE))]
    # glove box: seam, latch
    g = i2([(620, 470), (650, 400), (690, 350), (760, 318), (900, 302), (1200, 292), (1530, 290)]); o.append(sweep(px(*np.array(g).T, 882) + (0, -4, 0), [(-3, -2), (3, -2), (3, 2), (-3, 2)], up=(0, .3, 1)).color(rgb((12, 12, 13)))); o.append(plate(rounded([(-62, -13), (58, -13), (64, 10), (50, 15), (-40, 13), (-60, 0)], 6, 2), 8, px(907, 406, 878), facing(4, -3), (20, 20, 22), 2)); return o


def screens(c):
    """Digital dials in the binnacle, screen between the two middle vents."""
    M = facing(UP); w, h = c.cluster; W, H = c.screen; return [box((60, 30, 20), px(661, 300, 860), 4).color(rgb(LOW))], quad(w, h, px(322, 247, lambda x, y: face(x, y) + 7) + M @ (0, 0, 2.6), M), quad(W, H, px(661, 288, lambda x, y: face(x, y) + 5) + M @ (0, 0, 2.2), M)


def console(c):
    if c.layout == 'police': return interior.police_console(c)
    y, o, flat = c.console_y, [], rot('x', -90); up = lambda p, at, color, t=6, b=2: plate(p, t, at, flat, color, b)
    zs = [908, 960, 1090, 1140, 1300, 1420]; ry = [y + 40, y + 28, y + 16, y + 14, y + 10, y + 4]; rows = [[(-140, c.floor, z), (-134, t - 40, z), (-130, t - 6, z), (-118, t, z), (-102, t - 4, z), (-97, t - 16 - 34 * (z < 1100), z), (97, t - 16 - 34 * (z < 1100), z), (102, t - 4, z), (118, t, z), (130, t - 6, z), (134, t - 40, z), (140, c.floor, z)] for z, t in zip(zs, ry)]
    C = np.ones((len(zs), 12, 1)) * np.array(SOFT, float); C[:3, 5:7] = (10, 10, 11); o.append(grid(np.array(rows, float), C, hard=34, toward=(0, 1900, 1500)))
    # metal plate with the boot frame and the tray
    o.append(up(rounded([(-96, -82), (96, -82), (92, 82), (-92, 82)], 8, 2), (0, y + 8, 1218), SATIN, 16, 4)); o.append(sweep([(-97, y + 6, 1137), (97, y + 6, 1137)], [(-3, -3), (3, -3), (3, 3), (-3, 3)]).color(rgb(LINE)))
    o += [up(rounded([(-42, -52), (42, -52), (36, 52), (-36, 52)], 14, 3), (-41, y + 10.5, 1204), LINE), up(rounded([(-37, -47), (37, -47), (31, 47), (-31, 47)], 11, 3), (-41, y + 11.5, 1204), (16, 16, 17), 5, 1), up(rounded([(-33, -56), (33, -56), (29, 56), (-29, 56)], 9, 3), (44, y + 9.5, 1214), (38, 38, 40), 5, 1), up(rounded([(-28, -51), (28, -51), (24, 51), (-24, 51)], 7, 3), (44, y + 10.2, 1214), (13, 13, 14), 4, .5)]
    # cup holders behind a bright arc, armrest
    a = np.linspace(-1, 1, 9); o.append(sweep(np.stack([100 * a, y + 13 + 0 * a, 1318 + 14 * a ** 2], 1), [(-5, -3), (5, -3), (4, 4), (-4, 4)]).color(rgb(LINE))); o.append(up(rrect(196, 112, 12, 3), (0, y + 8, 1382), (24, 24, 26), 10, 3))
    for s in (-1, 1): r = lathe([(0, 43), (4, 42), (4, 38), (-1, 37), (-1, .5)], 20).transform(rot('z', 90)).moved((s * 47, y + 9, 1382)); r = r if r.N[:, 1].mean() > 0 else r.flipped(); r.color(rgb((13, 13, 14))); r.C[np.hypot(r.V[:, 0] - s * 47, r.V[:, 2] - 1382) > 38.5] = rgb((120, 119, 118)); o.append(r)
    A = [(1440, y - 60), (1442, y + 52), (1462, y + 68), (1720, y + 74), (1752, y + 60), (1758, y - 90)]; g = [[(-116, t - 14, z), (-104, t, z), (0, t + 5, z), (104, t, z), (116, t - 14, z)] for z, t in A]; o.append(grid(np.array(g, float), c.seat_color, hard=60, toward=(0, 1900, 1500)))
    for s in (-1, 1): o.append(grid([[(s * 116, t - 14, z), (s * 122, c.floor, z)] for z, t in A[1:]], LOW, toward=(s * 900, y, 1600)))
    o.append(grid([[(-122, c.floor, 1758), (122, c.floor, 1758)], [(-116, y + 50, 1758), (116, y + 50, 1758)]], LOW, toward=(0, y, 3000))); return o


def shifter(c):
    """T-handled lever in a leather boot (origin on the console)."""
    if c.lever == 'column': return interior.shifter(c)
    n = 14; q = np.linspace(0, 2 * np.pi, n + 1); ring = lambda y, a, b, x=0, z=0: [(x + a * np.cos(t), y, z + b * np.sin(t)) for t in q]; boot = grid(np.array([ring(0, 30, 42), ring(10, 29, 38), ring(18, 23, 30, 2), ring(28, 24, 27, 4), ring(40, 16, 18, 8, -4), ring(56, 14, 15, 12, -6)]), (24, 24, 26), hard=50, toward=(0, 300, 900))
    neck = grid(np.array([ring(55, 15.5, 16.5, 12, -6), ring(63, 15.5, 16.5, 13, -7), ring(64, 14, 15, 13, -7), ring(92, 15, 19, 16, -8), ring(112, 19, 21, 16, -8)]), (30, 30, 32), hard=40, toward=(0, 60, 900)); neck.C[neck.V[:, 1] < 63.5] = rgb(LINE)
    L = spline([(-24, 113, -16), (-8, 121, -13), (22, 119, -4), (52, 110, 8), (72, 101, 17)], 4); k = np.interp(np.linspace(0, 1, len(L)), [0, .12, .5, .85, 1], [.62, .95, 1.05, .86, .45]); g = sweep(L, rounded([(-19, -15), (19, -15), (19, 15), (-19, 15)], 11, 3), up=(0, 1, 0), scale=k).color(rgb((27, 27, 29))); top = sweep(L[1:-2] + (0, 13.5, 0), rounded([(-11, -3), (11, -3), (11, 3), (-11, 3)], 3, 2), up=(0, 1, 0), scale=k[1:-2]).color(rgb((58, 57, 58)))
    return join(boot, neck, g, top, box((12, 14, 16), (-24, 104, -12), 4).color(rgb((150, 148, 146))))


def steering_wheel(c):
    """Thick rim, large pad with a bright ring, metal-framed key fields, split lower spoke with a bright edge."""
    R = c.wheel_r - 17; I = np.eye(3); sy = lambda P: P + [(-x, y) for x, y in P[::-1] if x]; o = [torus(R, 17, 36, 8, 0, 1.05).color(rgb((23, 23, 25)))]
    pad = sy([(0, 66), (62, 62), (89, 44), (90, -5), (81, -58), (60, -90), (0, -105)]); ring = sy([(0, 38), (32, 38), (54, 32), (62, 12), (59, -11), (47, -43), (27, -63), (0, -68)]); P = np.array(ring, float)
    o += [plate(rounded(pad, 14, 3), 44, (0, 0, 32), I, (33, 33, 35), 11), plate(rounded(ring, 8, 3), 4, (0, 0, 34), I, (206, 206, 210), 1.5), plate(rounded(P * .93 + (0, -1), 7, 3), 4, (0, 0, 35.2), I, (30, 30, 32), 1), plate(rounded([(-30, -58), (30, -58), (20, -50), (-20, -50)], 3, 2), 3, (0, 0, 36.5), I, (206, 206, 210), 1)]
    for s in (-1, 1):
        f = lambda L: [(s * x, y) for x, y in L]; B = rot('y', s * 7); at = lambda z: (0, 0, z)
        o.append(hullp([[(s * 70, 45, 20), (s * 70, 45, 0), (s * 70, -48, 20), (s * 70, -48, 0)], [(s * 140, 44, 12), (s * 140, 44, -6), (s * 140, -38, 12), (s * 140, -38, -6)], [(s * (R - 3), 22, 8), (s * (R - 3), 22, -8), (s * (R - 3), -16, 8), (s * (R - 3), -16, -8)]], (26, 26, 28)))
        for L, z, cc, b in (([(74, 35), (130, 35), (158, 15), (163, -6), (149, -29), (74, -46)], 24.5, (134, 128, 126), 1.5), ([(74, 31), (128, 31), (152, 12), (152, 0), (74, -10)], 26, (24, 24, 26), 1), ([(92, -17), (154, -7), (146, -25), (92, -37)], 26, (24, 24, 26), 1)): L = np.array(f(L), float); c0 = L.mean(0); o.append(plate(rounded(L - c0, 4, 2), 8, (c0[0], c0[1], z - .05 * abs(c0[0])), rot('y', s * 5), cc, b))
        for x, y in ((92, 14), (113, 14), (133, 10), (103, 0), (124, 0)): o.append(box((17, 9, 3), (s * x, y + 4, 27 - .07 * x), 0, B).color(rgb((56, 56, 59))))
        for x in (103, 121, 138): o.append(box((14, 12, 3), (s * x, -23 + (x - 103) * .12, 27 - .07 * x), 0, B).color(rgb((56, 56, 59))))
        o.append(hullp([[(s * 28, -84, 18), (s * 56, -84, 18), (s * 28, -84, 0), (s * 56, -84, 0)], [(s * 22, -R + 4, 10), (s * 48, -R + 4, 10), (s * 22, -R + 4, -6), (s * 48, -R + 4, -6)]], (34, 34, 36)))
    o.append(hullp([[(-46, -144, 13), (46, -144, 13), (-46, -144, -4), (46, -144, -4)], [(-40, -R + 2, 10), (40, -R + 2, 10), (-40, -R + 2, -6), (40, -R + 2, -6)]], (34, 34, 36)))
    U = spline([(-55, -92, 19), (-50, -140, 15.5), (-38, -160, 13), (0, -164, 13), (38, -160, 13), (50, -140, 15.5), (55, -92, 19)], 4); o.append(sweep(U, [(-2, -2), (2, -2), (2, 2), (-2, 2)], up=(0, 0, 1)).color(rgb(LINE))); return join(*o)
