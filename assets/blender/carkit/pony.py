"""Cockpit of a retro pony coupe: two brows over one long metal wing panel, round vents, centre stack with a row of toggle
switches, ball lever in a leather boot. Used through `Cabin(kit=pony, ...)`; same measurements as `interior.Cabin`."""
import numpy as np
from interior import LOW, PIANO, RED, SILVER, TOP, facing, grid, hullp, plate, quad, rrect, torus
from kit import rgb
from surf import Mesh, box, facet, join, lathe, norm, rot, rounded, spline, sweep

STITCH, SPUN, SPUN2, KEY = (150, 152, 158), (150, 152, 157), (122, 124, 130), (58, 59, 64)


def turned(profile, M, at, color, seg=26):
    """Lathe whose axis looks along +z of the frame M (towards the occupants)."""
    m = lathe(profile, seg).transform(rot('y', -90)); m = m if m.N[:, 2].mean() > 0 else m.flipped(); return m.transform(M).moved(at).color(rgb(color))


def vent(at, M, r):
    """Round vent: bright ring, dark throat, three slats and a cross piece."""
    at = np.asarray(at, float); o = [turned([(-26, r * 1.12), (3, r * 1.10), (6, r * 1.03), (5, r * .92), (-8, r * .88)], M, at, SILVER), turned([(-10, r * .90), (-11, .5)], M, at, (5, 5, 6), 20)]
    for y in (-.46, 0, .46): w = 2 * r * .87 * np.sqrt(1 - y * y); o.append(box((w, 3.4, 12), at + M @ (0, y * r, -3), 1, M).color(rgb((44, 44, 48))))
    o.append(box((8, r * 1.5, 7), at + M @ (0, 0, 1), 2, M).color(rgb((30, 30, 33)))); o.append(turned([(0, 8), (5, 7), (6, .5)], M, at + M @ (0, 0, 3), SILVER, 12)); return o


def brows(c, x):
    """1 under a brow, 0 in the dip between the two."""
    d = np.abs(np.abs(x) - abs(c.driver) - 12); return np.interp(d, [0, 170, 232, 292], [1, .93, .55, 0])


