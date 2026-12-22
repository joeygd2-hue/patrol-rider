"""Cockpits: dashboard, console, seats, door cards, steering wheel, lever, pedals. Left-hand drive (driver at x < 0).

Everything is built from a few cabin measurements (class Cabin), so each car gets its own proportions and style.
Static parts carry vertex colours; moving parts are modelled around their own pivot in their rest pose.
"""
import numpy as np
from kit import rgb
from surf import Mesh, box, cut, facet, join, lathe, norm, pchip, rot, rounded, sd_poly, spline, sweep

TOP, LOW, SOFT, SILVER, CARBON, PIANO, RED = (38, 38, 41), (25, 25, 28), (31, 31, 34), (168, 170, 175), (24, 25, 29), (10, 10, 12), (190, 18, 22)
DARKER = (9, 9, 10)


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
    rear_seat, rear_z, shelf = True, 2380, None                            # shelf: rear corner (x, y, z) of the parcel shelf, keep it below the boot lid
    hood_rise, hood_out, cluster_at = 0., 58., (-50., -12.)               # hood over the dials: extra height, overhang towards the driver; dials from (dash_top, dash_z1)
    screen, cluster = (268, 108), (300, 112)
    cowl = (575, 690)                                                      # z of the windscreen base: centre, corner
    accent, seat_color, seat_mid, trim = (206, 96, 34), (30, 30, 33), (206, 96, 34), CARBON
    lever, style, pillars = 'console', 'modern', 30
    bright, bolster, wheel_style = SILVER, 1.0, 'sport'                    # colour of the thin trim lines; seat shape; steering wheel
    layout, upper, lower = 'sport', TOP, LOW                               # 'police': equipment console, computer mount, partition
    kit = None                                                             # module with its own dash, console, wheel and lever (exotic.py)
    line_from, line_z, line_to = 960, 560, 1e9                             # the inside of the body is lined above this height, between these z
    partition = 0                                                          # z of the partition behind the front seats, 0 = none
    dash, bulkhead = None, False                                           # function(cabin) -> parts of this car's own dashboard; wall below the parcel shelf
    lining_error = 0.0                                                     # mm: coarser inside skin (saves 1,000 triangles at 2.0)
    lever_at = None                                                        # hinge of a console lever, None = beside the armrest
    visor = (-26, 128, 160, 78, 14)                                        # sun visors: below and behind the header point, depth, tilt, thickness; low roofs need them flat against the lining
    cargo, load_y = 0, 740                                                 # utilities: z of the inner tailgate (0 = none), height of the loading floor

    def __init__(self, **k):
        for a, b in k.items():
            assert hasattr(self, a), a; setattr(self, a, b)


