"""Builder: turns a smooth half body into car parts by cutting outlines into it.

Outlines live in a projection: 'side' (z, y), 'top' (x, z), 'front' / 'rear' (x, y), or a solved photo camera (pixels),
so a lamp or shut line traced on a photo lands exactly where the photo shows it.
"""
import numpy as np
from surf import refine, Mesh, cut, join, lathe, norm, rot, rounded, sd_line, sd_poly, spline, sweep, wall, weld

BLACK, GLOSS, DARK = (28, 28, 30), (16, 16, 18), (9, 9, 10)
rgb = lambda c: np.asarray(c, float) / 255


class Photo:
    """A solved reference camera: pixel <-> car millimetres. side = -1 when the photo shows the car's left side."""

    def __init__(self, solved, name, side):
        self.c, self.pp, self.side, self.name = np.asarray(solved['C'][name], float), solved['pp'][name], side, name
        from scipy.spatial.transform import Rotation
        self.R = Rotation.from_rotvec(self.c[1:4]).as_matrix(); self.f = self.c[0] * 1000; self.t = self.c[4:7] * 1000; self.dy = self.c[7] * 100

    def __call__(self, X):
        X = np.atleast_2d(np.asarray(X, float)).copy(); X[:, 0] *= -self.side  # half model x >= 0, photo world is x-flipped
        Y = X @ self.R.T + self.t
        return np.stack([self.pp[0] + self.f * Y[:, 0] / Y[:, 2], self.pp[1] + self.dy - self.f * Y[:, 1] / Y[:, 2]], 1)

    def eye(self):
        e = -self.R.T @ self.t; e[0] *= -self.side; return e

    def scale(self, at):
        """Pixels per millimetre at a point."""
        return self.f / np.linalg.norm(np.asarray(at, float) - self.eye())

    def ray(self, u, v):
        d = self.R.T @ np.array([(u - self.pp[0]) / self.f, -(v - self.pp[1] - self.dy) / self.f, 1.]); d[0] *= -self.side; return self.eye(), d

    def at(self, u, v, axis, value):
        e, d = self.ray(u, v); return e + d * (value - e[axis]) / d[axis]


AXES = {'side': (2, 1), 'top': (0, 2), 'front': (0, 1), 'rear': (0, 1)}


