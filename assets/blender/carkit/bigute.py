"""Cockpit of a large body-on-frame utility: long flat dash with a stitched pad, hooded round dials, upright centre screen above
two square vents, shift switches beside the dials, wide knob panel. Used through `Cabin(kit=bigute, ...)`; same measurements as `interior.Cabin`."""
import numpy as np
from interior import PIANO, facing, grid, plate, police_console, quad, rrect, wheel_utility
from interior import console as low_console
from kit import rgb
from surf import box, join, lathe, rot, rounded, sweep

CHROME, STITCH, KEY = (150, 153, 159), (96, 98, 104), (52, 53, 57)
SWITCHES = (246, -96, 6)   # shift switches: x from the driver, height from the dash top, depth from the dash edge


def knob(p, a, r, d, color, ring=None):
    k = lathe([(0, r), (d - 3, r * .95), (d, r * .84), (d, .5)], 16).transform(rot('y', -90)); k = k if k.N[:, 2].mean() > 0 else k.flipped(); o = [k.transform(a).moved(p).color(rgb(color))]
    if ring: q = lathe([(0, r + 5), (3, r + 4), (3, r - 1)], 18).transform(rot('y', -90)); q = q if q.N[:, 2].mean() > 0 else q.flipped(); o.append(q.transform(a).moved(p).color(rgb(ring)))
    return o


def vent(p, a, w, h, n=4):
    """Rectangular vent: bright frame, dark throat, slats, slider."""
    o = [plate(rrect(w, h, 12, 2), 26, p, a, CHROME, 3), plate(rrect(w - 9, h - 9, 9, 2), 0, np.add(p, a @ (0, 0, 1.6)), a, (6, 6, 7))]
    return o + [box((w - 14, 5, 12), np.add(p, a @ (0, y, 5)), 0, a).color(rgb((44, 45, 48))) for y in np.linspace(-h / 2 + 16, h / 2 - 16, n)] + [box((12, 15, 8), np.add(p, a @ (0, 0, 12)), 2, a).color(rgb((74, 76, 81)))]


