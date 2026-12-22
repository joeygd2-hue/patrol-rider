"""Cockpit of a wide four-wheel-drive coupe: soft black dash over a stitched leather band, round vents in tubes at both ends, dials
in an arched housing with switch pods, screen in a gloss frame with key columns, leather struts down to a carbon console with a
T-lever, red start button and tray, wheel with a V-shaped lower spoke. Used through `Cabin(kit=samurai, ...)`; `accent` is the leather."""
import numpy as np
from interior import LOW, PIANO, facing, grid, hull_ring, hullp, plate, quad, rrect, torus
from kit import rgb
from surf import box, join, lathe, rot, rounded, spline, sweep

SOFT, KEY, MARK, CARBON, STEEL = (36, 36, 39), (50, 51, 55), (176, 178, 184), (30, 31, 35), (134, 136, 142)
TILT = 11.0


def turned(p, M, at, color, seg=22): m = lathe(p, seg).transform(rot('y', -90)); m = m if m.N[:, 2].mean() > 0 else m.flipped(); return m.transform(M).moved(at).color(rgb(color))


def loop(P, prof, color): return sweep(np.concatenate([P, P[:2]]), prof, up=(0, .2, 1)).color(rgb(color))


def vent(at, M, r=52):
    """Round vent at the end of a tube: gloss ring, dark throat, cross with a hub."""
    o = [turned([(-150, r + 9), (-6, r + 9), (4, r + 5), (6, r - 1), (2, r - 5), (-26, r - 9)], M, at, PIANO, 28), turned([(-26, r - 8), (-27, .5)], M, at, (5, 5, 6)), turned([(-10, 12), (3, 11), (6, 8), (6, .5)], M, at, (30, 31, 34), 14), turned([(5, r + 4.5), (7, r + 3), (7, r + 1), (5, r)], M, at, (92, 94, 99), 28)]
    for a in (20, 110, 200, 290): t = np.radians(a); u = np.array([np.cos(t), np.sin(t), 0]); o.append(sweep([np.add(at, M @ (u * 8)), np.add(at, M @ (u * (r - 6)))], [(-4, -7), (4, -7), (4, 5), (-4, 5)], up=tuple(M @ np.array([0, 0, 1.]))).color(rgb((24, 24, 27))))
    return o