def dash_classic(c):
    """Wide flat saloon dashboard: soft top, hooded dials, radio and climate stack, plain vents, glovebox."""
    out = []; x = np.array([-1, -.94, -.84, -.74, -.62, -.48, -.34, -.24, -.16, -.06, .08, .24, .42, .62, .82, .94, 1.]) * c.dash_half; hood = np.exp(-((x - c.driver) / 262) ** 6); T, z0, z1 = c.dash_top, c.dash_z0, c.dash_z1
    end = np.abs(x) / c.dash_half; back = 40 * end ** 6; rows = []; mid = np.exp(-(x / 190) ** 8)
    prof = [(0, 4, 0), (0, 8, 2), (z0 + 170, 6, 14), (z1 - 80, 2, 34), (z1 - 30, -4, 36), (z1 - 14, -16, 27), (z1 - 26, -34, -2), (z1 - 36, -54, 0), (z1 - 26, -92, 0), (z1 - 14, -128, 0), (z1 - 18, -200, 0), (z1 - 46, -262, 0), (z1 - 120, -340, 0)]; lift = c.hood_rise * np.array([0, 0, .35, 1, 1, 1, 2, 1, .3, 0, 0, 0, 0])
    for i, (z, y, h) in enumerate(prof): rows.append(np.stack([x, T + y + hood * (h + lift[i]), (z - back + (hood * c.hood_out if 3 <= i <= 5 else 0) + (mid * 16 if i >= 6 else 0)) if i > 1 else c.cowl[0] + (c.cowl[1] - c.cowl[0]) * end ** 2 + 22 + 80 * i], 1))
    col = np.array([c.upper] * 8 + [c.lower] * 5, float)[:, None].repeat(len(x), 1); out.append(grid(np.array(rows), col, hard=34, toward=(0, 1500, 1500))); f = facing(6); z = z1 + 4
    vent = lambda p, a, w, h: [plate(rrect(w, h, 8, 3), 22, p, a, (26, 26, 28), 3), plate(rrect(w - 14, h - 14, 5, 3), 3, np.add(p, a @ (0, 0, 1.5)), a, (5, 5, 6))] + [box((w - 18, 3, 10), np.add(p, a @ (0, r, 3)), 1, a).color(rgb((40, 40, 43))) for r in np.linspace(-h / 2 + 15, h / 2 - 15, 4)] + [box((3, h - 18, 8), np.add(p, a @ (q, 0, 2)), 1, a).color(rgb((40, 40, 43))) for q in (-w * .22, w * .22)]
    out.append(plate(rrect(318, 262, 14, 3), 26, (0, T - 172, z), f, (30, 31, 34), 4))
    for sx in (-1, 1): out += vent((sx * 76, T - 78, z + 6), f, 136, 58)
    out.append(plate(rrect(206, 66, 6, 2), 10, (0, T - 152, z + 7), f, (12, 12, 14), 2)); out.append(plate(rrect(96, 22, 3, 2), 3, (0, T - 138, z + 10), f, (58, 104, 92), 1))
    knob = lambda p, r, d, cc: (lambda k: k if k.N[:, 2].mean() > 0 else k.flipped())(lathe([(0, r), (d - 3, r * .92), (d, r * .8), (d, .5)], 16).transform(rot('y', -90))).transform(f).moved(p).color(rgb(cc))
    for sx in (-1, 1): out.append(knob((sx * 80, T - 146, z + 9), 14, 15, (44, 45, 48)))
    for i in range(6): out.append(box((17, 9, 5), (-52 + 21 * i, T - 170, z + 12), 1.5, f).color(rgb((74, 76, 80))))
    out.append(plate(rrect(270, 78, 8, 2), 8, (0, T - 240, z + 6), f, (18, 18, 20), 2))
    for i, r in enumerate((21, 21, 21)): out += [knob((-86 + 86 * i, T - 240, z + 8), r, 16, (38, 39, 42)), box((3, 15, 3), (-86 + 86 * i, T - 232, z + 25), .8, f).color(rgb((214, 214, 218)))]
    for sx in (-1, 1): out += vent((sx * (c.dash_half - 92), T - 84, z1 - 22), facing(4, -sx * 14), 122, 60)
    out.append(plate(rrect(520, 46, 6, 2), 12, (430, T - 84 - 58, z1 - 6), facing(3, -4), c.trim, 3)); out.append(plate(rrect(470, 132, 16, 3), 9, (430, T - 246, z1 - 20), facing(-8), (40, 41, 44), 3)); out.append(plate(rrect(74, 20, 6, 2), 8, (430, T - 200, z1 - 12), facing(-8), (18, 18, 20), 2))
    out.append(knob((c.driver - 236, T - 150, z1 - 14), 17, 20, (24, 24, 26))); out.append(plate(rrect(96, 60, 6, 2), 6, (c.driver - 236, T - 150, z1 - 16), f, (22, 22, 24), 2)); return out


