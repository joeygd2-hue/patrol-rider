"""Pulls a cage onto lines traced in the reference photos: python cagefit.py <id> [rounds]   ->  cars/<id>_cage.json (about 20 s)

The car file gives `TRACE`, a list of (photo, line, pixels[, weight]). A 2 after the photo's letter means the far side of the car.
  ('row', r, a, b)   row r of the side band from station a to b; 'F' / 'R' = the middle of the front / rear face, 'f2' / 'r2' = its column 2
  ('col', c, a, b)   line c of the top grid (0 = rail .. centre) from station a to b
  ('sta', i, a, b)   across the top at station i, columns a to b
  ('post', p, a, b)  down the band at one place of the perimeter, rows a to b: p as in 'row'
  ('limb',)          outline of the body against the background
A known place needs no photo: ('at', (row, p), (x, y, z)), None = free. For the published length: nose and tail on the centre line.
  ('pts',)           instead of pixels: points (x, y, z) in mm the surface passes through, e.g. a trim line triangulated from two photos
  ('near',)          no photo (None): points [x, y, z] in mm the surface has to pass, e.g. edges seen in two photos (`photofit.match`)
Only the distance across a line counts, a point may slide along it. Everything the photos do not show keeps the shape of the tables:
the correction is kept smooth, so the tables only have to be roughly right (within 60 mm). With `FAIR = 4` (mm) in the car file the
surface itself is kept free of dents as well: curvature may change only slowly along a panel, up to the next crease. Prints the remaining error per line.
`FIT = dict(smooth=2, keep=30)` in the car file asks for a calmer surface (defaults 6 and 60): large plain panels show every small wave.
"""
import importlib, os, sys
import numpy as np
from photofit import cameras
from surf import catmull_clark

HERE = os.path.dirname(os.path.abspath(__file__))