class Builder:
    def __init__(self, shell):
        self.shell = shell; self.base = shell.copy(); self.parts = {}; self.whole = {}; self.empties = {}; self.wheels = {}; self.cam = {}; self.notes = {}

    # ---- outlines
    def project(self, view):
        if callable(view): return view
        if view in self.cam: return self.cam[view]
        i, j = AXES[view]; return lambda X: np.atleast_2d(X)[:, [i, j]]

    def region(self, view, poly, grow=0.0):
        """Field of a closed outline; grow > 0 enlarges it (in the units of the view)."""
        pr, P = self.project(view), np.asarray(poly, float); return lambda m: sd_poly(pr(m.V), P) - grow

    def line(self, view, pts, width):
        pr, P = self.project(view), np.asarray(pts, float); return lambda m: sd_line(pr(m.V), P) - width / 2

    @staticmethod
    def zone(normal=None, least=.2, box=None):
        """Triangles that face `normal` and lie in box = (x0, x1, y0, y1, z0, z1)."""
        def f(m):
            c = m.centers(); ok = np.ones(len(m.F), bool)
            if normal is not None: ok &= m.N[m.F].mean(1) @ norm(np.asarray(normal, float)) > least
            if box is not None:
                for a in range(3): ok &= (c[:, a] > box[2 * a]) & (c[:, a] < box[2 * a + 1])
            return ok
        return f

    # ---- parts
    def put(self, name, *meshes, color=None):
        for m in meshes:
            if m is not None and len(m.F):
                if color is not None: m = m.copy().color(rgb(color))
                self.parts.setdefault(name, []).append(m)

    def take(self, field, where=None, size=40, target=None, reach=0.0):
        """Removes a region from the shell (or a part list) and returns (patch, patch edges, rest, rest edges)."""
        a, b, ea, eb = cut(self.shell if target is None else target, field, size=size, where=where, reach=reach)
        if target is None: self.shell = b
        return a, ea, b, eb

    def opening(self, field, where, depth, size=30, wall_part='Trim', wall_color=DARK, lip=0.0, paint_lip=0.0, direction=None):
        """Hole with a wall going in. Returns the removed surface (at its original place)."""
        a, ea, b, eb = self.take(field, where, size)
        if paint_lip:
            w = wall(b, eb, paint_lip, lip); self.put('Body', w)
            inner = wall(Mesh(b.V - b.N * paint_lip, b.F, b.N), eb, depth - paint_lip, lip, direction); self.put(wall_part, inner, color=wall_color)
        else: self.put(wall_part, wall(b, eb, depth, lip, direction), color=wall_color)
        return a, ea

    def recess(self, field, where, depth, size=40, smooth=True):
        """Pushes a region in by depth(V) mm; where the depth is not zero at the outline a painted step remains."""
        a, ea, b, eb = self.take(field, where, size); w = wall(b, eb, 1.0)
        if w is not None:
            k = len(w.V) // 2; d = depth(w.V[:k]); w = Mesh(np.concatenate([w.V[:k], w.V[:k] + (w.V[k:] - w.V[:k]) * d[:, None]]), w.F, w.N); w = w.keep(w.area() > .05)
        p = Mesh(a.V - a.N * depth(a.V)[:, None], a.F); fresh = np.unique(ea); ok = depth(a.V) < .5; p.N[ok & np.isin(np.arange(len(a.V)), fresh)] = a.N[ok & np.isin(np.arange(len(a.V)), fresh)]
        self.shell = join(self.shell, p); self.put('Body', w)

    def groove(self, field, where, width=7.0, depth=16.0, size=60):
        """Shut line around a closed region: the region comes back as its own panel, the shell keeps the rest."""
        a, ea, _, eb = self.take(lambda m: field(m) + width / 2, where, size)
        ring, er, rest, es = self.take(lambda m: field(m) - width / 2, where, size)
        self.put('Trim', ring.inset(depth), wall(a, ea, depth), wall(rest, es, depth), color=DARK); return a

    def seam(self, view, pts, width, where, depth=14.0, size=60, target=None, paint=False):
        """Shut line along an open line; width in units of the view (pixels for photos). `paint`: a pressed groove in body colour."""
        s = self.shell if target is None else target; a, b, _, eb = strip(s, self.project(view), pts, width, size, where); w = wall(b, eb, depth); part = 'Body' if paint else 'Trim'
        if target is None: self.shell = b
        if paint: self.put(part, Mesh(a.V - a.N * depth, a.F, a.N), w)
        else: self.put(part, a.inset(depth), w, color=DARK)
        return b

    def on(self, y, zs, out=0.0, ring=None):
        """Points of the side of the body at height y for the given z, pushed out by `out` mm (for blades and trims)."""
        V, N = self.base.V, self.base.N; P = []; ok = N[:, 0] > .15
        for i, z in enumerate(zs):
            h = y if np.ndim(y) == 0 else y[i]; d = np.hypot(V[:, 1] - h, V[:, 2] - z) + 1e6 * ~ok; j = np.argsort(d)[:4]; w = 1 / (d[j] + 1); x = (V[j, 0] * w).sum() / w.sum(); P.append((x + (out if np.ndim(out) == 0 else out[i]), h, z))
        return np.array(P)

    @staticmethod
    def rim(patch):
        """Directed border edges of a patch (for `wall`): the outer border as well as the holes."""
        at = np.unique(np.round(patch.V, 2), axis=0, return_inverse=True)[1].reshape(-1); E = np.concatenate([patch.F[:, [0, 1]], patch.F[:, [1, 2]], patch.F[:, [2, 0]]]); have = set(map(tuple, at[E].tolist()))
        return np.array([e for e, (a, b) in zip(E.tolist(), at[E].tolist()) if (b, a) not in have])

    def clean(self, area=400.0, parts=('Body_hood', 'Body_door', 'Body_trunk')):
        """Drops loose slivers of paint (mm2) that are left where two outlines nearly touch."""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        def f(m):
            at = np.unique(np.round(m.V, 1), axis=0, return_inverse=True)[1].reshape(-1); n = at.max() + 1; T = at[m.F]; k = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)), False)[1][T[:, 0]]; return m.keep(np.bincount(k, m.area(), k.max() + 1)[k] > area)
        self.shell = f(self.shell)
        for p in parts:
            if p in self.parts: self.parts[p] = [f(join(*self.parts[p]))]

    def finish(self):
        self.put('Body', self.shell); return {k: join(*v) for k, v in self.parts.items()}