def dash_utility(c):
    """Tall dashboard of a large utility: deep top, hooded dials, upright centre screen between two vents, climate panel, long trim strip, big outer vents."""
    out = []; x = np.array([-1, -.95, -.86, -.76, -.62, -.48, -.34, -.24, -.18, -.06, .08, .20, .42, .62, .82, .95, 1.]) * c.dash_half; hood = np.exp(-((x - c.driver) / 236) ** 6); T, z0, z1 = c.dash_top, c.dash_z0, c.dash_z1; f = facing(6)
    end = np.abs(x) / c.dash_half; back = 46 * end ** 5; mid = np.exp(-(x / 200) ** 8); rows = []
    prof = [(0, 0, 0), (0, 2, 2), (z0 + 170, 0, 8), (z1 - 110, -8, 34), (z1 - 46, -20, 44), (z1 - 26, -36, 36), (z1 - 34, -52, 4), (z1 - 40, -70, 0), (z1 - 40, -122, 0), (z1 - 16, -138, 0), (z1 - 10, -176, 0), (z1 - 40, -196, 0), (z1 - 34, -300, 0), (z1 - 96, -380, 0)]
    for i, (z, y, h) in enumerate(prof): rows.append(np.stack([x, T + y + hood * h, (z - back + (hood * 60 if 3 <= i <= 5 else 0) + (mid * 22 if i >= 6 else 0)) if i > 1 else c.cowl[0] + (c.cowl[1] - c.cowl[0]) * end ** 2 + 22 + 80 * i], 1))
    col = np.array([c.upper] * 8 + [c.lower] * 6, float)[:, None].repeat(len(x), 1); out.append(grid(np.array(rows), col, hard=34, toward=(0, 1700, 1500))); grey = (92, 94, 99)
    def vent(p, a, w, h, n):
        o = [plate(rrect(w, h, 14, 2), 24, p, a, grey, 3), plate(rrect(w - 12, h - 12, 10, 2), 0, np.add(p, a @ (0, 0, 1.6)), a, (5, 5, 6))]
        return o + [box((w - 18, 3, 10), np.add(p, a @ (0, r, 4)), 0, a).color(rgb((40, 40, 43))) for r in np.linspace(-h / 2 + 15, h / 2 - 15, n)] + [box((9, h - 20, 9), np.add(p, a @ (0, 0, 7)), 2, a).color(rgb((70, 72, 76)))]
    knob = lambda p, r, d, cc, a=f: (lambda k: k if k.N[:, 2].mean() > 0 else k.flipped())(lathe([(0, r), (d - 3, r * .94), (d, r * .82), (d, .5)], 14).transform(rot('y', -90))).transform(a).moved(p).color(rgb(cc))
    z = z1 - 14                                                              # centre: vents, screen in its frame, climate panel, open shelf
    out += vent((-138, T - 92, z), facing(5, 4), 84, 96, 5) + vent((146, T - 92, z), facing(5, -4), 98, 96, 5); b = facing(7, -4)
    out += [plate(rrect(214, 166, 12, 3), 34, (0, T - 74, z + 26), b, (16, 17, 19), 4), plate(rrect(196, 124, 5, 2), 2, np.add((0, T - 74, z + 26), b @ (0, 12, 1.5)), b, (22, 34, 50), 1), plate(rrect(150, 12, 3, 2), 2, np.add((0, T - 74, z + 26), b @ (0, -66, 1.5)), b, (46, 47, 50), 1)]
    g = facing(14); q = np.array([0, T - 216, z + 26.]); out += [plate(rrect(288, 92, 12, 3), 22, q, g, PIANO, 3), plate(rrect(196, 9, 3, 2), 4, q + g @ (0, 14, 1), g, (150, 152, 156), 1), plate(rrect(196, 9, 3, 2), 4, q + g @ (0, -24, 1), g, (150, 152, 156), 1)] + [knob(q + g @ (s * 116, 16, 0), 19, 18, (120, 122, 127), g) for s in (-1, 1)]
    for i in range(8): out.append(box((18, 10, 4), q + g @ (-77 + 22 * i, -4, 2), 0, g).color(rgb((66, 67, 71))))
    out.append(plate(rrect(250, 70, 10, 3), 6, (0, T - 312, z + 6), f, (8, 8, 9), 2))
    xs = np.linspace(206, c.dash_half - 150, 8); k = (xs - xs[0]) / (xs[-1] - xs[0]); path = np.stack([xs, T - 118 + 12 * k, z1 - 30 - 18 * k ** 2], 1); out += [sweep(path, [(-10, -20), (9, -18), (13, 0), (9, 16), (-10, 18)]).color(rgb(c.trim)), sweep(path + (0, -24, 8), [(-8, -3.5), (8, -3.5), (8, 3.5), (-8, 3.5)]).color(rgb((128, 130, 135)))]
    for s in (-1, 1): out += vent((s * (c.dash_half - 84), T - 94, z1 - 44), facing(5, -s * 16), 142, 90, 5)
    out.append(plate(rrect(470, 120, 16, 3), 9, (470, T - 258, z1 - 30), facing(-4), (34, 35, 38), 3)); out.append(plate(rrect(80, 18, 6, 2), 8, (470, T - 214, z1 - 24), facing(-4), (16, 16, 18), 2))   # glovebox
    p = (c.driver - 236, T - 196, z1 - 6); out += [plate(rrect(150, 52, 8, 2), 8, p, f, (18, 18, 20), 2), knob(np.add(p, (-36, 0, 2)), 19, 16, (70, 72, 76))] + [box((18, 14, 4), np.add(p, (8 + 24 * i, 0, 4)), 1.5, f).color(rgb((56, 57, 61))) for i in range(3)]
    return out


