"""Cockpit of a big two-door muscle coupe: two round dials behind a figure-of-eight bezel, centre stack turned towards the driver in a thick
satin frame (vent, screen, vent), climate pad climbing up from the console, metal console plate, flat-bottomed wheel, manual lever.
Used through `Cabin(kit=brawler, ...)`; the dials sit where the game draws its two round gauges."""
import numpy as np
from interior import LOW, PIANO, facing, grid, hullp, plate, quad, rrect, torus
from kit import rgb
from surf import box, join, lathe, rot, rounded, spline, sweep

SOFT, SATIN, DARKM, KEY, LINE = (40, 40, 42), (158, 160, 165), (84, 85, 89), (50, 50, 53), (196, 197, 200)
P = lambda c, x, y, z: np.array([x, c.dash_top + y, c.dash_z1 + z], float)


def turned(profile, M, at, color, seg=22):
    m = lathe(profile, seg).transform(rot('y', -90)); m = m if m.N[:, 2].mean() > 0 else m.flipped(); return m.transform(M).moved(at).color(rgb(color))


def knob(at, M, r, h=16): return [turned([(0, r + 2), (3, r + 1.5), (3.5, r - 1)], M, at, LINE), turned([(0, r - 1), (h - 3, r - 2.5), (h, r - 5), (h - 1, .5)], M, at, (34, 34, 36))]


def vent(at, M, w, h):
    at = np.asarray(at, float); q = lambda x, y, z: at + M @ np.array([x, y, z], float); o = [plate(rrect(w, h, 8, 2), 24, q(0, 0, 2), M, DARKM, 2), plate(rrect(w - 6, h - 6, 6, 2), 4, q(0, 0, 3), M, (10, 10, 11), 0)]
    n = max(3, int(h / 17)); o += [box((w - 9, 3, 11), q(0, y, 6), 0, M @ rot('x', -20)).color(rgb((40, 40, 43))) for y in np.linspace(-h / 2 + 14, h / 2 - 12, n)]; o.append(box((w * .42, 10, 9), q(0, 0, 12), 2, M).color(rgb((120, 121, 125)))); return o


def ring(inner, outer, M, at, color):
    """Panel between two outlines, matched by angle: hides the corners of the display behind it."""
    t = np.linspace(0, 2 * np.pi, 61); f = lambda Q: (lambda Q, a: np.stack([np.interp(t, a, Q[:, i]) for i in (0, 1)], 1))(*(lambda Q: (lambda a: (Q[np.argsort(a)][[-1, *range(len(Q)), 0]], np.r_[np.sort(a)[-1] - 2 * np.pi, np.sort(a), np.sort(a)[0] + 2 * np.pi]))(np.arctan2(Q[:, 1], Q[:, 0]) % (2 * np.pi)))(np.asarray(Q, float)))
    return grid(np.array([[np.asarray(at, float) + M @ np.array([x, y, z]) for x, y in f(Q)] for Q, z in ((inner, -14), (inner, 0), (outer, 8))]), color, hard=30, toward=np.asarray(at, float) + M @ np.array([0, 0, 900.]))