def dashboard(c):
    o = []; T, z1, H, X = c.dash_top, c.dash_z1, c.dash_half, c.driver; x = np.array([-1, -.95, -.86, -.74, -.62, -.5, -.38, -.27, -.2, -.1, 0, .1, .2, .3, .42, .55, .68, .8, .9, .96, 1.]) * H; e = np.abs(x) / H; back = 52 * e ** 4; up = 10 * np.exp(-((x - X) / 240) ** 4)
    row = lambda z, y, k=1.: np.stack([x, T + y + up * k, z - back], 1); base = np.stack([x, np.full(len(x), T + 4), c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 22], 1); up3 = (0, 1500, 1600)
    o.append(grid([base, base + (0, 3, 70), row(z1 - 130, 7), row(z1 - 56, 0), row(z1 - 22, -16), row(z1 - 7, -44), row(z1 - 6, -78), row(z1 - 26, -92, 0)], SOFT, hard=34, toward=up3))
    o.append(grid([row(z1 - 26, -92, 0), row(z1 - 4, -96, 0), row(z1 + 11, -112, 0), row(z1 + 14, -138, 0), row(z1 + 4, -164, 0), row(z1 - 24, -176, 0)], c.accent, hard=40, toward=up3)); o.append(grid([row(z1 - 24, -176, 0), row(z1 - 42, -196, 0), row(z1 - 60, -300, 0), row(z1 - 140, -374, 0)], LOW, hard=34, toward=up3))
    for y, z in ((-101, 5.5), (-158, 9.5)): q = row(z1 + z, y, 0); o += [sweep(q[a], [(-1.2, -1.2), (1.2, -1.2), (0, 1.4)], up=(0, .3, 1)).color(rgb(np.array(c.accent) * .62)) for a in (slice(0, 9), slice(12, 21))]
    for s in (-1, 1): o += vent((s * (H - 66), T - 62, z1 - 8), facing(5, -s * 9))
    # housing of the dials: an arched tube, switch pods left and right
    P = rounded([(-168, -78), (168, -78), (182, -34), (170, 34), (126, 68), (-126, 68), (-170, 34), (-182, -34)], 26, 3); M = facing(TILT); q = np.array([X, T + c.cluster_at[0], z1 + c.cluster_at[1]]); L = lambda k, d, top=0., dy=0.: q + np.stack([P[:, 0] * k + np.sign(P[:, 0]) * 0, P[:, 1] * k + dy, d + top * np.clip((P[:, 1] + 60) / 128, 0, 1)], 1) @ M.T; R = [np.r_[r, r[:1]] for r in (L(.90, -150, 0, -26), L(1.06, -60, 0, -4), L(1.10, 10, 34), L(1.085, 24, 52), L(1.03, 27, 54), L(.985, 20, 48), L(.955, 0, 0))]
    o.append(grid(R[:5], SOFT, hard=46, toward=q + (0, 2000, 900))); n = grid(R[4:], (17, 17, 19), hard=46); n = n if ((q - n.V) * n.N * (1, 1, 0)).sum() > 0 else n.flipped(); o.append(n); f = L(.96, -3); o.append(grid([np.r_[f, f[:1]], np.tile(f.mean(0), (len(f) + 1, 1))], (9, 9, 10), hard=80, toward=q + (0, 300, 900)))
    for s in (-1, 1):
        p = q + M @ np.array([s * 206, -34, 16.]); o.append(plate(rrect(42, 104, 7, 2), 46, p, M, (24, 24, 27), 3)); o += [plate(rrect(30, h, 4, 2), 3, p + M @ np.array([0, y, 2.5]), M, KEY, 1) for y, h in ((28, 30), (-18, 46))]; o += [box((9, 2.4, 1), p + M @ np.array([0, y, 6]), 0, M).color(rgb(MARK)) for y in (30, 24, -8, -28)]
    # screen: gloss frame, keys and a knob on each side, slot above
    N = facing(9); W, H2 = c.screen; q = np.array([0, T - 70, z1 + 30.]); m = lambda a, b, d=0.: q + N @ np.array([a, b, d], float); o.append(plate(rounded([(-122, -86), (122, -86), (132, 60), (116, 80), (-116, 80), (-132, 60)], 13, 3), 60, m(0, 0), N, (13, 13, 15), 5)); o.append(loop(np.stack([m(a, b, 1) for a, b in rounded([(-121, -84), (121, -84), (130, 59), (115, 78), (-115, 78), (-130, 59)], 12, 3)]), [(-1.4, -1.4), (1.4, -1.4), (1.4, 1.4), (-1.4, 1.4)], (84, 86, 92)))
    o += [box((150, 3, 3), m(0, 67, 1), 0, N).color(rgb((3, 3, 4))), plate(rrect(W + 8, H2 + 8, 4, 2), 2, m(0, 4, 1.5), N, (4, 4, 5), 1)]
    for s in (-1, 1): o += [plate(rrect(23, 17, 3, 2), 3, m(s * 107, y, 2.5), N, KEY, 1) for y in (46, 24, 2, -20)] + [box((10, 2, 1), m(s * 107, y, 5.8), 0, N).color(rgb(MARK)) for y in (46, 24, 2, -20)] + [turned([(0, 14), (3, 13.5), (4, 11), (15, 10), (17, 8), (17, .5)], N, m(s * 106, -56, 1), (62, 63, 68), 18)]
    # centre stack: two vents, climate panel, three toggles; leather struts beside it
    K = facing(17); q = np.array([0, T - 236, z1 + 40.]); m = lambda a, b, d=0.: q + K @ np.array([a, b, d], float); o.append(plate(rounded([(-118, -112), (118, -112), (128, 92), (-128, 92)], 8, 2), 110, m(0, 0), K, (19, 19, 21), 4))
    for s in (-1, 1): o.append(plate(rrect(108, 46, 7, 2), 2, m(s * 59, 52, 1.5), K, (5, 5, 6), 1)); o += [box((102, 3, 9), m(s * 59, 52 + y, 4), 0, K).color(rgb((42, 42, 46))) for y in (-14, 0, 14)]; o.append(box((8, 38, 9), m(s * 59, 52, 7), 1, K).color(rgb((60, 61, 66))))
    o.append(plate(rrect(226, 54, 6, 2), 4, m(0, -8, 3), K, (11, 11, 13), 2)); o.append(plate(rrect(84, 17, 3, 2), 2, m(0, 6, 5), K, (30, 44, 58), 1)); o += [turned([(0, 18), (4, 17), (15, 15), (17, 12), (17, .5)], K, m(s * 88, -8, 3), (46, 47, 51), 20) for s in (-1, 1)] + [box((17, 9, 4), m(a, -20, 4), 0, K).color(rgb(KEY)) for a in (-50, -30, -10, 10, 30, 50)]
    o.append(plate(rrect(214, 42, 5, 2), 4, m(0, -70, 3), K, (15, 15, 17), 2)); o += [box((26, 21, 13), m(a, -70, 7), 2, K).color(rgb((70, 71, 76))) for a in (-62, -22, 18)] + [box((26, 2.4, 2), m(a, -60, 14), 0, K).color(rgb(MARK)) for a in (-62, -22, 18)] + [plate(rrect(30, 22, 3, 2), 5, m(74, -70, 7), K, (150, 26, 24), 1)]
    y, w = c.console_y, c.tunnel_w / 2
    for s in (-1, 1): P = spline([(s * 141, T - 150, z1 + 4), (s * 141, T - 196, z1 + 34), (s * 142, T - 270, z1 + 62), (s * 144, y + 34, z1 + 138), (s * 143, y - 6, z1 + 262)], 4); o.append(sweep(P, rounded([(-15, -20), (13, -20), (15, 18), (-13, 20)], 7, 2), up=(0, .4, 1)).color(rgb(c.accent)))
    o.append(plate(rrect(112, 50, 9, 3), 8, (X - 212, T - 215, z1 - 36), facing(-6), PIANO, 2)); o.append(plate(rrect(400, 104, 16, 3), 7, (410, T - 250, z1 - 46), facing(-6), (31, 31, 34), 3)); o.append(plate(rrect(76, 17, 6, 2), 8, (410, T - 212, z1 - 38), facing(-6), (15, 15, 17), 2))
    return o + doors(c)