def cargo_bay(c):
    """Loading area behind the rear seats: floor, side panels over the wheel housings, inner tailgate, back of the rear seats with head restraints."""
    y, za, zb, X, B = c.load_y, c.rear_z + 300, c.cargo, c.door_x - 40, c.belt; top = c.seat_y + 450; zs = np.linspace(za - 340, zb, 6); taper = np.interp(zs, [zs[0], zb - 500, zb], [0, 30, 150]); out = [grid([[(-600, y, za), (600, y, za)], [(-600, y, zb), (600, y, zb)]], (24, 24, 26), toward=(0, 1800, za))]
    for s in (-1, 1): out.append(grid([[(s * (X - t - d), h, z) for z, t in zip(zs, taper)] for d, h in ((0, B + 50), (24, B - 10), (34, B - 170), (90, B - 210), (230, y + 90), (240, y - 10))], (38, 39, 42), hard=40, toward=(0, 1500, (za + zb) / 2)))
    out.append(grid([[(-640, h, zb - d), (640, h, zb - d)] for h, d in ((B + 40, 70), (B - 40, 20), (y, 0))], (32, 33, 36), toward=(0, 1500, za))); out.append(grid([[(-X + 60, h, za + d), (X - 60, h, za + d)] for h, d in ((top, -4), (y - 20, -90))], (30, 31, 34), toward=(0, 1500, zb)))
    for x in (-c.seat_x + 20, 0, c.seat_x - 20): out.append(box((230, 120, 84), (x, top + 66, za - 60), 22, rot('x', -14)).color(rgb(c.seat_color))); out.append(box((90, 40, 14), (x, top + 2, za - 54), 2, rot('x', -14)).color(rgb((70, 72, 76))))
    return out


def cowl(c):
    """Dark apron from the front edge of the dash up under the windscreen base, so that the engine bay is never visible."""
    x = np.linspace(-1, 1, 13) * c.dash_half * 1.02; end = np.abs(x) / c.dash_half; z = c.cowl[0] + (c.cowl[1] - c.cowl[0]) * end ** 2; T = c.dash_top
    return [grid(np.stack([np.stack([x, np.full(13, T + h), z + d], 1) for h, d in ((16, -70), (6, 10), (-6, 60), (-160, 70))]), DARKER, hard=60, toward=(0, 1600, 1600))]


def police_console(c):
    """Equipment console between the seats: radio, siren control box, microphones, cup holders; the computer stands in front of it."""
    y, z1, f = c.console_y, c.dash_z1, rot('x', -62); w = c.tunnel_w / 2; out = [box((2 * w + 30, y - 110 - c.floor, 1300), (0, (y - 110 + c.floor) / 2, z1 + 520), 16).color(rgb((22, 22, 24)))]
    prof = [(z1 + 40, y - 112), (z1 + 44, y - 30), (z1 + 60, y - 14), (z1 + 330, y + 26), (z1 + 520, y + 30), (z1 + 530, y + 16), (z1 + 532, y - 112)]; g = [[(-104, h - 4, z), (-98, h, z), (98, h, z), (104, h - 4, z)] for z, h in prof]; out.append(grid(np.array(g, float), (27, 28, 30), hard=30, toward=(0, 1800, z1 + 200)))
    for s in (-1, 1): q = Mesh([(s * 104, h - 4, z) for z, h in prof], [(0, i, i + 1) for i in range(1, len(prof) - 1)]); out.append((q if q.N[0, 0] * s > 0 else q.flipped()).color(rgb((24, 24, 26))))
    tilt = rot('x', -90 + 8.4); at = lambda d, px=0, up=1.5: (px, y - 14 + (d - 60) * .148 + up, z1 + d)
    out.append(plate(rrect(176, 58, 5, 2), 6, at(104), tilt, (10, 10, 12), 2)); out.append(plate(rrect(82, 20, 2, 2), 2, at(98, -18, 4.6), tilt, (196, 122, 40), 1)); out += [box((13, 6, 10), at(120, -60 + 17 * i, 5), 1.5, tilt @ rot('x', 90)).color(rgb((70, 72, 76))) for i in range(6)]
    for px in (-70, 66): out.append(lathe([(0, 13), (14, 12), (15, .5)], 14).transform(rot('z', 90)).moved(at(98, px, 4)).color(rgb((40, 41, 44))))
    out.append(plate(rrect(176, 84, 5, 2), 6, at(190), tilt, (10, 10, 12), 2))   # siren and light control
    for i, cc in enumerate(((196, 30, 28), (196, 30, 28), (36, 84, 190), (206, 206, 210), (206, 206, 210), (210, 140, 36))): out.append(box((22, 7, 16), at(172, -66 + 26 * i, 5), 1.5, tilt @ rot('x', 90)).color(rgb(cc)))
    for i in range(6): out.append(box((22, 6, 13), at(196, -66 + 26 * i, 5), 1.5, tilt @ rot('x', 90)).color(rgb((62, 64, 68))))
    out.append(lathe([(0, 17), (13, 16), (15, .5)], 16).transform(rot('z', 90)).moved(at(216, 60, 4)).color(rgb((46, 47, 50))))
    for px in (-48, 48): r = lathe([(0, 42), (5, 41), (5, 37), (-2, 36), (-2, .5)], 18).transform(rot('z', 90)).moved(at(330, px, 1)); out.append((r if r.N[:, 1].mean() > 0 else r.flipped()).color(rgb((44, 45, 48))))
    mic = join(box((44, 24, 66), (0, 0, 0), 9).color(rgb((20, 20, 22))), box((30, 4, 34), (0, 13, -8), 2).color(rgb((52, 53, 56)))); out.append(mic.transform(rot('x', 8)).moved(at(262, 74, 18)))
    cord = [(74 + 14 * np.sin(t * 2.2) * (t < 9), y + 24 - 4 * t + 9 * np.cos(t * 2.2), z1 + 226 - 16 * t) for t in np.linspace(0, 10, 36)]; out.append(sweep(cord, [(-3.2, -3.2), (3.2, -3.2), (3.2, 3.2), (-3.2, 3.2)]).color(rgb((16, 16, 18))))
    pad = [(z1 + 540, y + 4), (z1 + 544, y + 34), (z1 + 566, y + 44), (z1 + 790, y + 44), (z1 + 806, y + 34), (z1 + 810, y - 60)]; g = [[(-86, h - 9, z), (-76, h, z), (76, h, z), (86, h - 9, z)] for z, h in pad]; out.append(grid(np.array(g, float), c.seat_color, hard=60, toward=(0, 1800, 1500)))
    return out


