"""Cockpit of a low mid-engine car: digital cluster in a deep hood, screen turned to the driver on a bright ledge, a wall between the seats that
falls from the dash to the armrest and carries the long row of climate keys, squared steering wheel, toggles instead of a gear lever.
Used through `Cabin(kit=manta, ...)`."""
import numpy as np
from brawler import ring, turned
from interior import LOW, PIANO, facing, grid, hullp, plate, quad, rrect
from kit import rgb
from surf import Mesh, box, join, norm, rot, rounded, spline, sweep

SOFT, DARKM, KEY, LINE, FRAME = (38, 38, 41), (84, 85, 89), (47, 47, 51), (186, 188, 193), (24, 24, 26)
P = lambda c, x, y, z: np.array([x, c.dash_top + y, c.dash_z1 + z], float)
SPINE = [(30, -26, -170), (100, -46, -177), (210, -108, -193), (330, -170, -212), (450, -222, -232), (560, -262, -250), (650, -284, -264)]     # z from the dash edge; top of the wall and console face below it, from the dash top
WALL = (72, 92, 138, 154)                                                # x: foot, inner edge, outer edge, flank of the wall


def stitch(c, pts, color=None): return sweep(spline(pts, 3), [(-1.2, -1), (1.2, -1), (1.2, 1), (-1.2, 1)]).color(rgb(color or c.accent))


def dashboard(c):
    H = c.dash_half; o = []; x = np.array([-1, -.95, -.86, -.80, -.73, -.66, -.5, -.36, -.27, -.22, -.12, 0, .10, .20, .28, .4, .55, .7, .85, .95, 1.]) * H; e = np.abs(x) / H; up = lambda a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    d = up(c.driver - 232, c.driver - 172) * (1 - up(c.driver + 172, c.driver + 236)); right = up(20, 150); end = 70 * e ** 5
    rows = [(-8, None), (2 + 6 * d, -430), (4 + 34 * d, -230), (4 + 52 * d, -70 + 40 * d), (-2 + 50 * d, -40 + 60 * d), (-18 + 42 * d, -36 + 56 * d), (-40 + 26 * d - 24 * (1 - right), -56 - 40 * d), (-66 + 20 * d - 58 * (1 - right), -84 - 36 * d), (-84 - 50 * (1 - right), -58 + 8 * d), (-120 - 40 * (1 - right), -58), (-190, -80), (-300, -160), (-380, -280)]
    G = np.array([np.stack([x, c.dash_top + y - 10 * e ** 4 + 0 * x, (c.cowl[0] + 24 + (c.cowl[1] - c.cowl[0]) * e ** 2) if z is None else c.dash_z1 + z - end + 0 * x], 1) for y, z in rows]); col = np.array([SOFT] * 6 + [(12, 12, 13)] * 2 + [c.accent, c.accent] + [LOW] * 3, float)[:, None].repeat(len(x), 1); o.append(grid(G, col, hard=32, toward=(0, 1600, 1700)))
    k = x > 160; L = G[4][k] + (0, 4, 1); o.append(stitch(c, L)); k = x < c.driver - 180; o.append(stitch(c, G[4][k] + (0, 4, 1)))
    # slim vents over a bright blade: from the wall to the right door, and left of the column
    f = lambda q, y, z: P(c, q, y, z - 70 * (abs(q) / H) ** 5); blade = [(-9, -9), (7, -11), (12, 0), (7, 9), (-9, 9)]
    for a, b, y0, y1, n in ((158, H - 14, -78, -70, 9), (-H + 14, c.driver - 150, -132, -138, 5)):
        q = np.linspace(a, b, n); yy = np.linspace(y0, y1, n); o.append(sweep(np.array([f(u, v, -44) for u, v in zip(q, yy)]), blade, up=(0, 1, 0)).color(rgb(LINE)))
        for v in (18, 28): o.append(sweep(np.array([f(u, w + v, -58) for u, w in zip(q, yy)]), [(-12, -1.6), (4, -1.6), (4, 1.6), (-12, 1.6)], up=(0, 1, 0)).color(rgb((52, 52, 55))))
        for u in np.linspace(a + 90, b - 90, 2 if n > 5 else 1): w = np.interp(u, [a, b], [y0, y1]); p = f(u, w + 23, -50); o.append(box((16, 20, 12), p, 2).color(rgb((112, 113, 117))))
    # keys for lamps and drive, left of the column; start button between cluster and screen
    g = P(c, c.driver - 196, -166, -44); o.append(plate(rrect(104, 22, 9, 2), 8, g, facing(6), PIANO, 2)); o += [box((26, 11, 4), g + np.array([a, 0, 2]), 1, facing(6)).color(rgb(KEY)) for a in (-32, 0, 32)]
    g = P(c, -196, -98, 0); M = facing(10, -14); o += [turned([(0, 21), (5, 20), (6, 16.5)], M, g, LINE), turned([(4, 16.5), (6.5, .5)], M, g, (20, 20, 22))]
    # glove box
    o.append(plate(rounded([(-226, -62), (226, -62), (240, 54), (-240, 54)], 16, 3), 8, P(c, 440, -214, -84), facing(-14), (32, 32, 34), 3)); return o