def strip(mesh, project, pts, width, size=40, where=None):
    """Cuts a band along an open line, however narrow: first splits along the middle. Returns what `cut` returns."""
    P = np.asarray(pts, float); t = norm(np.gradient(P, axis=0)); n = np.stack([-t[:, 1], t[:, 0]], 1) * width * 12; Q = np.concatenate([P, (P + n)[::-1]])
    i, o, _, _ = cut(mesh, lambda m: sd_poly(project(m.V), Q), size=size, where=where); return cut(weld(join(i, o)), lambda m: sd_line(project(m.V), P) - width / 2, size=size, where=where, reach=width * .4)


def chain(edges):
    """Orders directed edges into polylines of vertex indices."""
    nxt = {a: b for a, b in edges}; starts = [a for a in nxt if a not in set(nxt.values())] or ([next(iter(nxt))] if nxt else []); out = []
    for s in starts:
        c = [s]
        while c[-1] in nxt: c.append(nxt.pop(c[-1]))
        out.append(c)
    return out


def bars(patch, axis, rows, profile, slope=0.0, along=0, step=60, shrink=0.0, up=(0, 1, 0)):
    """Bars lying on a surface patch where coordinate `axis` = row + slope * x: sweeps of a flat profile (depth, height)."""
    out = []
    for r in rows:
        a, _, ea, _ = cut(patch, lambda m, r=r: m.V[:, axis] - r - slope * m.V[:, along])
        for c in chain(ea):
            P = a.V[c]
            if len(P) < 2: continue
            P = P[np.argsort(P[:, along])]; L = P[-1, along] - P[0, along]
            if L < 25: continue
            t = np.linspace(P[0, along] + shrink, P[-1, along] - shrink, max(2, int(L / step) + 1)); P = np.stack([np.interp(t, P[:, along], P[:, i]) for i in range(3)], 1); out.append(sweep(P, profile, up=up))
    return join(*out)


def blade(path, width, thick, up=(0, 1, 0), taper=True):
    """Flat aero blade along a path: `width` to the outside, `thick` high, ends tapered."""
    P = np.asarray(path, float); n = len(P); s = np.ones(n)
    if taper: t = np.linspace(0, 1, n); s = np.clip(np.minimum(t, 1 - t) * 6 + .25, 0, 1)
    return sweep(P, [(-width / 2, -thick / 2), (width / 2, -thick * .2), (width / 2, thick * .2), (-width / 2, thick / 2)], up=up, scale=s)


