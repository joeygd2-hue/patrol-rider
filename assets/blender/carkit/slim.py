"""Triangle reduction: quadric edge collapse that keeps outlines, hard edges, colours and the original normals."""
import heapq
import numpy as np
from surf import Mesh, norm, weld


def slim(mesh, error=.6, angle=14.0, edge_max=400.0, border=3.0, bend=None):
    """Collapses edges while the surface stays within `error` mm and its shading normals within `angle` degrees. `bend`: the shading at the place
    of a removed vertex may turn by this many degrees at most, that keeps highlights on tight folds straight."""
    m = weld(mesh)
    if len(m.F) < 8: return m
    V, F, N, C = m.V.copy(), m.F.copy(), m.N.copy(), m.C; nf = len(F)
    # vertices split by normal or colour share a position: treat borders and splits as fixed lines
    _, w = np.unique(np.round(V, 2), axis=0, return_inverse=True); w = w.reshape(-1); copies = np.bincount(w)[w]
    faces = [set() for _ in V]
    for t, f in enumerate(F):
        for v in f: faces[v].add(t)
    Q = np.zeros((len(V), 4, 4)); a, b, c = (V[F[:, i]] for i in range(3)); fn = np.cross(b - a, c - a); ar = np.linalg.norm(fn, axis=1); fn = norm(fn); pl = np.concatenate([fn, -(fn * a).sum(1)[:, None]], 1); K = np.einsum('ij,ik->ijk', pl, pl)
    for i in range(3): np.add.at(Q, F[:, i], K)
    E = {}
    for t, f in enumerate(F):
        for i in range(3): E.setdefault(tuple(sorted((int(f[i]), int(f[(i + 1) % 3])))), []).append(t)
    rim = np.zeros(len(V), bool)
    for (p, q), ts in E.items():
        if len(ts) == 1:
            rim[[p, q]] = True; e = V[q] - V[p]; n = norm(np.cross(e, fn[ts[0]])); P = np.append(n, -n @ V[p]); K1 = np.outer(P, P) * border; Q[p] += K1; Q[q] += K1
    fold = np.cos(np.radians(bend or 0)); lim = np.cos(np.radians(angle)); dead = np.zeros(nf, bool); gone = np.zeros(len(V), bool); stamp = np.zeros(len(V), int); on_rim = {e for e, ts in E.items() if len(ts) == 1}; near = [set() for _ in V]
    for p, q in E: near[p].add(q); near[q].add(p)
    heap = []

    def cost(p, q):
        """Collapse p into q (q keeps its place, so split vertices and outlines stay exact)."""
        if copies[p] > 1 and not (rim[p]): return None
        if rim[p] and (tuple(sorted((p, q))) not in on_rim): return None
        if N[p] @ N[q] < lim or (V[p] - V[q]) @ (V[p] - V[q]) > edge_max ** 2: return None
        if C is not None and np.abs(C[p] - C[q]).max() > .03: return None
        x = np.append(V[q], 1); e = x @ (Q[p] + Q[q]) @ x
        return e if e < error ** 2 else None

    twin = {}
    for i, k in enumerate(w): twin.setdefault(k, []).append(i)

    def push(p, q):
        e = cost(p, q)
        if e is not None: heapq.heappush(heap, (e + 1e-7 * float((V[p] - V[q]) @ (V[p] - V[q])), p, q, stamp[p], stamp[q]))
    for p, q in E: push(p, q); push(q, p)
    while heap:
        _, p, q, sp, sq = heapq.heappop(heap)
        if gone[p] or gone[q] or sp != stamp[p] or sq != stamp[q]: continue
        shared = faces[p] & faces[q]; rest = faces[p] - faces[q]; bad = False
        if len(near[p] & near[q]) > len(shared): continue
        for t in rest:
            f = [q if v == p else v for v in F[t]]; n = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]); l = np.linalg.norm(n)
            if l < 1e-3 or (n / l) @ fn[t] < .90 or min((n / l) @ N[v] for v in f) < .45: bad = True; break
            if bend is not None:
                b = [np.cross(V[f[(i + 2) % 3]] - V[f[(i + 1) % 3]], V[p] - V[f[(i + 1) % 3]]) @ n / l ** 2 for i in range(3)]
                if min(b) > -.02:
                    s = b[0] * N[f[0]] + b[1] * N[f[1]] + b[2] * N[f[2]]
                    if s @ N[p] < fold * np.linalg.norm(s): bad = True; break
        if bad: continue
        for t in shared: dead[t] = True; [faces[v].discard(t) for v in F[t]]
        for t in rest:
            F[t] = [q if v == p else v for v in F[t]]; n = np.cross(V[F[t][1]] - V[F[t][0]], V[F[t][2]] - V[F[t][0]]); fn[t] = n / np.linalg.norm(n); faces[q].add(t)
        gone[p] = True; Q[q] += Q[p]; stamp[q] += 1
        for v in near[p]:
            near[v].discard(p)
            if v != q:
                near[v].add(q); near[q].add(v)
                if tuple(sorted((p, v))) in on_rim: on_rim.add(tuple(sorted((q, v))))
        near[p] = set()
        for v in near[q]: push(v, q); push(q, v)
    out = Mesh(V, F[~dead], N, C); return out.keep(np.ones(len(out.F), bool))
