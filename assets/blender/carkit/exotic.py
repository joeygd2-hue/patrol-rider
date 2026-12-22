"""Cockpit of a wedge-shaped mid-engine car: low binnacle, hexagonal vents, sloping bridge console with a row of toggle
switches, red start flap, flat-bottomed wheel. Used through `Cabin(kit=exotic, ...)`; same measurements as `interior.Cabin`."""
import numpy as np
from interior import CARBON, LOW, PIANO, RED, SILVER, TOP, facing, grid, hullp, plate, quad, rrect
from kit import rgb
from surf import Mesh, box, join, lathe, norm, rot, rounded, sweep

STITCH = (120, 122, 128)
HEX = np.array([(-1, .06), (-.62, .5), (.66, .5), (1, .02), (.7, -.5), (-.7, -.5)])


def vent(at, M, w, h, bright=(70, 72, 78)):
    """Hexagonal air vent: frame, dark throat, four slats, slider."""
    P = HEX * (w / 2, h); o = [plate(rounded(P, 7, 2), 34, at, M, TOP, 4), plate(rounded(P * (.9, .86), 5, 2), 5, np.add(at, M @ (0, 0, 2)), M, bright, 1.5), plate(rounded(P * (.84, .77), 5, 2), 4, np.add(at, M @ (0, 0, 3.5)), M, (5, 5, 6))]
    for i, y in enumerate((-.27, -.09, .09, .27)): o.append(box((w * (.70 - .5 * abs(y)), 2.6, 9), np.add(at, M @ (0, y * h, 6)), 1, M).color(rgb((44, 44, 48))))
    o.append(box((9, h * .5, 8), np.add(at, M @ (w * .08, 0, 9)), 1.5, M).color(rgb((120, 122, 128)))); return o


def dashboard(c):
    T, z0, z1, H = c.dash_top, c.dash_z0, c.dash_z1, c.dash_half; o = []
    x = np.array([-1, -.95, -.86, -.80, -.70, -.60, -.42, -.30, -.22, -.12, 0, .12, .24, .42, .62, .82, .95, 1.]) * H; e = np.abs(x) / H; d = np.abs(x - c.driver); hood = np.interp(d, [0, 118, 168, 230], [1, 1, .72, 0]); back = 60 * e ** 4; rows = []
    # wedge: long flat top, sharp edge, undercut face leaning away, knee roll
    for i, (z, y, h) in enumerate([(None, 6, 0), (None, 4, 6), (z0 + 210, 0, 40), (z1 - 150, -8, 62), (z1 - 62, -18, 66), (z1 - 52, -30, 58), (z1 - 88, -52, 8), (z1 - 112, -96, 0), (z1 - 84, -150, 0), (z1 - 60, -164, 0), (z1 - 78, -205, 0), (z1 - 170, -330, 0)]):
        zz = c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 26 + 60 * i if z is None else z - back + (hood * 58 if 3 <= i <= 5 else 0); rows.append(np.stack([x, T + y - 10 * e ** 3 * (i > 1) + hood * h, zz * np.ones(len(x))], 1))
    col = np.array([TOP] * 7 + [LOW] * 5, float)[:, None].repeat(len(x), 1); o.append(grid(np.array(rows), col, hard=26, toward=(0, 1500, 1500)))
    # stitched seam along the front edge, glove box with blade handle
    for a, b in ((-H + 70, c.driver - 190), (c.driver + 210, H - 40)): o.append(sweep([(a, T - 21, z1 - 58 - 60 * (a / H) ** 4), ((a + b) / 2, T - 19, z1 - 58 - 60 * ((a + b) / 2 / H) ** 4), (b, T - 21, z1 - 58 - 60 * (b / H) ** 4)], [(-2, -2), (2, -2), (2, 2), (-2, 2)]).color(rgb(STITCH)))
    o.append(plate(rounded([(-205, -52), (205, -52), (222, 0), (196, 48), (-196, 48), (-222, 0)], 10, 2), 8, (420, T - 232, z1 - 92), facing(-28), (28, 28, 31), 3)); o.append(sweep([(200, T - 172, z1 - 58), (430, T - 170, z1 - 60), (650, T - 172, z1 - 100)], [(-7, -10), (6, -10), (9, 6), (-7, 10)]).color(rgb(CARBON)))
    # two hexagonal vents in the middle, one at each end
    for sx in (-1, 1): o += vent((sx * 92, T - 92, z1 - 66), facing(12), 176, 96); o += vent((sx * (H - 82), T - 78, z1 - 112), facing(12, -sx * 24), 150, 88)
    o += [plate(rrect(150, 16, 3, 2), 5, (c.driver - 210, T - 178, z1 - 66), facing(10), PIANO, 1.5)] + [box((22, 9, 5), (c.driver - 258 + 32 * i, T - 178, z1 - 62), 1.5, facing(10)).color(rgb((78, 80, 86))) for i in range(4)]
    return o