def polyline(px, step=9.0):
    L = np.asarray(px, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; t = np.linspace(0, s[-1], max(int(s[-1] / step), 2)); return np.stack([np.interp(t, s, L[:, 0]), np.interp(t, s, L[:, 1])], 1)


class Fit:
    def __init__(self, cage, cam, trace, fair=0):
        self.fair = fair; self.c, self.cam, self.trace = cage, cam, trace; P, Q, cr = cage.full(); n = len(cage.P); self.n = n; mid = np.abs(cage.P[:, 0]) < 1e-6; self.mid = mid
        A, self.quads = catmull_clark(np.eye(len(P)), Q, cr, 2); L = A @ np.linalg.inv(A[:len(P)])   # surface points as a linear function of the cage points the surface passes through
        E = np.sort(np.stack([Q, np.roll(Q, -1, 1)], 2).reshape(-1, 2), 1); U = np.unique(E, axis=0); self.edge = {tuple(e): len(P) + len(Q) + i for i, e in enumerate(U)}
        far = L[:, n:]; self.Lx, self.Ly = L[:, :n].copy(), L[:, :n].copy(); self.Lx[:, ~mid] -= far; self.Ly[:, ~mid] += far; self.half = np.arange(len(L))[(self.Lx @ cage.P[:, 0]) > -1e-6]; self.P0 = cage.P.copy(); self.grids()

    def grids(self):
        """Second differences of the correction, along and across both grids."""
        c, D = self.c, []; nb = c.band.shape[1]; R = c.nr
        def line(i, X):
            for a, b, d in zip(i[:-2], i[1:-1], i[2:]):
                h, k = np.linalg.norm(X[b] - X[a]) + 1, np.linalg.norm(X[d] - X[b]) + 1; w = min(1.0, 200 / (h + k) * 2); D.append(((a, b, d), (w * k / (h + k), -w, w * h / (h + k))))
        for r in range(R): line([c.vid(r, p) for p in range(nb)], self.P0)
        for p in range(nb): line([c.vid(r, p) for r in range(R)], self.P0)
        for k in range(-1, c.nf): line([c.T(i, k) for i in range(c.ns)], self.P0)
        for i in range(1, c.ns - 1): line([c.vid(R - 2, c.nf + i), *(c.T(i, k) for k in range(-1, c.nf))], self.P0)
        S = np.zeros((len(D), self.n))
        for q, (i, w) in enumerate(D): S[q, list(i)] += w
        self.S = S; self.H = np.zeros((self.n, self.n))
        if self.fair: K = self.calm(); self.H = K.T @ K / self.fair ** 2

    def calm(self):
        """Changes of curvature along the car (mm of sag), broken where a crease crosses the line. Keeps panels free of dents."""
        c, X, out = self.c, self.P0, []; near = {}
        for (a, b), s in c.crease.items():
            if s >= .8: near.setdefault(a, set()).add(b); near.setdefault(b, set()).add(a)
        lines = [[c.vid(r, p) for p in range(c.nf, c.nf + c.ns)] for r in range(c.nr)] + [[c.T(i, k) for i in range(c.ns)] for k in range(c.nf)] + [[c.vid(r, p) for p in q] for r in range(c.nr) for q in (range(c.nf), range(c.nf + c.ns, c.band.shape[1]))] + [[c.T(i, k) for k in range(c.nf)] for i in range(1, c.ns - 1)]
        for L in lines:
            cut = [0] + [j for j in range(1, len(L) - 1) if near.get(L[j], set()) - {L[j - 1], L[j + 1]}] + [len(L) - 1]
            for lo, hi in zip(cut[:-1], cut[1:]):
                S = L[lo:hi + 1]; h = np.linalg.norm(np.diff(X[S], axis=0), axis=1) + 1
                for j in range(len(S) - 3):
                    r = np.zeros(self.n); a, b, d = h[j:j + 3]; m = (a + b + d) ** 2 / 24
                    for sign, (i, u, v) in ((-1, (j, a, b)), (1, (j + 1, b, d))): k = sign * 2 * m / (u + v); r[S[i]] += k / u; r[S[i + 1]] -= k / u + k / v; r[S[i + 2]] += k / v
                    out.append(r)
        return np.array(out)

    def place(self, p):
        """Perimeter index of a station number, 'F' / 'R' or a face column 'f1' / 'r1' (0 = centre)."""
        n = self.c.band.shape[1]; return self.c.nf + p if isinstance(p, int) else (0 if p == 'F' else int(p[1:])) if p[0] in 'Ff' else n - 1 if p == 'R' else n - 1 - int(p[1:])

    def path(self, what):
        k, *a = what; c = self.c
        if k == 'row':
            lo, hi = sorted((self.place(a[1]), self.place(a[2]))); i = [c.vid(a[0], p) for p in range(lo, hi + 1)]
        elif k == 'col': i = [c.T(s, a[0]) for s in range(a[1], a[2] + 1)]
        elif k == 'sta': i = [c.T(a[0], s) for s in range(a[1], a[2] + 1)]
        elif k == 'post': i = [c.vid(r, self.place(a[0])) for r in range(a[1], a[2] + 1)]
        out = [i[0]]
        for p, q in zip(i[:-1], i[1:]): out += [self.edge[tuple(sorted((p, q)))], q]
        return out

    def rows(self, P):
        """Measurements: (surface point, photo normal in car space per mm, distance in mm, weight, line number)."""
        out = []; X = np.stack([self.Lx @ P[:, 0], self.Ly @ P[:, 1], self.Ly @ P[:, 2]], 1); cen = {}
        for t, (view, what, px, *w) in enumerate(self.trace):
            if view == 'at':
                i = self.c.vid(what[0], self.place(what[1])); out += [(i, d, X[i] @ d - v, w[0] if w else 1.0, t) for d, v in zip(np.eye(3), px) if v is not None]; continue
            if what[0] == 'pts':
                B = X[self.half]
                for p in np.asarray(px, float): j = np.linalg.norm(B - p, axis=1).argsort()[:9]; n = np.linalg.svd(B[j] - B[j].mean(0))[2][2]; out.append((self.half[j[0]], n, (B[j].mean(0) - p) @ n, w[0] if w else 1.0, t))
                continue
            if what[0] == 'near':
                if t == [q[1][0] for q in self.trace].index('near'):
                    q = self.quads; e = np.cross(X[q[:, 2]] - X[q[:, 0]], X[q[:, 3]] - X[q[:, 1]]); N = np.zeros_like(X); [np.add.at(N, q[:, k], e) for k in range(4)]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
                for p in np.asarray(px, float): j = self.half[np.linalg.norm(X[self.half] - p, axis=1).argmin()]; out.append((j, N[j], (X[j] - p) @ N[j], w[0] if w else 1.0, t))
                continue
            cam = self.cam[view[0]]; m = np.array([-1., 1, 1]) if view.endswith('2') else np.ones(3); w = w[0] if w else 1.0; L = polyline(px)
            if what[0] == 'limb':
                i = np.r_[self.half, self.half]; mir = np.r_[np.ones(len(self.half)), -np.ones(len(self.half))]; Y = X[i] * np.stack([mir, np.ones(len(i)), np.ones(len(i))], 1); uv = cam(Y); c0 = cen.setdefault(view, (uv.max(0) + uv.min(0)) / 2)
                for a, b in zip(L[:-1], L[1:]):
                    q = (a + b) / 2; d = (b - a) / np.linalg.norm(b - a); n = np.array([-d[1], d[0]]); n = n if n @ (q - c0) > 0 else -n; e = uv - q; near = (np.abs(e @ d) < 11) & (np.abs(e @ n) < 90)
                    if near.any(): j = np.nonzero(near)[0][(e[near] @ n).argmax()]; out.append(self.one(cam, i[j], Y[j], np.array([mir[j], 1, 1]), n, e[j] @ n, w, t))
                continue
            i = self.path(what); Y = X[i] * m; uv = cam(Y)
            for j, u in zip(range(len(i)), uv):
                a, b = L[:-1], L[1:]; e = b - a; h = np.clip(((u - a) * e).sum(1) / (e * e).sum(1), 0, 1); q = a + h[:, None] * e; k = np.linalg.norm(u - q, axis=1).argmin(); d = e[k] / np.linalg.norm(e[k])
                if (k == 0 and h[k] == 0 or k == len(e) - 1 and h[k] == 1) and abs((u - q[k]) @ d) > 2: continue   # beyond the end of the traced line
                n = np.array([-d[1], d[0]]); out.append(self.one(cam, i[j], Y[j], m, n, (u - q[k]) @ n, w, t))
        return out

    def one(self, cam, i, X, m, n, r, w, t):
        s = cam.scale(X); g = np.array([(cam(X + d)[0] - cam(X - d)[0]) @ n / 2 for d in np.eye(3)]) * m / s; return i, g, r / s, w, t

    def solve(self, rounds=14, smooth=6.0, keep=60.0, sigma=3.0):
        n = self.n; P = self.P0.copy(); St = self.S.T @ self.S / smooth ** 2 + np.eye(n) / keep ** 2; H0 = np.kron(np.eye(3), St); H0[np.nonzero(self.mid)[0], np.nonzero(self.mid)[0]] += 1e6
        Hf = np.kron(np.eye(3), self.H)
        for k in range(rounds):
            M = self.rows(P); H = H0 + Hf; g = H0 @ (P - self.P0).T.ravel() + Hf @ P.T.ravel(); cap = max(120 * .6 ** k, 12)
            J = np.zeros((len(M), 3 * n)); r = np.array([q[2] for q in M]); w = np.array([q[3] for q in M]) / sigma ** 2 / np.sqrt(1 + (r / cap) ** 2)
            for q, (i, d, *_ ) in enumerate(M): J[q, :n] = self.Lx[i] * d[0]; J[q, n:2 * n] = self.Ly[i] * d[1]; J[q, 2 * n:] = self.Ly[i] * d[2]
            H += (J.T * w) @ J; g += (J.T * w) @ r; P = P - np.linalg.solve(H, g).reshape(3, n).T
        return P, self.rows(P)


if __name__ == '__main__':
    car = sys.argv[1]; sys.path[:0] = [HERE, os.path.join(HERE, 'cars')]; mod = importlib.import_module(car); c = mod.cage(fitted=False); f = Fit(c, cameras(f'{HERE}/cars/{car}_cams.json'), mod.TRACE, getattr(mod, 'FAIR', 0)); before = f.rows(c.P); P, after = f.solve(int(sys.argv[2]) if len(sys.argv) > 2 else 14, **getattr(mod, 'FIT', {}))
    for t, (v, what, *_) in enumerate(mod.TRACE): a, b = [np.abs([q[2] for q in m if q[4] == t]) for m in (before, after)]; print(f'{v or "":3s}{str(what):24s} {len(b):3d} points  mean {a.mean() if len(a) else np.nan:5.0f} -> {b.mean() if len(b) else np.nan:4.1f} mm   worst {b.max() if len(b) else np.nan:4.0f}')
    d = np.linalg.norm(P - c.P, axis=1); print('moved: median', d.mean().round(1), 'most', np.sort(d)[-4:].round(), ' all lines: median error', np.median(np.abs([q[2] for q in after])).round(1), 'mm'); c.save(car, P)