def dashboard(c):
    T, z0, z1, H = c.dash_top, c.dash_z0, c.dash_z1, c.dash_half; o = []
    x = np.array([-1, -.965, -.90, -.82, -.72, -.62, -.52, -.42, -.32, -.24, -.17, -.09, 0, .09, .17, .24, .32, .42, .52, .62, .72, .82, .90, .965, 1.]) * H; e = np.abs(x) / H; b = brows(c, x); back = 46 * e ** 5; mid = np.interp(np.abs(x), [0, 118, 158], [1, 1, 0]); drv = b * (x < 0)
    # top, brow edge, undercut, wing panel, lower lip, knee roll
    for_ = [(None, 5, 0, 0), (None, 7, 4, 0), (z0 + 170, 2, 18, 0), (z1 - 120, -8, 40, 26), (z1 - 52, -16, 44, 44), (z1 - 32, -28, 37, 50), (z1 - 40, -44, 16, 30), (z1 - 62, -58, 4, 0), (z1 - 40, -70, 0, 0), (z1 - 30, -140, 0, 0), (z1 - 18, -150, 0, 0), (z1 - 20, -200, 0, 0), (z1 - 60, -290, 0, 0), (z1 - 130, -350, 0, 0)]; rows = []
    for i, (z, y, h, f) in enumerate(for_):
        zz = c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 24 + 66 * i if z is None else z - back + b * f + drv * (16 if 3 <= i <= 6 else 0) + (mid * 26 if i >= 7 else 0); rows.append(np.stack([x, T + y + b * h - 12 * e ** 6 * (i < 7), zz * np.ones(len(x))], 1))
    col = np.array([TOP] * 8 + [LOW] * 6, float)[:, None].repeat(len(x), 1); o.append(grid(np.array(rows), col, hard=30, toward=(0, 1500, 1500)))
    # metal wings from the centre stack to both doors: thicker at the stack, pointed at the door, dark spun pattern on the passenger's
    for sx in (-1, 1):
        a = np.r_[np.linspace(146, 330, 9), np.linspace(400, H - 120, 5)]; k = (a - a[0]) / (a[-1] - a[0]); zz = z1 - 30 - 46 * (a / H) ** 5; t = np.clip((a - 160) / 150, 0, 1); up, lo = T - 72 - 6 * k ** 2 + 78 * (1 - t * t * (3 - 2 * t)), T - 138 + 26 * k ** 2
        P = np.array([[(sx * q, u + 0 * u, z + 1), (sx * q, u - 1, z + 7), (sx * q, l + 1, z + 9), (sx * q, l, z + 3)] for q, u, l, z in zip(a, up, lo, zz)]); C = np.array([SPUN2, SPUN, SPUN, SPUN2], float)[None].repeat(len(a), 0); o.append(grid(P, C, hard=50, toward=(0, 1000, 2500)))
        o.append(sweep(np.stack([sx * a, lo - 4, zz + 8], 1), [(-5, -3), (5, -3), (5, 3), (-5, 3)]).color(rgb(SILVER)))
        v = facing(8, -sx * 12); q = np.array([sx * (H - 74), T - 52, z1 - 52.]); o.append(plate(rrect(112, 50, 7, 2), 10, q, v, (24, 24, 27), 2)); o.append(plate(rrect(100, 38, 4, 2), 3, q + v @ (0, 0, 1), v, (7, 7, 8), 1))
        for i in range(4): o.append(box((98, 2.4, 9), q + v @ (0, -13.5 + 9 * i, 1), .8, v @ rot('x', 18)).color(rgb((38, 38, 42))))
        o.append(box((26, 5, 8), q + v @ (sx * 14, 0, 5), 1.5, v).color(rgb(SILVER)))
    o.append(plate(rrect(92, 20, 4, 2), 5, (368, T - 108, z1 - 22), facing(4), (176, 178, 184), 1.5)); o.append(plate(rrect(82, 12, 2, 2), 2, (368, T - 108, z1 - 20.5), facing(4), (30, 30, 33), .8))
    # centre stack: three round vents, screen in a bright frame (screens), radio and climate keys, toggles
    f = facing(10); o.append(plate(rounded([(-160, 50), (160, 50), (160, -84), (-160, -84)], [14, 14, 3, 3], 4), 34, (0, T - 42, z1 - 20), f, SPUN, 3))
    for px in (-98, 0, 98): o += vent((px, T - 40, z1 - 7), f, 40)
    g = facing(15); q = np.array([0., T - 268, z1 + 16]); o.append(plate(rounded([(-146, 56), (146, 56), (134, -56), (-134, -56)], 9, 3), 34, q, g, (118, 120, 126), 3)); o.append(plate(rounded([(-139, 50), (139, 50), (128, -50), (-128, -50)], 7, 3), 4, q + g @ (0, 0, 3), g, PIANO, 1.5))
    for px in (-104, 104): o += [turned([(0, 21), (15, 20), (18, 16), (18.5, .5)], g, q + g @ (px, 14, 3), (150, 152, 158), 22), turned([(0, 13), (1, .5)], g, q + g @ (px, 14, 21), (24, 24, 27), 16)]
    for i in range(6):
        for j in range(3): o.append(box((21, 11, 5), q + g @ (-61 + 24.4 * i, 30 - 17 * j, 4), 1.5, g).color(rgb(KEY)))
    for i in range(9): o.append(box((22, 11, 5), q + g @ (-100 + 25 * i, -32, 4), 1.5, g).color(rgb(KEY)))
    w = facing(26); q = np.array([0., T - 352, z1 + 40]); o.append(plate(rrect(262, 46, 10, 3), 24, q, w, (30, 30, 33), 3)); o.append(turned([(0, 18), (4, 18), (5, 15), (3, 14), (3, .5)], w, q + w @ (-104, 0, 1), SILVER, 22)); o.append(turned([(0, 13), (1, .5)], w, q + w @ (-104, 0, 4.5), (22, 22, 25), 18))
    for i in range(4): p = q + w @ (-58 + 43 * i, 0, 2); o += [plate(rrect(36, 32, 5, 2), 4, p, w, PIANO, 1), hullp([[p + w @ (s * 13, y, d) for s in (-1, 1)] for y, d in ((-9, 0), (9, 0), (-7, 7), (5, 19), (9, 18))], SILVER)]
    # knee pads, glove box line, light switch
    o.append(plate(rounded([(-215, -52), (215, -52), (228, 44), (-228, 44)], 16, 3), 7, (405, T - 222, z1 - 22), facing(-12), (32, 32, 35), 3)); o.append(plate(rrect(60, 14, 4, 2), 6, (405, T - 190, z1 - 12), facing(-12), PIANO, 1.5)); s = np.array([c.driver - 214, T - 188, z1 - 22.]); o.append(turned([(0, 20), (12, 18), (14, .5)], facing(0), s, (30, 30, 33), 18)); return o