def screens(c):
    """Digital cluster in a hexagonal binnacle; second screen on the upper console."""
    w, h = c.cluster; W, H = c.screen; T, z1 = c.dash_top, c.dash_z1; a = facing(20); p = np.array([c.driver, T - 26, z1 - 44.]); o = []
    P = np.array([(-w / 2 - 26, -4), (-w / 2 + 14, h / 2 + 12), (w / 2 - 14, h / 2 + 12), (w / 2 + 26, -4), (w / 2 - 6, -h / 2 - 16), (-w / 2 + 6, -h / 2 - 16)], float); o.append(plate(rounded(P, 8, 2), 60, p, a, PIANO, 3))
    b = facing(41); q = np.array([0., c.console_y + 218, z1 - 2]) + b @ (0, 0, 16); o.append(plate(rrect(W + 24, H + 20, 9, 2), 22, q, b, PIANO, 3)); return o, quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 0, 2.5), b)


def console(c):
    """Bridge console falling from the dash to the seats, silver flanks, toggle row, start flap, armrest."""
    w, y, z1 = c.tunnel_w / 2, c.console_y, c.dash_z1; o = []; L = [(z1 - 110, 300), (z1 - 62, 292), (z1 + 80, 128), (z1 + 330, 26), (z1 + 420, 8), (z1 + 760, 0), (z1 + 900, -10)]; rows = []
    for z, t in L: k = 1 - .10 * (t > 200); rows.append([(-w * k - 14, c.floor, z), (-w * k - 8, y + t - 80, z), (-w * k, y + t - 14, z), (-w * k + 12, y + t, z), (w * k - 12, y + t, z), (w * k, y + t - 14, z), (w * k + 8, y + t - 80, z), (w * k + 14, c.floor, z)])
    o.append(grid(np.array(rows, float), LOW, hard=28, toward=(0, 1800, 900)))
    for s in (-1, 1): o.append(sweep([(s * (w * .9 - 2), y + 288, z1 - 58), (s * (w - 2), y + 126, z1 + 82), (s * (w - 2), y + 24, z1 + 332), (s * (w - 4), y + 4, z1 + 430)], [(-9, -16), (7, -16), (10, 4), (2, 9), (-9, 6)]).color(rgb((112, 114, 120))))
    f = lambda t: (0, y + np.interp(t, [q[0] - z1 for q in L], [q[1] for q in L]), z1 + t)
    M = rot('x', -np.degrees(np.arctan2(80 - -62, 292 - 128)) * 1.0)   # plane of the upper slope
    up = facing(41); lo = facing(68)
    # toggle switches: seven levers under a guard bar, the middle one red
    t = np.array(f(50)); o.append(plate(rounded([(-124, -20), (124, -20), (132, 0), (124, 20), (-124, 20), (-132, 0)], 4, 2), 12, t + up @ (0, 0, 6), up, PIANO, 2))
    for i in range(7): x = -96 + 32 * i; k = RED if i == 3 else (150, 152, 158); o.append(hullp([[(x - 9, t[1] + 14, t[2] - 4), (x + 9, t[1] + 14, t[2] - 4)], [(x - 7, t[1] + 40, t[2] + 18), (x + 7, t[1] + 40, t[2] + 18)], [(x - 9, t[1] + 4, t[2] + 12), (x + 9, t[1] + 4, t[2] + 12)], [(x - 7, t[1] + 30, t[2] + 27), (x + 7, t[1] + 30, t[2] + 27)]], k)); o.append(box((4, 34, 40), (x + 16, t[1] + 20, t[2] + 10), 1.5, up).color(rgb((30, 30, 33))))
    # black panel with two knobs and keys
    q = np.array(f(170)); o.append(plate(rounded([(-112, -66), (112, -66), (124, 0), (112, 66), (-112, 66), (-124, 0)], 8, 2), 8, q + lo @ (0, 0, 5), lo, PIANO, 2))
    for x, r in ((-58, 25), (58, 19)): k = lathe([(0, r), (13, r - 1), (16, r - 5), (17, .5)], 20).transform(rot('y', -90)); k = k if k.V[:, 2].max() > 5 else k.transform(np.diag([1., 1, -1])); o.append(k.transform(lo).moved(q + lo @ (x, 6, 5)).color(rgb((92, 94, 100))))
    for x in (-16, 16):
        for v in (-34, -12, 10, 32): o.append(box((24, 13, 4), q + lo @ (x, v, 7), 1.5, lo).color(rgb((56, 57, 62))))
    # start button under its red flap
    s = np.array(f(292)); o.append(plate(rounded([(-40, -44), (40, -44), (48, 0), (40, 44), (-40, 44), (-48, 0)], 6, 2), 9, s + lo @ (0, 0, 6), lo, (112, 114, 120), 2)); o.append(plate(rounded([(-26, -30), (26, -30), (31, 0), (26, 30), (-26, 30), (-31, 0)], 5, 2), 13, s + lo @ (0, 0, 14), lo, RED, 3)); o.append(box((22, 5, 5), s + lo @ (0, -16, 16), 1.5, lo).color(rgb((230, 230, 232))))
    # lever plate, armrest
    o.append(plate(rrect(150, 150, 10, 2), 6, (0, y + 14, z1 + 440), rot('x', -90), PIANO, 2)); A = [(z1 + 540, 6), (z1 + 548, 42), (z1 + 575, 52), (z1 + 860, 58), (z1 + 885, 40), (z1 + 890, -20)]; g = [[(-w + 10, y + t - 12, z), (-w + 24, y + t, z), (0, y + t + 6, z), (w - 24, y + t, z), (w - 10, y + t - 12, z)] for z, t in A]
    o.append(grid(np.array(g, float), c.seat_mid, hard=60, toward=(0, 1800, 700))); return o


