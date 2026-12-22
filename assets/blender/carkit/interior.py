"""Cockpits: dashboard, console, seats, door cards, steering wheel, lever, pedals. Left-hand drive (driver at x < 0).

Everything is built from a few cabin measurements (class Cabin), so each car gets its own proportions and style.
Static parts carry vertex colours; moving parts are modelled around their own pivot in their rest pose.
"""
import numpy as np
from kit import rgb
from surf import Mesh, box, cut, facet, join, lathe, norm, pchip, rot, rounded, sd_poly, spline, sweep

TOP, LOW, SOFT, SILVER, CARBON, PIANO, RED = (38, 38, 41), (25, 25, 28), (31, 31, 34), (168, 170, 175), (24, 25, 29), (10, 10, 12), (190, 18, 22)


def grid(P, color=None, flip=False, hard=38, toward=None):
    """Surface over a (n, m, 3) lattice; colour is one value or (n, m, 3). `toward`: a point its front side faces."""
    P = np.asarray(P, float); n, m = P.shape[:2]; i = np.arange(n * m).reshape(n, m); a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    F = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)]); M = Mesh(P.reshape(-1, 3), F[:, ::-1] if flip else F); M = M.keep(M.area() > .5)
    if toward is not None:
        a, b, c = (M.V[M.F[:, i]] for i in range(3)); M = M if (np.cross(b - a, c - a) * (np.asarray(toward, float) - a)).sum() > 0 else Mesh(M.V, M.F[:, ::-1])
    if color is not None:
        col = np.asarray(color, float) / 255
        if col.ndim == 1: M.color(col)
        else:
            from scipy.spatial import cKDTree
            M.C = col.reshape(-1, 3)[cKDTree(P.reshape(-1, 3)).query(M.V)[1]]
    return split(M, hard)


def split(M, hard):
    if M.C is None: return facet(M, hard)
    out = facet(M, hard); from scipy.spatial import cKDTree; out.C = M.C[cKDTree(M.V).query(out.V)[1]]; return out


def plate(poly, thick, at=(0, 0, 0), M=None, color=PIANO, bevel=0.0):
    """Star-shaped outline in the x/y plane, front face towards +z, `thick` deep."""
    p = np.asarray(poly, float); n = len(p); w = np.roll(p, -1, 0); p = p if (p[:, 0] * w[:, 1] - p[:, 1] * w[:, 0]).sum() > 0 else p[::-1]; c = p.mean(0); q = c + (p - c) * (1 - bevel / np.abs(p - c).max(0).mean()) if bevel else p
    V = np.concatenate([[[*c, 0]], np.c_[q, np.zeros(n)], np.c_[p, np.full(n, -bevel)], np.c_[p, np.full(n, -thick)]]); F = []
    for j in range(n):
        k = (j + 1) % n; a = 1; F.append((0, a + j, a + k))
        for r in (0, 1): F += [(a + r * n + j, a + (r + 1) * n + j, a + (r + 1) * n + k), (a + r * n + j, a + (r + 1) * n + k, a + r * n + k)]
    m = Mesh(V, F); m = facet(m.keep(m.area() > .01), 28).color(rgb(color))
    if M is not None: m = m.transform(M)
    return m.moved(at)


def rrect(w, h, r, seg=3): return rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], r, seg)


def quad(w, h, at, M=None):
    m = Mesh([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [(0, 1, 2), (0, 2, 3)]); return (m.transform(M) if M is not None else m).moved(at)


def facing(tilt=0.0, yaw=0.0):
    """Turns a plate that faces +z (rearwards, to the occupants) up by `tilt` and to the driver's side by `yaw` degrees."""
    return rot('y', yaw) @ rot('x', -tilt)


def torus(R, r, seg=36, sides=8, flat=0.0, squash=1.0):
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False); P = np.stack([R * np.sin(a), R * np.cos(a), 0 * a], 1)
    if flat: P[:, 1] = np.maximum(P[:, 1], -R * (1 - flat))
    V = []; q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    for i in range(seg):
        n = norm(P[i] * (1, 1, 0)); V += [P[i] + n * np.cos(b) * r + np.array([0, 0, np.sin(b) * r * squash]) for b in q]
    F = []
    for i in range(seg):
        for j in range(sides): A, B, C, D = i * sides + j, i * sides + (j + 1) % sides, ((i + 1) % seg) * sides + (j + 1) % sides, ((i + 1) % seg) * sides + j; F += [(A, D, C), (A, C, B)]
    m = Mesh(V, F); c = m.V[m.F].mean(1); out = c - norm(c * (1, 1, 0)) * R; g = np.cross(m.V[m.F[:, 1]] - m.V[m.F[:, 0]], m.V[m.F[:, 2]] - m.V[m.F[:, 0]]); return m if (g * out).sum() > 0 else m.flipped()


