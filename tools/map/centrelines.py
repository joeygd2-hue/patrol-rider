"""Centre lines of the expressway corridors, from OpenStreetMap road lines.

    python3 -I centrelines.py <all.json from fetch.sh> centrelines.json

Input: Overpass JSON of `highway=motorway*` ways around central Tokyo (fetch.sh).
Output: per corridor the middle between its two carriageways, in metres (x east,
z south, origin ORIGIN), with the height tags of the ways along it.

Data: (c) OpenStreetMap contributors, Open Database License (ODbL) 1.0. The files
made from it (centrelines.json, src/shared/World/Map/Data*) stay under the ODbL.
"""
import heapq
import json
import math
import sys

ORIGIN = (35.6424, 139.7700)  # lat, lon of the world's origin
KX = 111320 * math.cos(math.radians(ORIGIN[0]))
KY = 110950

# Waypoints in metres (x east, z south) the corridor passes, in order, and the
# route numbers it prefers. `closed`: a loop.
CORRIDORS = {
    "inner": {
        "refs": {"C1"},
        "closed": True,
        "via": [(35.6837, 139.7779), (35.6723, 139.7721), (35.6675, 139.7675), (35.6598, 139.7602), (35.6532, 139.7491), (35.6558, 139.7381), (35.6661, 139.739), (35.6719, 139.7439), (35.6766, 139.7491), (35.6825, 139.7443), (35.6891, 139.7458), (35.6914, 139.7568), (35.6848, 139.7712)],
    },
    "east": {  # from the inner loop at Edobashi to the bay at Tatsumi
        "refs": {"6", "9"},
        "closed": False,
        "via": [(35.6843, 139.7788), (35.6805, 139.7812), (35.6766, 139.7942), (35.6722, 139.8042), (35.6645, 139.8053), (35.6563, 139.8109), (35.6458, 139.8122)],
    },
    "bay": {  # Tatsumi to Oi
        "refs": {"B"},
        "closed": False,
        "via": [(35.6445, 139.8133), (35.6381, 139.797), (35.6309, 139.7836), (35.6255, 139.7736), (35.6153, 139.7606), (35.6067, 139.7554)],
    },
    "south": {  # the bay side line, from Oi level up to the inner loop
        "refs": {"1"},
        "closed": False,
        "via": [(35.6071, 139.7506), (35.62, 139.7515), (35.6247, 139.7501), (35.6341, 139.7507), (35.647, 139.7573), (35.6524, 139.7601)],
    },
    "bridge": {  # Shibaura to Ariake
        "refs": {"11"},
        "closed": False,
        "via": [(35.6462, 139.7578), (35.6391, 139.7579), (35.6348, 139.7693), (35.6365, 139.7764), (35.6321, 139.7827)],
    },
}


def xy(p):
    return ((p["lon"] - ORIGIN[1]) * KX, -(p["lat"] - ORIGIN[0]) * KY)


def load(path):
    nodes, edges = {}, {}
    for way in json.load(open(path)):
        tags = way["tags"]
        level = int(tags.get("layer", "1" if tags.get("bridge") else "0").split(";")[0])
        kind = "tunnel" if tags.get("tunnel") else "bridge" if tags.get("bridge") else "ground"
        ids = way["nodes"]
        for i, p in zip(ids, way["geometry"]):
            nodes[i] = xy(p)
        dense = [ids[0]]
        for a, b in zip(ids, ids[1:]):  # a node every 40 m or closer
            pieces = max(1, math.ceil(math.dist(nodes[a], nodes[b]) / 40))
            for k in range(1, pieces):
                key = (a, b, k)
                nodes[key] = tuple(p + (q - p) * k / pieces for p, q in zip(nodes[a], nodes[b]))
                dense.append(key)
            dense.append(b)
        for a, b in zip(dense, dense[1:]):
            edges.setdefault(a, []).append((b, tags.get("ref", ""), kind, level, 1))
            edges.setdefault(b, []).append((a, tags.get("ref", ""), kind, level, 4))  # against the traffic: last resort
    return nodes, edges