def dashboard(c):
    H = c.dash_half; o = []; x = np.array([-1, -.95, -.86, -.80, -.72, -.62, -.50, -.40, -.31, -.25, -.20, -.12, 0, .12, .20, .26, .36, .5, .66, .82, .93, 1.]) * H; e = np.abs(x) / H; s = lambda a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    d = s(c.driver - 236, c.driver - 180) * (1 - s(c.driver + 176, c.driver + 226)); m = s(-196, -150) * (1 - s(150, 206)); q = 1 - s(150, 330); end = 44 * e ** 6      # driver's hood, centre stack, falling away to the passenger
    rows = [(-10, None, 0), (6, -210, 0), (8 + 22 * d, -140, 1), (4 + 40 * d + 6 * m, -58 + 24 * d + 12 * m, 1), (-10 + 40 * d + 8 * m - 26 * (1 - q), -40 + 26 * d + 12 * m - 18 * (1 - q), 1), (-24 + 38 * d + 10 * m - 30 * (1 - q), -46 - 52 * d - 6 * (1 - q), 1), (-64 + 24 * d - 10 * (1 - q), -72 - 36 * d + 10 * m, 1), (-124 + 18 * d, -76 - 6 * d + 22 * m, 1), (-150, -56 + 12 * d + 14 * m, 1), (-236, -56 + 26 * m, 1), (-262, -66 + 28 * m, 1), (-350, -130, 1), (-392, -210, 1)]
    G = np.array([P(c, 0, 0, 0) * (0, 1, 0) + np.stack([x, y - 10 * e ** 6 + 0 * x, (c.cowl[0] + 24 + (c.cowl[1] - c.cowl[0]) * e ** 2) if z is None else c.dash_z1 + z - end + 0 * x], 1) for y, z, _ in rows]); o.append(grid(G, np.array([SOFT] * 9 + [(34, 34, 36)] * 2 + [LOW] * 2, float)[:, None].repeat(len(x), 1), hard=34, toward=(0, 1600, 1700)))
    # stitched line along the front of the roll
    L = np.stack([x, G[4, :, 1] + 5, G[4, :, 2] + 1.5], 1)[1:-1]; o.append(sweep(spline(L, 2), [(-1.2, -1), (1.2, -1), (1.2, 1), (-1.2, 1)]).color(rgb((112, 40, 40))))
    # centre stack turned to the driver
    M = facing(13, -13); at = P(c, 8, -92, -8); q = lambda a, b, z=0: at + M @ np.array([a, b, z], float); F = np.array([(-150, 86), (146, 86), (160, 52), (154, -52), (122, -92), (-92, -92), (-138, -66), (-164, 8)], float)
    o += [plate(rounded(F, 26, 4), 70, q(0, 0, 0), M, SATIN, 5), plate(rounded(F * (.90, .84) + (5, 7), 18, 4), 6, q(0, 0, 2), M, (20, 20, 22), 1.5)]
    for a in (-116, 116): o += vent(q(a, 6, 4), M, 42, 116); o += [box((30, 8, 4), q(a, -62, 5), 1, M).color(rgb(KEY))]
    # outer vents, lamp switch, start button
    for sx in (-1, 1): o += vent(P(c, sx * (H - 62), -58 + 14 * (sx < 0), -76), facing(8, -sx * 10), 92, 62)
    o += knob(P(c, c.driver - 214, -178, -46), facing(4), 20); g = P(c, -196, -180, -36); o += [turned([(0, 21), (4, 20), (5, 17)], facing(10), g, LINE), turned([(3, 17), (5, .5)], facing(10), g, (22, 22, 24))]
    # glove box
    o.append(plate(rounded([(-232, -58), (232, -58), (244, 50), (-244, 50)], 16, 3), 8, P(c, 410, -204, -56), facing(-4), (36, 36, 38), 3)); o.append(plate(rrect(74, 15, 5, 2), 6, P(c, 410, -172, -50), facing(-4), PIANO, 1.5))
    # climate pad in a bright frame on the slope of the console
    N = facing(46, 0); at2 = np.array([0, c.console_y + 92, c.dash_z1 + 78.]); r = lambda a, b, z=0: at2 + N @ np.array([a, b, z], float); o += [plate(rounded([(-98, 62), (98, 62), (88, -62), (-88, -62)], 20, 4), 44, r(0, 0, 0), N, SATIN, 3), plate(rounded([(-91, 55), (91, 55), (81, -55), (-81, -55)], 15, 4), 5, r(0, 0, 2), N, (22, 22, 24), 1.5)]
    for a, b, w in ((-58, 26, 17), (-46, -24, 22), (46, -24, 22)): o += knob(r(a, b, 2), N, w)
    for j, b in enumerate((38, 20, 2, -16, -36)):
        for i, a in enumerate((-16, 8, 32, 58) if j < 2 else (-12, 12)): o.append(box((21, 13, 5), r(a, b, 4), 1.5, N).color(rgb((150, 28, 24) if (i, j) == (1, 0) else KEY)))
    return o


