"""Roadside trees as a mesh pack (tools/vehicle/meshpack.py): plain numpy, no Blender needed.

    python assets/blender/treekit/trees.py [--out DIR]

Every tree is two pieces with the same origin (foot of the trunk, Y up, studs):
  <Tree>      trunk, branches and the shaded body of the crown: drawn at every distance
  <Tree>Leaf  sprays of leaves standing off the crown: added near the camera
The leaves carry the normals of the crown they stand on, so light rolls over the tree instead of
flickering from leaf to leaf. Colours are painted per vertex (dark inside and below, light on top);
the game multiplies them with a tint per tree. Shapes come from the seeds below, nothing is traced.
"""
import argparse
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "vehicle"))
import meshpack  # noqa: E402

BARK = np.array([92, 78, 64.0])
BARK_DARK = np.array([58, 48, 40.0])


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Mesh:
    """Triangle corners with a normal and a colour each."""

    def __init__(self):
        self.p, self.n, self.c = [], [], []

    def add(self, p, n, c):
        p = np.asarray(p, float).reshape(-1, 3)
        self.p.append(p)
        self.n.append(np.broadcast_to(np.asarray(n, float), p.shape).copy())
        self.c.append(np.broadcast_to(np.asarray(c, float), p.shape).copy())

    def part(self, name):
        p, n, c = np.vstack(self.p), unit(np.vstack(self.n)), np.clip(np.vstack(self.c), 0, 255)
        return meshpack.from_corners(name, p, n, np.round(c / 4).astype(np.int64) * 4)


def tube(mesh, points, radii, sides, low=BARK_DARK, high=BARK):
    """A tapered limb through `points`."""
    points, rings = np.asarray(points, float), []
    for i, p in enumerate(points):
        along = unit(points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)])
        side = unit(np.cross(along, [0.31, 0.17, 0.93]))
        other = np.cross(along, side)
        a = np.arange(sides) / sides * 2 * np.pi
        rings.append((p, np.cos(a)[:, None] * side + np.sin(a)[:, None] * other, radii[i]))
    for i in range(len(rings) - 1):
        (p0, d0, r0), (p1, d1, r1) = rings[i], rings[i + 1]
        for k in range(sides):
            j = (k + 1) % sides
            quad = [p0 + d0[k] * r0, p1 + d1[k] * r1, p1 + d1[j] * r1, p0 + d0[k] * r0, p1 + d1[j] * r1, p0 + d0[j] * r0]
            nrm = [d0[k], d1[k], d1[j], d0[k], d1[j], d0[j]]
            t = np.clip([i / len(rings), (i + 1) / len(rings)], 0, 1)
            c0, c1 = low + (high - low) * t[0], low + (high - low) * t[1]
            face = np.cross(quad[1] - quad[0], quad[2] - quad[0])
            if np.dot(face, d0[k] + d0[j]) < 0:
                quad, nrm = [quad[m] for m in (0, 2, 1, 3, 5, 4)], [nrm[m] for m in (0, 2, 1, 3, 5, 4)]
                mesh.add(quad, nrm, [c0, c1, c1, c0, c0, c1])
            else:
                mesh.add(quad, nrm, [c0, c1, c1, c0, c1, c0])


def icosphere(level):
    g = (1 + 5 ** 0.5) / 2
    v = unit([(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)])
    f = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    for _ in range(level):
        tri = v[f]
        a, b, c = unit(tri[:, 0] + tri[:, 1]), unit(tri[:, 1] + tri[:, 2]), unit(tri[:, 2] + tri[:, 0])
        parts = np.concatenate([np.stack(x, 1) for x in ((tri[:, 0], a, c), (a, tri[:, 1], b), (c, b, tri[:, 2]), (a, b, c))])
        v, index = np.unique(np.round(parts.reshape(-1, 3), 6), axis=0, return_inverse=True)
        f = np.asarray(index).reshape(-1, 3)
    return v, f


def bumps(d, seed, strength):
    """Smooth noise over directions: a few random waves."""
    rng = np.random.default_rng(seed)
    total = np.zeros(len(d))
    for k in range(7):
        w = unit(rng.normal(size=3)) * rng.uniform(2.0, 6.5)
        total += np.sin(d @ w + rng.uniform(0, 6.28)) / 7
    return 1 + strength * total * 2


