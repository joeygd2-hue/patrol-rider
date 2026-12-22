"""Traffic version of a finished police car: python civ.py <body id> [--cache file.pkl] [--parts]

Reads the shipped pack of the police car, leaves out what nobody sees on a passing car (cabin, brakes, small parts) and
what only the police have (`drop`), gives it civilian wheels, reduces it and writes src/shared/CarMeshes/civ_<body id>.
The game draws the windows of traffic opaque and merges everything into at most ten MeshParts (client/CarMesh/MeshFactory).
"""
import argparse, os, pickle, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.normpath(os.path.join(HERE, '..', '..', '..')); sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'vehicle')]
import meshpack  # noqa: E402
from slim import slim  # noqa: E402
from surf import Mesh, facet, join, norm  # noqa: E402

MM = 280.0
# car: the police pack. drop: boxes ((x0, x1), (y0, y1), (z0, z1)) in mm, z from the middle of the wheelbase, nose at -z;
# a loose piece of trim or metal whose middle lies in one is left out. wheel: another car's rim.
# fine: factor on ERROR, body: the same for the painted parts only. police: a parked patrol car, keeps its equipment and its doors as a part of their own (white in the game).
CIVS = {
    'sedan': dict(car='sentinel_pi', wheel='mustero', drop=[((-1000, -780), (1080, 1340), (-930, -740)), ((-200, -160), (1150, 1650), (2000, 2120))]),
    'suv': dict(car='outrider', wheel='mustero', drop=[((-960, -800), (1170, 1400), (-1000, -860))]),
    'fullsize': dict(car='bastion', wheel='warden', drop=[((-600, -500), (1750, 1900), (-300, 0)), ((-900, -780), (1370, 1500), (-1060, -900)), ((780, 900), (1370, 1500), (-1060, -900))]),
    'midsize': dict(car='dart', wheel='stratos', drop=[((-960, -820), (1060, 1250), (-830, -720)), ((-200, -160), (1080, 1600), (2100, 2220))]),
    'classic': dict(car='sentinel', fine=.6, drop=[((-20, 20), (1200, 1400), (1900, 2020)), ((-1000, -820), (1030, 1300), (-850, -640)), ((-340, 340), (1020, 1250), (2080, 2130))]),
    'charger': dict(car='patrolman', wheel='warden', body=.5, drop=[((-860, -650), (1080, 1300), (-860, -690))]),
    'muscle': dict(car='mustero'),
    'coupe': dict(car='stratos'),
    'police': dict(car='patrolman', police=True, body=.3),
}
SMALL = 45.0     # mm: loose pieces with a smaller diagonal are left out
ERROR = {'Body': 14.0, 'Trim': 30.0, 'Metal': 30.0, 'Glass': 10.0, 'WheelRim': 16.0, 'RearRim': 16.0}   # not a distance: summed over every surface a point has replaced


def load(car):
    p = meshpack.read_pack(os.path.join(ROOT, 'src', 'shared', 'CarMeshes', car)); out = {}
    for n, q in p['parts'].items(): out[n] = (Mesh(q['verts'] * MM, q['tris'], q['normals'], None if q['colors'] is None else q['colors'] / 255.0), q['mirror'])
    return out, p['empties']