def shifter(c):
    """Short wedge lever between two keys (origin on the console)."""
    lever = hullp([[(-15, 0, -26), (15, 0, -26), (-15, 0, 22), (15, 0, 22)], [(-19, 26, -30), (19, 26, -30), (-19, 30, 12), (19, 30, 12)], [(-13, 40, -20), (13, 40, -20), (-13, 40, 4), (13, 40, 4)]], (150, 152, 158)); return join(lever, box((16, 3, 18), (0, 40, -8), 1).color(rgb((20, 20, 22))))


def steering_wheel(c):
    """Flat-bottomed rim, hexagonal hub, three spokes, toggle indicators, red mode key in the lower spoke."""
    R = c.wheel_r; t = np.radians(np.linspace(-90, 270, 45)[:-1]); P = np.stack([R * np.cos(t), np.maximum(R * np.sin(t), -R * .80), 0 * t], 1); n = len(P); T = norm(np.roll(P, -1, 0) - np.roll(P, 1, 0)); N = np.stack([T[:, 1], -T[:, 0], 0 * t], 1); V, F = [], []
    grip = 1 + .12 * np.exp(-((np.degrees(t) - 20) / 16) ** 2) + .12 * np.exp(-((np.degrees(t) - 160) / 16) ** 2)
    for i in range(n):
        for j in range(8): a = 2 * np.pi * j / 8; V.append(P[i] + (N[i] * np.cos(a) * 15.5 + np.array([0, 0, 1]) * np.sin(a) * 17) * grip[i])
    for i in range(n):
        for j in range(8): a, b, d, e = i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) % n * 8 + (j + 1) % 8, (i + 1) % n * 8 + j; F += [(a, b, d), (a, d, e)]

    rim = Mesh(V, F); rim = rim if (rim.N * (rim.V - P.repeat(8, 0))).sum() > 0 else rim.flipped(); rim = rim.color(rgb((22, 22, 24))); o = [rim]
    H = np.array([(-74, 8), (-48, 60), (48, 60), (74, 8), (40, -66), (-40, -66)], float); o += [plate(rounded(H, 12, 3), 36, (0, 0, 28), np.eye(3), (30, 30, 33), 9), plate(rounded([(-15, 14), (15, 14), (13, -8), (0, -22), (-13, -8)], 3, 2), 4, (0, 6, 32), np.eye(3), (168, 142, 62), 1.5)]
    for s in (-1, 1):
        o.append(hullp([[(s * 56, 28, 22), (s * 56, 28, 4), (s * 60, -28, 22), (s * 60, -28, 4)], [(s * (R - 6), 26, 8), (s * (R - 6), 26, -8), (s * (R - 6), -24, 8), (s * (R - 6), -24, -8)]], (28, 28, 31))); o.append(plate(rounded([(-34, -20), (30, -15), (34, 16), (-32, 22)], 6, 2), 5, (s * 112, 2, 20), rot('y', s * 7), (96, 98, 104), 1.5))
        for i in range(2): o.append(box((22, 12, 5), (s * (100 + 26 * i), 3, 25 - 3 * i), 1.5, rot('y', s * 7)).color(rgb((20, 20, 22))))
        o.append(sweep([(s * 92, -70, -30), (s * 122, -10, -32), (s * 132, 60, -30), (s * 116, 112, -26)], [(-17, -2), (17, -2), (17, 2), (-17, 2)], up=(0, 0, 1)).color(rgb((18, 18, 20))))
    o.append(hullp([[(-38, -58, 20), (38, -58, 20), (-38, -58, 2), (38, -58, 2)], [(-58, -R * .78, 8), (58, -R * .78, 8), (-58, -R * .78, -8), (58, -R * .78, -8)]], (28, 28, 31))); o.append(plate(rounded([(-26, 18), (26, 18), (34, -16), (-34, -16)], 4, 2), 5, (0, -R * .62, 17), rot('x', -8), (112, 114, 120), 1.5)); o.append(box((18, 12, 7), (0, -R * .63, 20), 2, rot('x', -8)).color(rgb(RED))); return join(*o)