class Cabin:
    """Measurements in mm. Defaults suit a two-door sports saloon; every car overrides what differs."""
    driver, wheel_at, wheel_tilt, wheel_r = -370, (850, 1068), 24.0, 178   # x of the driver; steering wheel (y, z)
    dash_top, dash_z0, dash_z1, dash_half = 962, 640, 945, 712             # top height, windscreen end, edge towards the cabin
    door_x, belt, sill = 742, 935, 330                                     # inner door face, window line, door bottom
    seat_y, seat_z, seat_w, seat_x = 470, 1530, 520, 370                   # cushion height at the hip, hip z
    back, head = 24.0, 1165                                                # backrest angle, top of the head restraint
    floor, tunnel_w, console_y = 255, 250, 590
    rear_seat, rear_z = True, 2380
    screen, cluster = (268, 108), (300, 112)
    cowl = (575, 690)                                                      # z of the windscreen base: centre, corner
    accent, seat_color, seat_mid, trim = (206, 96, 34), (30, 30, 33), (206, 96, 34), CARBON
    lever, style, pillars = 'console', 'modern', 30

    def __init__(self, **k):
        for a, b in k.items():
            assert hasattr(self, a), a; setattr(self, a, b)


def dashboard(c):
    """Upper dash with cluster hood, floating screen, vent frame, trim strip and lower part."""
    out = []; x = np.array([-1, -.94, -.80, -.70, -.60, -.50, -.40, -.30, -.18, -.06, .08, .24, .42, .62, .82, .94, 1.]) * c.dash_half; d = (x - c.driver) / 215; hood = np.exp(-d ** 4); T, z0, z1 = c.dash_top, c.dash_z0, c.dash_z1
    end = np.abs(x) / c.dash_half; back = 34 * end ** 6; rows = []
    prof = [(z0 - 30, 4, 0), (z0 + 60, 6, 4), (z0 + 150, 4, 22), (z1 - 85, 0, 40), (z1 - 40, -5, 42), (z1 - 22, -16, 34), (z1 - 30, -34, 6), (z1 - 46, -52, 0), (z1 - 30, -84, 0), (z1 - 12, -118, 0), (z1 - 14, -178, 0), (z1 - 40, -236, 0), (z1 - 110, -330, 0)]
    for i, (z, y, h) in enumerate(prof): rows.append(np.stack([x, T + y + hood * h, (z - back + (hood * 62 if 3 <= i <= 5 else 0)) if i > 1 else c.cowl[0] + (c.cowl[1] - c.cowl[0]) * end ** 2 + 22 + 70 * i], 1))
    col = np.array([TOP] * 6 + [LOW] * 7, float)[:, None].repeat(len(x), 1); out.append(grid(np.array(rows), col, hard=34, toward=(0, 1500, 1500)))
    # soft trim strip with silver edge, passenger side
    y0 = T - 66; xs = np.linspace(178, c.dash_half - 34, 9); k = (xs - xs[0]) / (xs[-1] - xs[0]); path = np.stack([xs, y0 - 8 + 18 * k, z1 - 28 - 30 * k ** 3], 1)
    out += [sweep(path, [(-10, -19), (9, -17), (13, 0), (9, 17), (-10, 19)], caps=True).color(rgb(c.trim)), sweep(path + (0, -22, 6), [(-8, -3.5), (8, -3.5), (8, 3.5), (-8, 3.5)]).color(rgb(SILVER))]
    # centre vents: silver frame, two dark openings with slats, button strips
    cy = T - 104; f = facing(8); fr = rounded([(-205, 12), (-180, 44), (190, 44), (212, 12), (176, -44), (-172, -44)], 9, 2); out.append(plate(fr, 40, (0, cy, z1 + 6), f, SILVER, 4)); out.append(plate(fr * .955, 10, (0, cy, z1 + 8.5), f, PIANO, 2))
    for sx in (-1, 1):
        out.append(plate(rrect(158, 46, 9, 2), 4, (sx * 92, cy + 8, z1 + 11), f, (6, 6, 7)))
        for r in (-13, 0, 13): out.append(box((150, 3.2, 12), (sx * 92, cy + 8 + r, z1 + 12), 1, f).color(rgb((46, 46, 50))))
        out.append(box((10, 34, 12), (sx * 92 + 30 * sx, cy + 8, z1 + 15), 2, f).color(rgb(SILVER)))
    out.append(plate(rrect(236, 13, 4, 2), 3, (0, cy - 29, z1 + 14), f, (196, 190, 176), 1)); out.append(plate(rrect(330, 26, 6, 2), 14, (0, cy - 72, z1 + 2), facing(14), PIANO, 2))
    for i in range(9): out.append(box((26, 12, 4), (-132 + 33 * i, cy - 72, z1 + 4), 1.5, facing(14)).color(rgb((64, 64, 68))))
    out.append(lathe([(0, 13), (12, 12), (14, 9), (14, .5)], 14).transform(rot('y', -90)).transform(facing(14)).moved((-152, cy - 72, z1 + 2)).color(rgb(SILVER)))
    # outer vents
    for sx in (-1, 1):
        a = facing(6, -sx * 20); p = (sx * (c.dash_half - 62), T - 62, z1 - 34); out += [plate(rrect(112, 66, 14, 3), 26, p, a, SILVER, 3), plate(rrect(98, 52, 10, 3), 4, np.add(p, a @ (0, 0, 2.5)), a, (6, 6, 7))]
        for r in (-15, -5, 5, 15): out.append(box((92, 3, 10), np.add(p, a @ (0, r, 5)), 1, a).color(rgb((46, 46, 50))))
    # glovebox line and knee roll
    out.append(plate(rrect(400, 120, 16, 3), 6, (430, T - 196, z1 - 6), facing(-6), (30, 30, 33), 3))
    return out