def doors(c):
    """Leather field on both door cards, gloss handle surround with a leather strap, large speaker."""
    X, B, o = c.door_x, c.belt, []; z = np.linspace(960, 1880, 9); t = (z - 960) / 920; P = [np.stack([np.full(9, X - a), B - b - 24 * (1 - t) * (b > 40), z], 1) for a, b in ((13, 30), (22, 44), (20, 100), (26, 160), (40, 196))]; o.append(grid(P, c.accent, hard=50, toward=(-600, 900, 1400)))
    f = [(980, B - 60), (1250, B - 42), (1268, B - 60), (1215, B - 176), (1192, B - 192), (1010, B - 186), (968, B - 160)]; q = rounded(f, 16, 3); L = lambda d, k=1.: np.stack([np.full(len(q), X - d), q.mean(0)[1] + (q[:, 1] - q.mean(0)[1]) * k, q.mean(0)[0] + (q[:, 0] - q.mean(0)[0]) * k], 1); r = [L(22), L(36), L(37, .93), L(28, .88)]; o.append(grid([np.r_[a, a[:1]] for a in r + [np.tile(r[-1].mean(0), (len(q), 1))]], PIANO, hard=40, toward=(-600, 860, 1100)))
    o.append(sweep(spline([(X - 34, B - 52, 1196), (X - 62, B - 78, 1186), (X - 66, B - 130, 1160), (X - 38, B - 178, 1140)], 4), rounded([(-9, -15), (9, -15), (9, 15), (-9, 15)], 6, 2), up=(1, 0, 0)).color(rgb(c.accent))); o.append(sweep([(X - 38, B - 96, 1040), (X - 44, B - 99, 1090), (X - 38, B - 102, 1128)], [(-3, -8), (3, -8), (3, 8), (-3, 8)], up=(1, 0, 0)).color(rgb(STEEL)))
    s = lathe([(0, 88), (7, 86), (8, 80), (3, 76), (3, .5)], 24).transform(rot('y', 180)); o.append((s if s.N[:, 0].mean() < 0 else s.flipped()).moved((X - 16, c.sill + 128, 1010)).color(rgb((26, 26, 29)))); r = join(*o); return [r, r.mirrored()]


def screens(c):
    M, N = facing(TILT), facing(9); w, h = c.cluster; W, H = c.screen; return [], quad(w, h, np.array([c.driver, c.dash_top + c.cluster_at[0], c.dash_z1 + c.cluster_at[1]]) + M @ np.array([0, -5, 1.5]), M), quad(W, H, np.array([0, c.dash_top - 70, c.dash_z1 + 30]) + N @ np.array([0, 4, 5.]), N)