def screens(c):
    """Wide instrument panel deep under the driver's brow; touch screen in a bright frame on the stack."""
    w, h = c.cluster; W, H = c.screen; T, z1 = c.dash_top, c.dash_z1; o = []; a = facing(14); p = np.array([c.driver, T - 42, z1 + 2.])
    o.append(plate(rounded([(-w / 2 - 39, 10), (-w / 2 - 14, h / 2 + 19), (w / 2 + 14, h / 2 + 19), (w / 2 + 39, 10), (w / 2 + 17, -h / 2 - 16), (-w / 2 - 17, -h / 2 - 16)], 28, 4), 40, p - a @ (0, 0, 3), a, SILVER, 3))
    o.append(plate(rounded([(-w / 2 - 34, 10), (-w / 2 - 12, h / 2 + 14), (w / 2 + 12, h / 2 + 14), (w / 2 + 34, 10), (w / 2 + 14, -h / 2 - 12), (-w / 2 - 14, -h / 2 - 12)], 26, 4), 44, p, a, PIANO, 4))
    b = facing(11); q = np.array([0., T - 152, z1 + 8]); o.append(plate(rounded([(-W / 2 - 34, H / 2 + 13), (W / 2 + 34, H / 2 + 13), (W / 2 + 30, -H / 2 - 13), (-W / 2 - 30, -H / 2 - 13)], 10, 3), 30, q, b, (150, 152, 158), 3)); o.append(plate(rounded([(-W / 2 - 27, H / 2 + 7), (W / 2 + 27, H / 2 + 7), (W / 2 + 24, -H / 2 - 7), (-W / 2 - 24, -H / 2 - 7)], 7, 3), 4, q + b @ (0, 0, 3), b, PIANO, 1.5))
    return o, quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 0, 5.5), b)


