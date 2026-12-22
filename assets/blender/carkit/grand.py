"""Cockpit of a grand tourer: two rounded dash pods divided by a thin metal spine that runs from the console up to the
windscreen with four dials on it, hooded cluster, crescent vents. Used through `Cabin(kit=grand, ...)`, measurements as `interior.Cabin`."""
import numpy as np
from interior import CARBON, LOW, PIANO, SILVER, TOP, facing, grid, hullp, plate, quad, rrect
from kit import rgb
from surf import Mesh, box, facet, join, lathe, norm, rot, rounded, spline, sweep

METAL, KNOB = (176, 179, 184), (206, 208, 212)
OVAL = np.stack([np.cos(np.linspace(0, 2 * np.pi, 24, endpoint=False)), np.sin(np.linspace(0, 2 * np.pi, 24, endpoint=False))], 1)


def spine(c):
    """Centre line of the metal spine: rows (z, y, half width), smoothed."""
    y, z1, T = c.console_y, c.dash_z1, c.dash_top
    P = [(z1 + 440, y + 8, 15), (z1 + 395, y + 14, 23), (z1 + 330, y + 34, 27), (z1 + 230, y + 104, 26), (z1 + 120, y + 196, 26), (z1 + 30, y + 272, 29), (z1 - 50, T - 34, 38), (z1 - 130, T + 4, 56), (z1 - 230, T + 13, 82), (z1 - 330, T + 9, 104)]
    return spline(np.array(P, float), 3)


def slope(c, t):
    """Point on the spine at dash_z1 + t and the frame standing on it (z = away from the surface)."""
    S = spine(c); S = S[np.argsort(S[:, 0])]; z = c.dash_z1 + t; y = np.interp(z, S[:, 0], S[:, 1]); d = np.interp(z + 12, S[:, 0], S[:, 1]) - np.interp(z - 12, S[:, 0], S[:, 1]); return np.array([0, y, z]), facing(np.degrees(np.arctan2(24, -d)))


def knob(at, M, r, h, glass=None):
    k = lathe([(0, r * .92), (h * .3, r), (h * .85, r), (h, r * .9), (h * .96, r * .78), (h * .96, .5)], 22).transform(rot('y', -90)); k = k if k.V[:, 2].max() > h * .5 else k.transform(np.diag([1., 1, -1])); o = [k.transform(M).moved(at).color(rgb(KNOB))]
    if glass: o.append(plate(OVAL * r * .74, 1.2, np.asarray(at) + M @ (0, 0, h * .96 + 1), M, glass, 0))
    return o