def console(c):
    """Rising front part with the lever gate, start button and controller, carbon rails, tray, handbrake, armrest."""
    y, w, z1, o = c.console_y, c.tunnel_w / 2, c.dash_z1, []; zs = z1 + np.array([40, 90, 150, 235, 300, 420, 560, 640.]); top = y + np.array([96, 72, 44, 14, 4, 0, 0, 0.]); g = [[(-w - 14, c.floor, z), (-w - 6, t - 70, z), (-w, t - 6, z), (-w + 8, t + 4, z), (-w + 34, t + 6, z), (-w + 42, t - 4, z), (w - 42, t - 4, z), (w - 34, t + 6, z), (w - 8, t + 4, z), (w, t - 6, z), (w + 6, t - 70, z), (w + 14, c.floor, z)] for z, t in zip(zs, top)]
    C = np.tile(np.array([LOW] * 3 + [CARBON] * 2 + [(17, 17, 19)] * 2 + [CARBON] * 2 + [LOW] * 3, float)[None], (len(zs), 1, 1)); o.append(grid(np.array(g, float), C, hard=30, toward=(0, 1800, 1500))); F = rot('x', -90 + 19); at = lambda z, x=0., d=0.: np.array([x, np.interp(z1 + z, zs, top) - 4 + d, z1 + z])
    for s in (-1, 1): P = np.stack([np.full(len(zs) - 1, s * (w - 38)), top[1:] + 6, zs[1:]], 1); o.append(sweep(P, [(-2, -2), (2, -2), (2, 2.5), (-2, 2.5)]).color(rgb((104, 106, 112))))
    q = at(176, 0, 4); o += [plate(rrect(122, 116, 12, 3), 8, q, F, (24, 24, 27), 2), plate(rrect(92, 82, 9, 2), 3, q + F @ np.array([-4, 4, 2.]), F, (62, 64, 69), 1), plate(rrect(12, 66, 3, 2), 2, q + F @ np.array([-8, 4, 4.]), F, (6, 6, 7), 0), plate(rrect(34, 10, 3, 2), 2, q + F @ np.array([8, -20, 4.]), F, (6, 6, 7), 0)]
    q = at(196, -78, 13); o += [turned([(0, 17), (4, 16), (4, 13.5)], F, q, (92, 94, 99), 18), turned([(3, 13.5), (6, 12), (6, .5)], F, q, (176, 24, 26), 18)]
    q = at(286, 72, 12); G = rot('x', -84); o += [turned([(0, 25), (5, 24), (16, 22), (18, 18), (17, .5)], G, q, (54, 55, 60), 22), turned([(17, 14), (18.6, 13), (18.6, .5)], G, q, (20, 20, 22), 18)] + [box((15, 8, 13), at(z, x, 13), 2).color(rgb(KEY)) for z, x in ((256, 40), (276, 34), (298, 34), (318, 40))]
    q = np.array([-26, y - 2, z1 + 408.]); r = rounded([(-46, -80), (44, -80), (50, 60), (30, 86), (-34, 86), (-52, 60)], 18, 3); L = lambda k, d: q + np.stack([r[:, 0] * k, np.full(len(r), d), r[:, 1] * k], 1); R = [L(1.06, 4), L(1.03, 8), L(.98, 6), L(.93, -20)]; o.append(grid([np.r_[a, a[:1]] for a in R + [np.tile(R[-1].mean(0), (len(r), 1))]], (13, 13, 15), hard=46, toward=q + (0, 900, 0)))
    P = spline([(70, y - 6, z1 + 580), (71, y + 22, z1 + 500), (71, y + 46, z1 + 410), (71, y + 60, z1 + 330)], 4); o += [sweep(P, rounded([(-12, -13), (12, -13), (11, 14), (-11, 14)], 7, 2), scale=np.interp(np.linspace(0, 1, len(P)), [0, .4, .9, 1], [1.5, 1, 1, .75])).color(rgb((22, 22, 25))), turned([(0, 7), (9, 6), (10, .5)], rot('y', 180) @ rot('x', 10), P[-1] + (0, 2, -2), (120, 122, 128), 12)]
    A = [(z1 + 548, y - 16), (z1 + 552, y + 50), (z1 + 572, y + 66), (z1 + 700, y + 70), (z1 + 850, y + 68), (z1 + 872, y + 54), (z1 + 878, y - 60)]; o.append(grid([[(-w + 6, h - 14, z), (-w + 18, h, z), (0, h + 5, z), (w - 18, h, z), (w - 6, h - 14, z)] for z, h in A], c.seat_color, hard=60, toward=(0, 1800, 1500)))
    for s in (-1, 1): o.append(grid([[(s * (w - 6), h - 14, z), (s * (w + 10), c.floor, z)] for z, h in A], LOW, toward=(s * 900, y, z1 + 700)))
    return o + [grid([[(-w - 10, c.floor, z1 + 878), (w + 10, c.floor, z1 + 878)], [(-w + 6, y - 60, z1 + 878), (w - 6, y - 60, z1 + 878)]], LOW, toward=(0, y, 4000))]