def console(c):
    """Tunnel with bright rails, metal deck around the boot, handbrake lever, cup holders, armrest."""
    w, y, z1 = c.tunnel_w / 2, c.console_y, c.dash_z1; L = [(z1 - 40, 96), (z1 + 50, 72), (z1 + 92, 14), (z1 + 130, 2), (z1 + 420, 4), (z1 + 440, 4), (z1 + 900, -20)]; o = []; rows = []
    for z, t in L: rows.append([(-w - 14, c.floor, z), (-w - 5, y + t - 62, z), (-w, y + t - 10, z), (-w + 9, y + t, z), (w - 9, y + t, z), (w, y + t - 10, z), (w + 5, y + t - 62, z), (w + 14, c.floor, z)])
    o.append(grid(np.array(rows, float), LOW, hard=30, toward=(0, 1800, 1500)))
    for s in (-1, 1): o.append(sweep(spline([(s * (w - 4), y + 78, z1 + 48), (s * (w - 4), y + 20, z1 + 96), (s * (w - 5), y + 9, z1 + 150), (s * (w - 6), y + 9, z1 + 430)], 3), [(-7, -5), (6, -5), (5, 5), (-5, 5)]).color(rgb(SPUN)))
    flat = rot('x', -90); lev = z1 + 215; o.append(plate(rounded([(-w + 18, -96), (w - 18, -96), (w - 24, 92), (-w + 24, 92)], 16, 3), 9, (0, y + 10, lev), flat, SPUN2, 2)); o.append(turned([(0, 60), (6, 58), (8, 53), (4, 50)], flat, (-28, y + 10, lev), SILVER, 28))
    bt = [(0, 52, 1.), (14, 47, .5), (24, 40, -2), (38, 34, 2), (50, 27, 0), (60, 20, 0), (66, 14, 0)]; n = 20; P = np.array([[(-28 + r * np.sin(q) * (1 + .06 * np.cos(4 * q + i)), y + 12 + t, lev + r * np.cos(q) * (1 + .06 * np.sin(4 * q + i))) for q in np.linspace(0, 2 * np.pi, n + 1)] for i, (t, r, _) in enumerate(bt)]); m = grid(P, (24, 24, 27), hard=70); m = m if ((m.V - (-28, y + 20, lev)) * m.N).sum() > 0 else m.flipped(); o.append(m)
    # handbrake lever on the passenger's side, cup holders, armrest
    o.append(sweep(spline([(72, y + 12, z1 + 400), (72, y + 40, z1 + 330), (72, y + 58, z1 + 240), (72, y + 62, z1 + 196)], 3), rounded([(-13, -11), (13, -11), (13, 11), (-13, 11)], 7, 2), scale=np.interp(np.linspace(0, 1, 10), [0, .4, 1], [.8, 1.05, .9])).color(rgb((26, 26, 29)))); o.append(turned([(0, 9), (12, 8), (13, .5)], rot('y', 180), (72, y + 62, z1 + 196), SILVER, 12)); o.append(plate(rrect(40, 190, 12, 2), 4, (72, y + 9, z1 + 315), flat, (12, 12, 14), 1.5))
    for pz in (350, 432):
        o.append(turned([(0, 43), (5, 42), (5, 37), (-4, 36), (-5, .5)], flat, (-32, y + 8, z1 + pz), SILVER, 24)); o.append(turned([(0, 36), (.5, .5)], flat, (-32, y + 9.5, z1 + pz), (6, 6, 7), 20))
    A = [(z1 + 492, 4), (z1 + 496, 52), (z1 + 520, 66), (z1 + 780, 72), (z1 + 806, 58), (z1 + 812, -20)]; g = [[(-w + 5, y + t - 12, z), (-w + 17, y + t, z), (0, y + t + 6, z), (w - 17, y + t, z), (w - 5, y + t - 12, z)] for z, t in A]; o.append(grid(np.array(g, float), c.seat_color, hard=60, toward=(0, 1800, 1200)))
    for s in (-1, 1): o.append(grid([[(s * (w - 5), y + t - 12, z), (s * (w - 5), y - 10, z)] for z, t in A], LOW, toward=(s * 900, y, z1 + 600))); o.append(sweep([(s * (w - 12), y + 59, z1 + 522), (s * (w - 12), y + 65, z1 + 778)], [(-1.6, -1.6), (1.6, -1.6), (1.6, 1.6), (-1.6, 1.6)]).color(rgb(STITCH)))
    return o


