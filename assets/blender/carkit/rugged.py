"""Cockpit of a modern full-size pickup: tall centre pod under a bright arch with a landscape screen between two upright vents, one bright strip from
the dials to the outer vent, knob panel below, broad console with a folding grip lever. Used through `Cabin(kit=rugged, ...)`; same measurements as `interior.Cabin`."""
import numpy as np
from bigute import knob
from interior import PIANO, facing, grid, plate, quad, rrect, wheel_utility
from kit import rgb
from surf import box, join, lathe, rot, rounded, spline, sweep

SATIN, CHROME, KEY, HOLE = (122, 125, 131), (176, 179, 185), (50, 51, 55), (6, 6, 7)


def slats(p, a, w, h, n):
    """Dark throat with slats and one bright slider."""
    return [plate(rrect(w, h, 9, 2), 4, p, a, HOLE)] + [box((w - 8, 4, 12), np.add(p, a @ (0, y, 4)), 0, a).color(rgb((42, 43, 46))) for y in np.linspace(-h / 2 + 11, h / 2 - 11, n)] + [box((10, 18, 6), np.add(p, a @ (0, 0, 12)), 1.5, a).color(rgb(CHROME))]


def dashboard(c):
    T, z0, z1, H = c.dash_top, c.dash_z0, c.dash_z1, c.dash_half; o = []; f = facing(6)
    x = np.array([-1, -.96, -.88, -.80, -.70, -.62, -.40, -.30, -.25, -.12, .12, .25, .30, .50, .74, .84, .95, 1.]) * H; e = np.abs(x) / H; bend = lambda x: 44 * (np.abs(x) / H) ** 5; d = x - c.driver
    hood = np.interp(d, [-232, -186, -140, 140, 176, 226], [0, .8, 1, 1, .8, 0]); rows = []
    prof = [(None, 0, 0), (None, 2, 2), (z0 + 200, 4, 10), (z1 - 130, 2, 38), (z1 - 60, -8, 46), (z1 - 40, -24, 38), (z1 - 44, -46, 4), (z1 - 62, -54, 0), (z1 - 64, -132, 0), (z1 - 30, -142, 0), (z1 - 14, -186, 0), (z1 - 22, -290, 0), (z1 - 60, -330, 0), (z1 - 130, -420, 0)]
    for i, (z, y, h) in enumerate(prof): rows.append(np.stack([x, T + y + hood * h, c.cowl[0] + (c.cowl[1] - c.cowl[0]) * e ** 2 + 22 + 80 * i if z is None else z - bend(x) + (hood * 62 if 3 <= i <= 5 else 0)], 1))
    o.append(grid(np.array(rows), np.array([c.upper] * 7 + [c.trim] * 2 + [c.lower] * 5, float)[:, None].repeat(len(x), 1), hard=32, toward=(0, T + 500, 1600)))
    # bright strip: from beside the wheel under the pod to the outer vent, thin line in the panel above it
    X = np.linspace(-236, H - 40, 12); y = T - 146 - 14 * np.exp(-(X / 180) ** 4); z = z1 - 26 - bend(X) + 58 * np.exp(-(X / 226) ** 6); o.append(sweep(np.stack([X, y, z], 1), [(-14, -15), (10, -13), (15, 0), (8, 14), (-14, 15)]).color(rgb(SATIN)))
    X = np.linspace(250, H - 230, 5); o.append(sweep(np.stack([X, 0 * X + T - 124, z1 - 58 - bend(X)], 1), [(-3, -2), (4, -2), (4, 2), (-3, 2)]).color(rgb((205, 208, 214)))); X = np.linspace(-H + 30, c.driver - 236, 4); o.append(sweep(np.stack([X, 0 * X + T - 146, z1 - 26 - bend(X)], 1), [(-14, -13), (10, -11), (14, 0), (8, 12), (-14, 13)]).color(rgb(SATIN)))
    # outer vents in bright frames
    for s in (-1, 1): a = facing(5, -s * 13); p = np.array([s * (H - 88), T - 94, z1 - 38.]); o += [plate(rounded([(-74, -62), (74, -62), (80, 0), (74, 58), (-74, 58)], 16, 2), 40, p, a, SATIN, 5), plate(rrect(122, 92, 10, 2), 3, p + a @ (0, 0, 1.5), a, PIANO, 1)] + slats(p + a @ (0, 0, 2.5), a, 108, 80, 5)
    # centre pod: bright arch, black face, two upright vents, dial and tray under them, thin bar over the screen
    a = facing(7); p = np.array([0, T - 92, z1 + 40.]); arch = rounded([(-212, -112), (212, -112), (212, 72), (158, 122), (-158, 122), (-212, 72)], 22, 3); o += [plate(arch, 90, p, a, SATIN, 7), plate(rounded([(-197, -108), (197, -108), (197, 66), (150, 108), (-150, 108), (-197, 66)], 18, 3), 3, p + a @ (0, 0, 1.6), a, (22, 23, 25), 1)]
    for s in (-1, 1): o += slats(p + a @ (s * 162, 26, 2.5), a, 54, 96, 6)
    o += [plate(rrect(150, 5, 2, 1), 3, p + a @ (0, 94, 3), a, CHROME)] + knob(p + a @ (-162, -58, 2), a, 21, 14, (28, 29, 31), (74, 76, 81)) + [plate(rrect(46, 30, 5, 2), 4, p + a @ (162, -58, 3), a, HOLE, 1)]
    a0 = facing(6, 4); q = np.array([-243., T - 136, z1 - 6]); o += [plate(rrect(52, 50, 9, 2), 26, q, a0, SATIN, 4)] + knob(q + a0 @ (0, 0, 1), a0, 18, 6, (18, 18, 20), CHROME)   # start button
    # knob panel with its two key blocks, open tray under it
    g = facing(13); k = np.array([0, T - 262, z1 + 40.]); o += [plate(rounded([(-200, 66), (200, 66), (190, -66), (-190, -66)], 10, 2), 60, k, g, (20, 21, 23), 4)]
    for s, xx, yy, r in ((-1, 42, 34, 14), (1, 42, 34, 14), (-1, 80, -10, 19), (1, 80, -10, 19)): o += knob(k + g @ (s * xx, yy, 1), g, r, 15, (34, 35, 38), CHROME)
    o += [plate(rrect(50, 4, 1, 1), 2, k + g @ (0, 34, 2), g, SATIN), plate(rrect(100, 4, 1, 1), 2, k + g @ (0, -2, 2), g, SATIN)] + [box((17, 11, 4), k + g @ (-46 + 18.4 * i, -18, 2), 0, g).color(rgb(KEY)) for i in range(6)]
    for s in (-1, 1): o += [plate(rrect(48, 104, 6, 2), 5, k + g @ (s * 154, 0, 3), g, (12, 12, 14), 1.5)]
    o += knob(k + g @ (-154, -16, 3), g, 17, 12, (40, 41, 44), (84, 86, 92)) + [box((19, 15, 4), k + g @ (-165 + 22 * i, y, 4), 1, g).color(rgb(KEY)) for i in range(2) for y in (38, 20)] + [box((40, 42, 4), k + g @ (154, y, 4), 2, g).color(rgb((30, 31, 34))) for y in (25, -25)]
    o += [plate(rrect(340, 84, 8, 2), 4, (0, T - 372, z1 + 6), facing(-6), HOLE), plate(rrect(110, 5, 2, 1), 5, (0, T - 330, z1 + 34), facing(-6), CHROME)]
    # driver's side: light switch and key row, knee panel; passenger's side: glove box with its latch
    w = np.array([c.driver - 250, T - 196, z1 - 22.]); l = facing(2, 5); o += [plate(rrect(178, 44, 7, 2), 8, w, l, (15, 15, 17), 2)] + knob(w + l @ (-60, 0, 1), l, 17, 13, KEY, SATIN) + [box((34, 16, 5), w + l @ (-12 + 42 * i, 0, 3), 1.5, l).color(rgb(KEY)) for i in range(3)]
    o += [plate(rrect(400, 96, 16, 3), 8, (c.driver, T - 268, z1 - 14), facing(-4), c.lower, 3), plate(rrect(H - 290, 132, 18, 3), 8, ((H + 180) / 2, T - 246, z1 - 14), facing(-4), np.array(c.lower) + 5, 3), plate(rrect(98, 26, 10, 3), 5, (330, T - 214, z1 - 9), facing(-4), (14, 14, 16), 2), plate(rrect(34, 14, 5, 2), 4, (344, T - 214, z1 - 6), facing(-4), SATIN, 1)]
    return o


