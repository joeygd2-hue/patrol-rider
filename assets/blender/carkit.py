"""carkit: procedural car bodies for the PATROLRIDER "Vehicle mesh contract v1.1".

A car is a lofted grid. Stations are cross-sections along the length (Blender +Y is forward, -X is
left, +Z is up, units are studs); every station has the same rows from the bottom centre, up the
side, over the shoulder and beltline, up the glass and across the roof to the top centre. Each grid
cell carries a tag (which part it belongs to) and a depth (how far it is recessed), so paint panels,
glass, shut lines, grilles and lamp housings all come out of one surface with shared normals.

Row index (half section, x >= 0):
    0 bottom centre   1 floor edge   2 sill      3 lower crease   4 lower door   5 bumper top
    6 lamp bottom     7 ledge low    8 shoulder  9 belt           10-12 glass rows
    13 edge (hood edge / pillar / roof rail)     14-17 across the top     18 top centre
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

WHITE = (1.0, 1.0, 1.0, 1.0)
N_ROWS = 19
EDGE = 13


def lerp(a, b, t):
    return a + (b - a) * t


def mirror(v):
    return Vector((-v.x, v.y, v.z))


def newell(pts):
    n = Vector((0.0, 0.0, 0.0))
    for a in range(len(pts)):
        p, q = pts[a], pts[(a + 1) % len(pts)]
        n += Vector(((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y)))
    return n


class Poly:
    """Polyline with rounded corners, used as a function. Points are (t, value) or (t, value, radius).
    A radius of None rounds as far as the neighbouring segments allow (a smooth curve); 0 keeps a kink."""

    def __init__(self, pts, r=None):
        pts = sorted(pts, key=lambda p: p[0])
        self.p = []
        for i, p in enumerate(pts):
            rr = p[2] if len(p) > 2 else r
            if 0 < i < len(pts) - 1:
                lim = 0.5 * min(p[0] - pts[i - 1][0], pts[i + 1][0] - p[0])
                rr = lim if rr is None else min(rr, lim)
            else:
                rr = 0.0
            self.p.append((p[0], p[1], rr))

    def _lin(self, i, t):
        a, b = self.p[i], self.p[i + 1]
        return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0])

    def __call__(self, t):
        p = self.p
        if t <= p[0][0]:
            return p[0][1]
        if t >= p[-1][0]:
            return p[-1][1]
        for j in range(1, len(p) - 1):
            tj, vj, r = p[j]
            if r > 0 and abs(t - tj) < r:
                va, vb = self._lin(j - 1, tj - r), self._lin(j, tj + r)
                u = (t - tj + r) / (2 * r)
                return (1 - u) ** 2 * va + 2 * u * (1 - u) * vj + u * u * vb
        for i in range(len(p) - 1):
            if p[i][0] <= t <= p[i + 1][0]:
                return self._lin(i, t)
        return p[-1][1]


class Builder:
    """One bmesh with a per-corner colour layer and an optional per-corner normal."""

    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Col")
        self.nrm = self.bm.loops.layers.float_vector.new("nrm")

    def paint(self, faces, color):
        for f in faces:
            for loop in f.loops:
                loop[self.col] = color

    def poly(self, pts, color, normals=None):
        clean, cn = [], []
        for k, p in enumerate(pts):
            p = Vector(p)
            if clean and (p - clean[-1]).length < 2e-4:
                continue
            clean.append(p)
            cn.append(normals[k] if normals else None)
        if len(clean) > 1 and (clean[0] - clean[-1]).length < 2e-4:
            clean.pop()
            cn.pop()
        if len(clean) < 3 or newell(clean).length < 1e-7:
            return None
        f = self.bm.faces.new([self.bm.verts.new(p) for p in clean])
        for loop, n in zip(f.loops, cn):
            loop[self.col] = color
            if n is not None:
                loop[self.nrm] = n
        return f

    def quad_grid(self, rows, color, flip=False):
        verts = [[self.bm.verts.new(p) for p in row] for row in rows]
        faces = []
        for i in range(len(verts) - 1):
            for j in range(len(verts[i]) - 1):
                loop = (verts[i][j], verts[i][j + 1], verts[i + 1][j + 1], verts[i + 1][j])
                faces.append(self.bm.faces.new(tuple(reversed(loop)) if flip else loop))
        self.paint(faces, color)
        return faces

    def facing(self, faces, direction=None, away_from=None, toward=None):
        for f in faces:
            f.normal_update()
            c = f.calc_center_median()
            want = direction if direction is not None else ((c - away_from) if away_from is not None else (toward - c))
            if f.normal.dot(Vector(want)) < 0:
                f.normal_flip()

    def box(self, size, loc, color, bevel=0.0, rot=None, segments=2):
        mat = Matrix.Translation(loc) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1))
        geom = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        verts = geom["verts"]
        faces = list({f for v in verts for f in v.link_faces})
        if bevel > 0:
            edges = list({e for v in verts for e in v.link_edges})
            out = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=segments, affect="EDGES", profile=0.5)
            faces = list({f for f in out["faces"]} | {f for f in faces if f.is_valid})
            faces = list({f for v in {v for f in faces for v in f.verts} for f in v.link_faces})
        self.paint(faces, color)
        return faces

    def cylinder(self, radius, depth, loc, axis, color, segments=20, caps=True, radius2=None, rot=None):
        base = {"X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 4, "X"), "Z": Matrix.Identity(4)}[axis]
        mat = Matrix.Translation(loc) @ (rot or Matrix.Identity(4)) @ base
        geom = bmesh.ops.create_cone(self.bm, cap_ends=caps, cap_tris=False, segments=segments, radius1=radius, radius2=radius if radius2 is None else radius2, depth=depth, matrix=mat)
        faces = list({f for v in geom["verts"] for f in v.link_faces})
        self.paint(faces, color)
        return faces

    def ellipsoid(self, radii, loc, color, u=12, v=7, flat_back=None):
        """UV sphere scaled to radii. flat_back=(axis index, sign, fraction) squashes one side flat."""
        geom = bmesh.ops.create_uvsphere(self.bm, u_segments=u, v_segments=v, radius=1.0)
        verts = geom["verts"]
        for vert in verts:
            co = vert.co.copy()
            if flat_back:
                ax, sign, frac = flat_back
                if co[ax] * sign > frac:
                    co[ax] = sign * frac
            vert.co = Vector((co.x * radii[0], co.y * radii[1], co.z * radii[2])) + Vector(loc)
        faces = list({f for vert in verts for f in vert.link_faces})
        self.paint(faces, color)
        return faces

    def revolve_x(self, profile, color_fn, segments=28):
        """profile: [(x, r)], revolved about the X axis."""
        rings = []
        for s in range(segments):
            a = 2 * math.pi * s / segments
            rings.append([self.bm.verts.new((x, r * math.cos(a), r * math.sin(a))) for x, r in profile])
        for s in range(segments):
            a, b = rings[s], rings[(s + 1) % segments]
            for k in range(len(profile) - 1):
                f = self.bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
                self.paint([f], color_fn(k))

    def finish(self, name, sharp_angle=35.0):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0006)
        bmesh.ops.dissolve_degenerate(bm, dist=0.0006, edges=bm.edges[:])
        for f in bm.faces:
            f.smooth = True
        limit = math.radians(sharp_angle)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > limit:
                e.smooth = False
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        attr = mesh.attributes.get("nrm")
        if attr is not None:
            data = [tuple(d.vector) for d in attr.data]
            if any(abs(c) > 1e-6 for v in data for c in v):
                mesh.normals_split_custom_set(data)
            mesh.attributes.remove(mesh.attributes.get("nrm"))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


class Relief:
    """A grid of points with a tag and a depth per cell. Cells with a tag of None are holes."""

    def __init__(self, P, hint, sym0=True, symn=True):
        self.P = P
        self.ni, self.nj = len(P), len(P[0])
        self.hint, self.sym0, self.symn = hint, sym0, symn
        self.tag = [[None] * (self.nj - 1) for _ in range(self.ni - 1)]
        self.depth = [[0.0] * (self.nj - 1) for _ in range(self.ni - 1)]
        self.extra = {}
        self.N = None

    def compute_normals(self):
        P, N = self.P, []
        for i in range(self.ni):
            row = []
            for j in range(self.nj):
                p = P[i][j]
                a = b = None
                for k in range(1, 8):
                    if a is None and i - k >= 0 and (P[i - k][j] - p).length > 1e-3:
                        a = P[i - k][j]
                    if b is None and i + k < self.ni and (P[i + k][j] - p).length > 1e-3:
                        b = P[i + k][j]
                du = (b if b is not None else p) - (a if a is not None else p)
                c = P[i][j - 1] if j > 0 else (mirror(P[i][1]) if self.sym0 else p)
                d = P[i][j + 1] if j < self.nj - 1 else (mirror(P[i][j - 1]) if self.symn else p)
                n = du.cross(d - c)
                h = self.hint(p)
                if n.length < 1e-9:
                    n = h.copy()
                n.normalize()
                if n.dot(h) < 0:
                    n = -n
                row.append(n)
            N.append(row)
        self.N = N

    def cell(self, i, j, depth=None):
        P, N = self.P, self.N
        D = self.depth[i][j] if depth is None else depth
        idx = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        pts, nr = [], []
        for a in range(4):
            u, v = idx[a], idx[(a + 1) % 4]
            pts.append(P[u[0]][u[1]] - N[u[0]][u[1]] * D)
            nr.append(N[u[0]][u[1]])
            key = (min(u, v), max(u, v))
            ex = self.extra.get(key)
            if ex:
                for q, qn in (ex if u == key[0] else list(reversed(ex))):
                    pts.append(q - qn * D)
                    nr.append(qn)
        if newell(pts).dot(sum(nr, Vector((0.0, 0.0, 0.0)))) < 0:
            pts.reverse()
            nr.reverse()
        return pts, nr

    def emit(self, sink, wall_tag=None):
        """sink(tag, pts, normals, side) is called for the +x half (side 1) and the mirror (side -1)."""
        P, N = self.P, self.N

        def put(tag, pts, nr):
            sink(tag, pts, nr, 1)
            sink(tag, [mirror(p) for p in reversed(pts)], [mirror(n) for n in reversed(nr)] if nr else None, -1)

        for i in range(self.ni - 1):
            for j in range(self.nj - 1):
                if self.tag[i][j] is not None:
                    put(self.tag[i][j], *self.cell(i, j))

        def wall(a, b, e1, e2):
            ta, tb = self.tag[a[0]][a[1]], self.tag[b[0]][b[1]]
            if ta is None or tb is None:
                return
            da, db = self.depth[a[0]][a[1]], self.depth[b[0]][b[1]]
            if abs(da - db) < 1e-6:
                return
            p1, p2, n1, n2 = P[e1[0]][e1[1]], P[e2[0]][e2[1]], N[e1[0]][e1[1]], N[e2[0]][e2[1]]
            quad = [p1 - n1 * da, p2 - n2 * da, p2 - n2 * db, p1 - n1 * db]
            deep = a if da > db else b
            corners = [P[deep[0] + s][deep[1] + t] for s in (0, 1) for t in (0, 1)]
            centre = sum(corners, Vector((0.0, 0.0, 0.0))) / 4 - (n1 + n2) * 0.25 * (da + db)
            mid = sum(quad, Vector((0.0, 0.0, 0.0))) / 4
            if newell(quad).dot(centre - mid) < 0:
                quad.reverse()
            shallow_tag, deep_tag = (tb, ta) if da > db else (ta, tb)
            put(wall_tag(shallow_tag, deep_tag) if wall_tag else shallow_tag, quad, None)

        for i in range(self.ni - 1):
            for j in range(self.nj - 1):
                if i + 1 < self.ni - 1:
                    wall((i, j), (i + 1, j), (i + 1, j), (i + 1, j + 1))
                if j + 1 < self.nj - 1:
                    wall((i, j), (i, j + 1), (i, j + 1), (i + 1, j + 1))


def material(name, base=None, vertex=True, metallic=0.0, roughness=0.5, emission=None, alpha=1.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    if vertex:
        attr = tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    if base:
        bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.05
    if emission:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = 4.0
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
    return mat


class Car:
    """Set the curves and numbers in a subclass, then call build()."""

    name = "car"
    R, WW, WB, TRACK = 1.2, 0.9, 10.6, 5.7
    Ra = 1.40  # wheel arch radius
    flare = 0.11  # how far the arches stand out
    lip = 0.20  # arch lip return
    ledge_h, ledge_w, lean, barrel = 0.09, 0.055, 0.30, 0.05
    S_TOP = (0.035, 0.12, 0.38, 0.70, 1.0)
    ROWX = (0.86, 0.955, 0.98, 0.993)  # rows 1-4 as a fraction of the half width
    glass_depth, gap_depth = 0.03, 0.022
    bow_front, bow_rear = 0.14, 0.12
    COLS = (0.0, 0.14, 0.30, 0.46, 0.62, 0.78, 0.90, 0.96, 1.0)
    TAGS = {}

    # --- section ------------------------------------------------------------------------------
    def xb(self, y):
        return self.W(y) - self.ledge_w - self.lean * (self.zbelt(y) - self.zs(y))

    def section(self, y):
        W, zb, zs, zbelt = self.W(y), self.zb(y), self.zs(y), self.zbelt(y)
        rows = [
            (0.0, zb),
            (W * self.ROWX[0], zb),
            (W * self.ROWX[1], zb + 0.10),
            (W * self.ROWX[2], self.z3(y)),
            (W * self.ROWX[3], self.z4(y)),
            (W, self.z5(y)),
            (W, self.z6(y)),
            (W * 0.999, zs - self.ledge_h),
            (W - self.ledge_w, zs),
        ]
        B = Vector((self.xb(y), zbelt))
        E = Vector((self.xe(y), self.ze(y)))
        d = E - B
        h = max(d.length, 1e-4)
        out = Vector((d.y, -d.x)) / h
        if out.x < 0:
            out = -out
        t1, t3 = min(0.10 / h, 0.3), max(1 - self.rail(y) / h, 0.62)
        bulge = self.barrel * min(h, 1.8)
        rows.append((B.x, B.y))
        for t in (t1, 0.5, t3):
            p = B + d * t + out * bulge * math.sin(math.pi * t)
            rows.append((p.x, p.y))
        rows.append((E.x, E.y))
        zt = max(self.zt(y), E.y + 0.02)
        for s in self.S_TOP:
            rows.append((E.x * (1 - s), E.y + (zt - E.y) * (1 - (1 - s) ** 2) + self.top_extra(y, s)))
        return rows

    def top_extra(self, y, s):
        return 0.0

    def side_x(self, y, z):
        rows = self.section(y)[1:10]
        if z <= rows[0][1]:
            return rows[0][0]
        for (x0, z0), (x1, z1) in zip(rows, rows[1:]):
            if z <= z1:
                return lerp(x0, x1, (z - z0) / max(z1 - z0, 1e-6))
        return rows[-1][0]

    def arch_d(self, y, z):
        return min(math.hypot(y - yc, z - self.R) for yc in (-self.WB / 2, self.WB / 2))

    def flare_at(self, y, z):
        return self.flare * math.exp(-(((self.arch_d(y, z) - self.Ra - 0.05) / 0.40) ** 2))

    def side_point(self, y, z, lift=0.0):
        """Point and outward normal on the side of the body (+x half)."""
        def f(yy, zz):
            return self.side_x(yy, zz) + self.flare_at(yy, zz)
        e = 0.05
        n = Vector((1.0, -(f(y + e, z) - f(y - e, z)) / (2 * e), -(f(y, z + e) - f(y, z - e)) / (2 * e))).normalized()
        return Vector((f(y, z), y, z)) + n * lift, n

    def top_point(self, y, x, lift=0.0):
        """Point on the top surface (hood, glass, roof, trunk) at lateral position x."""
        def f(yy, xx):
            xe, ze = self.xe(yy), self.ze(yy)
            s = 1 - min(abs(xx) / xe, 1.0)
            return ze + (max(self.zt(yy), ze + 0.02) - ze) * (1 - (1 - s) ** 2) + self.top_extra(yy, s)
        e = 0.05
        n = Vector((-(f(y, x + e) - f(y, x - e)) / (2 * e), -(f(y + e, x) - f(y - e, x)) / (2 * e), 1.0)).normalized()
        return Vector((x, y, f(y, x))) + n * lift, n

    # --- grid ---------------------------------------------------------------------------------
    def grid(self):
        P = []
        for y in self.ys:
            sec, row = self.section(y), []
            for j, (x, z) in enumerate(sec):
                yy = y
                for _ in range(3):
                    lim = min(max(yy, self.tail(z)), self.nose(z))
                    if abs(lim - yy) < 1e-6:
                        break
                    yy = lim
                    x, z = self.section(yy)[j]
                row.append(Vector((x, yy, z)))
            P.append(row)
        return P

    def cut_arches(self, rel):
        P, inside = rel.P, {}
        for i in range(rel.ni):
            for j in range(1, 10):
                p = P[i][j]
                if j <= 8:
                    for yc in (-self.WB / 2, self.WB / 2):
                        dy, dz = p.y - yc, p.z - self.R
                        d = math.hypot(dy, dz)
                        if d < self.Ra:
                            if d < 1e-6:
                                dy, dz, d = 0.0, 1.0, 1.0
                            ny, nz = yc + dy / d * self.Ra, self.R + dz / d * self.Ra
                            p = Vector((self.side_x(ny, nz), ny, nz))
                            inside[(i, j)] = yc
                p.x += self.flare_at(p.y, p.z)
                P[i][j] = p
        self.inside = inside

    def arch_details(self, rel, sink):
        """Delete cells inside the arches, round the opening, add the lip."""
        inside, R, Ra = self.inside, self.R, self.Ra
        for i in range(rel.ni - 1):
            ym = (self.ys[i] + self.ys[i + 1]) / 2
            if any(abs(ym - yc) < Ra + 0.02 for yc in (-self.WB / 2, self.WB / 2)):
                rel.tag[i][0] = None
            for j in range(1, 8):
                if all(c in inside for c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                    rel.tag[i][j] = None

        def alive(i, j):
            return 0 <= i < rel.ni - 1 and 0 <= j < rel.nj - 1 and rel.tag[i][j] is not None

        edges = []
        for i in range(rel.ni):
            for j in range(1, 9):
                if (i, j) not in inside:
                    continue
                if i + 1 < rel.ni and (i + 1, j) in inside:
                    edges.append((((i, j), (i + 1, j)), [(i, j - 1), (i, j)]))
                if (i, j + 1) in inside and j + 1 <= 8:
                    edges.append((((i, j), (i, j + 1)), [(i - 1, j), (i, j)]))
        step = math.radians(8.0)
        for (u, v), cells in edges:
            live = [c for c in cells if alive(*c)]
            if not live:
                continue
            yc = inside[u]
            pu, pv = rel.P[u[0]][u[1]], rel.P[v[0]][v[1]]
            au, av = math.atan2(pu.z - R, pu.y - yc), math.atan2(pv.z - R, pv.y - yc)
            span = (av - au + math.pi) % (2 * math.pi) - math.pi
            n = int(abs(span) / step)
            ex = []
            for k in range(1, n + 1):
                a = au + span * k / (n + 1)
                y, z = yc + Ra * math.cos(a), R + Ra * math.sin(a)
                q = Vector((self.side_x(y, z) + self.flare_at(y, z), y, z))
                qn = rel.N[u[0]][u[1]].lerp(rel.N[v[0]][v[1]], k / (n + 1)).normalized()
                ex.append((q, qn))
            if ex:
                rel.extra[(u, v)] = ex
            if len(live) == 1:
                seq = [pu] + [q for q, _ in ex] + [pv]
                tag = rel.tag[live[0][0]][live[0][1]]
                for p, q in zip(seq, seq[1:]):
                    quad = [p, q, q + Vector((-self.lip, 0, 0)), p + Vector((-self.lip, 0, 0))]
                    nr = [Vector((0, yc - s.y, R - s.z)).normalized() for s in (p, q, q, p)]
                    mid = (p + q) / 2
                    if newell(quad).dot(Vector((0, yc - mid.y, R - mid.z))) < 0:
                        quad.reverse()
                        nr.reverse()
                    sink(tag, quad, nr, 1)
                    sink(tag, [mirror(s) for s in reversed(quad)], [mirror(s) for s in reversed(nr)], -1)

    def cap(self, ring, sgn, bow):
        X = max(p.x for p in ring)
        G = []
        for k in range(1, len(ring)):
            p = ring[k]
            G.append([Vector((f * p.x, p.y + sgn * bow * ((p.x / X) ** 2 - (f * p.x / X) ** 2), p.z)) for f in self.COLS])
        return Relief(G, hint=lambda p: Vector((0.0, sgn, 0.0)), sym0=True, symn=False)

    def cap_point(self, ring, sgn, bow, x, z, depth=0.0):
        X = max(p.x for p in ring)
        rows = ring[1:EDGE + 1]
        k = 0
        while k < len(rows) - 2 and z > rows[k + 1].z:
            k += 1
        a, b = rows[k], rows[k + 1]
        t = min(max((z - a.z) / max(b.z - a.z, 1e-6), 0.0), 1.0)
        xk, yk = lerp(a.x, b.x, t), lerp(a.y, b.y, t)
        return Vector((x, yk + sgn * bow * ((xk / X) ** 2 - (x / X) ** 2) - sgn * depth, z))

    def cap_patch(self, builder, ring, sgn, bow, x0, x1, z0, z1, color, depth=0.0, nx=6):
        rows = [[self.cap_point(ring, sgn, bow, lerp(x0, x1, i / nx), z, depth) for i in range(nx + 1)] for z in (z0, z1)]
        faces = builder.quad_grid(rows, color)
        builder.facing(faces, direction=(0, sgn, 0))
        return faces

    # --- pipeline -----------------------------------------------------------------------------
    def build_shell(self):
        """Returns {object name: Builder} for the body panels, Trim and Glass, plus the two cap rings."""
        builders = {}

        def sink(tag, pts, nr, side):
            obj, color = self.TAGS[tag]
            builders.setdefault(obj, Builder()).poly(pts, color, nr)

        def wall_tag(shallow, deep):
            if deep == "glass":
                return "surround"
            if deep in ("gap", "grille", "housing"):
                return deep
            return shallow

        P = self.grid()
        rel = Relief(P, hint=lambda p: Vector((p.x, 0.0, p.z - 2.2)) if abs(p.x) + abs(p.z - 2.2) > 1e-6 else Vector((0, 0, 1)))
        self.cut_arches(rel)
        rel.compute_normals()
        front = self.cap(P[-1], 1, self.bow_front)
        rear = self.cap(P[0], -1, self.bow_rear)
        front.compute_normals()
        rear.compute_normals()
        last = len(self.COLS) - 1
        for cap, i in ((front, rel.ni - 1), (rear, 0)):  # blend the normals where the caps meet the body
            for k in range(1, N_ROWS):
                n = (rel.N[i][k] + cap.N[k - 1][last]).normalized()
                rel.N[i][k] = n
                cap.N[k - 1][last] = n.copy()
        for i in range(rel.ni - 1):
            ym = (self.ys[i] + self.ys[i + 1]) / 2
            for j in range(rel.nj - 1):
                tag = self.tag(ym, j)
                rel.tag[i][j] = tag
                rel.depth[i][j] = {"glass": self.glass_depth, "gap": self.gap_depth}.get(tag, 0.0)
        self.arch_details(rel, sink)
        for cap, fn in ((front, self.front_tag), (rear, self.rear_tag)):
            for i in range(cap.ni - 1):
                for c in range(cap.nj - 1):
                    cap.tag[i][c], cap.depth[i][c] = fn(i + 1, (self.COLS[c] + self.COLS[c + 1]) / 2)
        rel.emit(sink, wall_tag)
        front.emit(sink, wall_tag)
        rear.emit(sink, wall_tag)
        self.rel, self.front_ring, self.rear_ring = rel, P[-1], P[0]
        return builders

    def inner_shell(self, builder, color, y0, y1, depth=0.07):
        """Inward-facing copy of the cabin's solid cells (headliner and pillar trims)."""
        rel = self.rel
        for i in range(rel.ni - 1):
            ym = (self.ys[i] + self.ys[i + 1]) / 2
            if not (y0 < ym < y1):
                continue
            for j in range(9, rel.nj - 1):
                if rel.tag[i][j] in (None, "glass"):
                    continue
                pts, _ = rel.cell(i, j, depth)
                builder.poly(list(reversed(pts)), color)
                builder.poly([mirror(p) for p in pts], color)

    def liners(self, builder, color, x_in=1.75):
        rr = self.Ra + 0.05
        arc = [math.radians(2 + 176 * i / 18) for i in range(19)]
        for yc in (-self.WB / 2, self.WB / 2):
            x_out = self.side_x(yc, self.R + self.Ra) + self.flare - 0.08
            for side in (-1, 1):
                rows = [[(side * x_in, yc + rr * math.cos(a), self.R + rr * math.sin(a)), (side * x_out, yc + rr * math.cos(a), self.R + rr * math.sin(a))] for a in arc]
                builder.facing(builder.quad_grid(rows, color), toward=Vector((side * (x_in + x_out) / 2, yc, self.R)))
                cap = builder.poly([(side * x_in, yc + rr * math.cos(a), self.R + rr * math.sin(a)) for a in arc], color)
                if cap:
                    builder.facing([cap], direction=(side, 0, 0))