def dashboard(c):
    T, z0, z1, H = c.dash_top, c.dash_z0, c.dash_z1, c.dash_half; o = []
    x = np.array([-1, -.95, -.86, -.74, -.62, -.50, -.38, -.27, -.19, -.13, -.08, 0, .08, .13, .19, .27, .38, .50, .62, .74, .86, .95, 1.]) * H; e = np.abs(x) / H
    left = np.array([(-190, 0), (-120, -6), (-84, -16), (-70, -34), (-88, -62), (-90, -112), (-74, -160), (-84, -212), (-190, -335)], float); right = np.array([(-190, 0), (-124, -10), (-68, -38), (-30, -82), (-10, -126), (-8, -168), (-24, -208), (-70, -246), (-190, -335)], float)
    k = np.clip((x - 40) / 110, 0, 1); k = k * k * (3 - 2 * k); valley = np.exp(-(x / 78) ** 2); rows = []
    for i in (0, 1): rows.append(np.stack([x, T + 6 - 4 * i + 0 * x, c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 26 + 60 * i], 1))
    for i, (a, b) in enumerate(zip(left, right)): d = a[None] * (1 - k[:, None]) + b[None] * k[:, None]; rows.append(np.stack([x, T + d[:, 1] - 12 * e ** 3, z1 + d[:, 0] - 78 * e ** 4 - valley * np.interp(i, [0, 2, 8], [0, 70, 90])], 1))
    o.append(grid(np.array(rows), np.array([TOP] * 7 + [LOW] * 4, float)[:, None].repeat(len(x), 1), hard=60, toward=(0, 1500, 1500)))
    # metal line round each pod, crescent vents beside the spine, slats at the ends, glove box line
    for s in (-1, 1):
        M = facing(8, -s * 38); at = np.array([s * 112, T - 122, z1 - 58.]); A = np.stack([OVAL[:, 0] * 17 - s * 5 * OVAL[:, 1] ** 2, OVAL[:, 1] * 50], 1); o += [plate(A, 14, at, M, METAL, 3), plate(A * (.72, .86), 5, at + M @ (0, 0, 2), M, (6, 6, 7))] + [box((22, 2.4, 5), at + M @ (0, v, 5), .8, M).color(rgb((92, 94, 100))) for v in (-24, -8, 8, 24)]
        M = facing(16, -s * 20); at = np.array([s * (H - 78), T - 74, z1 - 128.]); o += [plate(OVAL * (62, 25), 16, at, M, (52, 53, 58), 3), plate(OVAL * (54, 18), 5, at + M @ (0, 0, 2), M, (6, 6, 7))] + [box((86, 2.4, 6), at + M @ (0, v, 5), .8, M).color(rgb((46, 46, 50))) for v in (-7, 0, 7)]
    P = [(x0, T - y0, z1 + dz) for x0, y0, dz in ((150, 60, -52), (240, 36, -58), (380, 30, -56), (520, 40, -64), (612, 70, -78))]; o.append(sweep(spline(np.array(P, float), 4), [(-2.5, -2.5), (2.5, -2.5), (2.5, 2.5), (-2.5, 2.5)]).color(rgb((104, 106, 112))))
    P = [(x0, T - y0, z1 + dz) for x0, y0, dz in ((150, 226, -34), (300, 218, -24), (460, 218, -32), (600, 214, -76))]; o.append(sweep(spline(np.array(P, float), 4), [(-2, -2), (2, -2), (2, 2), (-2, 2)]).color(rgb((8, 8, 9))))
    # hood over the cluster: a curved visor that reaches towards the driver
    u = np.linspace(-1, 1, 15); a = np.sqrt(np.clip(1 - u ** 2, 0, 1)); V = []
    for t in (0, .25, .5, .75, 1): V.append(np.stack([c.driver + u * (196 - 14 * t), T - 24 + a ** .7 * (30 + 38 * np.sin(np.pi / 2 * min(1, t * 1.3))), z1 - 230 + t * (196 + 34 * a)], 1))
    top = np.array(V); lip = top[-1] - [0, 7, 3]; und = np.stack([c.driver + u * 168, T - 32 + a ** .7 * 52, 0 * u + z1 - 96], 1); o += [grid(top, TOP, hard=60, toward=(c.driver, 2500, 900)), grid(np.array([top[-1], lip]), METAL, hard=60, toward=(c.driver, T, 2500)), grid(np.array([lip, und]), (10, 10, 11), hard=60, toward=(c.driver, 0, 900))]
    return o


def screens(c):
    """Cluster below the hood; the police computer is a slim tablet on an arm beside the spine."""
    w, h = c.cluster; W, H = c.screen; T, z1 = c.dash_top, c.dash_z1; a = facing(20); p = np.array([c.driver, T - 26, z1 - 60.]); o = [plate(rounded([(-w / 2 - 16, -h / 2 + 8), (-w / 2 + 6, -h / 2 - 12), (w / 2 - 6, -h / 2 - 12), (w / 2 + 16, -h / 2 + 8), (w / 2 + 2, h / 2 + 10), (-w / 2 - 2, h / 2 + 10)], 14, 3), 46, p, a, PIANO, 3)]
    b = facing(16, -24); q = np.array([186., T - 28, z1 + 34]); o += [plate(rrect(W + 20, H + 18, 10, 3), 16, q, b, PIANO, 3), sweep([(150, T - 130, z1 - 40), (168, T - 100, z1 + 4), q + b @ (0, 0, -14)], [(-9, -5), (9, -5), (9, 5), (-9, 5)]).color(rgb((40, 41, 45)))]
    return o, quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 0, 2.5), b)