def mirror(at, size=(205, 118, 150), color=GLOSS, stalk=((-150, -62, -20), (-40, -48, 0)), paint=False):
    """Door mirror for x > 0: housing (x wide, y high, z long, rounded nose to the front), glass to the rear, foot."""
    n, m = 16, 9; V, F = [], []; sx, sy, sz = np.asarray(size, float) / 2
    for i in range(m):
        t = i / (m - 1); k = np.sin(np.pi / 2 * min(1, t * 1.25)) ** .62 if t < .8 else 1 - (t - .8) * .25
        for j in range(n):
            a = 2 * np.pi * j / n; c, s = np.cos(a), np.sin(a); e = .62
            V.append((np.sign(c) * abs(c) ** e * sx * k * (1 - .10 * (s < 0) * abs(s)), np.sign(s) * abs(s) ** e * sy * k + 6 * c * k, -sz + 2 * sz * t - 26 * c * t))
    for i in range(m - 1):
        for j in range(n): a, b, c, d = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j; F += [(a, b, c), (a, c, d)]
    from surf import facet
    h = Mesh(V, F); h = h if (h.N[:, 0] * h.V[:, 0]).sum() > 0 else h.flipped(); nose = Mesh([(0, 0, -sz)] + V[:n], [(0, (j + 1) % n + 1, j + 1) for j in range(n)]); nose = nose if nose.N[0, 2] < 0 else nose.flipped()
    ring = np.array(V[-n:]); c = ring.mean(0); g = Mesh([c + (0, 0, -8)] + [tuple(c + (p - c) * .9 + (0, 0, -8)) for p in ring], [(0, j + 1, (j + 1) % n + 1) for j in range(n)]); g = g if g.N[0, 2] > 0 else g.flipped()
    lip = Mesh(np.concatenate([ring, c + (ring - c) * .9 + (0, 0, -8)]), [f for j in range(n) for f in ((j, (j + 1) % n, n + (j + 1) % n), (j, n + (j + 1) % n, n + j))]); lip = lip if lip.N[:, 2].mean() > 0 else lip.flipped()
    foot = sweep(spline([(stalk[0]), ((stalk[0][0] + stalk[1][0]) / 2, stalk[0][1] - 6, stalk[1][2] - 5), stalk[1]], 3), [(-32, -9), (32, -9), (32, 9), (-32, 9)])
    if paint: return join(h, nose).moved(at), join(lip, foot).color(rgb(color)).moved(at), g.color(rgb((120, 134, 150))).moved(at)
    body = join(h, nose, lip, foot).color(rgb(color)); glass = g.color(rgb((120, 134, 150))); return body.moved(at), glass.moved(at)


def tyre(radius, width, rim, seg=44, tread=True):
    """Tyre around x, outer face at x = 0 (car right side), going to negative x."""
    w, r, s = width, radius, radius - rim
    p = [(-w * .5, rim - 4), (-w * .02, rim - 2), (w * .015, rim + s * .10), (w * .028, rim + s * .45), (w * .012, rim + s * .80), (-w * .045, r - 5), (-w * .10, r)]
    if tread:
        for x in (.36, .64): p += [(-w * (x - .018), r + 1), (-w * (x - .012), r - 7), (-w * (x + .012), r - 7), (-w * (x + .018), r + 1)]
    p += [(-w * .90, r), (-w * .955, r - 5), (-w * 1.012, rim + s * .8), (-w * 1.028, rim + s * .45), (-w, rim)]
    m = lathe(p, seg); from surf import facet; return facet(m, 42).color(rgb((21, 21, 23)))


def rim_barrel(rim, width, seg=48, lip=9):
    p = [(4, rim - 1), (6, rim - 4), (5, rim - lip), (-8, rim - lip - 5), (-30, rim - lip - 8), (-width * .55, rim - 32), (-width, rim - 22)]
    m = lathe(p, seg, inner=True); from surf import facet; return facet(m, 40)