def computer(c):
    """Mobile data terminal on its mount: returns the static parts and the screen quad."""
    W, H = c.screen; b = facing(17, -24); p = np.array([34., c.console_y + 312, c.dash_z1 + 92]); base = b @ rot('x', -72); k = p + b @ (0, -H / 2 - 20, 6); mid = k + base @ np.array([0, -96, 0.]); out = [plate(rrect(W + 34, H + 34, 10, 3), 18, p, b, (24, 25, 28), 3), plate(rrect(W + 34, 196, 10, 3), 26, mid, base, (30, 31, 34), 4), plate(rrect(W - 6, 96, 4, 2), 3, mid + base @ (0, 28, 2), base, (14, 14, 16), 1), plate(rrect(74, 44, 4, 2), 3, mid + base @ (0, -56, 2), base, (44, 45, 48), 1)]
    for r in range(4): out.append(box((W - 20, 13, 5), mid + base @ (0, 62 - 21 * r, 4), 1.5, base).color(rgb((52, 53, 57))))
    foot = np.array([34., c.console_y - 60, c.dash_z1 + 30]); out.append(sweep([foot, foot + (0, 150, 0), mid + base @ (0, 0, -20)], rounded([(-17, -17), (17, -17), (17, 17), (-17, 17)], 8, 2)).color(rgb((20, 20, 22)))); out.append(plate(rrect(150, 130, 6, 2), 8, mid + base @ (0, 0, -15), base, (20, 20, 22), 1)); return out, quad(W, H, p + b @ (0, 0, 2.5), b)


def partition(c, z):
    """Prisoner partition: steel lower panel, tube frame, sliding-window rails and bars over the clear part."""
    X, y0, y1 = c.door_x - 30, c.floor + 40, c.head + 90; tube = lambda pts, r=13: sweep(pts, rounded([(-r, -r), (r, -r), (r, r), (-r, r)], r * .7, 2)).color(rgb((18, 18, 20))); m = c.belt - 30
    frame = spline([(-X, y0, z), (-X + 6, m, z + 6), (-X + 70, y1 - 90, z + 30), (-X + 190, y1, z + 40)], 4); out = [tube(np.concatenate([frame, (frame * (-1, 1, 1))[::-1]])), tube([(-X, m, z + 6), (X, m, z + 6)], 11)]
    out.append(plate(rounded([(-X + 8, y0 - m + 10), (X - 8, y0 - m + 10), (X - 8, -6), (-X + 8, -6)], 10, 2), 12, (0, m, z), facing(-1), (34, 35, 38), 2)); g = plate(rounded([(-X + 8, y0 - m + 10), (X - 8, y0 - m + 10), (X - 8, -6), (-X + 8, -6)], 10, 2), 12, (0, m, z - 6), rot('y', 180), (34, 35, 38), 2); out.append(g)
    for x in np.linspace(-X + 150, X - 150, 9): out.append(box((9, y1 - m - 14, 9), (x, (y1 + m) / 2, z + 26), 2).color(rgb((24, 24, 27))))
    out.append(tube([(-X + 40, (y1 + m) / 2 + 20, z + 20), (X - 40, (y1 + m) / 2 + 20, z + 20)], 8)); return out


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
    a = facing(13); p = np.array([c.driver, y + c.cluster_at[0], z + c.cluster_at[1]]); b = facing(9, -7); q = np.array([-6., y + 10, z - 4]) if c.style == 'modern' else np.array([0., y - 30, z + 2])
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
        o = prof * bol * c.bolster; P[i, :, 0] = side * c.seat_x + u * W * wd; P[i, :, 1] = a + nn[i, 0] * o; P[i, :, 2] = b + nn[i, 1] * o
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
    P = np.array([[(x - (dip[i] if 4 <= r <= 8 else 0) + (40 * (1 - np.sin(np.pi * np.clip(t[i] * 1.15, 0, 1)) ** .5) if 5 <= r <= 7 else 0), y - 26 * (1 - t[i]) * (r > 2), z) for i, z in enumerate(zs)] for r, (x, y) in enumerate(rows)], float); C = np.array(col, float)[:, None].repeat(len(zs), 1); d = [grid(P, C, hard=40, toward=(-600, 1000, 1500))]; ln = spline([(X - 6, B - 78, z0 + 40), (X - 12, B - 88, z0 + 260), (X - 14, B - 104, z0 + 560), (X - 6, B - 122, z1 - 160)], 4); d.append(sweep(ln, [(-6, -15), (6, -12), (6, 12), (-6, 15)]).color(rgb(c.trim))); d.append(sweep(ln + (0, -20, 0), [(-7, -3), (7, -3), (7, 3), (-7, 3)]).color(rgb(c.bright)))
    d.append(sweep(spline([(X - 16, B - 62, z0 + 200), (X - 44, B - 70, z0 + 230), (X - 46, B - 78, z0 + 330), (X - 18, B - 84, z0 + 370)], 4), [(-6, -9), (6, -9), (6, 9), (-6, 9)]).color(rgb(c.bright))); sp = lathe([(0, 74), (6, 72), (6, .5)], 20).transform(rot('y', 180)); d.append(sp.moved((X - 14, S + 110, z0 + 190)).color(rgb((44, 44, 48))))
    for i in range(4): d.append(box((30, 6, 22), (X - 84, B - 219, z0 + 330 + 30 * i), 2).color(rgb((58, 58, 62))))
    r = join(*d); return [r, r.mirrored()]


