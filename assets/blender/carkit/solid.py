"""Bodies from outlines: solids described by distance fields, turned into a clean mesh (numpy only).

side / top / front take a closed outline and make an endless prism of it; `both` keeps what lies in all of them, with one edge
radius, `either` melts solids together, `nets` turns the result into a Mesh whose normals come from the field (calm reflections).
"""
import numpy as np
from surf import Mesh, cut, norm, sd_poly


def sym(points):
    """Closed outline from its right half (x >= 0), listed from one end of the centre line to the other."""
    P = np.asarray(points, float); Q = np.concatenate([P, (P * (-1, 1))[::-1]]); return Q[np.linalg.norm(Q - np.roll(Q, 1, 0), axis=1) > 1e-6]


def side(poly):
    """Outline as (z, y)."""
    P = np.asarray(poly, float); return lambda X: sd_poly(X[:, [2, 1]], P)


def front(half):
    """Right half of the cross-section as (x, y), from the bottom to the top."""
    P = sym(half); return lambda X: sd_poly(X[:, [0, 1]], P)


def top(half, lean=None):
    """Right half of the plan as (x, z). lean(y): moves the plan to the rear with the height, for a sloping, curved windscreen."""
    P = sym(half)
    def f(X): Q = X[:, [0, 2]].copy(); Q[:, 1] -= 0 if lean is None else lean(X[:, 1]); return sd_poly(Q, P)
    return f


def both(r, *fields):
    def f(X):
        a = np.stack([g(X) for g in fields]) + r; return np.minimum(a.max(0), 0) + np.linalg.norm(np.maximum(a, 0), axis=0) - r
    return f


def either(r, *fields):
    g = both(r, *[lambda X, h=h: -h(X) for h in fields]); return lambda X: -g(X)


def nets(field, lo, hi, cell, rounds=8):
    """Surface of field = 0 inside the box lo..hi (surface nets), every vertex pulled onto the field, only x >= 0."""
    ax = [np.arange(a, b + cell, cell) for a, b in zip((-1.5 * cell, *lo[1:]), hi)]; n = [len(a) for a in ax]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    v = np.concatenate([field(G[i:i + 200000]) for i in range(0, len(G), 200000)]).reshape(n); s = v < 0; c = [k - 1 for k in n]; total = np.zeros((*c, 3)); hits = np.zeros(c)
    corner = lambda o, A: A[o[0]:o[0] + c[0], o[1]:o[1] + c[1], o[2]:o[2] + c[2]]
    for a in range(3):
        for p in range(4):
            o = [0, 0, 0]; o[(a + 1) % 3], o[(a + 2) % 3] = p & 1, p >> 1; q = list(o); q[a] = 1; A, B = corner(o, v), corner(q, v); x = (A < 0) != (B < 0); t = np.where(x, A / np.where(x, A - B, 1), 0)
            for i in range(3): total[..., i] += x * (o[i] + (t if i == a else 0))
            hits += x
    on = hits > 0; idx = np.full(c, -1); idx[on] = np.arange(on.sum()); cells = np.argwhere(on); V = np.array([a[0] for a in ax]) + (cells + total[on] / hits[on][:, None]) * cell; F = []
    for a in range(3):
        b, d = (a + 1) % 3, (a + 2) % 3; A = [slice(None)] * 3; B = [slice(None)] * 3; A[a] = slice(0, -1); B[a] = slice(1, None); x = np.argwhere(s[tuple(A)] != s[tuple(B)]); x = x[(x[:, b] > 0) & (x[:, d] > 0) & (x[:, b] < c[b]) & (x[:, d] < c[d])]
        e = np.eye(3, dtype=int); q = [idx[tuple((x - u * e[b] - w * e[d]).T)] for u, w in ((0, 0), (1, 0), (1, 1), (0, 1))]; turn = s[tuple(x.T)]; Q = np.stack(q, 1); Q = np.where(turn[:, None], Q, Q[:, ::-1]); F += [Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]
    F = np.concatenate(F); h = cell * .02; E = np.eye(3) * h; grad = lambda P: np.stack([field(P + e) - field(P - e) for e in E], 1) / (2 * h)
    for _ in range(rounds):
        g = grad(V); step = (field(V) / np.maximum((g * g).sum(1), .05))[:, None] * g; V = V - np.clip(step, -cell / 2, cell / 2)
    # the shorter diagonal of every quad follows the shape better
    m = Mesh(V, F, norm(grad(V))); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (fn * m.N[F].mean(1)).sum() < 0: m.F = m.F[:, ::-1]
    m = m.keep(m.area() > 1e-3); return cut(m, lambda q: -q.V[:, 0] - 1e-4)[0]