def pieces(m):
    """Number of the loose piece of every triangle."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    at = np.unique(np.round(m.V, 1), axis=0, return_inverse=True)[1].reshape(-1); n = at.max() + 1; T = at[m.F]
    k = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)), directed=False)[1]
    return np.unique(k[T[:, 0]], return_inverse=True)[1].reshape(-1)


def boxes(m):
    k = pieces(m); n = k.max() + 1; lo = np.full((n, 3), 1e9); hi = -lo
    for i in range(3): np.minimum.at(lo, k, m.V[m.F[:, i]]); np.maximum.at(hi, k, m.V[m.F[:, i]])
    return k, lo, hi


def thin(m, drop=(), small=SMALL):
    if not len(m): return m
    k, lo, hi = boxes(m); mid = (lo + hi) / 2; bad = np.linalg.norm(hi - lo, axis=1) < small
    for b in drop: bad |= np.all([(mid[:, i] >= b[i][0]) & (mid[:, i] <= b[i][1]) for i in range(3)], axis=0)
    return m.keep(~bad[k])


def directions(n, low=-.35):
    """Evenly spread view directions, down to a little below the horizon."""
    i = np.arange(n) + .5; y = 1 - 2 * i / n; a = np.pi * (1 + 5 ** .5) * i; r = np.sqrt(1 - y * y); D = np.stack([r * np.cos(a), y, r * np.sin(a)], 1); return D[D[:, 1] > low]


def seen(meshes, wheel=False, count=140):
    """The meshes without the triangles that no view direction reaches (windows count as solid)."""
    import bpy  # noqa: F401  (brings mathutils)
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V = np.concatenate([m.V for m in meshes]); o = np.cumsum([0] + [len(m.V) for m in meshes]); F = np.concatenate([m.F + k for m, k in zip(meshes, o)]); tree = BVHTree.FromPolygons(V.tolist(), F.tolist())
    D = directions(count, -1 if wheel else -.35); D = D[D[:, 0] > .15] if wheel else D; out = []
    for m in meshes:
        a, b, c = (m.V[m.F[:, i]] for i in range(3)); n = norm(np.cross(b - a, c - a)); keep = np.zeros(len(m.F), bool)
        for t in range(len(m.F)):
            ds = D[D @ n[t] > .06]; pts = [(a[t] * p + b[t] * q + c[t] * r) + n[t] * .4 for p, q, r in ((1 / 3, 1 / 3, 1 / 3), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8))]
            for p in pts:
                v = Vector(p)
                if any(tree.ray_cast(v, Vector(d))[0] is None for d in ds): keep[t] = True; break
        out.append(m.keep(keep) if keep.any() else m.keep(slice(0, 0)))
    return out


def crush(m, error, crease=38.0):
    """Reduction for small hard parts: vertices are joined by place and colour, the shading is made new afterwards."""
    if not len(m): return m
    key = np.concatenate([np.round(m.V, 1)] + ([np.round(m.C * 255)] if m.C is not None else []), 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); F = inv.reshape(-1)[m.F]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])]; q = slim(Mesh(m.V[first], F, None, None if m.C is None else m.C[first]), error, angle=80, edge_max=1500, border=1.0); r = facet(q, crease)
    if q.C is not None: r.C = np.zeros_like(r.V); r.C[r.F] = q.C[q.F]
    return r


def relight(m, source):
    """Vertex normals from the nearest place on the unreduced surface that faces the same way, so highlights stay smooth."""
    import bpy  # noqa: F401
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V, F = source.V, source.F; tree = BVHTree.FromPolygons(V.tolist(), F.tolist()); fn = norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); N = m.N.copy()
    for i, p in enumerate(m.V):
        best = None
        for q, _, t, d in tree.find_nearest_range(Vector(p), 14.0):
            if fn[t] @ m.N[i] > .75 and (best is None or d < best[0]): best = (d, t, np.array(q))
        if best:
            a, b, c = V[F[best[1]]]; q = best[2]; n = np.cross(b - a, c - a); k = n @ n; u, v, w = np.cross(c - b, q - b) @ n / k, np.cross(a - c, q - c) @ n / k, np.cross(b - a, q - a) @ n / k; x = np.clip([u, v, w], 0, 1) @ source.N[F[best[1]]]
            if np.linalg.norm(x) > .3: N[i] = x / np.linalg.norm(x)
    return Mesh(m.V, m.F, N, m.C)


def tyre(width, radius, rim):
    """A plain tyre: rounded shoulders, 28 sides, open on the hidden inner side."""
    w, r = width / 2, radius; prof = np.array([(-w * .8, r - 18), (-w * .62, r), (w * .62, r), (w * .86, r - 14), (w, r - 48), (w * .93, rim + 18), (w * .72, rim - 4)]); n = 28; a = np.arange(n) * 2 * np.pi / n
    V = np.stack([np.repeat(prof[:, 0], n), np.outer(prof[:, 1], np.cos(a)).ravel(), np.outer(prof[:, 1], np.sin(a)).ravel()], 1); F = []
    for i in range(len(prof) - 1):
        for j in range(n): p, q = i * n + j, i * n + (j + 1) % n; F += [(p, p + n, q), (q, p + n, q + n)]
    m = Mesh(V, F); out = (norm(np.cross(V[m.F[:, 1]] - V[m.F[:, 0]], V[m.F[:, 2]] - V[m.F[:, 0]])) * (m.centers() * (0, 1, 1))).sum() > 0; m = m if out else Mesh(V, m.F[:, ::-1]); m = facet(m, 60); g = np.where(np.linalg.norm(m.V[:, 1:], axis=1) > r - 30, 20, 30)[:, None] / 255; m.C = np.tile(g, (1, 3)); return m


def job(a): n, m, e = a; return n, crush(m, e) if n in ('Trim', 'Metal') or n.endswith('Rim') else relight(crush(m, e), m)


def build(body):
    c = CIVS[body]; P, E = load(c['car']); out = {}; body_parts = [n for n in P if n.startswith('Body') and not (c.get('police') and n == 'Body_door')]
    right = lambda m, mirror: m if mirror else m.keep(m.V[m.F][:, :, 0].max(1) > 1)
    out['Body'] = (join(*[right(*P[n]) for n in body_parts]), True)
    if c.get('police'): out['Body_door'] = (right(*P['Body_door']), True)
    for n in ('Trim', 'Metal'): out[n] = (thin(P[n][0], c.get('drop', ())), False)
    out['Glass'] = P['Glass']
    for n, v in P.items():
        if n in meshpack.LAMPS or n in ('PlateRear', 'PlateFront'): out[n] = v
    rims = P
    if c.get('wheel'):
        rims = load(c['wheel'])[0]
    names = [n for n in out if not n.startswith('Plate')]; whole = [join(out[n][0], out[n][0].mirrored()) if out[n][1] else out[n][0] for n in names]; vis = seen(whole)
    for n, m in zip(names, vis): out[n] = (m.keep(m.V[m.F][:, :, 0].max(1) > 1) if out[n][1] else m, out[n][1])
    for ax in ('Wheel', 'Rear'):
        if ax + 'Tire' not in P: continue
        own = P[ax + 'Tire'][0]; src = ax if ax + 'Tire' in rims else 'Wheel'; r = lambda m: np.linalg.norm(m.V[:, 1:], axis=1).max(); w = lambda m: np.ptp(m.V[:, 0])
        T, R = rims[src + 'Tire'][0], rims[src + 'Rim'][0]; k = r(own) / r(T); R = R.transform(np.diag([w(own) / w(T), k, k])); tire = tyre(w(own), r(own), r(R))
        out[ax + 'Rim'] = (seen([thin(R, small=30), tire], wheel=True)[0], False); out[ax + 'Tire'] = (tire, False)
    with ProcessPoolExecutor(2) as ex: red = dict(ex.map(job, [(n, m, ERROR.get(n[:4] if n.startswith('Body') else n, 2.5) * c.get('body' if n.startswith('Body') and 'body' in c else 'fine', 1)) for n, (m, _) in out.items() if not n.startswith('Plate') and not n.endswith('Tire')]))
    return {n: (red.get(n, m), mirror) for n, (m, mirror) in out.items()}, {k: v for k, v in E.items() if k in ('WheelFL', 'WheelFR', 'WheelRL', 'WheelRR') or c.get('police') and k == 'LightbarMount'}


def write(body, P, E):
    V = np.concatenate([P[n][0].V for n in ('Body', 'Trim')]); mid = np.array([0, 0, (V[:, 2].min() + V[:, 2].max()) / 2]); parts = []   # origin: the middle of the body, as for the part-built traffic
    P = {n: (m if n.startswith(('Wheel', 'Rear')) else m.moved(-mid), k) for n, (m, k) in P.items()}; E = {k: (*(np.array(v[:3]) - mid / MM), *v[3:]) for k, v in E.items()}
    for n, (m, mirror) in P.items():
        if mirror: parts.append(meshpack.right_half(n, m.V / MM, m.F, m.N))
        else: parts.append(meshpack.part(n, m.V / MM, m.F, m.N, m.C if n in ('Trim', 'Metal', 'WheelTire', 'RearTire') else None))
    return meshpack.write_pack(os.path.join(ROOT, 'src', 'shared', 'CarMeshes', 'civ_' + body), parts, E)


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('body'); p.add_argument('--cache'); p.add_argument('--parts', action='store_true', help='list the loose pieces of trim and metal, to find what to drop'); a = p.parse_args(); t = time.time()
    if a.parts:
        P, _ = load(CIVS[a.body]['car'])
        for n in ('Trim', 'Metal'):
            k, lo, hi = boxes(P[n][0]); size = hi - lo; count = np.bincount(k)
            for i in np.argsort(-count):
                if np.linalg.norm(size[i]) >= SMALL and hi[i, 0] > 0: print(n, 'triangles', count[i], 'middle', *np.round((lo[i] + hi[i]) / 2).astype(int), 'size', *np.round(size[i]).astype(int))
        sys.exit()
    P, E = build(a.body); drawn = {n: len(m) * (2 if mirror else 4 if n == 'WheelRim' and 'RearRim' not in P or n == 'WheelTire' and 'RearTire' not in P else 2 if n.startswith(('Wheel', 'Rear')) else 1) for n, (m, mirror) in P.items()}
    r = write(a.body, P, E); print(a.body, 'in', round(time.time() - t), 's,', sum(drawn.values()), 'triangles drawn', drawn, r['bytes'] // 1024, 'KB, problems:', r['problems'])
    if a.cache:
        wb = abs(E['WheelFR'][2]) * MM; shift = np.array([0, 0, wb]); Q = {}
        for n, (m, mirror) in P.items(): Q[n] = (m if n.startswith(('Wheel', 'Rear')) else m.moved(shift), 'half' if mirror else 'local' if n.startswith(('Wheel', 'Rear')) else 'whole')
        pickle.dump((Q, {}, {ax: tuple(np.array(E['Wheel' + ax + 'R'][:3]) * MM + shift) for ax in 'FR'}), open(a.cache, 'wb'))