def tub(c, z_end=2700):
    """Floor, firewall, side walls behind the doors, parcel shelf."""
    f, X = c.floor, c.door_x + 6; out = [grid([[(-X, f + 330, c.dash_z0 + 60), (X, f + 330, c.dash_z0 + 60)], [(-X, f + 40, c.dash_z0 + 150), (X, f + 40, c.dash_z0 + 150)], [(-X, f, c.dash_z0 + 260), (X, f, c.dash_z0 + 260)], [(-X, f, 2150), (X, f, 2150)], [(-X, f + 160, 2230), (X, f + 160, 2230)]], (17, 17, 19), toward=(0, 1500, 1500))]
    for s in (-1, 1):
        g = grid([[(s * X, y, c.dash_z0 + 20), (s * X, y, z_end)] for y in (c.belt + 10, f - 10)], LOW); out.append(g if g.N[:, 0].mean() * s < 0 else g.flipped())
        q = grid([[(s * (X - 6), c.belt + 40, 2000), (s * (X - 60), c.belt + 60, z_end)], [(s * (X - 40), c.belt - 30, 2000), (s * (X - 110), c.belt - 10, z_end)], [(s * (X - 40), f + 100, 2000), (s * (X - 110), f + 100, z_end)]], SOFT); out.append(q if q.N[:, 0].mean() * s < 0 else q.flipped())
        out.append(plate(rrect(150, 210, 16, 2), 8, (s * (c.seat_x + 0), f + 6, c.dash_z1 + 130), rot('x', -90), (28, 28, 31), 2))
    e = c.shelf or (X - 120, c.belt + 92, 3420)
    if c.rear_seat and not c.cargo: g = grid([[(-X, c.belt + 40, z_end - 90), (X, c.belt + 40, z_end - 90)], [(-e[0], e[1], e[2]), e]], (22, 22, 24)); out.append(g if g.N[:, 1].mean() > 0 else g.flipped())
    if c.bulkhead: out.append(grid([[(-X, y, z_end - 90), (X, y, z_end - 90)] for y in (c.belt + 41, f)], (22, 22, 24), toward=(0, 900, 0)))
    return out


def lining(base, holes, inset=30, color=(40, 40, 43), y0=960, z0=560, z1=1e9):
    """Headliner and pillar trims: the body above the belt, moved inwards, without the window openings."""
    m = base.keep((base.centers()[:, 1] > y0) & (base.centers()[:, 2] > z0) & (base.centers()[:, 2] < z1))
    for f, where in holes:
        if len(m.F): m = cut(m, f, size=90, where=where)[1]
    r = m.inset(inset).flipped().color(rgb(color)); return [r, r.mirrored()]