def finalize(objects_report_skip=("Wheel",), target=None, out_dir=None, blend_path=None, name="car"):
    scene = bpy.context.scene
    for obj in scene.objects:
        if obj.type == "MESH" and obj.data.color_attributes:
            obj.data.color_attributes.active_color = obj.data.color_attributes[0]
            obj.data.color_attributes.render_color_index = 0
    report = {}
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for obj in scene.objects:
        if obj.type != "MESH":
            continue
        report[obj.name] = len(obj.data.polygons)
        if obj.name in objects_report_skip:
            continue
        for vtx in obj.data.vertices:
            lo = Vector(map(min, lo, vtx.co))
            hi = Vector(map(max, hi, vtx.co))
    size = hi - lo
    tag = name.upper()
    paint = sum(v for k, v in report.items() if k == "Body" or k.startswith("Body_"))
    print(tag, "tris", report, "total", sum(report.values()))
    print(tag, "paint panels", paint, "trim", report.get("Trim", 0), "body+trim", paint + report.get("Trim", 0), "glass", report.get("Glass", 0), "interior", report.get("Interior", 0), "wheel", report.get("Wheel", 0))
    print(tag, "size x=%.2f y=%.2f z(top)=%.2f min z=%.2f y range %.2f..%.2f" % (size.x, size.y, hi.z, lo.z, lo.y, hi.y), "target", target)
    print(tag, "objects", len([o for o in scene.objects if o.type == "MESH"]), "meshes")
    if blend_path:
        bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        try:
            bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
        except TypeError:
            bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True)
        bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, name + ".fbx"), apply_scale_options="FBX_SCALE_UNITS", use_mesh_modifiers=True, object_types={"MESH", "EMPTY"}, colors_type="LINEAR", axis_forward="-Z", axis_up="Y")
        print(tag, "saved and exported")