def screens(c):
    """Two round dials in a figure-of-eight bezel with a bright lip; touch screen between the vents of the stack."""
    w, h = c.cluster; W, H = c.screen; M = facing(13); at = P(c, c.driver, -40, -58); k = h / 380.; cx, R = w / 2 - 200 * k, 184 * k; a = lambda lo, hi: np.radians(np.linspace(lo, hi, 15)); f = lambda r: np.concatenate([np.stack([cx + r * np.cos(a(-128, 128)), r * np.sin(a(-128, 128))], 1), np.stack([-cx + r * np.cos(a(52, 308)), r * np.sin(a(52, 308))], 1)])
    q = lambda z: at + M @ np.array([0, 0, z], float); o = [ring(f(R), rounded([(-214, 74), (214, 74), (222, -20), (190, -84), (-190, -84), (-222, -20)], 34, 4), M, q(17), (23, 23, 25))]; e = f(R + 1.5); e = np.concatenate([e, e[:2]]); o.append(sweep(np.array([q(18.5) + M @ np.array([x, y, 0]) for x, y in e]), [(-2.4, -2), (2.4, -2), (2.4, 2.4), (-2.4, 2.4)], up=M @ np.array([0, 0, 1.])).color(rgb(LINE)))
    B = facing(13, -13); s = P(c, 8, -92, -8) + B @ np.array([0, 6, 6.5]); o.append(plate(rrect(W + 9, H + 9, 5, 2), 5, s - B @ (0, 0, 1), B, PIANO, 1.5)); return o, quad(w, h, at, M), quad(W, H, s + B @ (0, 0, 1.2), B)


def console(c):
    y, fl = c.console_y, c.floor; o = []; flat = rot('x', -90); z0 = c.dash_z1; up = lambda p, at, color, t=6, b=2: plate(p, t, at, flat, color, b); zs = [z0 - 60, z0 + 10, z0 + 60, z0 + 130, z0 + 190, z0 + 330, z0 + 470]; ys = [y + 150, y + 126, y + 96, y + 34, y + 12, y + 6, y + 2]; ws = [112, 112, 114, 118, 122, 124, 124]
    G = [[(-w - 10, fl, z), (-w - 4, t - 46, z), (-w, t - 6, z), (-w + 12, t, z), (-w + 26, t - 3, z), (w - 26, t - 3, z), (w - 12, t, z), (w, t - 6, z), (w + 4, t - 46, z), (w + 10, fl, z)] for z, t, w in zip(zs, ys, ws)]; o.append(grid(np.array(G, float), SOFT, hard=34, toward=(0, 1900, 1500)))
    # metal plate: lever field with bright rim, tray, two cup holders in one waisted opening
    a = lambda z: y + 12 - (z - z0 - 190) * .028; top = lambda p, x, z, color, d=0, t=6, b=1.5: up(p, (x, a(z) + d, z), color, t, b); z1 = z0 + 262
    o += [top(rounded([(-96, -92), (96, -92), (96, 196), (-96, 196)][::1], 9, 2), 0, z1, (0, 0, 0), -9), top(rounded([(-94, -186), (94, -186), (92, 88), (-92, 88)], 12, 3), 0, z1, (128, 130, 135), 1, 12, 3), top(rounded([(-82, -72), (82, -72), (72, 74), (-74, 74)], 16, 3), 0, z1 - 8, LINE, 3.5), top(rounded([(-78, -68), (78, -68), (68, 70), (-70, 70)], 13, 3), 0, z1 - 8, (18, 18, 20), 4.5, 6, 1), top(rounded([(-24, -58), (24, -58), (20, 56), (-20, 56)], 9, 3), 46, z1 - 6, (10, 10, 11), 5.5, 6, .5)]
    for x, z in ((-34, z1 + 104), (36, z1 + 136)):
        o += [turned([(0, 45), (3, 44), (3, 40), (-2, 39)], flat, (x, a(z) + 6, z), LINE, 24), turned([(3.2, 39.5), (3.2, .5)], flat, (x, a(z) + 5, z), (12, 12, 13), 24)]
    # armrest
    A = [(z0 + 480, y - 60), (z0 + 482, y + 44), (z0 + 506, y + 66), (z0 + 760, y + 74), (z0 + 792, y + 58), (z0 + 798, y - 90)]; g = [[(-120, t - 16, z), (-106, t, z), (0, t + 5, z), (106, t, z), (120, t - 16, z)] for z, t in A]; o.append(grid(np.array(g, float), c.seat_color, hard=60, toward=(0, 1900, 1500)))
    for s in (-1, 1): o.append(grid([[(s * 120, t - 16, z), (s * 128, fl, z)] for z, t in A[1:]], LOW, toward=(s * 900, y, 1600)))
    o.append(grid([[(-128, fl, z0 + 798), (128, fl, z0 + 798)], [(-120, y + 46, z0 + 798), (120, y + 46, z0 + 798)]], LOW, toward=(0, y, 3200))); return o