def overhead(c, y, z):
    """Rear-view mirror, roof console, sun visors. (y, z) is the header point at the centre of the windscreen."""
    out = [sweep([(0, y - 14, z + 26), (0, y - 60, z + 58), (0, y - 78, z + 74)], [(-9, -7), (9, -7), (9, 7), (-9, 7)]).color(rgb(LOW)), plate(rrect(238, 62, 24, 4), 24, (0, y - 88, z + 92), facing(-8, -12), (14, 14, 16), 4), quad(222, 48, np.add((0, y - 88, z + 92), facing(-8, -12) @ (0, 0, 1)), facing(-8, -12)).color(rgb((126, 138, 150)))]
    out.append(plate(rrect(210, 190, 26, 3), 26, (0, y - 14, z + 190), rot('x', 84), (34, 34, 37), 6))
    dy, dz, deep, tilt, thick = c.visor
    for s in (-1, 1): out.append(plate(rrect(390, deep, 24, 3), thick, (s * 350, y + dy, z + dz), rot('x', tilt), (46, 46, 49), 4)); out.append(box((36, 5, 20), (s * 52, y - 30, z + 120), 2).color(rgb((230, 214, 170))))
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


def wheel_classic(c):
    """Four-spoke saloon wheel with a large airbag cover."""
    R = c.wheel_r; o = [torus(R, 15.5, 36, 8, .03, 1.0).color(rgb((27, 27, 30)))]; pad = rounded([(-84, -72), (84, -72), (98, 14), (70, 62), (-70, 62), (-98, 14)], 22, 4)
    o.append(plate(pad, 34, (0, 0, 24), np.eye(3), (36, 37, 40), 9)); o.append(plate(rounded([(-52, -40), (52, -40), (58, 10), (42, 38), (-42, 38), (-58, 10)], 14, 3), 3, (0, 0, 26), np.eye(3), (41, 42, 45), 2)); em = lathe([(0, 16), (3, 15), (3, .5)], 18).transform(rot('y', -90)); em = em if em.N[:, 2].mean() > 0 else em.transform(np.diag([1., 1, -1])); o.append(em.moved((0, 4, 27)).color(rgb((150, 152, 158))))
    for s in (-1, 1):
        for (ax, ay, aw), (bx, by, bw) in (((78, 12, 30), (R - 6, 34, 20)), ((62, -58, 26), (R * .74, -R * .62, 18))):
            d = norm(np.array([bx - ax, by - ay, 0.])); n = np.array([-d[1], d[0], 0]); L = [[(ax, ay, 14) + n * aw, (ax, ay, 14) - n * aw, (ax, ay, -2) + n * aw, (ax, ay, -2) - n * aw], [(bx, by, 5) + n * bw, (bx, by, 5) - n * bw, (bx, by, -8) + n * bw, (bx, by, -8) - n * bw]]; o.append(hullp([[(s * p[0], p[1], p[2]) for p in r] for r in L], (30, 31, 34)))
        for i in range(2): o.append(box((22, 15, 5), (s * (112 + 25 * i), 17 + 4 * i, 15 - 2 * i), 2).color(rgb((62, 63, 67))))
    return join(*o)


def wheel_utility(c):
    """Thick three-spoke wheel of a modern truck or utility: large airbag cover, button pods with bright bezels, open double lower spoke."""
    R = c.wheel_r; o = [torus(R, 17, 36, 8, .02, .98).color(rgb((25, 25, 27)))]; pad = rounded([(-62, -66), (62, -66), (96, 18), (78, 62), (-78, 62), (-96, 18)], 24, 4); silver = (112, 114, 119)
    o.append(plate(pad, 36, (0, 0, 24), np.eye(3), (33, 34, 37), 10)); em = lathe([(0, 17), (3, 16), (3, .5)], 18).transform(rot('y', -90)); em = em if em.N[:, 2].mean() > 0 else em.transform(np.diag([1., 1, -1])); o.append(em.moved((0, 8, 27)).color(rgb((92, 94, 99))))
    for s in (-1, 1):
        o.append(hullp([[(s * 78, 44, 10), (s * 78, -26, 10), (s * 78, 44, -8), (s * 78, -26, -8)], [(s * (R - 6), 40, 4), (s * (R - 6), 2, 4), (s * (R - 6), 40, -10), (s * (R - 6), 2, -10)]], (27, 27, 30)))
        q = rounded([(-38, -26), (34, -14), (38, 24), (-34, 30)], 9, 3) * (s, 1); q = q if s > 0 else q[::-1]; o.append(plate(q, 8, (s * 122, 16, 12), rot('y', s * 6), silver, 2)); o.append(plate(q * .86, 4, (s * 122, 16, 13.5), rot('y', s * 6), (14, 14, 16), 1))
        for i in range(2):
            for j in range(2): o.append(box((22, 14, 5), (s * (109 + 28 * i), 7 + 19 * j, 15 - i), 2, rot('y', s * 6)).color(rgb((60, 61, 65))))
        o.append(hullp([[(s * 34, -56, 12), (s * 66, -50, 12), (s * 34, -56, -4), (s * 66, -50, -4)], [(s * 26, -R + 10, 4), (s * 62, -R * .92 + 8, 4), (s * 26, -R + 10, -10), (s * 62, -R * .92 + 8, -10)]], silver))
    o.append(hullp([[(-32, -R + 26, 4), (-32, -R + 4, 4), (-32, -R + 26, -8), (-32, -R + 4, -8)], [(32, -R + 26, 4), (32, -R + 4, 4), (32, -R + 26, -8), (32, -R + 4, -8)]], silver)); return join(*o)