def console(c):
    """Low leather tunnel, metal spine with four dials and start button, open pocket below it, cup tray."""
    w, y, z1 = c.tunnel_w / 2, c.console_y, c.dash_z1; o = []; rows = []
    for z, k, d in ((z1 - 120, .62, -10), (z1 + 60, .66, -4), (z1 + 240, .80, 0), (z1 + 420, 1, 0), (z1 + 760, 1.02, 2), (z1 + 960, 1, -6)): rows.append([(-w * k - 16, c.floor, z), (-w * k - 8, y + d - 70, z), (-w * k + 4, y + d - 16, z), (-w * k + 26, y + d, z), (0, y + d + 5, z), (w * k - 26, y + d, z), (w * k - 4, y + d - 16, z), (w * k + 8, y + d - 70, z), (w * k + 16, c.floor, z)])
    o.append(grid(np.array(rows, float), LOW, hard=60, toward=(0, 1800, 900))); S = spine(c)
    band = np.array([[(-b - 3, h - 11, z), (-b, h - 2, z), (-b * .5, h + 2, z), (b * .5, h + 2, z), (b, h - 2, z), (b + 3, h - 11, z)] for z, h, b in S]); o.append(grid(band, METAL, hard=70, toward=(0, 2200, 1700)))
    for s in (-1, 1):   # carbon flanks, wider towards the tunnel
        low = np.interp(S[:, 0], [z1 - 60, z1 + 60, z1 + 440], [c.dash_top - 330, y - 6, y - 6]); g = np.array([[(s * (b + 3), h - 11, z), (s * (b + 10), h - 11 - .35 * max(h - 11 - l, 0), z), (s * (b + 34), l, z)] for (z, h, b), l in zip(S, low)]); g = g[S[:, 0] > z1 - 170]; o.append(grid(g, CARBON, hard=70, toward=(s * 3000, 900, 1000)))
        o.append(plate(rounded([(-96, -26), (50, -26), (74, 6), (52, 58), (-6, 22)], 14, 3), 5, (s * 57, y + 46, z1 + 118), rot('x', 0) @ rot('y', s * 90) @ np.diag([float(s), 1, 1]) if s > 0 else rot('y', -90) @ np.eye(3), (7, 7, 8), 0))
    for t in (34, 88, 142, 196): p, M = slope(c, t); N = facing(34); o += [plate(OVAL * (23, 23), 5, p + M @ (0, 0, 4), M, (92, 94, 98), 1)] + knob(p + M @ (0, 0, 2), N, 19.5, 30, (12, 16, 24))
    p, M = slope(c, 252); o += [plate(OVAL * 18, 5, p + M @ (0, 0, 4), M, KNOB, 1.5), plate(OVAL * 13, 3, p + M @ (0, 0, 7), M, (24, 25, 28), 1)]
    p, M = slope(c, 334); o += [plate(OVAL * (30, 44), 6, p + M @ (0, 0, 5), M, KNOB, 2), plate(OVAL * (20, 32), 3, p + M @ (0, 0, 8), M, (16, 16, 18), 1)]
    up = rot('x', -90); o += [plate(OVAL * (58, 96), 5, (0, y + 5, z1 + 566), up, (70, 72, 78), 1.5), plate(OVAL * (50, 88), 3, (0, y + 8, z1 + 566), up, (6, 6, 7), 0)]
    A = [(z1 + 700, 4), (z1 + 708, 34), (z1 + 736, 46), (z1 + 930, 50), (z1 + 955, 30), (z1 + 960, -10)]; o.append(grid(np.array([[(-w + 12, y + t - 14, z), (-w + 28, y + t, z), (0, y + t + 6, z), (w - 28, y + t, z), (w - 12, y + t - 14, z)] for z, t in A], float), c.seat_mid, hard=70, toward=(0, 1800, 700)))
    return o