def screens(c):
    """Bezels (static) and the two screen quads the game draws on."""
    y, z = c.dash_top, c.dash_z1; w, h = c.cluster; W, H = c.screen; out = []
    a = facing(13); p = np.array([c.driver, y - 50, z - 12.]); b = facing(9, -7); q = np.array([-6., y + 10, z - 4]) if c.style == 'modern' else np.array([0., y - 30, z + 2])
    out.append(plate(rrect(w + 44, h + 26, 18, 3), 30, p, a, PIANO, 3)); out.append(plate(rrect(W + 20, H + 18, 9, 3), 16, q, b, PIANO, 2.5)); out.append(box((W * .5, 60, 26), q + (0, -40, -26), 6, b).color(rgb(LOW)))
    if c.style == 'modern':   # one piece of black glass from the cluster to the centre screen
        x0, x1 = p[0] + w / 2 + 6, q[0] - W / 2; out.append(grid([[(x0, p[1] + 60, p[2] - 30), (x1, q[1] + 52, q[2] - 6)], [(x0, p[1] - 58, p[2] + 24), (x1, q[1] - 56, q[2] + 10)]], PIANO, toward=(c.driver, 1100, 1700)))
    return out, quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 0, 2.5), b)


def console(c):
    """Tunnel, cup holders, control panel, armrest."""
    w, y, z1 = c.tunnel_w / 2, c.console_y, c.dash_z1; zs = np.array([z1 - 60, z1 + 40, z1 + 95, z1 + 150, z1 + 420, z1 + 440, 2150.]); top = np.array([y + 80, y + 34, y + 4, y, y + 6, y + 4, y - 40]); rows = []
    for z, t in zip(zs, top): rows.append([(-w - 16, c.floor, z), (-w - 6, t - 60, z), (-w, t - 10, z), (-w + 9, t, z), (w - 9, t, z), (w, t - 10, z), (w + 6, t - 60, z), (w + 16, c.floor, z)])
    out = [grid(np.array(rows, float), LOW, hard=30, toward=(0, 1800, 1500))]; rail = lambda s: [(s * (w - 5), y + 46, z1 + 24), (s * (w - 4), y + 14, z1 + 92), (s * (w - 5), y + 8, z1 + 160), (s * (w - 7), y + 10, z1 + 405)]
    for s in (-1, 1): out.append(sweep(spline(rail(s), 3), [(-5, -4), (5, -4), (4, 5), (-4, 5)]).color(rgb(SILVER)))
    flat = rot('x', -90)
    for s in (-1, 1): r = lathe([(0, 41), (4, 40), (4, 36), (-3, 35), (-3, .5)], 18).transform(rot('z', 90)).moved((s * 48, y + 6, z1 + 104)); r = r if r.N[:, 1].mean() > 0 else r.flipped(); out.append(r.color(rgb((62, 62, 66))))
    out.append(plate(rrect(2 * w - 26, 246, 14, 3), 8, (0, y + 9, z1 + 276), flat, c.trim, 2)); out.append(plate(rrect(74, 190, 10, 3), 6, (-28, y + 12, z1 + 270), flat, PIANO, 2))
    k = lathe([(0, 32), (15, 31), (19, 27), (20, 1)], 24).transform(rot('z', 90)); k = k if k.V[:, 1].max() > 10 else k.transform(np.diag([1., -1, 1])); kn = k.moved((56, y + 9, z1 + 292)).color(rgb(SILVER)); kn.C[kn.V[:, 1] > y + 27.5] = rgb((22, 22, 25)); out.append(kn)
    for i, (px, pz, cc) in enumerate([(-88, 214, (52, 52, 56)), (-88, 240, (52, 52, 56)), (-88, 272, RED), (-88, 304, (52, 52, 56)), (-88, 330, (52, 52, 56)), (56, 226, (52, 52, 56)), (56, 352, (52, 52, 56))]): out.append(box((30 if cc != RED else 34, 6, 17 if cc != RED else 28), (px, y + 13, z1 + pz), 2).color(rgb(cc)))
    a = np.linspace(0, 1, 6); L = [(z1 + 415, y + 8), (z1 + 418, y + 50), (z1 + 440, y + 62), (z1 + 690, y + 66), (z1 + 712, y + 54), (z1 + 716, y - 20)]; g = [[(-w + 6, yy - 10, z), (-w + 16, yy, z), (0, yy + 5, z), (w - 16, yy, z), (w - 6, yy - 10, z)] for z, yy in L]; out.append(grid(np.array(g, float), c.seat_mid, hard=60, toward=(0, 1800, 1400)))
    for s in (-1, 1): out.append(grid([[(s * (w - 6), yy - 10, z), (s * (w - 6), y - 10, z)] for z, yy in L], LOW, toward=(s * 900, y, z1 + 500)))
    return out


