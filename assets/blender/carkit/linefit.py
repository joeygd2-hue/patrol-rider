"""Second step after photofit.py: cameras from whole LINES, not only from points. python linefit.py cars/<id>_fit.json   (a few seconds)

A car is symmetric. A line that runs across it (lip over the lamps, bumper edge, spoiler edge) is the same curve on both sides, in every photo.
That holds a camera far better than single points: small yaw errors show up as a left half that lies before the right half. Use it when the
points agree to 2 px but lines measured on the left and on the right side of the same photo differ by more than 20 mm.

"lines" in the fit file: {name: {"axis": "x" (across, default) or "z" (along the side, one side only), "to": last x in mm ("from" and "to" for z),
"step": mm between nodes (default 80), "start": [y, z] at the middle (axis z: [x, y]), "x": [value, tolerance, from z] = known width there,
"F": [[u, v], ...], "K": ..., ...}}. Trace each line as a chain of pixels, as long as it is visible; both halves in one chain. Only the distance
across a line counts. Reads and rewrites cars/<id>_cams.json (`photofit.py` first) and prints the course of every line in mm: the first numbers for the cage."""
import json, sys
import numpy as np
from scipy.optimize import least_squares
from scipy.optimize._numdiff import approx_derivative, group_columns
from scipy.sparse import csr_matrix, lil_matrix
from scipy.spatial.transform import Rotation as Ro


def away(uv, Q):
    """Signed distance of points from a chain; 0 beyond its ends."""
    a, b = Q[:-1], Q[1:]; e = b - a; n = np.linalg.norm(e, axis=1); d = uv[:, None] - a; h = (d * e).sum(2) / n ** 2; r = np.linalg.norm(d - np.clip(h, 0, 1)[..., None] * e, axis=2); j = r.argmin(1); i = np.arange(len(uv)); s = (e[j, 0] * d[i, j, 1] - e[j, 1] * d[i, j, 0]) / n[j]
    return np.where(((j == 0) & (h[i, j] < 0)) | ((j == len(e) - 1) & (h[i, j] > 1)), 0, np.clip(s, -40, 40))


def soft(r, s): a = np.abs(r); return np.sign(r) * np.where(a < s, a, np.sqrt(np.maximum(2 * s * a - s * s, 0)))


