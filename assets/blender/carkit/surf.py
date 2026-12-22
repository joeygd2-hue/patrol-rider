"""Surface kernel of the car kit: subdivision, cutting and offsetting of triangle meshes (numpy only).

Space while modelling: millimetres, x right, y up, z rearward, origin on the ground under the front axle.
Cars are symmetric: everything is modelled for x >= 0 and mirrored at export.
"""
import numpy as np


def norm(v, axis=-1):
    return v / np.maximum(np.linalg.norm(v, axis=axis, keepdims=True), 1e-12)


# ---------------------------------------------------------------- curves
def pchip(xs, ys, x):
    """Monotone cubic through (xs, ys): never overshoots, so surfaces do not ripple."""
    xs, ys, x = np.asarray(xs, float), np.asarray(ys, float), np.asarray(x, float)
    if len(xs) == 1:
        return np.full_like(x, ys[0])
    h = np.diff(xs); d = np.diff(ys) / h; m = np.zeros(len(xs))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(xs) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    x = np.clip(x, xs[0], xs[-1]); i = np.clip(np.searchsorted(xs, x) - 1, 0, len(h) - 1)
    t = (x - xs[i]) / h[i]; t2, t3 = t * t, t ** 3
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])


def spline(points, per=8, closed=False):
    """Centripetal Catmull-Rom through points (n, k)."""
    P = np.asarray(points, float); n = len(P); out = []
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p1, p2 = P[i % n], P[(i + 1) % n]
        p0 = P[(i - 1) % n] if closed or i > 0 else 2 * p1 - p2
        p3 = P[(i + 2) % n] if closed or i + 2 < n else 2 * p2 - p1
        t0 = 0.0; t1 = t0 + max(np.linalg.norm(p1 - p0), 1e-6) ** .5
        t2 = t1 + max(np.linalg.norm(p2 - p1), 1e-6) ** .5; t3 = t2 + max(np.linalg.norm(p3 - p2), 1e-6) ** .5
        for t in np.linspace(t1, t2, per, endpoint=False):
            a1 = (t1 - t) / (t1 - t0) * p0 + (t - t0) / (t1 - t0) * p1
            a2 = (t2 - t) / (t2 - t1) * p1 + (t - t1) / (t2 - t1) * p2
            a3 = (t3 - t) / (t3 - t2) * p2 + (t - t2) / (t3 - t2) * p3
            b1 = (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
            b2 = (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
            out.append((t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2)
    if not closed:
        out.append(P[-1])
    return np.array(out)


def rounded(poly, r, seg=4):
    """Polygon with every corner replaced by an arc-like fillet of size r (scalar or per corner)."""
    P = np.asarray(poly, float); n = len(P); r = np.broadcast_to(r, (n,)); out = []
    for i in range(n):
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b); k = min(r[i], la * .48, lc * .48)
        if k < 1e-6:
            out.append(b); continue
        p, q = b + (a - b) / la * k, b + (c - b) / lc * k
        for t in np.linspace(0, 1, seg + 1):
            out.append((1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q)
    return np.array(out)


def sd_poly(p, poly):
    """Signed distance of points (n, 2) to a closed polygon, negative inside."""
    p = np.asarray(p, float); V = np.asarray(poly, float); W = np.roll(V, -1, 0); d = np.full(len(p), np.inf); s = np.ones(len(p))
    for a, b in zip(V, W):
        e = b - a; w = p - a; h = np.clip((w @ e) / max(e @ e, 1e-12), 0, 1)
        d = np.minimum(d, np.linalg.norm(w - h[:, None] * e, axis=1))
        c1 = p[:, 1] >= a[1]; c2 = p[:, 1] < b[1]; c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * d


def sd_line(p, line):
    """Unsigned distance of points (n, k) to an open polyline."""
    p = np.asarray(p, float); L = np.asarray(line, float); d = np.full(len(p), np.inf)
    for a, b in zip(L[:-1], L[1:]):
        e = b - a; w = p - a; h = np.clip((w @ e) / max(e @ e, 1e-12), 0, 1)
        d = np.minimum(d, np.linalg.norm(w - h[:, None] * e, axis=1))
    return d


# ---------------------------------------------------------------- subdivision surfaces
def catmull_clark(P, Q, crease, levels=2, left=False):
    """P (n, k) points, Q (m, 4) quads, crease {(i, j): sharpness}. Original points keep their index."""
    P, Q = np.asarray(P, float), np.asarray(Q, int); crease = {tuple(sorted(e)): s for e, s in crease.items()}
    for _ in range(levels):
        n, m = len(P), len(Q)
        E = np.sort(np.stack([Q, np.roll(Q, -1, 1)], 2).reshape(-1, 2), 1)
        U, inv = np.unique(E, axis=0, return_inverse=True); inv = inv.reshape(-1); fe = inv.reshape(m, 4)
        FP = P[Q].mean(1); cnt = np.bincount(inv, minlength=len(U)); sumF = np.zeros((len(U), P.shape[1]))
        np.add.at(sumF, inv, np.repeat(FP, 4, 0)); mid = P[U].mean(1)
        sharp = np.array([crease.get((a, b), 0.0) for a, b in U]); sharp[cnt < 2] = 99.0
        smooth = (P[U].sum(1) + sumF) / (2 + cnt)[:, None]; w = np.clip(sharp, 0, 1)[:, None]
        EP = np.where(cnt[:, None] == 2, smooth, mid) * (1 - w) + mid * w
        val = np.bincount(U.ravel(), minlength=n).astype(float); nf = np.bincount(Q.ravel(), minlength=n).astype(float)
        F = np.zeros_like(P); np.add.at(F, Q.ravel(), np.repeat(FP, 4, 0)); F /= np.maximum(nf, 1)[:, None]
        R = np.zeros_like(P); np.add.at(R, U[:, 0], mid); np.add.at(R, U[:, 1], mid); R /= np.maximum(val, 1)[:, None]
        VS = (F + 2 * R + (val - 3)[:, None] * P) / val[:, None]
        ns = np.zeros(n); ss = np.zeros(n); other = np.zeros_like(P)
        for (a, b), s in zip(U, sharp):
            if s > 0:
                for i, j in ((a, b), (b, a)):
                    ns[i] += 1; ss[i] += min(s, 99); other[i] += P[j]
        VC = np.where((ns == 2)[:, None], (6 * P + other) / 8, np.where((ns > 2)[:, None], P, VS))
        k = np.clip(ss / np.maximum(ns, 1), 0, 1)[:, None]; k[ns < 2] = 0
        VP = VS * (1 - k) + VC * k
        fi, ei = n + np.arange(m), n + m + fe
        NQ = np.stack([np.stack([Q[:, c], ei[:, c], fi, ei[:, (c + 3) % 4]], 1) for c in range(4)], 1).reshape(-1, 4)
        nc = {}
        for idx, ((a, b), s) in enumerate(zip(U, sharp)):
            if s > 1 and s < 90:
                e = n + m + idx; nc[tuple(sorted((a, e)))] = s - 1; nc[tuple(sorted((b, e)))] = s - 1
        P, Q, crease = np.concatenate([VP, FP, EP]), NQ, nc
    return (P, Q, crease) if left else (P, Q)   # left: also the edges that are still sharp


def fit_cage(T, Q, crease, levels=2, rounds=12, relax=0.9, free=None):
    """Moves the control points so that the smooth surface passes through the targets T."""
    P = T.copy()
    for _ in range(rounds):
        S, _q = catmull_clark(P, Q, crease, levels); d = T - S[:len(T)]
        if free is not None:
            d[free] = 0
        P += relax * d
    return P


# ---------------------------------------------------------------- triangle meshes
class Mesh:
    """V positions, N unit normals, F triangles (counter-clockwise from outside), C optional colours."""

    def __init__(self, V, F, N=None, C=None):
        self.V = np.asarray(V, float).reshape(-1, 3); self.F = np.asarray(F, int).reshape(-1, 3)
        self.N = self.normals() if N is None else np.asarray(N, float).reshape(-1, 3)
        self.C = None if C is None else np.asarray(C, float).reshape(-1, 3)

    def __len__(self):
        return len(self.F)

    def normals(self):
        a, b, c = (self.V[self.F[:, i]] for i in range(3)); fn = np.cross(b - a, c - a); N = np.zeros_like(self.V)
        fu = norm(fn)
        for i in range(3):
            p, q, r = (self.V[self.F[:, (i + k) % 3]] for k in range(3))
            ang = np.arccos(np.clip((norm(q - p) * norm(r - p)).sum(1), -1, 1)); np.add.at(N, self.F[:, i], fu * ang[:, None])
        return norm(N)

    def copy(self):
        return Mesh(self.V.copy(), self.F.copy(), self.N.copy(), None if self.C is None else self.C.copy())

    def color(self, rgb):
        self.C = np.tile(np.asarray(rgb, float), (len(self.V), 1)); return self

    def keep(self, mask):
        """Sub-mesh of the triangles in mask, unused vertices dropped."""
        F = self.F[mask]; used, inv = np.unique(F, return_inverse=True)
        return Mesh(self.V[used], inv.reshape(-1, 3), self.N[used], None if self.C is None else self.C[used])

    def flipped(self):
        return Mesh(self.V, self.F[:, ::-1], -self.N, self.C)

    def moved(self, d):
        return Mesh(self.V + np.asarray(d, float), self.F, self.N, self.C)

    def inset(self, depth):
        """Offset along the normals, positive = into the body."""
        return Mesh(self.V - self.N * (depth if np.ndim(depth) == 0 else np.asarray(depth)[:, None]), self.F, self.N, self.C)

    def transform(self, M, t=(0, 0, 0)):
        M = np.asarray(M, float); V = self.V @ M.T + np.asarray(t, float); N = norm(self.N @ np.linalg.inv(M))
        F = self.F if np.linalg.det(M) > 0 else self.F[:, ::-1]
        return Mesh(V, F, N, self.C)

    def mirrored(self):
        return self.transform(np.diag([-1., 1, 1]))

    def centers(self):
        return self.V[self.F].mean(1)

    def area(self):
        a, b, c = (self.V[self.F[:, i]] for i in range(3)); return np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2


def join(*meshes):
    ms = [m for m in meshes if m is not None and len(m.F)]
    if not ms:
        return Mesh(np.zeros((0, 3)), np.zeros((0, 3), int), np.zeros((0, 3)))
    col = any(m.C is not None for m in ms); V, N, F, C, o = [], [], [], [], 0
    for m in ms:
        V.append(m.V); N.append(m.N); F.append(m.F + o); o += len(m.V)
        C.append(m.C if m.C is not None else np.ones_like(m.V))
    return Mesh(np.concatenate(V), np.concatenate(F), np.concatenate(N), np.concatenate(C) if col else None)


def _bend(p, q, n, m, k):
    """Point between p and q, bulged to the curved surface the normals describe."""
    x = p * (1 - k) + q * k; a = x - ((x - p) @ n) * n; b = x - ((x - q) @ m) * m
    return x * .25 + (a * (1 - k) + b * k) * .75


def refine(mesh, field, size, reach=0.0, rounds=6, where=None):
    """Splits edges longer than `size` in the triangles crossed by field = 0 (or within reach)."""
    m = mesh
    for _ in range(rounds):
        f = field(m); T = f[m.F]; near = (T.min(1) <= reach) & (T.max(1) >= -reach)
        if where is not None:
            near &= where(m)
        L = np.linalg.norm(m.V[m.F] - m.V[np.roll(m.F, -1, 1)], axis=2); E = np.sort(np.stack([m.F, np.roll(m.F, -1, 1)], 2), 2)
        need = near[:, None] & (L > size)
        if not need.any():
            break
        key = E[..., 0].astype(np.int64) * len(m.V) + E[..., 1]; marked = np.unique(key[need])
        V, N, C = [m.V], [m.N], [m.C] if m.C is not None else None; mid = {}
        nv = []; nn = []; nc = []
        for j, kk in enumerate(marked):
            a, b = divmod(int(kk), len(m.V)); mid[int(kk)] = len(m.V) + j
            nv.append(_bend(m.V[a], m.V[b], m.N[a], m.N[b], .5)); nn.append(norm(m.N[a] + m.N[b]))
            if C is not None: nc.append((m.C[a] + m.C[b]) / 2)
        hit = np.isin(key, marked); whole = ~hit.any(1); F = [m.F[whole]]; extra = []
        for t in np.nonzero(~whole)[0]:
            a, b, c = m.F[t]; h = hit[t]; e = [mid.get(int(key[t, i])) if h[i] else None for i in range(3)]
            for r in range(3):
                if h[0] and (h.sum() == 3 or (h.sum() == 2 and not h[2]) or h.sum() == 1):
                    break
                a, b, c = b, c, a; h = np.roll(h, -1); e = e[1:] + e[:1]
            if h.sum() == 3: extra += [(a, e[0], e[2]), (e[0], b, e[1]), (e[2], e[1], c), (e[0], e[1], e[2])]
            elif h.sum() == 2: extra += [(e[0], b, e[1]), (a, e[0], e[1]), (a, e[1], c)]
            else: extra += [(a, e[0], c), (e[0], b, c)]
        V.append(np.array(nv)); N.append(np.array(nn))
        m = Mesh(np.concatenate(V), np.concatenate(F + [np.array(extra)]), np.concatenate(N), None if C is None else np.concatenate([m.C, np.array(nc)]))
    return m


def cut(mesh, field, size=None, where=None, reach=0.0):
    """Cuts along field(mesh) = 0. Returns (inside, outside, edges_in, edges_out).

    field takes a Mesh and returns a value per vertex, negative inside. `where` limits the cut to some triangles
    (the rest counts as outside). Edges are the new border, as directed vertex pairs of each piece.
    """
    m = refine(mesh, field, size, reach, where=where) if size else mesh
    f = field(m).astype(float); f[np.abs(f) < 1e-7] = 1e-7
    ok = np.ones(len(m.F), bool) if where is None else where(m)
    s = f[m.F] < 0; k = s.sum(1); inside = ok & (k == 3); outside = ~ok | (k == 0); cross = ok & (k > 0) & (k < 3)
    V, N, C = [*m.V], [*m.N], ([*m.C] if m.C is not None else None); memo = {}

    def point(a, b):
        key = (a, b) if a < b else (b, a)
        if key not in memo:
            i, j = key; lo, hi, fl, fh = 0.0, 1.0, f[i], f[j]
            for _ in range(5):
                t = lo + (hi - lo) * fl / (fl - fh); t = min(max(t, lo + .02 * (hi - lo)), hi - .02 * (hi - lo))
                x = _bend(m.V[i], m.V[j], m.N[i], m.N[j], t); g = field(Mesh(x[None], [[0, 0, 0]], norm(m.N[i] * (1 - t) + m.N[j] * t)[None]))[0]
                if abs(g) < .05: break
                if (g < 0) == (fl < 0): lo, fl = t, g
                else: hi, fh = t, g
            memo[key] = len(V); V.append(x); N.append(norm(m.N[i] * (1 - t) + m.N[j] * t))
            if C is not None: C.append(m.C[i] * (1 - t) + m.C[j] * t)
        return memo[key]

    Fi, Fo, Ei, Eo = [], [], [], []
    for t in np.nonzero(cross)[0]:
        a, b, c = m.F[t]
        while (f[a] < 0) == (f[b] < 0) or (f[a] < 0) == (f[c] < 0):
            a, b, c = b, c, a
        p, q = point(a, b), point(a, c); one, two = (Fi, Fo) if f[a] < 0 else (Fo, Fi); eo, et = (Ei, Eo) if f[a] < 0 else (Eo, Ei)
        one.append((a, p, q)); two += [(p, b, c), (p, c, q)]; eo.append((p, q)); et.append((q, p))
    V, N = np.array(V), np.array(N); C = None if C is None else np.array(C)

    def piece(mask, extra, edges):
        F = np.concatenate([m.F[mask], np.array(extra, int).reshape(-1, 3)]); used, inv = np.unique(F, return_inverse=True)
        back = np.full(len(V), -1); back[used] = np.arange(len(used))
        E = np.array([(back[a], back[b]) for a, b in edges], int).reshape(-1, 2)
        return Mesh(V[used], inv.reshape(-1, 3), N[used], None if C is None else C[used]), E
    A, ea = piece(inside, Fi, Ei); B, eb = piece(outside, Fo, Eo)
    return A, B, ea, eb


def weld(mesh, tol=.01):
    """Merges vertices with the same position and normal."""
    key = np.concatenate([np.round(mesh.V / tol), np.round(mesh.N * 200)] + ([np.round(mesh.C * 255)] if mesh.C is not None else []), 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    F = inv.reshape(-1)[mesh.F]; ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0]); return Mesh(mesh.V[first], F[ok], mesh.N[first], None if mesh.C is None else mesh.C[first])


def wall(mesh, edges, depth, lip=0.0, direction=None):
    """Strip that folds a cut border into the body. `edges` as returned by cut for that piece."""
    if len(edges) == 0:
        return None
    a, b = edges[:, 0], edges[:, 1]; V, N = mesh.V, mesh.N; e = norm(V[b] - V[a])
    side = norm(np.cross(e, (N[a] + N[b]) / 2)); acc = np.zeros_like(V); np.add.at(acc, a, side); np.add.at(acc, b, side)
    ids = np.unique(edges); pos = np.full(len(V), -1); pos[ids] = np.arange(len(ids)); n = norm(acc[ids]); k = len(ids)
    inward = -N[ids] if direction is None else np.tile(norm(np.asarray(direction, float)), (k, 1))
    top = V[ids]; low = top + inward * depth + n * lip
    F = np.concatenate([np.stack([pos[b], pos[a], pos[a] + k], 1), np.stack([pos[b], pos[a] + k, pos[b] + k], 1)])
    M = Mesh(np.concatenate([top, low]), F, np.concatenate([n, n])); g = np.cross(M.V[F[:, 1]] - M.V[F[:, 0]], M.V[F[:, 2]] - M.V[F[:, 0]])
    if (g * M.N[F[:, 0]]).sum() < 0:
        M.F = M.F[:, ::-1]
    return M


def sweep(path, profile, up=(0, 1, 0), closed_profile=True, caps=True, scale=None):
    """Profile (k, 2: side, up) swept along a 3D path."""
    P = np.asarray(path, float); S = np.asarray(profile, float); n, k = len(P), len(S); T = norm(np.gradient(P, axis=0)); up = np.asarray(up, float); V = []
    for i in range(n):
        r = norm(np.cross(T[i], up)); u = np.cross(r, T[i]); q = S * (1 if scale is None else scale[i]); V.append(P[i] + q[:, :1] * r + q[:, 1:] * u)
    V = np.concatenate(V); F = []; r = range(k) if closed_profile else range(k - 1)
    for i in range(n - 1):
        for j in r:
            a, b, c, d = i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j; F += [(a, b, c), (a, c, d)]
    body = Mesh(V, F); out = [facet(body, 40)]
    if caps and closed_profile:
        for ring, rev in ((0, True), (n - 1, False)):
            Vc = V[ring * k:(ring + 1) * k]; f = [(0, j, j + 1) for j in range(1, k - 1)]; out.append(Mesh(Vc, [x[::-1] for x in f] if not rev else f))
    m = join(*out); c = m.V[m.F].mean(1); vol = np.einsum('ij,ij->i', m.V[m.F[:, 0]] - m.V.mean(0), np.cross(m.V[m.F[:, 1]] - m.V.mean(0), m.V[m.F[:, 2]] - m.V.mean(0))).sum()
    return m if vol > 0 else m.flipped()


def split_normals(mesh, edges):
    """Hard shading along the given edges {(i, j)}: corners on both sides get their own vertex and normal."""
    V, F = mesh.V, mesh.F; fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); hard = {tuple(sorted(e)) for e in edges}; touched = {v for e in hard for v in e}; at = {v: [] for v in touched}
    for t, tri in enumerate(F.tolist()):
        for v in tri:
            if v in at: at[v].append(t)
    NV, NN, NF = list(V), list(mesh.N), F.copy()
    for v, ts in at.items():
        nb = {t: [w for w in F[t] if w != v] for t in ts}; free = set(ts); first = True
        while free:
            g, st = set(), [free.pop()]
            while st:
                t = st.pop(); g.add(t)
                for u in [u for u in free if any(w in nb[u] and tuple(sorted((v, w))) not in hard for w in nb[t])]: free.discard(u); st.append(u)
            g = list(g); k = v if first else len(NV); n = norm(fn[g].sum(0))
            if first: NN[v] = n; first = False
            else: NV.append(V[v]); NN.append(n); NF[g] = np.where(F[g] == v, k, NF[g])
    return Mesh(np.array(NV), NF, np.array(NN))


def facet(mesh, angle=35.0):
    """Hard edges where neighbouring triangles meet at more than `angle` degrees."""
    V, F = mesh.V, mesh.F; fn = norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); at = [[] for _ in V]
    for t, tri in enumerate(F):
        for v in tri: at[v].append(t)
    lim = np.cos(np.radians(angle)); ar = mesh.area(); nv, nn, nf, memo = [], [], np.zeros_like(F), {}
    for t, tri in enumerate(F):
        for c, v in enumerate(tri):
            g = [u for u in at[v] if fn[u] @ fn[t] > lim]; key = (v, tuple(g))
            if key not in memo:
                memo[key] = len(nv); nv.append(V[v]); nn.append(norm((fn[g] * ar[g][:, None]).sum(0)))
            nf[t, c] = memo[key]
    return Mesh(nv, nf, nn)


