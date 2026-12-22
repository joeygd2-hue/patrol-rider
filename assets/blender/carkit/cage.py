"""Control cage of a car body: a box grid (side band, front, rear, top) whose smooth surface passes through measured points.

A car gives: `sta` (z of the side stations), `rows` (bottom to belt: x, y and optional dz along z), `front` and `rear`
(per row: x, y, z of four columns from the centre outwards) and `top` (per station: rail, two inner points, centre).
"""
import hashlib, json, os
import numpy as np
from surf import catmull_clark, fit_cage, Mesh, pchip, split_normals


class Cage:
    def __init__(self, sta, rows, front, rear, top, crease_rows=(), crease_cols=(), crease_sta=(), crease_vert=()):
        ns, nr = len(sta), len(rows); nf = len(front[0]); self.ns, self.nr, self.nf = ns, nr, nf; sta = np.asarray(sta, float)
        band = np.zeros((nr, nf + ns + nf, 3))
        for r, row in enumerate(rows):
            z = np.array([k[0] for k in row], float); x = pchip(z, [k[1] for k in row], sta); y = pchip(z, [k[2] for k in row], sta)
            dz = pchip(z, [k[3] if len(k) > 3 else 0 for k in row], sta)
            band[r, :nf] = np.asarray(front[r], float); band[r, nf:nf + ns] = np.stack([x, y, sta + dz], 1); band[r, nf + ns:] = np.asarray(rear[r], float)[::-1]
        top = np.asarray(top, float)  # (ns - 2, nf, 3): columns from the rail to the centre
        assert top.shape == (ns - 2, nf, 3), top.shape
        self.band, self.top = band, top; np_ = nf + ns + nf
        vid = lambda r, p: r * np_ + p
        base = nr * np_; tid = lambda i, c: base + i * nf + c
        P = np.concatenate([band.reshape(-1, 3), top.reshape(-1, 3)]); Q = []
        for r in range(nr - 1):
            for p in range(np_ - 1): Q.append((vid(r, p), vid(r + 1, p), vid(r + 1, p + 1), vid(r, p + 1)))
        R = nr - 1
        def T(i, c):  # top grid incl. borders: i = station, c = -1 belt, 0 rail .. nf-1 centre
            if c < 0: return vid(R, nf + i)
            if i == 0: return vid(R, nf - 1 - c)
            if i == ns - 1: return vid(R, nf + ns + c)
            return tid(i - 1, c)
        for i in range(ns - 1):
            for c in range(-1, nf - 1): Q.append((T(i, c), T(i, c + 1), T(i + 1, c + 1), T(i + 1, c)))
        # quads are wound for x >= 0: check outside below
        Q = np.array(Q); self.T = T; self.vid = vid; cr = {}
        for r, a, b, s in crease_rows:       # along the car on row r, stations a..b (perimeter indices may be 'F'/'R')
            pa = 0 if a == 'F' else nf + a; pb = np_ - 1 if b == 'R' else nf + b
            for p in range(pa, pb): cr[(vid(r, p), vid(r, p + 1))] = s
        for c, a, b, s in crease_cols:       # along the car on top column c
            for i in range(a, b): cr[(T(i, c), T(i + 1, c))] = s
        for i, a, b, s in crease_sta:        # across the top at station i, columns a..b
            for c in range(a, b): cr[(T(i, c), T(i, c + 1))] = s
        for p, a, b, s in crease_vert:       # down the band at perimeter index p ('f' / 'r' = front / rear corner), rows a..b
            q = nf if p == 'f' else nf + ns - 1 if p == 'r' else p
            for r in range(a, b): cr[(vid(r, q), vid(r + 1, q))] = s
        self.P, self.Q, self.crease = P, Q, cr

    # ---- result of cagefit.py: fitted points for exactly these tables
    def _file(self, car): return os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cars', car + '_cage.json')

    def _key(self): return hashlib.md5(np.round(self.P, 3).tobytes()).hexdigest()[:12]

    def save(self, car, P): json.dump({'tables': self._key(), 'P': np.round(P, 1).tolist()}, open(self._file(car), 'w')); print('wrote', car + '_cage.json')

    def load(self, car):
        d = json.load(open(self._file(car)))
        if d['tables'] != self._key(): raise SystemExit(f'the tables of {car} changed: run python cagefit.py {car}')
        self.P = np.array(d['P'], float); self.P[np.abs(self.P[:, 0]) < 1, 0] = 0; n = self.band.shape[0] * self.band.shape[1]; self.band, self.top = self.P[:n].reshape(self.band.shape), self.P[n:].reshape(self.top.shape); return self

    def full(self):
        """Mirrored cage; the centre points (x = 0) are shared."""
        P, Q, cr = self.P, self.Q, self.crease; n = len(P); mid = np.abs(P[:, 0]) < 1e-6; m = np.where(mid, np.arange(n), 0); k = n
        for i in range(n):
            if not mid[i]: m[i] = k; k += 1
        P2 = P[~mid].copy(); P2[:, 0] *= -1
        return np.concatenate([P, P2]), np.concatenate([Q, m[Q][:, ::-1]]), {**cr, **{(m[a], m[b]): s for (a, b), s in cr.items()}}

    def surface(self, levels=2, fit=True, shape=None):
        """Smooth half body (x >= 0) as a Mesh with clean normals. `shape` may move the points of the full surface.
        A crease of 3 or more is also a hard line in the shading."""
        P, Q, cr = self.full(); C = fit_cage(P, Q, cr, levels, rounds=14, relax=.8) if fit else P
        S, q, hard = catmull_clark(C, Q, cr, levels, left=True); T = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]); m = Mesh(S, T)
        side = np.abs(m.V[:, 0]) > np.abs(m.V[:, 0]).max() * .9
        if (m.N[side, 0] * m.V[side, 0]).sum() < 0: q = q[:, ::-1]
        a, b, c, d = (S[q[:, i]] for i in range(4)); short = np.linalg.norm(a - c, axis=1) <= np.linalg.norm(b - d, axis=1)
        T = np.concatenate([q[short][:, [0, 1, 2]], q[short][:, [0, 2, 3]], q[~short][:, [0, 1, 3]], q[~short][:, [1, 2, 3]]])
        if shape is not None: S = shape(S, Mesh(S, T).N)
        m = Mesh(S, T); m = split_normals(m, hard) if hard else m; h = m.keep(m.centers()[:, 0] > 0); h.V[np.abs(h.V[:, 0]) < 1e-3, 0] = 0; h.N[h.V[:, 0] == 0, 0] = 0
        h.N /= np.linalg.norm(h.N, axis=1, keepdims=True); self.fitted = C; return h