def rib(a, b, wa, wb, face, back, bevel=2.5):
    """Spoke rib between two points (x out, y, z): flat face, slightly tapered sides."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = norm(b - a); n = norm(np.cross(d, (1, 0, 0))); X = np.array([1., 0, 0]); V = []
    for p, w in ((a, wa), (b, wb)):
        for s, x in ((-1.25, -back), (-1, -bevel), (-.72, 0), (.72, 0), (1, -bevel), (1.25, -back)): V.append(p + n * s * w / 2 + X * (x + face))
    F = []
    for i in range(5): F += [(i, i + 1, i + 7), (i, i + 7, i + 6)]
    from surf import facet
    m = Mesh(V, F); m = m if (np.cross(m.V[7] - m.V[2], m.V[8] - m.V[2]) @ X) * 0 + m.N[2, 0] > 0 else m.flipped(); return facet(m, 25)


def mesh_wheel(rim, width, dish=18, n=10, node=(.60, .47), hub=.21, face=(62, 64, 70), edge=None, w=13):
    """Y-spoke mesh wheel: every rim foot splits into two ribs that meet the neighbours at a node, then run to the hub."""
    R = rim - 12; out = [rim_barrel(rim, width)]; pt = lambda r, a: np.array([-dish * (1 - (r / R) ** 2) - 3, r * np.cos(a), r * np.sin(a)]); st = 2 * np.pi / n
    for k in range(n):
        a = k * st; r1 = node[k % 2] * R; c = a + st / 2
        for s in (0, 1): out.append(rib(pt(R, a + s * st + (.045 if s == 0 else -.045)), pt(r1, c), w, w * .95, 0, 30))
        out.append(rib(pt(r1, c), pt(hub * R, c + (st * .18 if k % 2 else -st * .18)), w * 1.1, w * 1.5, 0, 30))
        r0 = node[(k + 1) % 2] * R
    h = lathe([(-dish - 34, hub * R * 1.25), (-dish - 8, hub * R * 1.22), (-dish, hub * R * 1.05), (-dish + 1, hub * R * .62), (-dish + 5, hub * R * .58), (-dish + 6, 1)], 30); out.append(h); m = join(*out); m.C = None; return m


def multi_spoke(rim, width, dish=22, n=5, pair=.17, hub=.2, w0=30, w1=17, twin=True):
    """n (double) straight spokes, tapering to the rim."""
    R = rim - 12; out = [rim_barrel(rim, width)]; pt = lambda r, a: np.array([-dish * (1 - (r / R) ** 1.6) - 3, r * np.cos(a), r * np.sin(a)])
    for k in range(n):
        a = k * 2 * np.pi / n
        for s in ((-1, 1) if twin else (0,)): P = [pt(hub * R, a + s * pair * .9), pt(.6 * R, a + s * pair), pt(R, a + s * pair * 1.25)]; out += [rib(P[0], P[1], w0, (w0 + w1) / 2, 0, 34), rib(P[1], P[2], (w0 + w1) / 2, w1, 0, 34)]
    out.append(lathe([(-dish - 34, hub * R * 1.45), (-dish - 6, hub * R * 1.42), (-dish, hub * R * 1.2), (-dish + 1, hub * R * .62), (-dish + 6, hub * R * .58), (-dish + 7, 1)], 30)); m = join(*out); m.C = None; return m


def steel_wheel(rim, width, slots=16, cap=(196, 198, 204), dish=26):
    """Pressed steel police wheel: bowl with a ring of slots near the rim, lug nuts and a small bright cap. Returns (rim, cap)."""
    R = rim - 14; pr = [(-dish - 2, R), (-dish + 6, R * .93), (-dish + 13, R * .84), (-dish + 13, R * .72), (-dish + 2, R * .60), (-dish - 12, R * .50), (-dish - 6, R * .40), (-dish + 8, R * .33), (-dish + 10, R * .1)]
    p = np.array(pr); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = np.linspace(0, t[-1], 26); bowl = lathe(np.stack([np.interp(s, t, p[:, 0]), np.interp(s, t, p[:, 1])], 1), 64); bowl = bowl if bowl.N[:, 0].mean() > 0 else bowl.flipped()
    def f(m):
        r = np.hypot(m.V[:, 1], m.V[:, 2]); a = np.arctan2(m.V[:, 2], m.V[:, 1]) * slots / (2 * np.pi); a = (a - np.round(a)) * 2 * np.pi / slots * r; return np.hypot(np.maximum(np.abs(a) - R * .062, 0), np.maximum(np.abs(r - R * .80) - R * .012, 0)) - R * .042
    _, disc, _, e = cut(bowl, f, size=16); out = [rim_barrel(rim, width), disc, wall(disc, e, 12)]
    for i in range(5): a = 2 * np.pi * i / 5 + .3; out.append(lathe([(-dish - 14, 11), (-dish + 10, 11), (-dish + 13, 8), (-dish + 13, .5)], 6).moved((0, R * .455 * np.cos(a), R * .455 * np.sin(a))))
    m = join(*out); m.C = None; c = lathe([(-dish + 2, R * .335), (-dish + 16, R * .33), (-dish + 24, R * .29), (-dish + 27, R * .20), (-dish + 27, 1)], 28).color(rgb(cap)); return m, c


def police_wheel(rim, width, holes=5, cap=(206, 208, 213), dish=20, nuts=5):
    """Pressed steel wheel with a few large rounded openings and a big bright centre cap showing the nuts. Returns (rim, cap)."""
    R = rim - 12; pr = np.array([(-dish - 14, R), (-dish - 16, R * .93), (-dish - 2, R * .88), (-dish + 6, R * .80), (-dish + 10, R * .72), (-dish + 11, R * .56), (-dish + 12, R * .42), (-dish + 10, R * .36), (-dish - 4, R * .33), (-dish - 6, R * .1)]); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]; s = np.linspace(0, t[-1], 30); face = lathe(np.stack([np.interp(s, t, pr[:, 0]), np.interp(s, t, pr[:, 1])], 1), 60); face = face if face.N[:, 0].mean() > 0 else face.flipped()
    def f(m, grow=0.0):
        r = np.hypot(m.V[:, 1], m.V[:, 2]); a = np.arctan2(m.V[:, 2], m.V[:, 1]) * holes / (2 * np.pi); a = (a - np.round(a)) * 2 * np.pi / holes * r; u, v = np.abs(a) - R * (.140 + .16 * (r / R - .565)), np.abs(r - R * .565) - R * .080; return np.hypot(np.maximum(u, 0), np.maximum(v, 0)) + np.minimum(np.maximum(u, v), 0) - R * .062 - grow
    V = face.V.copy(); V[:, 0] -= 7 * np.clip(1 - f(face) / (R * .07), 0, 1) ** 2; face = Mesh(V, face.F); hole, disc, _, e = cut(face, f, size=14); m = join(rim_barrel(rim, width), disc, wall(disc, e, 14)); m.C = None
    c = lathe([(-dish - 2, R * .355), (-dish + 14, R * .35), (-dish + 22, R * .325), (-dish + 27, R * .27), (-dish + 31, R * .12), (-dish + 31, 1)], 36); out = [c]
    for i in range(nuts): a = 2 * np.pi * (i + .5) / nuts; p = np.array([0, R * .225 * np.cos(a), R * .225 * np.sin(a)]); out.append(lathe([(-dish + 22, R * .062), (-dish + 31, R * .058), (-dish + 32, R * .040), (-dish + 38, R * .034), (-dish + 38, .5)], 10).moved(p))
    from surf import facet
    return m, facet(join(*out), 34).color(rgb(cap))


def lattice(patch, cell=(54.0, 36.0), bar=4.6, depth=12.0, axes=(0, 1), color=(40, 41, 44), step=70):
    """Diamond mesh of crossing bars lying on a surface patch: `cell` = width and height of one diamond."""
    w, h = cell; u, v = patch.V[:, axes[0]], patch.V[:, axes[1]]; k = h / w; b = bar / 2 * np.hypot(1, k); out = []
    for s in (-1, 1):
        q = v - s * k * u; rows = np.arange(np.floor(q.min() / h), np.ceil(q.max() / h) + 1) * h; out.append(bars(patch, axes[1], rows + h * .25, [(-depth, -b), (0, -b * .8), (0, b * .8), (-depth, b)], slope=s * k, along=axes[0], step=step))
    return join(*[m for m in out if m is not None and len(m.F)]).color(rgb(color))


def honeycomb(patch, cell=44.0, bar=8.0, depth=26.0, size=9, axes=(0, 1), color=(26, 26, 28)):
    """Honeycomb grille cut into a surface patch: bars with walls going in."""
    h = cell * np.sqrt(3) / 2; n = np.array([(1, 0), (.5, np.sqrt(3) / 2), (.5, -np.sqrt(3) / 2)])
    def f(m):
        p = m.V[:, list(axes)]; best = np.full(len(p), 1e9)
        for off in (np.zeros(2), np.array([cell / 2, h])): q = p - off; q = q - np.stack([np.round(q[:, 0] / cell) * cell, np.round(q[:, 1] / (2 * h)) * 2 * h], 1); best = np.minimum(best, np.abs(q @ n.T).max(1))
        return cell / 2 - bar / 2 - best
    fine = refine(patch, lambda m: np.zeros(len(m.V)), bar * 2); b, _, e, _ = cut(fine, f, size=size); return (join(b, wall(b, e, depth)) if depth else b).color(rgb(color))


def brake(rim, disc=.80, color=(16, 52, 150), inset=78, angle=0.0):
    """Drilled-look disc and a caliper behind it (angle in degrees, 0 = rear of the wheel)."""
    r = rim * disc; d = lathe([(-inset - 30, r), (-inset, r), (-inset, r * .56), (-inset + 16, r * .52), (-inset + 18, 1)], 36); from surf import facet; d = facet(d, 40).color(rgb((150, 151, 155)))
    q = np.radians(np.linspace(-34, 34, 7)); P = [(-inset - 14, r * .86 * np.sin(t), r * .86 * np.cos(t)) for t in q]; c = sweep(P, [(-r * .20, -34), (r * .17, -34), (r * .17, 30), (r * .10, 40), (-r * .16, 40), (-r * .20, 30)], up=(1, 0, 0)).transform(rot('x', angle)).color(rgb(color)); return d, c


def oval_wheel(rim, width, n=5, cap=(200, 202, 207), dish=44, hub=84, at=149, size=(64, 34), nuts=56, turn=0.0):
    """Pressed steel wheel with n large oval openings between raised spokes and a bright domed cap that shows the wheel nuts. Returns (rim, cap)."""
    R = rim - 14; p = np.array([(-dish + 14, R), (-dish - 2, R - 12), (-dish - 18, R - 20), (-dish - 20, R - 27), (-dish - 10, R - 33), (-dish - 4, R - 40), (-dish - 6, at + 8), (-dish - 4, at - 20), (-dish + 1, hub + 20), (-dish + 2, hub + 6), (-dish - 6, hub - 6)], float); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = np.linspace(0, t[-1], 26)
    bowl = lathe(np.stack([np.interp(s, t, p[:, 0]), np.interp(s, t, p[:, 1])], 1), 60); bowl = bowl if bowl.N[:, 0].mean() > 0 else bowl.flipped(); polar = lambda V: (np.hypot(V[:, 1], V[:, 2]), (lambda a: (a - np.round(a)) * 2 * np.pi / n)((np.arctan2(V[:, 2], V[:, 1]) - np.radians(turn)) * n / (2 * np.pi)))
    r, a = polar(bowl.V); w = np.clip(1 - ((r - at + 6) / 52) ** 2, 0, 1); q = np.pi / n - np.abs(a); V = bowl.V.copy(); V[:, 0] += w * (13 * np.exp(-((q * r - 17) / 12) ** 2) - 8 * np.exp(-(a * r / 66) ** 4)); bowl = Mesh(V, bowl.F)   # two ridges per spoke
    def f(m): q, b = polar(m.V); return ((np.abs(b * at / size[0]) ** 2.5 + np.abs((q - at) / size[1]) ** 2.5) ** .4 - 1) * size[1]
    _, disc, _, e = cut(bowl, f, size=18); m = join(rim_barrel(rim, width), disc, wall(disc, e, 14, 2)); m.C = None
    dome = [(-dish, hub), (-dish + 13, hub - 1), (-dish + 21, hub - 9), (-dish + 26, hub * .62), (-dish + 28, hub * .34), (-dish + 28, .5)]; c = [lathe(dome, 30)]
    for i in range(5): a = 2 * np.pi * i / 5 + np.radians(turn); c.append(lathe([(-dish + 20, 14), (-dish + 29, 13), (-dish + 28, 10), (-dish + 33, 9), (-dish + 36, 5), (-dish + 36, .5)], 12).moved((0, nuts * np.cos(a), nuts * np.sin(a))))
    return m, join(*[q if q.N[:, 0].mean() > 0 else q.flipped() for q in c]).color(rgb(cap))


def box_mirror(at, size=(240, 160, 165), color=(24, 24, 26), arm=(-60, -14)):
    """Large upright door mirror of trucks and utilities for x > 0: boxy housing on a flat arm. Returns (housing, glass)."""
    sx, sy, sz = np.asarray(size, float) / 2; q = np.linspace(0, 2 * np.pi, 20, endpoint=False); c, s = np.sign(np.cos(q)) * np.abs(np.cos(q)) ** .5, np.sign(np.sin(q)) * np.abs(np.sin(q)) ** .5; from surf import facet
    R = [np.stack([c * sx * a + sx * o, s * sy * b - sy * (1 - b) * .75, np.full(20, z * sz) + (c * -14 if z > .9 else c * -26 * (1 - a) / .4)], 1) for z, a, b, o in ((-1, .56, .40, -.10), (-.92, .72, .60, -.06), (-.66, .88, .80, -.02), (-.25, .97, .93, 0), (.35, 1, 1, 0), (1, 1, .98, 0))]
    V = np.concatenate(R + [[R[0].mean(0)]]); F = [f for i in range(5) for j in range(20) for f in ((i * 20 + j, i * 20 + (j + 1) % 20, i * 20 + 20 + (j + 1) % 20), (i * 20 + j, i * 20 + 20 + (j + 1) % 20, i * 20 + 20 + j))] + [(120, (j + 1) % 20, j) for j in range(20)]; h = Mesh(V, F); h = h if (h.N[:, 0] * h.V[:, 0]).sum() > 0 else h.flipped()
    m = R[-1].mean(0); g = m + (R[-1] - m) * .92 + (0, 0, -7); lip = Mesh(np.concatenate([R[-1], g]), [f for j in range(20) for f in ((j, (j + 1) % 20, 20 + (j + 1) % 20), (j, 20 + (j + 1) % 20, 20 + j))]); lip = lip if lip.N[:, 2].mean() > 0 else lip.flipped(); gl = Mesh(np.concatenate([[m + (0, 0, -7)], g]), [(0, j + 1, (j + 1) % 20 + 1) for j in range(20)]); gl = gl if gl.N[0, 2] > 0 else gl.flipped()
    foot = sweep([(arm[0] - sx, arm[1] - sy, -10), (-sx + 10, arm[1] * .6 - sy, -6), (sx * .35, 4 - sy, 0)], [(-50, -20), (44, -20), (50, 13), (-46, 13)], scale=[1, 1, .8]); return join(h, lip, foot).color(rgb(color)).moved(at), gl.color(rgb((120, 134, 150))).moved(at)