def seat(c, side):
    """Bucket seat as one lofted skin (cushion, bolsters, back, head restraint) plus the hard shell behind it."""
    W, H, Z = c.seat_w / 2, c.seat_y, c.seat_z; t = np.radians(c.back); up = np.array([np.cos(t), np.sin(t)]); L = (c.head - H - 40) / np.cos(t)  # (y, z) along the back
    path = [(H - 120, Z - 372, 1, .25), (H - 20, Z - 392, 1, .35), (H + 34, Z - 340, 1, .55), (H + 30, Z - 250, 1.0, .85), (H + 8, Z - 120, 1.0, 1.), (H + 4, Z - 10, 1.0, 1.)]
    hip = np.array([H + 26., Z + 44]); n = 11
    for i in range(n):
        s = i / (n - 1); p = hip + up * L * (.05 + .95 * s); wd = np.interp(s, [0, .25, .55, .70, .78, .92, 1], [.92, .98, 1.04, .86, .55, .50, .40]); bol = np.interp(s, [0, .3, .6, .74, .8, 1], [.9, 1.15, 1.0, .5, .25, .2]); q = -20 * np.sin(np.pi * min(s / .6, 1)) + (26 if s > .8 else 0) * np.sin(np.pi * (s - .8) / .2) ; path.append((p[0], p[1] + q, wd, bol))
    u = np.array([-1.0, -.985, -.90, -.76, -.62, -.52, -.28, 0, .28, .52, .62, .76, .90, .985, 1.0]); P = np.zeros((len(path), len(u), 3)); C = np.zeros_like(P); yz = np.array([(a, b) for a, b, _, _ in path]); d = norm(np.gradient(yz, axis=0)); nn = np.stack([d[:, 1], -d[:, 0]], 1)  # towards the sitter
    prof = np.interp(np.abs(u), [0, .28, .52, .62, .76, .90, .985, 1], [0, 0, 4, 26, 74, 78, 40, -40])
    for i, (a, b, wd, bol) in enumerate(path):
        o = prof * bol; P[i, :, 0] = side * c.seat_x + u * W * wd; P[i, :, 1] = a + nn[i, 0] * o; P[i, :, 2] = b + nn[i, 1] * o
        C[i] = np.where((np.abs(u) < .56)[:, None], c.seat_mid, c.seat_color)
        if i > 13: C[i] = c.seat_color
    X = side * c.seat_x; out = [grid(P, C, hard=70, toward=(X, 1500, 600))]
    back = P[5:].copy(); off = np.array([0, 0, 1.]); s2 = back.copy(); mid = back[:, len(u) // 2].copy()
    for i in range(len(s2)): s2[i] = np.stack([back[i, :, 0], np.full(len(u), mid[i, 1]) - 6, np.full(len(u), mid[i, 2]) + 78 - 40 * np.abs(u) ** 3], 1)
    out.append(grid(s2, (18, 18, 20), hard=70, toward=(X, 700, 3500))); e = lambda j: np.stack([back[:, j], s2[:, j]], 1); out += [grid(e(0), c.seat_color, toward=(X - 2000, 800, Z)), grid(e(-1), c.seat_color, toward=(X + 2000, 800, Z)), grid(np.stack([back[-1], s2[-1]]), c.seat_color, toward=(X, 3000, Z))]
    M = P[8:11, 6:9].mean((0, 1)); out.append(plate(rounded([(-26, -58), (26, -58), (34, 58), (-34, 58)], 8, 2), 6, (side * c.seat_x, c.head - 215, Z + 44 + np.tan(t) * (c.head - 215 - H - 26) - 8), facing(0) @ rot('x', 180 + c.back), CARBON, 2))
    out.append(box((420, 60, 560), (side * c.seat_x, c.floor + 40, Z - 110), 12).color(rgb((16, 16, 18))))
    for s in (-1, 1): out.append(box((26, H - c.floor - 60, 420), (side * c.seat_x + s * (W - 22), (H + c.floor) / 2 - 20, Z - 130), 8).color(rgb(LOW)))
    return out


def rear_bench(c):
    H, Z, w = c.seat_y + 10, c.rear_z, c.door_x - 90; u = np.array([-1, -.86, -.62, -.5, -.24, -.12, 0, .12, .24, .5, .62, .86, 1]) * w; pts = [(H - 130, Z - 300), (H - 10, Z - 310), (H + 22, Z - 260), (H - 6, Z), (H + 20, Z + 40), (H + 200, Z + 110), (H + 400, Z + 200), (H + 440, Z + 226), (H + 436, Z + 290)]
    k = np.interp(np.abs(u) / w, [0, .12, .24, .5, .62, .86, 1], [26, 24, 0, 0, 14, 40, 44]); P = [[(x, y + o * .55, z - o * .75) for x, o in zip(u, k)] for y, z in pts]; C = np.where((np.abs(np.abs(u) / w - .4) < .18)[None, :, None], c.seat_mid, c.seat_color) * np.ones((len(pts), 1, 1)); return [grid(np.array(P, float), C, hard=60, toward=(0, 1700, 1200))]


def door_cards(c, z0, z1):
    """Both door panels: upper roll, trim blade with handle, armrest, pocket."""
    out = []; X, B, S = c.door_x, c.belt, c.sill; zs = np.linspace(z0, z1, 9); t = (zs - z0) / (z1 - z0); dip = 14 * np.sin(np.pi * t)
    rows = [(X + 24, B + 6), (X - 4, B), (X - 14, B - 34), (X - 2, B - 92), (X + 4, B - 170), (X - 34, B - 205), (X - 96, B - 222), (X - 100, B - 262), (X - 40, B - 292), (X - 4, B - 330), (X - 10, S + 60), (X - 30, S - 30)]; col = [TOP, TOP, TOP, SOFT, SOFT, SOFT, c.seat_color, LOW, LOW, LOW, LOW, LOW]
    P = np.array([[(x - (dip[i] if 4 <= r <= 8 else 0) + (40 * (1 - np.sin(np.pi * np.clip(t[i] * 1.15, 0, 1)) ** .5) if 5 <= r <= 7 else 0), y - 26 * (1 - t[i]) * (r > 2), z) for i, z in enumerate(zs)] for r, (x, y) in enumerate(rows)], float); C = np.array(col, float)[:, None].repeat(len(zs), 1); d = [grid(P, C, hard=40, toward=(-600, 1000, 1500))]; ln = spline([(X - 6, B - 78, z0 + 40), (X - 12, B - 88, z0 + 260), (X - 14, B - 104, z0 + 560), (X - 6, B - 122, z1 - 160)], 4); d.append(sweep(ln, [(-6, -15), (6, -12), (6, 12), (-6, 15)]).color(rgb(c.trim))); d.append(sweep(ln + (0, -20, 0), [(-7, -3), (7, -3), (7, 3), (-7, 3)]).color(rgb(SILVER)))
    d.append(sweep(spline([(X - 16, B - 62, z0 + 200), (X - 44, B - 70, z0 + 230), (X - 46, B - 78, z0 + 330), (X - 18, B - 84, z0 + 370)], 4), [(-6, -9), (6, -9), (6, 9), (-6, 9)]).color(rgb(SILVER))); sp = lathe([(0, 74), (6, 72), (6, .5)], 20).transform(rot('y', 180)); d.append(sp.moved((X - 14, S + 110, z0 + 190)).color(rgb((44, 44, 48))))
    for i in range(4): d.append(box((30, 6, 22), (X - 84, B - 219, z0 + 330 + 30 * i), 2).color(rgb((58, 58, 62))))
    r = join(*d); return [r, r.mirrored()]


def tub(c, z_end=2700):
    """Floor, firewall, side walls behind the doors, parcel shelf."""
    f, X = c.floor, c.door_x + 6; out = [grid([[(-X, f + 330, c.dash_z0 + 60), (X, f + 330, c.dash_z0 + 60)], [(-X, f + 40, c.dash_z0 + 150), (X, f + 40, c.dash_z0 + 150)], [(-X, f, c.dash_z0 + 260), (X, f, c.dash_z0 + 260)], [(-X, f, 2150), (X, f, 2150)], [(-X, f + 160, 2230), (X, f + 160, 2230)]], (17, 17, 19), toward=(0, 1500, 1500))]
    for s in (-1, 1):
        g = grid([[(s * X, y, c.dash_z0 + 20), (s * X, y, z_end)] for y in (c.belt + 10, f - 10)], LOW); out.append(g if g.N[:, 0].mean() * s < 0 else g.flipped())
        q = grid([[(s * (X - 6), c.belt + 40, 2000), (s * (X - 60), c.belt + 60, z_end)], [(s * (X - 40), c.belt - 30, 2000), (s * (X - 110), c.belt - 10, z_end)], [(s * (X - 40), f + 100, 2000), (s * (X - 110), f + 100, z_end)]], SOFT); out.append(q if q.N[:, 0].mean() * s < 0 else q.flipped())
        out.append(plate(rrect(150, 210, 16, 2), 8, (s * (c.seat_x + 0), f + 6, c.dash_z1 + 130), rot('x', -90), (28, 28, 31), 2))
    if c.rear_seat: g = grid([[(-X, c.belt + 40, z_end - 90), (X, c.belt + 40, z_end - 90)], [(-X + 120, c.belt + 92, 3420), (X - 120, c.belt + 92, 3420)]], (22, 22, 24)); out.append(g if g.N[:, 1].mean() > 0 else g.flipped())
    return out


def lining(base, holes, inset=30, color=(40, 40, 43), y0=960, extra=None):
    """Headliner and pillar trims: the body above the belt, moved inwards, without the window openings."""
    m = base.keep((base.centers()[:, 1] > y0) & (base.centers()[:, 2] > 560))
    for f, where in holes:
        if len(m.F): m = cut(m, f, size=90, where=where)[1]
    r = m.inset(inset).flipped().color(rgb(color)); return [r, r.mirrored()]


def overhead(c, y, z):
    """Rear-view mirror, roof console, sun visors. (y, z) is the header point at the centre of the windscreen."""
    out = [sweep([(0, y - 14, z + 26), (0, y - 60, z + 58), (0, y - 78, z + 74)], [(-9, -7), (9, -7), (9, 7), (-9, 7)]).color(rgb(LOW)), plate(rrect(238, 62, 24, 4), 24, (0, y - 88, z + 92), facing(-8, -12), (14, 14, 16), 4), quad(222, 48, np.add((0, y - 88, z + 92), facing(-8, -12) @ (0, 0, 1)), facing(-8, -12)).color(rgb((126, 138, 150)))]
    out.append(plate(rrect(210, 190, 26, 3), 26, (0, y - 14, z + 190), rot('x', 84), (34, 34, 37), 6))
    for s in (-1, 1): out.append(plate(rrect(390, 160, 24, 3), 14, (s * 350, y - 26, z + 128), rot('x', 78), (46, 46, 49), 4)); out.append(box((36, 5, 20), (s * 52, y - 30, z + 120), 2).color(rgb((230, 214, 170))))
    return out


def steering_wheel(c, logo=SILVER):
    """Three-spoke sports wheel around the hub; +z of the local frame faces the driver before the tilt."""
    R = c.wheel_r; o = [torus(R, 16.5, 36, 8, .06, .95).color(rgb((24, 24, 26))), torus(R, 17.2, 4, 3).keep(slice(0, 0))]
    hub = lathe([(0, 70), (20, 69), (29, 62), (33, 48), (35, 26), (36, .5)], 28).transform(rot('y', -90)); hub = hub if hub.V[:, 2].max() > 20 else hub.transform(np.diag([1., 1, -1])); o.append(hub.transform(np.diag([1.08, .92, 1])).color(rgb((30, 30, 33)))); em = lathe([(0, 17), (3, 16), (3, .5)], 18).transform(rot('y', -90)); em = em if em.N[:, 2].mean() > 0 else em.transform(np.diag([1., 1, -1])); o.append(em.moved((0, 0, 35)).color(rgb(logo)))
    for s in (-1, 1):
        g = [[(s * 52, 30, 22), (s * 52, 30, 6)], [(s * 105, 26, 20), (s * 105, 26, 4)], [(s * (R - 8), 20, 6), (s * (R - 8), 20, -8)]]; L = [[(s * 52, -34, 22), (s * 52, -34, 6)], [(s * 105, -30, 20), (s * 105, -30, 4)], [(s * (R - 8), -26, 6), (s * (R - 8), -26, -8)]]
        o.append(hullp(g + L, (28, 28, 31))); o.append(plate(rounded([(-40, -24), (34, -20), (36, 18), (-40, 22)], 8, 2), 5, (s * 104, -1, 23), rot('y', s * 8), (12, 12, 14), 2))
        for i in range(3):
            for j in range(2): o.append(box((17, 11, 4), (s * (84 + 21 * i), 8 - 16 * j, 25 - i * 2.4), 1.5, rot('y', s * 8)).color(rgb((58, 58, 62))))
        o.append(box((30, 13, 14), (s * 74, 44, 16), 4, rot('z', -s * 18)).color(rgb(RED))); o.append(sweep([(s * 96, -34, -26), (s * 118, 10, -28), (s * 120, 62, -26)], [(-13, -2), (13, -2), (13, 2), (-13, 2)], up=(0, 0, 1)).color(rgb(CARBON)))
        o.append(hullp([[(s * 14, -52, 16), (s * 14, -52, 0)], [(s * 40, -52, 14), (s * 40, -52, 0)], [(s * 12, -R * .93, 4), (s * 12, -R * .93, -8)], [(s * 34, -R * .93, 4), (s * 34, -R * .93, -8)]], (28, 28, 31)))
    o.append(plate(rounded([(-13, -52), (13, -52), (10, 40), (-10, 40)], 4, 2), 5, (0, -108, 12), rot('x', -4), CARBON, 1.5)); return join(*o)


def hullp(rows, color):
    from surf import hull
    return facet(hull(np.array([p for r in rows for p in r], float)), 32).color(rgb(color))


def shifter(c):
    """Lever around its hinge (origin on the console)."""
    if c.lever == 'column': return sweep([(0, 0, 0), (90, 26, 4), (190, 60, 14)], rounded([(-9, -9), (9, -9), (9, 9), (-9, 9)], 5, 2)).color(rgb(LOW))
    n = 14; V = []; lv = [(8, 17, 17), (26, 15, 16), (44, 17, 20), (64, 23, 29), (88, 27, 36), (106, 24, 33), (118, 14, 20), (122, 2, 3)]
    for y, a, b in lv:
        for j in range(n): q = 2 * np.pi * j / n; V.append((a * np.sign(np.cos(q)) * abs(np.cos(q)) ** .8, y, b * np.sign(np.sin(q)) * abs(np.sin(q)) ** .8 - y * .10))
    F = [f for i in range(len(lv) - 1) for j in range(n) for f in ((i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n), (i * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n))]; m = Mesh(V, F); m = m if (m.N[:, 0] * m.V[:, 0]).sum() > 0 else m.flipped(); m.color(rgb((26, 26, 29))); m.C[m.V[:, 1] < 50] = rgb(SILVER)
    base = facet(hull_ring([(-6, 34, 40), (2, 30, 36), (12, 17, 19)]), 40).color(rgb((20, 20, 22))); return join(m, base, box((10, 4, 26), (0, 100, -40), 1.5, rot('x', 70)).color(rgb((210, 210, 214))))


def hull_ring(rows, n=14):
    from surf import hull
    return hull(np.array([(a * np.cos(q), y, b * np.sin(q)) for y, a, b in rows for q in np.linspace(0, 2 * np.pi, n, endpoint=False)]))


def pedals():
    t = join(plate(rounded([(-24, 0), (24, 0), (20, 158), (-20, 158)], 8, 2), 9, (0, 0, 0), rot('x', -28), (150, 152, 156), 2), *[box((34, 5, 4), rot('x', -28) @ (0, 26 + 22 * i, 2), 1, rot('x', -28)).color(rgb((22, 22, 24))) for i in range(6)])
    b = join(plate(rrect(88, 62, 10, 2), 10, (0, -170, 30), rot('x', -20), (150, 152, 156), 2), sweep([(0, 0, 0), (0, -90, -14), (0, -166, 20)], [(-8, -7), (8, -7), (8, 7), (-8, 7)], up=(0, 0, 1)).color(rgb((30, 30, 32))), *[box((66, 5, 4), np.add((0, -170, 30), rot('x', -20) @ (0, -20 + 13 * i, 2)), 1, rot('x', -20)).color(rgb((22, 22, 24))) for i in range(4)]); return t, b


def build(c, base=None, holes=(), header=(1318, 1235), doors=(700, 1990), end=2700):
    """Returns ({part: full mesh}, {empty: (position, axis)}) in car millimetres."""
    st = dashboard(c); s, cl, ds = screens(c); st += s + console(c) + door_cards(c, *doors) + tub(c, end) + overhead(c, *header)
    for side in (-1, 1): st += seat(c, side)
    if c.rear_seat: st += rear_bench(c)
    if base is not None: st += lining(base, holes, c.pillars)
    T = np.radians(c.wheel_tilt); axis = np.array([0, np.sin(T), np.cos(T)]); hub = np.array([c.driver, *c.wheel_at], float); st.append(sweep([hub - axis * 25, hub - axis * 150], rounded([(-44, -40), (44, -40), (44, 40), (-44, 40)], 16, 3)).color(rgb(LOW)))
    for sx in (-1, 1): st.append(sweep(np.array([(sx * 40, -10, -70), (sx * 130, 2, -76), (sx * 190, 16, -78)]) @ rot('x', -c.wheel_tilt).T + hub, [(-8, -6), (8, -6), (8, 6), (-8, 6)]).color(rgb(LOW)))
    t, b = pedals(); lev = np.array([-28., c.console_y + 12, c.dash_z1 + 215]) if c.lever == 'console' else hub - axis * 90 + (30, 10, 0)
    parts = {'Interior': join(*st), 'ClusterScreen': cl, 'DashScreen': ds, 'SteeringWheel': steering_wheel(c).transform(rot('x', -c.wheel_tilt)), 'Shifter': shifter(c), 'PedalThrottle': t, 'PedalBrake': b}; z = c.dash_z0 + 235
    head = np.array([c.driver, c.head - 45, c.seat_z + 44 + np.tan(np.radians(c.back)) * (c.head - 45 - c.seat_y) - 150])
    emp = {'SteeringWheel': (hub, axis), 'Shifter': (lev, (1, 0, 0)), 'PedalThrottle': (np.array([c.driver + 132, c.floor + 26, z]), (-1, 0, 0)), 'PedalBrake': (np.array([c.driver + 22, c.floor + 330, z - 40]), (1, 0, 0)), 'EyeDriver': (head, (0, 0, -1)), 'SeatDriver': (np.array([c.driver, c.seat_y, c.seat_z]), (0, 0, -1))}
    return parts, emp