def dashboard(c):
    T, z0, z1, H = c.dash_top, c.dash_z0, c.dash_z1, c.dash_half; o = []; f = facing(8)
    x = np.array([-1, -.96, -.88, -.80, -.68, -.50, -.36, -.27, -.20, -.10, .10, .20, .32, .55, .80, .95, 1.]) * H; e = np.abs(x) / H; back = 40 * e ** 5; d = x - c.driver
    hood = np.interp(d, [-262, -206, -150, 150, 214, 290], [0, .72, 1, 1, .8, 0]); mid = np.interp(np.abs(x), [150, 215], [1, 0]); rows = []
    prof = [(None, 0, 0), (None, 2, 2), (z0 + 190, 2, 10), (z1 - 120, 0, 40), (z1 - 52, -10, 50), (z1 - 30, -26, 42), (z1 - 40, -46, 4), (z1 - 46, -60, 0), (z1 - 46, -96, 0), (z1 - 22, -108, 0), (z1 - 12, -150, 0), (z1 - 16, -232, 0), (z1 - 40, -262, 0), (z1 - 120, -400, 0)]
    for i, (z, y, h) in enumerate(prof):
        zz = c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 22 + 80 * i if z is None else z - back + (hood * 56 if 3 <= i <= 5 else 0) + (mid * 26 if i >= 6 else 0); rows.append(np.stack([x, T + y + hood * h, zz], 1))
    o.append(grid(np.array(rows), np.array([c.upper] * 8 + [c.lower] * 6, float)[:, None].repeat(len(x), 1), hard=32, toward=(0, 1800, 1600)))
    # seams on the pad, dark trim strip with a thin bright line on both sides
    for a, b in ((c.driver + 300, H - 40),): X = np.linspace(a, b, 6); o.append(sweep(np.stack([X, 0 * X + T - 14, z1 - 48 - 40 * (np.abs(X) / H) ** 5 + 6], 1), [(-2, -2), (2, -2), (2, 2), (-2, 2)]).color(rgb(STITCH)))
    for a, b in ((-H + 26, c.driver - 214), (214, H - 26)):
        X = np.linspace(a, b, 6); p = np.stack([X, 0 * X + T - 78, z1 - 42 - 40 * (np.abs(X) / H) ** 5], 1); o.append(sweep(p, [(-8, -19), (8, -17), (11, 0), (8, 17), (-8, 19)]).color(rgb(c.trim))); o.append(sweep(p + (0, -23, 5), [(-6, -2.5), (8, -2.5), (8, 2.5), (-6, 2.5)]).color(rgb(CHROME)))
    # centre: screen in an upright housing, two square vents over a bright bar, knob panel
    b = facing(9, -5); q = np.array([0., T + 8, z1 + 6]); o += [plate(rounded([(-134, -86), (134, -86), (122, 88), (-122, 88)], 14, 3), 46, q, b, (24, 25, 27), 5), plate(rrect(206, 128, 4, 2), 2, q + b @ (0, 8, 1.6), b, (20, 30, 46), 1), plate(rrect(196, 9, 3, 2), 3, q + b @ (0, -70, 1.6), b, KEY, 1)] + knob(q + b @ (-112, -70, 1), b, 8, 7, (120, 122, 127))
    for s in (-1, 1): o += vent((s * 66, T - 132, z1 + 12), facing(8), 124, 82, 4)
    o.append(sweep([(-152, T - 180, z1 + 6), (0, T - 180, z1 + 16), (152, T - 180, z1 + 6)], [(-8, -5), (7, -5), (9, 0), (7, 5), (-8, 5)]).color(rgb(CHROME)))
    g = facing(12); k = np.array([0, T - 246, z1 + 14.]); o += [plate(rrect(296, 116, 16, 3), 26, k, g, (26, 27, 29), 4), plate(rrect(150, 62, 8, 2), 3, k + g @ (0, -18, 1.5), g, PIANO, 1.5), plate(rrect(196, 26, 8, 2), 5, k + g @ (0, 36, 1.5), g, KEY, 1.5)]
    for s in (-1, 1): o += knob(k + g @ (s * 104, -18, 0), g, 23, 20, (40, 41, 44), (46, 92, 168)) + knob(k + g @ (s * 122, 36, 0), g, 14, 14, (120, 122, 127))
    for i in range(6): o += [box((19, 15, 5), k + g @ (-55 + 22 * i, y, 3), 0, g).color(rgb(cc)) for y, cc in ((36, (74, 76, 81)), (-34, KEY))]
    o.append(plate(rrect(230, 54, 8, 2), 5, (0, T - 344, z1 - 14), facing(-14), (9, 9, 10), 2))
    # housing of the shift switches between dials and screen, with its bright frame
    sx, sy, sz = SWITCHES; s0 = np.array([c.driver + sx, T + sy, z1 + sz]); m = facing(12, 8); o += [plate(rrect(92, 190, 18, 3), 34, s0 + m @ (0, 0, -6), m, CHROME, 4), plate(rrect(80, 178, 14, 3), 4, s0 + m @ (0, 0, -3.5), m, (15, 15, 17), 2), plate(rrect(26, 96, 6, 2), 0, s0 + m @ (22, 8, -1), m, (4, 4, 5))]
    # driver's side: large outer vent, key row, two switches; passenger side: vent, glove box
    o += vent((-H + 96, T - 150, z1 - 26), facing(7, 12), 156, 84, 4) + vent((H - 96, T - 150, z1 - 26), facing(7, -12), 156, 84, 4); l = facing(4, 4); w = np.array([c.driver - 238, T - 236, z1 - 8.]); o.append(plate(rrect(176, 36, 7, 2), 8, w, l, (16, 16, 18), 2)); o += [box((25, 22, 5), w + l @ (-64 + 32 * i, 0, 3), 1.5, l).color(rgb(KEY)) for i in range(5)]
    n = np.array([c.driver - 238, T - 300, z1 - 34.]); l = facing(-8, 4); o.append(plate(rrect(186, 78, 14, 3), 12, n, l, (28, 29, 31), 3))
    for s in (-1, 1): o += knob(n + l @ (s * 44, -8, 1), l, 24, 18, (74, 76, 81)) + [box((44, 13, 5), n + l @ (s * 44, 28, 2), 1.5, l).color(rgb(KEY))]
    o += [plate(rrect(500, 130, 18, 3), 8, (H - 330, T - 290, z1 - 52), facing(-14), (32, 33, 36), 3), plate(rrect(92, 18, 6, 2), 9, (H - 330, T - 244, z1 - 36), facing(-14), (15, 15, 17), 2)]
    return o


def screens(c):
    """Housing of the dials and the two screen quads the game draws on."""
    w, h = c.cluster; W, H = c.screen; T, z1 = c.dash_top, c.dash_z1; a = facing(13); p = np.array([c.driver, T - 50, z1 - 14.]); b = facing(9, -5); q = np.array([0., T + 8, z1 + 6])
    return [plate(rrect(w + 48, h + 30, 30, 4), 34, p, a, PIANO, 4)], quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 8, 3), b)


def console(c): return police_console(c) if c.layout == 'police' else low_console(c)


def shifter(c):
    """Column of shift switches P R N D L (origin at its middle, see `SWITCHES` for the pivot)."""
    m = facing(12, 8); o = [box((40, 27, 9), m @ (-18, 66 - 33 * i, 3), 2.5, m).color(rgb((34, 35, 38))) for i in range(4)] + [box((22, 22, 8), m @ (-27 + 25 * i, -70, 3), 2, m).color(rgb((34, 35, 38))) for i in range(3)]
    o += [box((36, 3, 3), m @ (-18, 49.5 - 33 * i, 7), 0, m).color(rgb(CHROME)) for i in range(3)] + [box((9, 9, 2), m @ (-18, 66 - 33 * i, 8), 0, m).color(rgb((176, 40, 34) if i == 0 else (206, 208, 212))) for i in range(4)]; return join(*o)


def steering_wheel(c): return wheel_utility(c)