class Crown:
    """Leaf masses: ellipsoids (centre, radii). Shade = height in the crown and in the mass."""

    def __init__(self, masses, top, under):
        self.masses = [(np.array(c, float), np.array(r, float)) for c, r in masses]
        self.low = min(c[1] - r[1] for c, r in self.masses)
        self.high = max(c[1] + r[1] for c, r in self.masses)
        self.middle = np.mean([c for c, _ in self.masses], axis=0)
        self.top, self.under = np.array(top, float), np.array(under, float)

    def inside(self, p, skip, grow=0.94):
        hit = np.zeros(len(p), bool)
        for i, (c, r) in enumerate(self.masses):
            if i != skip:
                hit |= (((p - c) / (r * grow)) ** 2).sum(1) < 1
        return hit

    def light(self, p, d):
        t = 0.55 * (p[:, 1] - self.low) / (self.high - self.low) + 0.45 * (d[:, 1] * 0.5 + 0.5)
        out = np.linalg.norm((p - self.middle) * [1, 0.6, 1], axis=1)
        return np.clip(t * (0.72 + 0.28 * np.clip(out / max(out.max(), 1e-6), 0, 1)), 0, 1)

    def colour(self, p, d, dim=1.0):
        t = self.light(p, d)[:, None]
        return (self.under + (self.top - self.under) * t ** 1.15) * dim

    def normal(self, p, d):
        return unit(0.62 * d + 0.38 * unit(p - (self.middle - [0, 2, 0])))

    def body(self, mesh, seed, level=0, scale=0.86, dim=0.6):
        v, f = icosphere(level)
        for i, (c, r) in enumerate(self.masses):
            p = c + v * r * scale * bumps(v, seed + i, 0.2)[:, None]
            d = unit(v / r)
            col, nrm = self.colour(p, d, dim), self.normal(p, d)
            tri = p[f]
            hidden = self.inside(tri.reshape(-1, 3), i, 0.8).reshape(-1, 3).all(1)
            for t in f[~hidden]:
                mesh.add(p[t], nrm[t], col[t])

    def leaves(self, mesh, seed, per_area, size, jag=0.5, spread=(0.82, 1.24)):
        """Jagged sprays: a fan of three pointed lobes, tilted out of the surface."""
        rng = np.random.default_rng(seed)
        for i, (c, r) in enumerate(self.masses):
            area = 4 * np.pi * (((r[0] * r[1]) ** 1.6 + (r[0] * r[2]) ** 1.6 + (r[1] * r[2]) ** 1.6) / 3) ** (1 / 1.6)
            n = int(area * per_area)
            k = np.arange(n) + 0.5
            y = 1 - 2 * k / n
            a = k * 2.399963 + rng.uniform(0, 6.28)
            s = np.sqrt(1 - y ** 2)
            d0 = unit(np.stack([np.cos(a) * s, y, np.sin(a) * s], 1) + rng.normal(scale=0.12, size=(n, 3)))
            p = c + d0 * r * (spread[0] + (spread[1] - spread[0]) * rng.uniform(0, 1, n) ** 1.7)[:, None]
            keep = ~self.inside(p, i)
            d0, p = d0[keep], p[keep]
            d = unit(d0 / r)
            col, nrm = self.colour(p, d), self.normal(p, d)
            for q, u, colour, soft in zip(p, d, col, nrm):
                side = unit(np.cross(u, rng.normal(size=3)))
                face = unit(u + side * rng.uniform(-0.95, 0.95) + [0, 0.22, 0])
                e1 = unit(np.cross(face, rng.normal(size=3)))
                e2 = np.cross(face, e1)
                L = size * rng.uniform(0.75, 1.3)
                shade = colour * rng.uniform(0.84, 1.16) + [rng.uniform(-6, 8), 0, 0]
                turn = rng.uniform(0, 6.28)
                hub = q - face * 0.1 * L
                for lobe in range(3):
                    b = turn + lobe * 2.094 + rng.uniform(-0.25, 0.25)
                    reach = L * rng.uniform(0.8, 1.2)
                    tip = hub + (e1 * np.cos(b) + e2 * np.sin(b)) * reach - face * 0.12 * reach
                    w = 0.5
                    left = hub + (e1 * np.cos(b - w) + e2 * np.sin(b - w)) * reach * jag
                    right = hub + (e1 * np.cos(b + w) + e2 * np.sin(b + w)) * reach * jag
                    mesh.add([hub, left, tip, hub, tip, right], soft, [shade * 0.8, shade, shade * 1.1, shade * 0.8, shade * 1.1, shade])