def hullp(rows, color):
    from surf import hull
    return facet(hull(np.array([p for r in rows for p in r], float)), 32).color(rgb(color))


def shifter(c):
    """Lever around its hinge (origin on the console)."""
    if c.lever == 'column': return join(sweep(spline([(0, 0, 0), (60, 30, 6), (130, 62, 10), (196, 84, 26)], 4), rounded([(-6, -6), (6, -6), (6, 6), (-6, 6)], 4, 2)).color(rgb((120, 122, 126))), sweep([(178, 78, 20), (196, 84, 26), (244, 97, 38), (250, 99, 40)], rounded([(-12, -10), (12, -10), (12, 10), (-12, 10)], 7, 2), scale=[.75, 1, 1, .7]).color(rgb((24, 24, 26))))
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
    police = c.layout == 'police'; X = c.kit; s, cl, ds = X.screens(c) if X else screens(c); st = X.dashboard(c) if X else c.dash(c) if c.dash else dash_classic(c) if c.style == 'classic' else dash_utility(c) if c.style == 'utility' else dashboard(c)
    if police: more, ds = computer(c); s = s[:1] + more
    st += s + (X.console(c) if X else police_console(c) if police else console(c)) + door_cards(c, *doors) + tub(c, end) + overhead(c, *header)
    st += cowl(c)
    if c.cargo: st += cargo_bay(c)
    if c.partition: st += partition(c, c.partition)
    for side in (-1, 1): st += seat(c, side)
    if c.rear_seat: st += rear_bench(c)
    if base is not None:
        skin = lining(base, holes, c.pillars, y0=c.line_from, z0=c.line_z, z1=c.line_to)
        if c.lining_error: from slim import slim; skin = [slim(join(*skin), c.lining_error)]
        st += skin
    T = np.radians(c.wheel_tilt); axis = np.array([0, np.sin(T), np.cos(T)]); hub = np.array([c.driver, *c.wheel_at], float); st.append(sweep([hub - axis * 25, hub - axis * 150], rounded([(-44, -40), (44, -40), (44, 40), (-44, 40)], 16, 3)).color(rgb(LOW)))
    for sx in (-1, 1): st.append(sweep(np.array([(sx * 40, -10, -70), (sx * 130, 2, -76), (sx * 190, 16, -78)]) @ rot('x', -c.wheel_tilt).T + hub, [(-8, -6), (8, -6), (8, 6), (-8, 6)]).color(rgb(LOW)))
    t, b = pedals(); lev = np.array(c.lever_at or (-28., c.console_y + 12, c.dash_z1 + 215), float) if c.lever == 'console' else hub - axis * 90 + (30, 10, 0)
    parts = {'Interior': join(*st), 'ClusterScreen': cl, 'DashScreen': ds, 'SteeringWheel': (X.steering_wheel(c) if X else wheel_classic(c) if c.wheel_style == 'classic' else wheel_utility(c) if c.wheel_style == 'utility' else steering_wheel(c)).transform(rot('x', -c.wheel_tilt)), 'Shifter': X.shifter(c) if X else shifter(c), 'PedalThrottle': t, 'PedalBrake': b}; z = c.dash_z0 + 235
    head = np.array([c.driver, c.head - 45, c.seat_z + 44 + np.tan(np.radians(c.back)) * (c.head - 45 - c.seat_y) - 150])
    emp = {'SteeringWheel': (hub, axis), 'Shifter': (lev, (1, 0, 0)), 'PedalThrottle': (np.array([c.driver + 132, c.floor + 26, z]), (-1, 0, 0)), 'PedalBrake': (np.array([c.driver + 22, c.floor + 330, z - 40]), (1, 0, 0)), 'EyeDriver': (head, (0, 0, -1)), 'SeatDriver': (np.array([c.driver, c.seat_y, c.seat_z]), (0, 0, -1))}
    return parts, emp