def shifter(c):
    """Leather-wrapped grip leaning back, metal collar and cap (origin on the console)."""
    n = 14; a = np.linspace(0, 2 * np.pi, n, endpoint=False); R = [(4, 9, 9, 0), (26, 10, 10, 2), (40, 17, 19, 4), (66, 20, 26, 6), (92, 21, 28, 4), (112, 17, 23, 0), (122, 8, 12, -2)]
    V = [(0, 0, 0)] + [(rx * np.cos(t), h, rz * np.sin(t) + dz) for h, rx, rz, dz in R for t in a] + [(0, 125, -2)]; F = [(0, i + 1, (i + 1) % n + 1) for i in range(n)] + [f for r in range(len(R) - 1) for i in range(n) for f in ((1 + r * n + i, 1 + r * n + (i + 1) % n, 1 + (r + 1) * n + (i + 1) % n), (1 + r * n + i, 1 + (r + 1) * n + (i + 1) % n, 1 + (r + 1) * n + i))] + [(len(V) - 1, 1 + (len(R) - 1) * n + (i + 1) % n, 1 + (len(R) - 1) * n + i) for i in range(n)]
    m = Mesh(V, F); m = m if (m.N[1:-1, 0] * m.V[1:-1, 0]).sum() > 0 else m.flipped(); col = np.where((m.V[:, 1:2] < 30) | (m.V[:, 1:2] > 108), rgb(KNOB), rgb((26, 26, 29))); m.C = np.asarray(col, m.V.dtype if col.max() <= 1 else float); return m


def steering_wheel(c):
    """Round rim with a flat foot, round hub, metal side spokes with keys and a forked lower spoke, long paddles."""
    R = c.wheel_r; t = np.radians(np.linspace(-90, 270, 45)[:-1]); P = np.stack([R * np.cos(t), np.maximum(R * np.sin(t), -R * .86), 0 * t], 1); n = len(P); T = norm(np.roll(P, -1, 0) - np.roll(P, 1, 0)); N = np.stack([T[:, 1], -T[:, 0], 0 * t], 1); V, F = [], []
    grip = 1 + .10 * np.exp(-((np.degrees(t) - 22) / 16) ** 2) + .10 * np.exp(-((np.degrees(t) - 158) / 16) ** 2)
    for i in range(n):
        for j in range(8): a = 2 * np.pi * j / 8; V.append(P[i] + (N[i] * np.cos(a) * 15 + np.array([0, 0, 1]) * np.sin(a) * 16.5) * grip[i])
    for i in range(n):
        for j in range(8): a, b, d, e = i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) % n * 8 + (j + 1) % 8, (i + 1) % n * 8 + j; F += [(a, b, d), (a, d, e)]
    rim = Mesh(V, F); rim = rim if (rim.N * (rim.V - P.repeat(8, 0))).sum() > 0 else rim.flipped(); o = [rim.color(rgb((22, 22, 25)))]; I = np.eye(3)
    o += [plate(OVAL * (62, 58), 40, (0, 0, 30), I, (28, 28, 31), 10), plate(OVAL * (30, 30), 4, (0, 2, 33), I, SILVER, 2), plate(OVAL * (25, 25), 3, (0, 2, 35), I, (24, 48, 104), 1)]
    for s in (-1, 1):
        o.append(hullp([[(s * 52, 22, 24), (s * 52, 22, 6), (s * 52, -22, 24), (s * 52, -22, 6)], [(s * (R - 8), 34, 8), (s * (R - 8), 34, -8), (s * (R - 8), -16, 8), (s * (R - 8), -16, -8)]], METAL)); o += [plate(rrect(40, 24, 8, 3), 6, (s * 102, 8, 24), rot('y', s * 8), (22, 22, 25), 2), box((13, 13, 5), (s * 94, 8, 28), 2, rot('y', s * 8)).color(rgb((120, 122, 128))), box((13, 13, 5), (s * 112, 8, 26), 2, rot('y', s * 8)).color(rgb((120, 122, 128)))]
        o.append(hullp([[(s * 16, -48, 22), (s * 40, -44, 22), (s * 16, -48, 6), (s * 40, -44, 6)], [(s * 22, -R * .84, 7), (s * 56, -R * .84, 7), (s * 22, -R * .84, -7), (s * 56, -R * .84, -7)]], METAL)); o.append(plate(OVAL * (13, 13), 7, (s * 72, -42, 20), I, (30, 74, 150) if s > 0 else (60, 62, 68), 2))
        o.append(sweep([(s * 88, -58, -30), (s * 124, 0, -32), (s * 130, 58, -30), (s * 112, 108, -26)], [(-16, -2), (16, -2), (16, 2), (-16, 2)], up=(0, 0, 1)).color(rgb((150, 152, 158))))
    return join(*o)