def lathe(profile, seg=48, inner=False):
    """Profile (k, 2: along x, radius) turned around x. Faces look away from the solid, or into it with inner."""
    S = np.asarray(profile, float); k = len(S); a = np.arange(seg) * 2 * np.pi / seg
    V = np.stack([np.repeat(S[None, :, 0], seg, 0), S[None, :, 1] * np.cos(a)[:, None], S[None, :, 1] * np.sin(a)[:, None]], 2).reshape(-1, 3)
    F = []
    for i in range(seg):
        for j in range(k - 1):
            p, q, r, s = i * k + j, i * k + j + 1, ((i + 1) % seg) * k + j + 1, ((i + 1) % seg) * k + j; F += [(p, q, r), (p, r, s)]
    m = Mesh(V, F); m = m.keep(m.area() > 1e-6); vol = np.einsum('ij,ij->i', m.V[m.F[:, 0]], np.cross(m.V[m.F[:, 1]], m.V[m.F[:, 2]])).sum()
    return m if (vol > 0) != inner else m.flipped()


def box(size, at=(0, 0, 0), bevel=0.0, M=None):
    """Box, optionally with chamfered edges."""
    x, y, z = np.asarray(size, float) / 2; b = min(bevel, x * .9, y * .9, z * .9)
    if b <= 0:
        V = np.array([[sx * x, sy * y, sz * z] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)])
    else:
        V = np.array([[sx * (x - (0 if i == 0 else b)), sy * (y - (0 if i == 1 else b)), sz * (z - (0 if i == 2 else b))]
                      for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1) for i in range(3)])
    m = hull(V); m = facet(m, 30)
    if M is not None: m = m.transform(M)
    return m.moved(at)


def hull(V):
    from scipy.spatial import ConvexHull
    H = ConvexHull(V); F = H.simplices.copy(); c = V[H.vertices].mean(0)
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); bad = ((V[F[:, 0]] - c) * n).sum(1) < 0; F[bad] = F[bad][:, ::-1]
    return Mesh(V, F)


def rot(axis, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), 'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]