def shifter(c):
    """Manual lever: leather boot with a bright collar, round leather knob with a flat metal cap (origin on the console)."""
    n = 14; q = np.linspace(0, 2 * np.pi, n + 1); ring_ = lambda y, a, b, x=0, z=0: [(x + a * np.cos(t), y, z + b * np.sin(t)) for t in q]; boot = grid(np.array([ring_(0, 38, 46), ring_(9, 36, 43), ring_(20, 27, 32), ring_(30, 27, 30), ring_(44, 18, 19, 2, -2), ring_(58, 15, 15, 2, -3)]), (24, 24, 26), hard=50, toward=(0, 300, 900))
    r = lambda p, color: (lambda m: m if m.N[:, 1].mean() > 0 else m.flipped())(lathe(p, 18).transform(rot('z', 90))).moved((2, 0, -3)).color(rgb(color)); return join(boot, r([(56, 16), (57, 17), (66, 15), (67, 9)], LINE), r([(64, 9), (92, 9.5), (97, 17), (106, 25), (120, 28.5), (132, 26), (139, 19)], (27, 27, 29)), r([(138.5, 20), (142, 19), (143, .5)], (150, 151, 155)))


def steering_wheel(c):
    """Thick rim with a flat bottom, small shield-shaped pad with a bright edge, two bright lower spokes, key fields."""
    R = c.wheel_r - 17; I = np.eye(3); rim = torus(R, 17, 40, 8, 0, 1.05); lo = rim.V[:, 1] < -R * .82; rim.V[lo, 1] = -R * .82 + (rim.V[lo, 1] + R * .82) * .42; rim.color(rgb((23, 23, 25))); o = [rim]; sy = lambda L: L + [(-x, y) for x, y in L[::-1] if x]
    o += [plate(rounded(sy([(0, 62), (54, 60), (84, 44), (88, 6), (66, -40), (36, -74), (0, -80)]), 16, 3), 42, (0, 0, 30), I, (33, 33, 35), 11), plate(rounded(sy([(0, 34), (36, 32), (44, 8), (30, -28), (0, -42)]), 10, 3), 4, (0, 0, 32), I, (112, 113, 117), 1.5), plate(rounded(sy([(0, 31), (33.5, 29.5), (41, 8), (28, -26), (0, -39)]), 9, 3), 4, (0, 0, 33.2), I, (30, 30, 32), 1)]
    for s in (-1, 1):
        B = rot('y', s * 7); o.append(hullp([[(s * 68, 44, 19), (s * 68, 44, 0), (s * 68, -22, 19), (s * 68, -22, 0)], [(s * 138, 38, 12), (s * 138, 38, -6), (s * 138, -20, 12), (s * 138, -20, -6)], [(s * (R - 3), 28, 8), (s * (R - 3), 28, -8), (s * (R - 3), -10, 8), (s * (R - 3), -10, -8)]], (26, 26, 28)))
        L = np.array([(s * a, b) for a, b in ((76, 34), (132, 32), (146, 14), (138, -10), (82, -18))], float); m = L.mean(0); o.append(plate(rounded(L - m, 7, 2), 8, (m[0], m[1], 22), rot('y', s * 5), (18, 18, 20), 1.5))
        for a, b in ((92, 18), (112, 18), (130, 15), (92, 0), (112, 0), (130, 0)): o.append(box((15, 11, 3), (s * a, b, 28.5 - .07 * a), 0, B).color(rgb((56, 56, 59))))
        o.append(hullp([[(s * 30, -58, 19), (s * 58, -40, 19), (s * 30, -58, 2), (s * 58, -40, 2)], [(s * 56, -R * .80, 9), (s * 92, -R * .74, 9), (s * 56, -R * .80, -7), (s * 92, -R * .74, -7)]], (30, 30, 32))); o.append(hullp([[(s * 38, -58, 22), (s * 52, -49, 22), (s * 38, -58, 17), (s * 52, -49, 17)], [(s * 64, -R * .78, 12), (s * 82, -R * .75, 12), (s * 64, -R * .78, 7), (s * 82, -R * .75, 7)]], SATIN))
    return join(*o)