def masses(seed, count, low, high, wide, shape, size, flat=0.72, lean=0.0):
    """Leaf masses spread over a crown between the heights `low` and `high`: `shape(t)` is the
    share of `wide` at height t (0..1), `size` the radius range of a mass, `flat` its height."""
    rng = np.random.default_rng(seed)
    result = []
    for k in range(count):
        t = (k + 0.5) / count
        a = k * 2.399963 + rng.uniform(-0.45, 0.45)
        r = rng.uniform(*size) * (1.12 - 0.4 * t)
        away = max(0.0, wide * shape(t) - r * 0.75) * rng.uniform(0.72, 1.12)
        y = low + (high - low) * t + rng.uniform(-0.8, 0.8)
        c = (np.cos(a) * away + lean * t, y, np.sin(a) * away)
        result.append((c, (r * rng.uniform(0.9, 1.15), r * flat * rng.uniform(0.88, 1.12), r * rng.uniform(0.9, 1.15))))
    return result


def broadleaf(name, seed, height, blobs, top, under, stem, size=1.0, density=1.0, limbs=6, coarse=0.07, girth=0.026):
    """blobs: leaf masses; the trunk forks at `stem` towards the biggest ones."""
    rng = np.random.default_rng(seed)
    crown = Crown(blobs, top, under)
    core, leaf = Mesh(), Mesh()
    bend = rng.uniform(-0.5, 0.5, 2)
    fork = np.array([bend[0], stem, bend[1]])
    r = height * girth
    tube(core, [[0, -0.6, 0], [0, 0.5, 0], fork * [0.4, 0.5, 0.4], fork], [r * 1.75, r * 1.2, r, r * 0.85], 7)
    spine = max(crown.masses, key=lambda m: m[0][1])[0]
    for k, (c, rad) in enumerate(sorted(crown.masses, key=lambda m: -m[1].prod())[:limbs]):
        # limbs leave the trunk one above the other and rise in a bow
        start = fork + (spine - fork) * [0.35, 0.5, 0.35] * (k / limbs) - [0, 0.3, 0]
        end = c - [0, rad[1] * 0.3, 0]
        knee = start * 0.45 + end * 0.55 - [0, abs(end[1] - start[1]) * 0.12, 0] + rng.normal(scale=0.3, size=3)
        tube(core, [start, knee, end], [r * 0.6, r * 0.38, r * 0.16], 4)
    tube(core, [fork, (fork + spine) / 2 + rng.normal(scale=0.3, size=3), spine], [r * 0.85, r * 0.5, r * 0.15], 5)
    crown.body(core, seed)
    crown.leaves(core, seed + 90, coarse, size * 1.35, spread=(0.8, 1.0))
    crown.leaves(leaf, seed + 50, density, size)
    return [core.part(name), leaf.part(name + "Leaf")]


def conifer(name, seed, height, width, first, whorls, top, under, droop=0.42):
    """Whorls of drooping boughs round a straight trunk, narrower towards the tip."""
    rng = np.random.default_rng(seed)
    core, leaf = Mesh(), Mesh()
    r = height * 0.019
    tube(core, [[0, -0.6, 0], [0, 0.6, 0], [0, height * 0.55, 0], [0, height * 0.97, 0]], [r * 1.6, r * 1.15, r * 0.6, r * 0.1], 6)
    top, under = np.array(top, float), np.array(under, float)
    turns = {}

    def k_side(start):  # the two sprays of a pair go left and right
        turns[start] = not turns.get(start, False)
        return turns[start]

    for w in range(whorls):
        t = w / (whorls - 1)
        y = first + (height * 0.96 - first) * t ** 0.92
        reach = width * (1 - t) ** 0.85 * rng.uniform(0.8, 1.14) + 0.45
        drop = reach * droop + 0.4
        # body: a skirt with a zigzag hem
        n = 9 if t < 0.6 else 7
        turn = rng.uniform(0, 6.28)
        apex = np.array([0, y + drop * 0.55, 0])
        rim = []
        for k in range(n * 2):
            a = turn + k * np.pi / n
            long = k % 2 == 0
            q = reach * (0.9 if long else 0.46) * rng.uniform(0.8, 1.15)
            rim.append([np.cos(a) * q, y - drop * (0.85 if long else 0.3) * rng.uniform(0.8, 1.2), np.sin(a) * q])
        rim = np.array(rim)
        light = 0.25 + 0.6 * t
        inner, outer = under + (top - under) * light * 0.35, (under + (top - under) * light) * 0.86
        for k in range(n * 2):
            tri = [apex, rim[(k + 1) % (n * 2)], rim[k]]
            d = unit([rim[k][0] + rim[(k + 1) % (n * 2)][0], reach * 0.8, rim[k][2] + rim[(k + 1) % (n * 2)][2]])
            mesh_n = [unit(d + [0, 0.5, 0]), d, d]
            core.add(tri, mesh_n, [inner, outer, outer])
        # shaded underside, seen from the road
        base = np.array([0, y - drop * 0.25, 0])
        for k in range(0, n * 2, 2):
            tri = [base, rim[k], rim[(k + 2) % (n * 2)]]
            core.add(tri, [0, -1, 0], under * 0.6)
        # boughs: pointed sprays along the hem, near the camera only
        count = max(5, int(round(4 + reach)))
        for k in range(count):
            a = turn + (k + rng.uniform(-0.3, 0.3)) / count * 2 * np.pi
            out = np.array([np.cos(a), 0, np.sin(a)])
            side = np.array([-out[2], 0, out[0]])
            q = reach * rng.uniform(0.72, 1.24)
            root = out * q * 0.25 + [0, y + drop * 0.25, 0]
            tip = out * q + [0, y - drop * rng.uniform(0.6, 1.0), 0]
            shade = (under + (top - under) * np.clip(light * rng.uniform(0.8, 1.3), 0, 1)) * rng.uniform(0.9, 1.12)
            soft = unit(out + [0, 0.75, 0])
            # a main spray and shorter side sprays along it, all narrow and pointed
            for start, end, half in ((0.0, 1.0, 0.075 * q + 0.1), (0.3, 0.78, 0.055 * q + 0.09), (0.3, 0.78, 0.055 * q + 0.09), (0.55, 0.98, 0.04 * q + 0.08), (0.55, 0.98, 0.04 * q + 0.08)):
                sign = 0 if start == 0 else (1 if k_side(start) else -1)
                a0 = root + (tip - root) * start
                fan = side * sign * q * (0.3 if start < 0.5 else 0.2)
                a1 = root + (tip - root) * end + fan - [0, abs(sign) * 0.06 * q, 0]
                mid = a0 * 0.55 + a1 * 0.45 + [0, drop * 0.1, 0]
                across = unit(np.cross(a1 - a0, soft)) * half
                for tri, col in (([a0, mid + across, a1], (0.72, 0.95, 1.2)), ([a0, a1, mid - across], (0.72, 1.2, 1.0))):
                    tri = np.array(tri)
                    if np.dot(np.cross(tri[1] - tri[0], tri[2] - tri[0]), soft) < 0:
                        tri, col = tri[[0, 2, 1]], (col[0], col[2], col[1])
                    leaf.add(tri, soft, np.array(col)[:, None] * shade)
    return [core.part(name), leaf.part(name + "Leaf")]