def screens(c):
    """Housing of the dials with its bright edges and the two screen quads the game draws on."""
    w, h = c.cluster; W, H = c.screen; T, z1 = c.dash_top, c.dash_z1; a = facing(12); p = np.array([c.driver, T - 42, z1 - 20.]); b = facing(7); q = np.array([0, T - 92, z1 + 40.]) + b @ (0, 4, 3.4); o = [plate(rrect(w + 52, h + 30, 26, 4), 40, p, a, PIANO, 4), plate(rrect(W + 8, H + 8, 5, 2), 2, q, b, HOLE)]
    for s in (-1, 1): o.append(sweep([p + a @ (s * (w / 2 + 16), y, 4 + d) for y, d in ((52, 0), (20, 4), (-30, 4), (-58, 0))], [(-3, -2), (3, -2), (3, 2), (-3, 2)]).color(rgb(SATIN)))
    return o, quad(w, h, p + a @ (0, 0, 2.5), a), quad(W, H, q + b @ (0, 0, 2), b)


def console(c):
    """Broad console: bright side rails from the knob panel down, tray, lever slot, two cup holders, flat lid."""
    y, z1, w = c.console_y, c.dash_z1, c.tunnel_w / 2; prof = [(z1 - 60, y + 70), (z1 + 14, y + 26), (z1 + 60, y + 2), (z1 + 330, y + 4), (z1 + 336, y - 4), (z1 + 760, y - 30)]
    o = [grid(np.array([[(-w - 6, c.floor, z), (-w, t - 40, z), (-w, t - 8, z), (-w + 8, t, z), (w - 8, t, z), (w, t - 8, z), (w, t - 40, z), (w + 6, c.floor, z)] for z, t in prof], float), (27, 28, 30), hard=30, toward=(0, 1900, z1 + 300))]
    for s in (-1, 1): o.append(sweep(spline([(s * 196, y + 160, z1 - 6), (s * (w + 14), y + 74, z1 + 22), (s * (w - 2), y + 24, z1 + 74), (s * (w - 4), y + 8, z1 + 160), (s * (w - 4), y + 8, z1 + 332)], 3), [(-9, -6), (9, -6), (7, 7), (-7, 7)]).color(rgb(SATIN)))
    flat = rot('x', -90); o += [plate(rrect(2 * w - 34, 250, 12, 3), 6, (0, y + 7, z1 + 200), flat, (14, 14, 16), 2), plate(rrect(66, 176, 10, 3), 3, (-w + 62, y + 9.5, z1 + 176), flat, HOLE, 1), plate(rrect(96, 60, 6, 2), 3, (52, y + 9.5, z1 + 104), flat, (34, 35, 38), 1)]
    for z in (186, 278): r = lathe([(0, 43), (5, 42), (5, 37), (-2, 36), (-2, .5)], 18).transform(rot('z', 90)).moved((52, y + 9, z1 + z)); o.append((r if r.N[:, 1].mean() > 0 else r.flipped()).color(rgb((70, 72, 77))))
    pad = [(z1 + 338, y - 6), (z1 + 342, y + 44), (z1 + 362, y + 56), (z1 + 730, y + 58), (z1 + 752, y + 46), (z1 + 758, y - 40)]; o.append(grid(np.array([[(-w + 2, h - 12, z), (-w + 14, h, z), (0, h + 3, z), (w - 14, h, z), (w - 2, h - 12, z)] for z, h in pad], float), c.seat_mid, hard=50, toward=(0, 1900, z1 + 500)))
    for s in (-1, 1): o.append(grid(np.array([[(s * (w - 2), h - 12, z), (s * (w - 2), y - 40, z)] for z, h in pad], float), (24, 24, 27), toward=(s * 900, y, z1 + 500)))
    o.append(plate(rrect(2 * w - 40, 210, 14, 3), 10, (0, y - 120, z1 + 764), facing(0), (22, 22, 25), 3)); return o


def shifter(c):
    """Broad grip on a short bright stem (origin at the hinge on the console)."""
    g = [(-40, 52, 24), (-44, 68, 30), (-40, 84, 26), (-20, 92, 22), (20, 92, 22), (40, 84, 26), (44, 68, 30), (40, 52, 24)]; F = np.array([[(x, y, z * s - 14) for x, y, z in g] for s in (-1, -.72, .72, 1)]); F[0, :, 1] -= 6; F[3, :, 1] -= 6
    from surf import facet, hull
    return join(facet(hull(F.reshape(-1, 3)), 40).color(rgb((23, 23, 25))), box((18, 58, 26), (0, 26, -10), 4).color(rgb(SATIN)), box((70, 4, 30), (0, 91, -14), 1.5).color(rgb((36, 37, 40))), box((5, 14, 28), (-44, 70, -14), 1.5).color(rgb(CHROME)))


def steering_wheel(c): return wheel_utility(c)