def shifter(c):
    """Short T-lever: gloss head with leather cheeks on a bright stem."""
    p = [(0, 0, 0), (0, 44, -4), (0, 66, -8)]; o = [sweep(p, rounded([(-9, -11), (9, -11), (9, 11), (-9, 11)], 5, 2), up=(0, 0, 1)).color(rgb((104, 106, 112))), hull_ring([(-8, 24, 26), (3, 20, 22), (14, 12, 14)]).color(rgb((18, 18, 20)))]
    o.append(hullp([[(s * 19, 52, -30), (s * 19, 52, 20), (s * 25, 74, -36), (s * 25, 74, 26), (s * 22, 100, -30), (s * 22, 104, 18), (s * 12, 109, -20), (s * 12, 111, 12)] for s in (-1, 1)], PIANO)); o += [hullp([[(s * 24, 58, -20), (s * 24, 58, 14), (s * 29, 74, -28), (s * 29, 74, 20), (s * 26, 97, -22), (s * 26, 99, 12), (s * 14, 70, -10), (s * 14, 70, 8)]], c.accent) for s in (-1, 1)]; return join(*o)


def steering_wheel(c):
    """Leather rim, wide rounded pad, side spokes with key panels under leather bridges, V-shaped lower spoke with a bright inlay, shift paddles."""
    R = c.wheel_r; o = [torus(R, 16.5, 40, 8, .05, 1.0).color(rgb(c.accent))]; pad = rounded([(-40, -66), (40, -66), (72, -8), (78, 30), (50, 54), (-50, 54), (-78, 30), (-72, -8)], 20, 3); o.append(plate(pad, 40, (0, 0, 26), np.eye(3), (27, 27, 30), 12)); o.append(plate(pad * .74, 3, (0, 0, 28), np.eye(3), (32, 32, 35), 2))
    for s in (-1, 1):
        o.append(hullp([[(s * 62, 34, 16), (s * 62, -26, 16), (s * 62, 34, -4), (s * 62, -26, -4)], [(s * (R - 6), 14, 5), (s * (R - 6), -40, 5), (s * (R - 6), 14, -9), (s * (R - 6), -40, -9)]], (18, 18, 20)))
        o.append(hullp([[(s * 66, 46, 17), (s * 70, 26, 20), (s * 66, 46, 0)], [(s * (R - 2), 34, 9), (s * (R - 2), 2, 11), (s * (R - 2), 34, -9)]], c.accent)); q = rounded([(-36, -20), (36, -24), (38, 12), (-34, 20)], 7, 2) * (s, 1); q = q if s > 0 else q[::-1]; M = rot('z', -s * 11) @ rot('y', s * 5); o.append(plate(q, 5, (s * 114, -10, 17), M, (11, 11, 13), 2))
        for i in range(3): o += [box((17, 9, 4), np.array([s * 114, -10, 17.5]) + M @ np.array([s * (-21 + 21 * i), 5 - 14 * j, 1.5]), 0, M).color(rgb((62, 63, 68))) for j in range(2)]
        o.append(hullp([[(s * 10, -50, 20), (s * 46, -44, 20), (s * 10, -50, 0), (s * 46, -44, 0)], [(s * 13, -R + 8, 7), (s * 40, -R + 14, 7), (s * 13, -R + 8, -9), (s * 40, -R + 14, -9)]], (20, 20, 22)))
        o.append(hullp([[(s * 92, 8, -30), (s * 92, 52, -30), (s * 92, 8, -34), (s * 92, 52, -34)], [(s * 142, 34, -28), (s * 138, 92, -26), (s * 142, 34, -32), (s * 138, 92, -30)]], (14, 14, 16)))
    o.append(hullp([[(-20, -58, 20), (20, -58, 20), (0, -60, 26)], [(-14, -R + 10, 9), (14, -R + 10, 9), (0, -R + 14, 13)], [(-16, -60, 6), (16, -60, 6), (-12, -R + 12, 0), (12, -R + 12, 0)]], (118, 120, 126))); return join(*o)