def build():
    # nominal heights 26 to 29 studs (7 to 8 m); the game stretches them between 20 and 32
    oak = masses(11, 15, 11.5, 23.5, 8.6, lambda t: np.sin(np.pi * (0.16 + 0.78 * t)) ** 0.8, (2.9, 4.0))
    lime = masses(24, 14, 8.5, 24.5, 6.0, lambda t: np.sin(np.pi * (0.2 + 0.76 * t)) ** 0.9, (2.5, 3.5), flat=0.85)
    elm = masses(37, 14, 14.0, 23.5, 9.2, lambda t: 0.62 + 0.38 * t if t < 0.72 else 1.0 - (t - 0.72) * 1.9, (2.6, 3.7), flat=0.6)
    pine = masses(53, 11, 15.0, 27.5, 6.4, lambda t: 1.0 - 0.62 * t, (2.2, 3.1), flat=0.42)
    bush = [((0, 1.5, 0), (2.4, 1.9, 2.2)), ((1.9, 1.1, 0.8), (1.6, 1.4, 1.6)), ((-1.8, 1.2, -0.6), (1.7, 1.5, 1.6)), ((0.3, 1.0, -1.9), (1.4, 1.2, 1.3))]
    parts = []
    parts += broadleaf("Oak", 11, 26, oak, (122, 142, 68), (30, 44, 28), 8.0, size=1.5, density=0.205)
    parts += broadleaf("Lime", 23, 26, lime, (130, 150, 76), (32, 47, 29), 6.0, size=1.4, density=0.235)
    parts += broadleaf("Elm", 37, 26, elm, (116, 134, 64), (30, 42, 28), 9.0, size=1.4, density=0.235)
    parts += conifer("Spruce", 41, 29, 6.2, 4.8, 15, (86, 112, 74), (22, 36, 28), droop=0.5)
    parts += broadleaf("Pine", 53, 28, pine, (92, 114, 74), (26, 40, 32), 13.0, size=1.3, density=0.27, limbs=5, girth=0.02)
    parts += broadleaf("Bush", 61, 8, bush, (116, 134, 68), (30, 42, 28), 0.6, size=1.05, density=0.5, limbs=0, coarse=0.2)
    return parts


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "src", "shared", "CarMeshes", "kit_trees"))
    result = meshpack.write_pack(ap.parse_args().out, build(), {})
    print("TREES", result["triangles"], "triangles", result["bytes"], "bytes", result["chunks"], "chunks", result["problems"])