def path(nodes, edges, refs, points):
    """Cheapest directed path past every point (layered Dijkstra over way nodes)."""
    def near(p):
        found = [(math.dist(nodes[a], p), a) for a in edges if any(set(r.split(";")) & refs for _, r, _, _, way in edges[a] if way == 1)]
        found.sort()
        return {a: d for d, a in found[:24] if d < 220}
    layer = {a: (d, [a]) for a, d in near(points[0]).items()}
    for target in points[1:]:
        goals = near(target)
        assert goals, target
        best, heap, done = {}, [(c, str(a), a, None) for a, (c, _) in layer.items()], {}
        start = dict(layer)
        came = {}
        heapq.heapify(heap)
        while heap and len(done) < len(goals):
            cost, _, a, parent = heapq.heappop(heap)
            if a in came:
                continue
            came[a] = parent
            if a in goals:
                done[a] = cost
            for b, ref, _, _, against in edges.get(a, []):
                if b not in came:
                    factor = against * (1 if set(ref.split(";")) & refs else 3)
                    heapq.heappush(heap, (cost + factor * math.dist(nodes[a], nodes[b]), str(b), b, a))
        assert done, ("no way to", target)
        layer = {}
        for g, cost in done.items():
            trail, at = [], g
            while at is not None:
                trail.append(at)
                at = came[at]
            trail.reverse()
            layer[g] = (cost + goals[g] * 2, start[trail[0]][1] + trail[1:])
    return min(layer.values())[1]


def resample(points, step, closed=False):
    if closed:
        points = points + [points[0]]
    out, carry = [points[0]], 0.0
    for a, b in zip(points, points[1:]):
        length = math.dist(a, b)
        at = step - carry
        while at <= length:
            t = at / length
            out.append(tuple(p + (q - p) * t for p, q in zip(a, b)))
            at += step
        carry = (carry + length) % step
    return out


def nearest(points, p):
    best, where = 1e18, None
    for a, b in zip(points, points[1:]):
        ax, az, bx, bz = a[0], a[1], b[0], b[1]
        dx, dz = bx - ax, bz - az
        n = dx * dx + dz * dz
        t = 0 if n == 0 else max(0, min(1, ((p[0] - ax) * dx + (p[1] - az) * dz) / n))
        qx, qz = ax + dx * t, az + dz * t
        d = (qx - p[0]) ** 2 + (qz - p[1]) ** 2
        if d < best:
            best, where = d, (qx, qz)
    return where, math.sqrt(best)


def main():
    nodes, edges = load(sys.argv[1])
    result = {"license": "(c) OpenStreetMap contributors, Open Database License (ODbL) 1.0, https://www.openstreetmap.org/copyright"}
    for name, spec in CORRIDORS.items():
        via = [((lon - ORIGIN[1]) * KX, -(lat - ORIGIN[0]) * KY) for lat, lon in spec["via"]]
        loop = via + [via[0]] if spec["closed"] else via
        one = path(nodes, edges, spec["refs"], loop)
        two = path(nodes, edges, spec["refs"], loop[::-1])[::-1]
        kinds = {}
        for ids in (one, two[::-1]):
            for a, b in zip(ids, ids[1:]):
                for c, _, kind, level, _ in edges[a]:
                    if c == b:
                        kinds[(nodes[a], nodes[b])] = (kind, level)
        a, b = [nodes[i] for i in one], [nodes[i] for i in two]
        middle, gaps, tags = [], [], []
        dense = resample(a, 10)
        segments = list(kinds.items())
        for p in dense:
            q, d = nearest(b, p)
            if d > 60:
                q = p
            middle.append(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2))
            gaps.append(d)
            (_, tag) = min(segments, key=lambda s: math.dist(((s[0][0][0] + s[0][1][0]) / 2, (s[0][0][1] + s[0][1][1]) / 2), p) - math.dist(*s[0]) / 2)
            tags.append(tag)
        result[name] = {"closed": spec["closed"], "points": middle, "tags": tags}
        length = sum(math.dist(p, q) for p, q in zip(middle, middle[1:]))
        print(f"{name}: {length:.0f} m, carriageways {sorted(gaps)[len(gaps) // 2]:.1f} m apart (median), {max(gaps):.0f} at most")
    json.dump(result, open(sys.argv[2], "w"))


main()