def shifter(c):
    """Bright stalk with a ball knob and a bright shift-pattern disc; hinge at the bottom of the boot."""
    P = [(0, 7), (62, 7), (70, 9.5), (92, 9.5), (94, 12)]; s = lathe([(a, r) for a, r in P], 14).transform(rot('z', 90)); t = np.linspace(-62, 90, 9); R = 27; ball = lathe([(106 - 0 + R * np.sin(np.radians(q)), max(R * np.cos(np.radians(q)), .5)) for q in t], 22).transform(rot('z', 90)); cap = lathe([(R * .955, R * .40), (R + 1.2, R * .34), (R + 1.8, .5)], 18).transform(rot('z', 90))
    fix = lambda m, k: (m if m.V[:, 1].max() > 5 else m.transform(np.diag([1., -1, 1]))).color(rgb(k)); s, ball = fix(s, SILVER), fix(ball, (20, 20, 22)); cap = fix(cap, SILVER).moved((0, 106, 0)); m = join(s, ball, cap, *[box((2, 1.4, 11), (px, 106 + R + 2, 0), .3).color(rgb((24, 24, 26))) for px in (-5, 0, 5)], box((12, 1.4, 2), (0, 106 + R + 2, 0), .3).color(rgb((24, 24, 26)))); m.V[:, 2] -= .10 * m.V[:, 1]; return m


def steering_wheel(c):
    """Round leather rim, three spokes with bright insets, round airbag cover, paddles behind."""
    R = c.wheel_r; o = [torus(R, 16.5, 40, 8, .05, .98).color(rgb((24, 24, 26)))]; pad = lathe([(0, 74), (18, 73), (29, 66), (35, 50), (38, 26), (39, .5)], 30).transform(rot('y', -90)); pad = pad if pad.V[:, 2].max() > 20 else pad.transform(np.diag([1., 1, -1])); o.append(pad.transform(np.diag([1.06, .94, 1])).color(rgb((29, 29, 32)))); o += [turned([(0, 25), (4, 24), (4.5, 20)], np.eye(3), (0, 0, 37), SILVER, 24), turned([(0, 20), (1, .5)], np.eye(3), (0, 0, 38), (20, 20, 23), 20)]
    for s in (-1, 1):
        o.append(hullp([[(s * 54, 32, 22), (s * 54, 32, 4), (s * 60, -30, 22), (s * 60, -30, 4)], [(s * 112, 25, 18), (s * 112, 25, 2), (s * 112, -26, 18), (s * 112, -26, 2)], [(s * (R - 6), 21, 7), (s * (R - 6), 21, -7), (s * (R - 6), -23, 7), (s * (R - 6), -23, -7)]], (27, 27, 30)))
        for y, q in ((27, 4), (-29, -4)): o.append(sweep([(s * 70, y + q, 23), (s * 112, y * .9 + q * .6, 19.5), (s * (R - 14), y * .80, 10)], [(-3, -3.4), (3, -3.4), (3, 3.4), (-3, 3.4)], up=(0, 0, 1)).color(rgb(SILVER)))
        o.append(plate(rounded([(-31, -17), (29, -13), (30, 13), (-31, 17)], 7, 2), 5, (s * 108, -1, 23), rot('y', s * 9), PIANO, 1.5))
        for i in range(3):
            for j in range(2): o.append(box((15, 9, 4), (s * (89 + 19 * i), 7 - 15 * j, 26.5 - i * 3), 1.2, rot('y', s * 9)).color(rgb((70, 71, 76))))
        o.append(sweep([(s * 94, -40, -26), (s * 118, 6, -28), (s * 121, 62, -26)], [(-13, -2), (13, -2), (13, 2), (-13, 2)], up=(0, 0, 1)).color(rgb((120, 122, 128))))
        o.append(hullp([[(s * 16, -56, 18), (s * 16, -56, 2), (s * 42, -54, 16), (s * 42, -54, 2)], [(s * 14, -R * .93, 6), (s * 14, -R * .93, -8), (s * 33, -R * .92, 6), (s * 33, -R * .92, -8)]], (27, 27, 30)))
    o.append(hullp([[(-30, -R * .70, 12), (30, -R * .70, 12), (-30, -R * .70, 0), (30, -R * .70, 0)], [(-34, -R * .94, 7), (34, -R * .94, 7), (-34, -R * .94, -6), (34, -R * .94, -6)]], (27, 27, 30))); o.append(plate(rounded([(-18, 14), (18, 14), (22, -14), (-22, -14)], 4, 2), 4, (0, -R * .81, 12.5), rot('x', -7), SPUN, 1.2)); return join(*o)