def solve(path, rounds=120):
    d = json.load(open(path)); out = path.replace('_fit.json', '_cams.json'); s = json.load(open(out)); ph = list(d['photos']); PT = d['points']; names = [n for n in PT if n in s['points']]; L = d['lines']
    pp = np.array([s['pp'][p] for p in ph]); side = np.array([s['side'][p] for p in ph]); P0 = np.array([s['points'][n] for n in names]); nc = len(ph); grid, at, o, x0 = {}, {}, 8 * nc + 3 * len(names), [np.array([s['C'][p] for p in ph]).ravel(), P0.ravel() / 1000]
    for n, l in L.items():
        ax = l.get('axis', 'x'); g = np.arange(l.get('from', 0), l['to'] + 1, l.get('step', 80), dtype=float); grid[n] = (ax, g); at[n] = (o, len(g)); o += 2 * len(g); q = np.tile(np.array(l['start'], float), (len(g), 1))
        if ax == 'x': q[:, 1] += (160 if q[0, 1] < 1500 else -160) * (g / 850) ** 2
        x0.append(q.ravel() / 1000)
    def proj(c, k, X): Y = Ro.from_rotvec(c[1:4]).apply(X * (-side[k], 1, 1)) + c[4:7] * 1000; return pp[k] + np.stack([c[0] * 1000 * Y[:, 0] / Y[:, 2], c[7] * 100 - c[0] * 1000 * Y[:, 1] / Y[:, 2]], 1)
    obs = [(i, ph.index(k[0]), -1 if k.endswith('2') else 1, v) for i, n in enumerate(names) for k, v in PT[n].items() if k not in ('guess', 'fix', 'weight') and k[0] in ph]
    I, K, M = (np.array([q[j] for q in obs]) for j in range(3)); UV = np.array([q[3] for q in obs], float); M = np.stack([M, 0 * M + 1, 0 * M + 1], 1); W = np.array([PT[n].get('weight', 1) for n in names])[I]
    def parts(x): return x[:8 * nc].reshape(nc, 8), x[8 * nc:8 * nc + 3 * len(names)].reshape(-1, 3) * 1000, {n: x[a:a + 2 * m].reshape(m, 2) * 1000 for n, (a, m) in at.items()}
    def world(n, Y): ax, g = grid[n]; return np.stack([g, Y[:, 0], Y[:, 1]], 1) if ax == 'x' else np.stack([Y[:, 0], Y[:, 1], g], 1)
    def lines(C, Y): return {(n, p, m): away(proj(C[k], k, world(n, Y[n]) * (m, 1, 1)), np.array(L[n][p], float)) for n in grid for k, p in enumerate(ph) if p in L[n] for m in ((1,) if grid[n][0] == 'z' else (1, -1))}
    def points(C, P, k): j = K == k; return proj(C[k], k, P[I[j]] * M[j]) - UV[j]
    def blocks(x):
        """The residuals in blocks: (values, camera or None, first parameter per value or None, how many parameters from there)."""
        C, P, Y = parts(x); p0 = 8 * nc
        for k in range(nc): yield (soft(points(C, P, k), 2.) * W[K == k][:, None]).ravel(), k, np.repeat(p0 + 3 * I[K == k], 2), 3
        for (n, p, m), v in lines(C, Y).items(): yield soft(v, 1.5), ph.index(p), at[n][0] + 2 * np.arange(len(v)), 2
        yield (P - P0).ravel() / 400, None, p0 + np.arange(P.size), 1
        for n, (ax, g) in grid.items():
            v = np.diff(np.diff(Y[n], axis=0) / np.diff(g)[:, None], axis=0) * 8; yield v.ravel(), None, np.repeat(at[n][0] + 2 * np.arange(len(v)), 2), 6                   # stiffness
            if ax == 'x': yield (Y[n][1] - Y[n][0]) / 6, None, np.full(2, at[n][0]), 4                                                                       # level at the middle
            if 'x' in L[n]: v, tol, z = L[n]['x']; j = np.nonzero(g >= z)[0]; yield (Y[n][j, 0] - v) / tol, None, at[n][0] + 2 * j, 1
        q = [(i, a, v) for i, n in enumerate(names) for a, v in enumerate(PT[n].get('fix') or ()) if v is not None]; yield np.array([(P[i, a] - v) / 4 for i, a, v in q]), None, np.array([p0 + 3 * i + a for i, a, _ in q], int), 1
        for k, p in enumerate(ph):
            f = d['photos'][p].get('focal'); yield np.array([C[k, 7] * d['photos'][p].get('centre', 2.5), (C[k, 0] * 1000 / f - 1) * d['photos'][p].get('sure', 60) if f else 0.]), k, None, 0
            for c in d.get('circles', {}).values():
                if p in c: a = np.linspace(0, 2 * np.pi, 48, endpoint=False); X = np.array(c['at'], float) + np.stack([0 * a, c['r'] * np.sin(a), c['r'] * np.cos(a)], 1); u = proj(C[k], k, X); yield soft(away(np.array(c[p], float), np.r_[u, u[:1]]), 1.5) * 1.5, k, None, 0
    res = lambda x: np.concatenate([b[0] for b in blocks(x)]); x0 = np.concatenate(x0); B = list(blocks(x0)); S = lil_matrix((sum(len(b[0]) for b in B), len(x0)), dtype=int); r = 0
    for v, k, first, n in B:
        if k is not None: S[r:r + len(v), 8 * k:8 * k + 8] = 1
        for j in range(n): S[r + np.arange(len(v)), first + j] = 1
        r += len(v)
    S = csr_matrix(S); G = group_columns(S); jac = lambda x: approx_derivative(res, x, sparsity=(S, G)).toarray()
    f = least_squares(res, x0, jac=jac, x_scale='jac', max_nfev=rounds); C, P, Y = parts(f.x); print('cost', round(f.cost, 1), 'rounds', f.nfev, '' if f.nfev < rounds else '(not finished: run again)')
    for k, p in enumerate(ph):
        e = np.linalg.norm(points(C, P, k), axis=1); j = np.nonzero(K == k)[0]; eye = -Ro.from_rotvec(C[k, 1:4]).as_matrix().T @ C[k, 4:7] * 1000 * (-1, 1, 1); print(p, 'focal px', round(C[k, 0] * 1000), 'eye', eye.round().tolist(), 'median error px', np.median(e).round(1), 'worst', [(names[I[j[q]]], round(float(e[q]), 1)) for q in np.argsort(-e)[:4]])
    r = lines(C, Y)
    for n in grid: print(f'{n:10s}', ' '.join(f'{p}{"2" if m < 0 else " "} {np.abs(v).mean():.1f}px' for (q, p, m), v in r.items() if q == n)); print('   ', world(n, Y[n]).round().astype(int).tolist())
    s['C'] = {p: [round(float(v), 6) for v in C[k]] for k, p in enumerate(ph)}; s['points'] = {n: P[i].round(1).tolist() for i, n in enumerate(names)}; json.dump(s, open(out, 'w'), indent=1); print('wrote', out)


if __name__ == '__main__': solve(sys.argv[1])