def screens(c):
    """Cluster in a carbon hood; touch screen on a bright ledge, turned to the driver."""
    w, h = c.cluster; W, H = c.screen; a = facing(17); p = P(c, c.driver, -26, -34); q = lambda x, y, z: p + a @ np.array([x, y, z], float); f = lambda k, s=0: rounded([(-w / 2 - k, h / 2 + k), (w / 2 + k, h / 2 + k), (w / 2 + k + s, 0), (w / 2 + k - 26, -h / 2 - k), (-w / 2 - k + 26, -h / 2 - k), (-w / 2 - k - s, 0)], 14, 3)
    o = [plate(f(9, 4), 60, q(0, 0, -1), a, (9, 9, 10), 1), ring(f(4, 3), f(17, 8), a, q(0, 0, 8), (31, 31, 34)), ring(f(16.5, 8), f(27, 13), a, q(0, 1, 20), FRAME)]
    b = facing(16, -17); s = P(c, -66, -72, 14); o.append(plate(rrect(W + 22, H + 18, 13, 3), 20, s, b, (12, 12, 13), 2.5)); g = lambda x, y, z: s + b @ np.array([x, y, z], float); n = W / 2 + 13; m = -H / 2 - 20
    o.append(sweep(spline([g(-n - 30, m + 2, -6), g(-n * .4, m - 1, 8), g(n * .5, m, 10), g(n - 12, m + 2, 6), g(n + 6, m + 18, 0), g(n + 8, m + 52, -6)], 4), [(-22, -9), (10, -11), (15, 0), (9, 8), (-22, 7)], up=(0, 1, 0)).color(rgb(LINE))); o.append(plate(rrect(44, 9, 3, 2), 5, g(4, m + 12, 9), b, PIANO, 1))
    return o, quad(w, h, q(0, 0, 0), a), quad(W, H, g(0, 1.5, .6), b)


def console(c):
    """Console face in the accent colour, wall with the climate keys on its crest, cup tray, lid, rear wall of the cabin."""
    o = []; fl = c.floor; S = np.array([P(c, 0, t, z)[[1, 2]].tolist() + [c.dash_top + u] for z, t, u in SPINE]); Q = np.array(spline([(0, a, b) for a, b, _ in S], 3)); yt, zz = Q[:, 1], Q[:, 2]; yf = np.interp(zz, S[:, 1], S[:, 2]); f, i, e, r = WALL; ax = lambda z: np.interp(z, S[:, 1], S[:, 2]); slope = np.degrees(np.arctan2(S[0, 2] - S[-1, 2], S[-1, 1] - S[0, 1])); flat = rot('x', slope - 90)
    G = [[(-166, fl, z), (-160, y - 90, z), (-154, y - 14, z), (-142, y, z), (-120, y - 3, z), (f - 12, y - 3, z), (f, y + 4, z), (i - 6, t - 8, z), (i, t, z), (e, t, z), (r - 4, t - 9, z), (r, t - 40, z), (r + 6, fl, z)] for y, t, z in zip(yf, yt, zz)]
    C = np.array([LOW, SOFT] + [c.accent] * 7 + [SOFT] * 3 + [LOW], float)[None].repeat(len(G), 0); o.append(grid(np.array(G, float), C, hard=34, toward=(0, 1900, 1100))); o += [stitch(c, [(-140, y + 1.5, z) for y, z in zip(yf, zz)], LINE if sum(c.accent) < 200 else (30, 30, 32))]
    z1 = zz[-1]; y1, t1 = yf[-1], yt[-1]; o.append(grid([[(x, y, z1) for x, y in ((-154, y1 - 14), (-60, y1 - 3), (f, y1), (i, t1), (e, t1), (r, t1 - 30))], [(x, y1 - 40, z1 + 3) for x in (-154, -60, f, i, e, r)]], c.accent, toward=(0, y1, 9000)))
    # row of keys on the crest
    k0, k1 = 2, len(Q) - 1; strip = Q[k0:k1 + 1].copy(); strip[:, 0] = (i + e) / 2; o.append(sweep(strip, [(-19, -4), (19, -4), (18, 2), (-18, 2)], up=(0, 1, 0)).color(rgb(PIANO))); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(strip, axis=0), axis=1))]; n = 16; L = s[-1] / n
    for j in range(n):
        a = (j + .5) * L; m = np.array([np.interp(a, s, strip[:, d]) for d in range(3)]); u = np.array([np.interp(a + 3, s, strip[:, d]) - np.interp(a - 3, s, strip[:, d]) for d in range(3)]); T = rot('x', np.degrees(np.arctan2(-u[1], u[2])))
        lit = j in (1, 11); o.append(box((31, 5, L - 4.5), m + T @ (0, 3.5, 0), 1.2, T).color(rgb((128, 130, 135) if lit else KEY)))
        if not lit: g = quad(11, 5, m + T @ (0, 6.3, 0), T @ rot('x', -90)); o.append(g.color(rgb((170, 172, 176))))
    # oval with the gear keys and its two toggles, wrist rest with the mode dial, carbon field behind it
    at = lambda x, z, h=0.: np.array([x, ax(z) - 3, z]) + flat @ np.array([0, 0, h]); up = lambda p, x, z, color, h, t=6, b=1.5: plate(p, t, at(x, z, h), flat, color, b); z = c.dash_z1 + 176
    oval = np.array([(-22, 74), (18, 78), (31, 40), (27, -20), (14, -76), (-22, -76), (-33, -30), (-32, 40)], float); o += [up(rounded(oval, 13, 3), -102, z, LINE, 4), up(rounded(oval * .87, 11, 3), -102, z, (14, 14, 15), 5.5)]
    for q, h, w in ((-52, 20, 30), (54, 18, 32)): o.append(box((w, h, 5), at(-103, z + q * .94, 7), 1.5, flat).color(rgb(KEY)))
    o.append(up(rounded([(-52, 62), (54, 62), (54, -30), (-52, -30)], 10, 2), 8, z - 24, (30, 30, 33), 2)); R = [[(-34, -52, 6), (34, -52, 6)], [(-38, 50, 6), (38, 50, 6)], [(-30, -44, 34), (30, -44, 34)], [(-33, 26, 38), (33, 26, 38)], [(-26, 48, 24), (26, 48, 24)], [(-24, -8, 46), (24, -8, 46)]]; o.append(hullp([[at(2, z + 8) + flat @ np.array(v, float) for v in g] for g in R], c.seat_mid)); o.append(box((40, 7, 12), at(2, z - 40, 36), 2, flat).color(rgb(LINE)))
    # cup tray with two wells
    q = z + 196; tray = rounded([(-70, 96), (52, 96), (60, 60), (60, -92), (-58, -92), (-74, 10)], 16, 3); o += [up(tray, -46, q, (50, 50, 53), 7, 10, 3), up(tray * (.92, .94), -46, q, (13, 13, 14), 7.6, 4, 0)]
    for x, v, w in ((-52, 42, 38), (-42, -42, 41)): o += [turned([(0, w + 4), (4, w + 3), (4, w)], flat, at(x, q - v, 8), (66, 66, 70), 22), turned([(3, w), (3, .5)], flat, at(x, q - v, 7.5), (6, 6, 7), 22)]
    # lid between the seats
    y = y1 - 8; A = [(z1 + 2, y - 60, 0), (z1 + 4, y + 8, 0), (z1 + 24, y + 20, 0), (z1 + 330, y + 26, 0), (z1 + 356, y + 10, 0), (z1 + 360, y - 120, 0)]; o.append(grid(np.array([[(-152, t - 22, v), (-146, t - 6, v), (-128, t, v), (0, t + 4, v), (128, t, v), (146, t - 6, v), (152, t - 22, v)] for v, t, _ in A], float), SOFT, hard=50, toward=(0, 1900, 1100)))
    for sx in (-1, 1): o.append(grid([[(sx * 152, t - 22, v), (sx * 160, fl, v)] for v, t, _ in A[1:]], LOW, toward=(sx * 900, y, 1300))); o.append(stitch(c, [(sx * 130, t + 1.5, v) for v, t, _ in A[2:4]], LINE if sum(c.accent) < 200 else None))
    # wall behind the seats with its small window to the engine
    X, B = c.door_x + 6, c.rear_z; Y = [(fl, X), (c.belt - 60, X), (c.belt + 50, X - 60), (c.belt + 160, X - 150), (c.belt + 250, X - 250), (c.belt + 335, X - 420)]; o.append(grid([[(x * w / X, v, B + (v - fl) * .10 - 70 * (abs(x) / X) ** 3) for x in np.linspace(-X, X, 9)] for v, w in Y], (27, 27, 29), hard=50, toward=(0, 900, 0))); a = rot('y', 180) @ rot('x', 5.7)
    o.append(plate(rounded([(-330, -66), (330, -66), (280, 66), (-280, 66)], 24, 3), 4, (0, c.belt + 170, B + (c.belt + 170 - fl) * .10 - 10), a, (52, 58, 64), 1)); return o


def shifter(c):
    """The two toggles inside the oval of gear keys: pulled for forward, pushed for reverse (origin on the console)."""
    slope = np.degrees(np.arctan2(SPINE[0][2] - SPINE[-1][2], SPINE[-1][0] - SPINE[0][0])); T = rot('x', slope - 90); o = []
    for y, h, color in ((13, 24, KEY), (-17, 26, KEY)): o += [box((38, h, 9), T @ (0, y, 4), 3, T).color(rgb(color)), box((32, 5, 4), T @ (0, y + h * .36, 9), 1.5, T).color(rgb(LINE))]
    return join(*o)


def lever(c):
    """Place of the toggles on the console, for `Cabin(lever_at=...)`."""
    S = np.array(SPINE, float); z = 178.; return (-102., c['dash_top'] + np.interp(z, S[:, 0], S[:, 2]) + 5, c['dash_z1'] + z)


def steering_wheel(c):
    """Squared rim, six-sided pad with a bright inlay, two low spokes in bright frames with key fields, metal paddles."""
    R = c.wheel_r; n = 48; t = np.linspace(0, 2 * np.pi, n + 1)[:-1] + np.pi / n; s = lambda v, k: np.sign(v) * np.abs(v) ** k; W = np.stack([R * 1.03 * s(np.cos(t), .66), R * .95 * s(np.sin(t), .70) - 3 * np.cos(t) ** 2, 0 * t], 1); T = norm(np.roll(W, -1, 0) - np.roll(W, 1, 0)); N = np.stack([T[:, 1], -T[:, 0], 0 * t], 1); V, F = [], []
    for i in range(n):
        k = 1 + .10 * np.exp(-((abs(W[i, 0]) - R) / 30) ** 2) * (W[i, 1] > 0)
        for j in range(8): a = 2 * np.pi * j / 8; V.append(W[i] + (N[i] * np.cos(a) * 16.5 + np.array([0, 0, 1]) * np.sin(a) * 17) * k)
        for j in range(8): a, b, d, e = i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) % n * 8 + (j + 1) % 8, (i + 1) % n * 8 + j; F += [(a, b, d), (a, d, e)]
    rim = Mesh(V, F); rim = rim if (rim.N * (rim.V - W.repeat(8, 0))).sum() > 0 else rim.flipped(); rim = rim.color(rgb((30, 30, 32))); top = (np.abs(rim.V[:, 0]) < 14) & (rim.V[:, 1] > 0); rim.C[top] = rgb(c.accent); o = [rim]; I = np.eye(3); sy = lambda L: L + [(-x, y) for x, y in L[::-1] if x]
    pad = np.array(sy([(0, 66), (48, 64), (78, 48), (82, 8), (62, -48), (34, -70), (0, -73)]), float); o += [plate(rounded(pad, 13, 3), 44, (0, 0, 32), I, (32, 32, 34), 12)]; hx = np.array(sy([(0, 37), (34, 36), (46, 16), (32, -30), (14, -39), (0, -40)]), float); o += [plate(rounded(hx, 7, 3), 4, (0, 0, 34), I, LINE, 1.2), plate(rounded(hx * .92, 6, 3), 4, (0, 0, 35), I, (27, 27, 29), 1)]
    for sx in (-1, 1):
        g = lambda L: [(sx * a, b) for a, b in L]; o.append(hullp([[(sx * 62, 36, 20), (sx * 62, 36, 0), (sx * 62, -34, 20), (sx * 62, -34, 0)], [(sx * 128, 16, 12), (sx * 128, 16, -8), (sx * 118, -42, 12), (sx * 118, -42, -8)], [(sx * (R - 4), 4, 6), (sx * (R - 4), 4, -8), (sx * (R - 6), -36, 6), (sx * (R - 6), -36, -8)]], (28, 28, 30)))
        L = np.array(g([(66, 38), (122, 20), (150, 6), (152, -20), (136, -38), (112, -36), (70, -14)]), float); m = L.mean(0); B = rot('y', sx * 5); o += [plate(rounded(L - m, 8, 2), 9, (m[0], m[1], 21), B, LINE, 1.5), plate(rounded((L - m) * (.90, .84), 7, 2), 6, (m[0], m[1], 22.3), B, (18, 18, 20), 1)]
        o.append(plate(rrect(24, 24, 5, 2), 6, (sx * 124, -10, 23.5), B, KEY, 1.5)); o.append(box((6, 17, 5), (sx * 124, -10, 26), 1.5, B).color(rgb((120, 121, 125)))); o += [box((19, 10, 4), (sx * 91, y, 25.5), 1, B @ rot('z', -sx * 16)).color(rgb(KEY)) for y in (18, 5, -8)]
        o.append(sweep([(sx * 86, 22, -32), (sx * 108, 52, -34), (sx * 124, 88, -32)], [(-15, -2), (15, -2), (15, 2), (-15, 2)], up=(0, 0, 1)).color(rgb((150, 152, 157))))
    return join(*o)
