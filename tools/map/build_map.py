"""Builds the expressway map: lanes, paved strips, walls, structures.

    python3 -I build_map.py centrelines.json out.json [picture.png]

Works in metres (x east, z south, y up) and writes studs (1 stud = 0.28 m).

  corridor   a two-way divided road along one centre line:
               inner   closed loop, 2 lanes each way
               outer   east side, bay straight, south side: 3 lanes each way
               bridge  link over the harbour, 2 lanes each way
  trumpet    where a corridor ends on another one: two right-turn ramps, a loop
             and a ramp round it, both over the main road
  strip      paved surface of constant width along a path; strips may overlap
  wall       every strip edge that no other strip covers

Traffic keeps right (the real road keeps left: every direction is reversed, so
the map keeps its shape). Data: (c) OpenStreetMap contributors, ODbL 1.0.
"""
import json
import math
import sys

STUD = 0.28
SHIFT = (430.0, -760.0)  # metres: the middle of the network becomes the world's origin
STEP = 2.0  # metres between samples of every path

# name: lanes each way, lane width, centre line to lane 1, right shoulder, speed limit (mph)
SECTION = {
    "inner": dict(lanes=2, lane=3.25, median=1.5, shoulder=1.8, mph=60, title="Inner Loop"),
    "outer": dict(lanes=3, lane=3.5, median=1.8, shoulder=2.5, mph=75, title="Bay Route"),
    "bridge": dict(lanes=2, lane=3.5, median=1.6, shoulder=1.8, mph=65, title="Harbor Link"),
}
RAMP = dict(left=2.8, right=3.4, lane=3.6)  # lane centre to the paved edges
OFF, OFF_TAPER = 170.0, 60.0  # deceleration lane
ON, ON_TAPER = 230.0, 90.0  # acceleration lane
CLEAR = 7.0  # road surface to road surface where one passes over another
GRADE = 0.05


# --- paths ---------------------------------------------------------------


def dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def resample(points, step):
    out, need = [points[0]], step
    for a, b in zip(points, points[1:]):
        length = dist(a, b)
        at = need
        while at <= length:
            t = at / length
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            at += step
        need = at - length
    if dist(out[-1], points[-1]) > step * 0.25:
        out.append(points[-1])
    return out


def smooth(points, sigma, closed=False, step=STEP):
    """Gaussian smoothing; open paths keep their ends and end directions."""
    reach = int(3 * sigma / step)
    weights = [math.exp(-0.5 * (k * step / sigma) ** 2) for k in range(-reach, reach + 1)]
    total = sum(weights)
    n = len(points)
    if closed:
        get = lambda i: points[i % n]
    else:
        a, b = points[0], points[-1]
        def get(i):  # mirrored through the end point
            if i < 0:
                p = points[min(-i, n - 1)]
                return tuple(2 * q - r for q, r in zip(a, p))
            if i >= n:
                p = points[max(2 * (n - 1) - i, 0)]
                return tuple(2 * q - r for q, r in zip(b, p))
            return points[i]
    size = len(points[0])
    return [tuple(sum(w * get(i + k)[c] for k, w in zip(range(-reach, reach + 1), weights)) / total for c in range(size)) for i in range(n)]


def smooth1(values, sigma, closed=False, step=STEP):
    return [p[0] for p in smooth([(v,) for v in values], sigma, closed, step)]


def bezier(p0, t0, p1, t1, k0, k1, n=200):
    a = (p0[0] + t0[0] * k0, p0[1] + t0[1] * k0)
    b = (p1[0] - t1[0] * k1, p1[1] - t1[1] * k1)
    out = []
    for i in range(n + 1):
        t = i / n
        c = [(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3]
        out.append(tuple(c[0] * p0[j] + c[1] * a[j] + c[2] * b[j] + c[3] * p1[j] for j in (0, 1)))
    return out


def radius(points, k=3):
    """Smallest radius along a path."""
    best = (1e9, 0)
    for i in range(k, len(points) - k):
        a, b, c = points[i - k], points[i], points[i + k]
        x, y, z = dist(b, c), dist(a, c), dist(a, b)
        area = abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2
        if area > 1e-9:
            best = min(best, (x * y * z / (4 * area), i))
    return best


def widen(points, least):
    """Smooths a closed path further, only around the bends tighter than `least` metres."""
    n = len(points)
    for _ in range(60):
        tight = [0.0] * n
        found = False
        for i in range(n):
            a, b, c = points[i - 6], points[i], points[(i + 6) % n]
            area = abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2
            r = dist(b, c) * dist(a, c) * dist(a, b) / (4 * area) if area > 1e-9 else 1e9
            if r < least:
                found = True
                for k in range(-60, 61):
                    j = (i + k) % n
                    tight[j] = max(tight[j], easing(1 - abs(k) / 60))
        if not found:
            break
        soft = smooth(points, 16, True)
        points = [tuple(p + (q - p) * w for p, q in zip(a, b)) for a, b, w in zip(points, soft, tight)]
    return points


def right_of(t):
    return (-t[1], t[0])  # x east, z south: heading north (0, -1) -> east (1, 0)


def easing(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


class Path:
    """Horizontal polyline with heights, sampled about every STEP metres."""

    def __init__(self, points, closed=False):
        self.p = points
        self.closed = closed
        self.y = [0.0] * len(points)
        loop = points + [points[0]] if closed else points
        self.s = [0.0]
        for a, b in zip(loop, loop[1:]):
            self.s.append(self.s[-1] + dist(a, b))
        self.length = self.s[-1]

    def locate(self, s):
        if self.closed:
            s %= self.length
        s = max(0.0, min(self.length, s))
        lo, hi = 0, len(self.s) - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            if self.s[mid] <= s:
                lo = mid
            else:
                hi = mid
        return lo, (s - self.s[lo]) / max(self.s[hi] - self.s[lo], 1e-9)

    def index(self, i):
        return i % len(self.p) if self.closed else max(0, min(len(self.p) - 1, i))

    def tangent(self, i):
        a, b = self.p[self.index(i - 1)], self.p[self.index(i + 1)]
        d = dist(a, b)
        return ((b[0] - a[0]) / d, (b[1] - a[1]) / d)

    def at(self, s):
        i, t = self.locate(s)
        j = self.index(i + 1)
        a, b = self.p[i], self.p[j]
        ta, tb = self.tangent(i), self.tangent(j)
        tx, tz = ta[0] + (tb[0] - ta[0]) * t, ta[1] + (tb[1] - ta[1]) * t
        n = math.hypot(tx, tz)
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), (tx / n, tz / n), self.y[i] + (self.y[j] - self.y[i]) * t


# --- corridors -------------------------------------------------------------


def cut(points, start=None, stop=None):
    """Part of a path between the samples nearest to two places."""
    i = 0 if start is None else min(range(len(points)), key=lambda k: dist(points[k], start))
    j = len(points) - 1 if stop is None else min(range(len(points)), key=lambda k: dist(points[k], stop))
    return points[i : j + 1]


def heading(points, at):
    a, b = (points[0], points[4]) if at == 0 else (points[-5], points[-1])
    d = dist(a, b)
    return ((b[0] - a[0]) / d, (b[1] - a[1]) / d)


def join(first, second, handle=0.42):
    d = dist(first[-1], second[0]) * handle
    return first + bezier(first[-1], heading(first, 1), second[0], heading(second, 0), d, d, 60)[1:-1] + second


def corridors(source):
    c = {k: resample([tuple(p) for p in v["points"]], 5.0) for k, v in source.items() if k != "license"}
    moved = lambda pts: [(p[0] - SHIFT[0], p[1] - SHIFT[1]) for p in pts]
    out = {}

    # inner loop: starts in the west, away from every junction
    ring = c["inner"]
    k = int(8150 / 5)
    ring = resample(ring[k:] + ring[:k] + [ring[k]], STEP)[:-1]
    out["inner"] = Path(moved(resample(widen(smooth(smooth(ring, 18, True), 14, True), 78), STEP)), True)

    # outer route: from the inner loop's east leg along the east side, round to
    # the bay straight, a wide turn at its south end, up the south side
    east, bay, south = c["east"], c["bay"], c["south"]
    start = [(470 + 20 * i, -3985 - 1.0 * i) for i in range(20)]
    a = join(start, cut(east, (1290, -4215), (3790, -800)))
    b = cut(bay, (3420, -30), (-1318, 3300))
    a = join(a, b, 0.5)
    r = 217
    turn = [(-1309 - r + r * math.cos(t * math.pi / 40), 3560 + r * math.sin(t * math.pi / 40)) for t in range(41)]
    a = join(a, turn)
    a = join(a, cut(south, (-1735, 3300), (-1345, 40)))
    end = [(-1345, -420 - 20 * i) for i in range(39)]
    a = join(a, end)
    out["outer"] = Path(moved(resample(smooth(smooth(resample(a, STEP), 26), 20), STEP)))

    # harbour link: the main span's line runs straight on to the south side
    link = c["bridge"]
    tail = cut(link, (-560, 662), None)
    d = heading(cut(link, (-700, 610), (-250, 776)), 0)
    back = [(tail[0][0] - d[0] * 20 * i, tail[0][1] - d[1] * 20 * i) for i in range(48, 0, -1)]
    last = heading(tail, 1)
    ahead = [(tail[-1][0] + last[0] * 10 * i, tail[-1][1] + last[1] * 10 * i) for i in range(1, 40)]
    out["bridge"] = Path(moved(resample(smooth(smooth(resample(back + tail + ahead, STEP), 26), 20), STEP)))
    return out


def crossing(main, branch, at_end):
    """Where a branch meets its main road: station on the main road; the branch is cut there."""
    best = (1e9, 0, 0)
    n = len(branch.p)
    span = range(max(0, n - 700), n) if at_end else range(0, min(700, n))
    for i in span:
        for j in range(0, len(main.p), 6):
            d = dist(branch.p[i], main.p[j])
            if d < best[0]:
                best = (d, i, j)
    _, i, j = best
    j = min(range(max(0, j - 8), min(len(main.p), j + 9)), key=lambda k: dist(main.p[k], branch.p[i]))
    return i, j


# --- heights -----------------------------------------------------------------


def profile(path, keys):
    """Heights from (station, height) keys with eased slopes in between."""
    ys = []
    for s in path.s[: len(path.p)]:
        k = 0
        while k < len(keys) - 2 and s > keys[k + 1][0]:
            k += 1
        (s0, y0), (s1, y1) = keys[k], keys[k + 1]
        ys.append(y0 + (y1 - y0) * easing((s - s0) / max(s1 - s0, 1e-6)))
    path.y = smooth1(ys, 25, path.closed)


def steepest(path):
    worst = (0, 0)
    n = len(path.p)
    for i in range(n - (0 if path.closed else 5)):
        j = (i + 5) % n
        run = 5 * STEP
        worst = max(worst, (abs(path.y[j] - path.y[i]) / run, i))
    return worst


def heights(roads, station, report):
    """Deck heights in metres above the ground. Mostly raised road; it comes down to the
    ground where it runs through tunnels; the link climbs to the high bridge."""
    inner = roads["inner"].length
    a, b = station[("outer", False)], station[("outer", True)]
    low = 2
    keys = [(0, low), (450, low), (950, 10), (2150, 10), (2650, low), (3500, low), (4100, 11), (a - 700, 11), (a + 800, 11), (a + 1350, low),
            (a + 2000, low), (a + 2550, 11), (b - 300, 11), (b + 700, 11), (b + 1700, 14), (inner - 550, 9), (inner, low)]
    profile(roads["inner"], keys)
    outer = roads["outer"].length
    c, d = station[("bridge", True)], station[("bridge", False)]
    profile(roads["outer"], [(0, 11), (600, 11), (1300, 15), (2500, 13), (4900, 15), (6900, 9), (c - 700, 9), (c + 700, 9), (c + 1000, 9), (c + 1500, low),
                             (c + 2600, low), (c + 3150, 9), (d - 800, 12), (d + 700, 12), (outer - 500, 11), (outer, 11)])
    link = roads["bridge"].length
    profile(roads["bridge"], [(0, 14), (30, 14), (600, 34), (1700, 11), (link, 11)])
    for name, path in roads.items():
        grade, i = steepest(path)
        report.append(f"{name}: heights {min(path.y):.0f} to {max(path.y):.0f} m, steepest {grade * 100:.1f} % at {path.s[i]:.0f} m")


# --- network -------------------------------------------------------------------


class Net:
    def __init__(self, roads):
        self.roads = roads
        self.lanes = []  # dicts
        self.strips = []  # dicts: points (x, y, z), left, right, kind
        self.aux = {}  # (road, dir) -> list of dicts u0, u1, kind, ramp
        self.ends = {}

    # u runs with the traffic; dir 1 follows the centre line, -1 runs against it
    def pose(self, road, way, u, offset):
        path = self.roads[road]
        s = u if way > 0 else path.length - u
        (x, z), t, y = path.at(s)
        if way < 0:
            t = (-t[0], -t[1])
        r = right_of(t)
        return (x + r[0] * offset, z + r[1] * offset), t, y

    def offset(self, road, lane):
        c = SECTION[road]
        return c["median"] + (lane - 0.5) * c["lane"]

    def u_of(self, road, way, s):
        length = self.roads[road].length
        u = s if way > 0 else length - s
        return u % length if self.roads[road].closed else u


def aux_offset(net, road, count, kind, u, u0, u1):
    inner, outer = net.offset(road, count), net.offset(road, count + 1)
    if kind == "off":
        return inner + (outer - inner) * easing((u - u0) / OFF_TAPER)
    return outer - (outer - inner) * easing((u - (u1 - ON_TAPER)) / ON_TAPER)


def raise_over(net, points, ends, others):
    """Heights along a ramp: from end to end, high enough above whatever it crosses."""
    s = [0.0]
    for a, b in zip(points, points[1:]):
        s.append(s[-1] + dist(a, b))
    total = s[-1]
    y0, y1 = ends
    ys = [y0 + (y1 - y0) * easing((v - 50) / (total - 150)) for v in s]  # level where it leaves and joins
    need = []
    grid = {}
    for strip, half in others:
        for i, q in enumerate(strip):
            n0, n1 = strip[max(0, i - 1)], strip[min(len(strip) - 1, i + 1)]
            d = math.hypot(n1[0] - n0[0], n1[2] - n0[2]) or 1
            grid.setdefault((int(q[0] // 20), int(q[2] // 20)), []).append((q, half, ((n1[0] - n0[0]) / d, (n1[2] - n0[2]) / d)))
    for i, (p, v) in enumerate(zip(points, s)):
        n0, n1 = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]
        d = dist(n0, n1) or 1
        along = ((n1[0] - n0[0]) / d, (n1[1] - n0[1]) / d)
        cx, cz = int(p[0] // 20), int(p[1] // 20)
        top = None
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for q, half, t in grid.get((cx + dx, cz + dz), []):
                    if abs(along[0] * t[1] - along[1] * t[0]) < 0.42:
                        continue
                    if math.hypot(q[0] - p[0], q[2] - p[1]) < half + 4.5:
                        top = q[1] if top is None else max(top, q[1])
        if top is not None:
            need.append((v, top + CLEAR + 0.35))
    if need:
        lifted = []
        for v, y in zip(s, ys):
            lifted.append(max([y] + [h - GRADE * abs(v - w) for w, h in need]))
        ys = lifted
    return smooth1(ys, 14), need, s


def trumpet(net, main, sm, branch, at_end, back, report):
    """Ramps between the end of `branch` and station `sm` of `main`. `back`:
    metres of the branch left out before the main road."""
    way_in = 1 if at_end else -1
    length = net.roads[branch].length
    p_in, h, y_in = net.pose(branch, way_in, length, 0)
    (mx, mz), t, _ = net.roads[main].at(sm)
    r = right_of(h)
    near = 1 if t[0] * r[0] + t[1] * r[1] > 0 else -1
    far = -near
    um = {w: net.u_of(main, w, sm) for w in (1, -1)}
    n = SECTION[main]["lanes"]
    lanes_b = 2
    others = [([(x, y, z) for (x, z), y in zip(net.roads[main].p, net.roads[main].y)], net.offset(main, n + 1) + 3)]
    done = []

    def ramp(name, before, path, after, lane_from, lane_to, speed):
        """before / after: lists of (x, z, y) of the aux lanes the ramp starts and ends in."""
        points = resample(path, STEP)
        points = smooth(points, 9)
        y0 = before[-1][2] if before else net.pose(*lane_from)[2]
        y1 = after[0][2] if after else net.pose(*lane_to)[2]
        ys, need, s = raise_over(net, points, (y0, y1), others + done)
        full = [tuple(p) for p in before] + [(p[0], p[1], y) for p, y in zip(points, ys)][1 if before else 0 : -1 if after else None] + [tuple(p) for p in after]
        grade = max(abs(b - a) / STEP for a, b in zip(ys, ys[1:]))
        low = min([y - h0 for (v, h0) in need for y in [ys[min(range(len(s)), key=lambda k: abs(s[k] - v))]]] or [0])
        report.append(f"{branch}/{name}: {s[-1]:.0f} m, radius {radius(points)[0]:.0f} m, grade {grade * 100:.1f} %, clearance margin {low:+.2f} m")
        done.append(([(p[0], p[2], p[1]) for p in full], RAMP["right"]))
        return dict(name=name, points=[(p[0], p[1]) for p in points], ys=ys, full=full, mph=speed, title=SECTION[main]["title"] + " Ramp")

    def aux(way, u0, kind):
        u1 = u0 + (OFF if kind == "off" else ON)
        size = net.roads[main].length
        entry = dict(u0=u0 % size, u1=(u0 % size) + (u1 - u0), kind=kind, lane=n)
        out, u = [], u0
        while u < u1 + 1e-6:
            (x, z), _, y = net.pose(main, way, u, aux_offset(net, main, n, kind, u, u0, u1))
            out.append((x, z, y))
            u += STEP
        net.aux.setdefault((main, way), []).append(entry)
        return entry, out

    edge = net.offset(main, n + 1)
    # inbound, right lane -> near carriageway
    e_a, on_a = aux(near, um[near] + back + 10, "on")
    p0, h0, _ = net.pose(branch, way_in, length, net.offset(branch, lanes_b))
    q, tq, _ = net.pose(main, near, um[near] + back + 10, edge)
    k = 0.56 * back
    a = ramp("right_in", [], bezier(p0, h0, q, tq, k, k), on_a, (branch, way_in, length, 0), None, 50)
    # near carriageway -> outbound, right lane
    e_b, off_b = aux(near, um[near] - back - 10 - OFF, "off")
    q, tq, _ = net.pose(main, near, um[near] - back - 10, edge)
    p1, h1, _ = net.pose(branch, -way_in, 0, net.offset(branch, lanes_b))
    b = ramp("right_out", off_b, bezier(q, tq, p1, h1, k, k), [], None, (branch, -way_in, 0, 0), 50)
    # far carriageway -> loop -> over the main road -> outbound, left lane
    loop = 58.0
    lane1 = net.offset(branch, 1)
    goal = math.atan2(-h[1], -h[0])
    p1, h1, _ = net.pose(branch, -way_in, 0, lane1)

    def circle_from(exit_u):
        q, tq, _ = net.pose(main, far, exit_u, edge)
        path, angle, at = [q], math.atan2(tq[1], tq[0]), q
        turn = (goal - angle) % (2 * math.pi)  # clockwise on the map = turning right (z south)
        if turn < math.pi:
            turn += 2 * math.pi
        steps = 180
        for i in range(steps):  # spiral in, circle, spiral out
            x = (i + 0.5) / steps
            size = loop * (1 + 1.1 * max(0, 1 - x * 7) ** 2 + 0.9 * max(0, 1 - (1 - x) * 7) ** 2)
            w = turn / steps
            at = (at[0] + math.cos(angle + w / 2) * size * w, at[1] + math.sin(angle + w / 2) * size * w)
            angle += w
            path.append(at)
        aside = (at[0] - p1[0]) * -h1[1] + (at[1] - p1[1]) * h1[0]
        return abs(aside), path, angle, at

    # the exit is placed so that the circle runs out exactly on the branch's lane
    exit_u = min((um[far] + 2 * k for k in range(-40, 160)), key=lambda u: circle_from(u)[0])
    aside, path, angle, at = circle_from(exit_u)
    report.append(f"{branch}/loop: exit {exit_u - um[far]:+.0f} m after the crossing, {aside:.1f} m beside the lane")
    e_d, off_d = aux(far, exit_u - OFF, "off")
    tq = net.pose(main, far, exit_u, edge)[1]
    gap = dist(at, p1)
    path += bezier(at, (math.cos(angle), math.sin(angle)), p1, h1, gap * 0.4, gap * 0.4)[1:]
    d = ramp("loop", off_d, path, [], None, (branch, -way_in, 0, 0), 40)
    # inbound, left lane -> over the main road -> round the loop -> far carriageway
    p0, h0, _ = net.pose(branch, way_in, length, lane1)
    circle = [q for q in d["points"] if (q[0] - mx) * h[0] + (q[1] - mz) * h[1] > 12 and abs((q[0] - p0[0]) * h0[1] - (q[1] - p0[1]) * h0[0]) > 13]
    arc_r = 84.0
    chosen = None
    for go in range(int(back) + 40, int(back) + 420, 6):
        path, angle, at = [p0], math.atan2(h0[1], h0[0]), (p0[0] + h0[0] * go, p0[1] + h0[1] * go)
        path.append(at)
        aim = math.atan2(tq[1], tq[0]) - math.radians(24)  # turning left: ends heading 24 degrees towards the main road
        sweep = (angle - aim) % (2 * math.pi)
        for i in range(60):
            w = sweep / 60
            bend = arc_r * (1 + 1.2 * max(0, 1 - i / 9) ** 2)
            at = (at[0] + math.cos(angle - w / 2) * bend * w, at[1] + math.sin(angle - w / 2) * bend * w)
            angle -= w
            path.append(at)
        turned = resample(path, 6)
        if min(dist(p, q) for p in turned[int(back / 6) + 8 :] for q in circle[::3]) < 11.5 and go < back + 410:
            continue
        # merge where the main road's edge lies ahead at a comfortable angle
        for out in range(80, 700, 10):
            u = um[far] + out
            q, tq2, _ = net.pose(main, far, u, edge)
            gap = dist(at, q)
            if (q[0] - at[0]) * tq2[0] + (q[1] - at[1]) * tq2[1] < 120:
                continue
            tail = bezier(at, (math.cos(angle), math.sin(angle)), q, tq2, gap * 0.4, gap * 0.4)
            if radius(resample(tail, 4))[0] < 170:
                continue
            whole = resample(path + tail[1:], 4)
            crossed = [i for i, p in enumerate(whole) if min(dist(p, c) for c in circle[::2]) < 5]
            line = [net.pose(main, far, u + 6 * k, edge)[0] for k in range(-60, 1)]
            beside = next(i for i, p in enumerate(whole) if i * 4 > back + 100 and min(dist(p, m) for m in line) < 8)
            if crossed and (beside - crossed[-1]) * 4 < 215:
                continue  # it has to come down from over the loop first
            chosen = (path + tail[1:], u)
            break
        if chosen:
            break
    assert chosen, (branch, "over ramp")
    path, u_on = chosen
    e_c, on_c = aux(far, u_on, "on")
    c = ramp("over", [], path, on_c, (branch, way_in, length, 0), None, 50)
    return dict(main=main, near=near, far=far, branch=branch, way_in=way_in,
                right_in=(a, e_a), right_out=(b, e_b), loop=(d, e_d), over=(c, e_c))


# --- output -----------------------------------------------------------------------


def simplify(points, flat=0.035, high=0.008, longest=66.0):
    """Fewest samples so that no chord leaves the path by more than `flat` / `high` metres."""
    out, i = [points[0]], 0
    n = len(points)
    while i < n - 1:
        best = i + 1
        step = 1
        j = i + 2
        while j < n:
            a, b = points[i], points[j]
            length = math.hypot(b[0] - a[0], b[2] - a[2])
            if length > longest:
                break
            ok = True
            for k in range(i + 1, j):
                p = points[k]
                t = ((p[0] - a[0]) * (b[0] - a[0]) + (p[2] - a[2]) * (b[2] - a[2])) / max(length * length, 1e-9)
                dx, dz = a[0] + (b[0] - a[0]) * t - p[0], a[2] + (b[2] - a[2]) * t - p[2]
                if dx * dx + dz * dz > flat * flat or abs(a[1] + (b[1] - a[1]) * t - p[1]) > high:
                    ok = False
                    break
            if not ok:
                break
            best = j
            j += step
        out.append(points[best])
        i = best
    return out


JOINT = 0.25  # share of a 2 m segment: enough for the widest road in the tightest bend


def covered(grid, own, x, y, z, margin=0.12):
    for strip, i in grid.get((int(x // 25), int(z // 25)), ()):
        if strip is own:
            continue
        p, q = strip["points"][i], strip["points"][i + 1]
        dx, dz = q[0] - p[0], q[2] - p[2]
        size = dx * dx + dz * dz
        if size < 1e-9:
            continue
        t = ((x - p[0]) * dx + (z - p[2]) * dz) / size
        # outside a bend the segments fan out: beside a joint a point belongs to both
        last = len(strip["points"]) - 2
        low = -0.02 if i == 0 else -JOINT
        high = 1.02 if i == last else 1 + JOINT
        if t < low or t > high or abs(p[1] + (q[1] - p[1]) * t - y) > 1.6:
            continue
        side = ((x - p[0]) * -dz + (z - p[2]) * dx) / math.sqrt(size)  # + right
        if -strip["left"][i] + margin < side < strip["right"][i] - margin:
            return True
    return False


def walls(strips):
    grid = {}
    for strip in strips:
        for i, (p, q) in enumerate(zip(strip["points"], strip["points"][1:])):
            reach = max(strip["left"][i], strip["right"][i]) + 2
            for cx in range(int((min(p[0], q[0]) - reach) // 25), int((max(p[0], q[0]) + reach) // 25) + 1):
                for cz in range(int((min(p[2], q[2]) - reach) // 25), int((max(p[2], q[2]) + reach) // 25) + 1):
                    grid.setdefault((cx, cz), []).append((strip, i))
    result = []
    for strip in strips:
        pts = strip["points"]
        n = len(pts)
        for side in ("left", "right"):
            if side in strip.get("open", ()):
                continue
            sign = 1 if side == "right" else -1
            run = []
            for i in range(n):
                a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
                d = math.hypot(b[0] - a[0], b[2] - a[2]) or 1
                r = (-(b[2] - a[2]) / d, (b[0] - a[0]) / d)
                off = sign * strip[side][i]
                x, z = pts[i][0] + r[0] * off, pts[i][2] + r[1] * off
                if covered(grid, strip, x, pts[i][1], z):
                    if len(run) > 2:
                        result.append(dict(points=run, side=sign, kind=strip["kind"], strip=strip["id"]))
                    run = []
                else:
                    run.append((x, pts[i][1], z))
            if len(run) > 2:
                result.append(dict(points=run, side=sign, kind=strip["kind"], strip=strip["id"]))
    return result


def caps(strip, others):
    """The two open ends of a strip as walls, where nothing joins it (the start lot)."""
    grid = {}
    for other in others:
        for i, (p, q) in enumerate(zip(other["points"], other["points"][1:])):
            reach = max(max(other["left"]), max(other["right"])) + 2
            for cx in range(int((min(p[0], q[0]) - reach) // 25), int((max(p[0], q[0]) + reach) // 25) + 1):
                for cz in range(int((min(p[2], q[2]) - reach) // 25), int((max(p[2], q[2]) + reach) // 25) + 1):
                    grid.setdefault((cx, cz), []).append((other, i))
    result = []
    pts = strip["points"]
    for i, j in ((0, 1), (len(pts) - 1, len(pts) - 2)):
        d = math.hypot(pts[j][0] - pts[i][0], pts[j][2] - pts[i][2])
        inward = ((pts[j][0] - pts[i][0]) / d, (pts[j][2] - pts[i][2]) / d)
        r = (-inward[1], inward[0]) if i == 0 else (inward[1], -inward[0])  # to the strip's right
        run, off = [], -strip["left"][i]
        while off <= strip["right"][i] + 1e-6:
            x, z = pts[i][0] + r[0] * off, pts[i][2] + r[1] * off
            if covered(grid, strip, x, pts[i][1], z):
                if len(run) > 2:
                    result.append(dict(points=run, side=0, strip=strip["id"], kind="lot"))
                run = []
            else:
                run.append((x, pts[i][1], z))
            off += 1.0
        if len(run) > 2:
            result.append(dict(points=run, side=0, strip=strip["id"], kind="lot"))
    return result


ZONE = 260.0  # the outer route has two lanes for this long at its ends
DROP = (70.0, 230.0)  # there its third lane begins / ends
LOT = dict(road="outer", way=1, u=7650.0, length=151.2, depth=73.92, gap=2.4, lane=6.5, swing=110.0)


def edges(net, road, extra=0.0):
    c = SECTION[road]
    return c["median"] + c["lanes"] * c["lane"] + c["shoulder"] + extra


def build_strips(net, joints):
    strips = []

    def add(kind, points, left, right, **more):
        n = len(points)
        spread = lambda v: list(v) if isinstance(v, (list, tuple)) else [v] * n
        strips.append(dict(id=len(strips), kind=kind, points=points, left=spread(left), right=spread(right), **more))
        return strips[-1]

    for name, path in net.roads.items():
        half = edges(net, name)
        pts = [(p[0], y, p[1]) for p, y in zip(path.p, path.y)]
        if path.closed:
            add("road", pts + [pts[0]], half, half, road=name)
        elif name != "outer":
            add("road", pts, half, half, road=name)
        else:
            c = SECTION[name]
            narrow = net.offset(name, 2) + RAMP["right"]
            first, last = int(ZONE / STEP), len(pts) - 1 - int(ZONE / STEP)
            add("road", pts[: first + 1], narrow, narrow, road=name)
            add("road", pts[first : last + 1], half, half, road=name)
            add("road", pts[last:], narrow, narrow, road=name)
            for way in (1, -1):
                for u0, u1, e0, e1 in ((DROP[0] - 20, ZONE + 4, narrow, half), (path.length - ZONE - 4, path.length - DROP[0] + 20, half, narrow)):
                    line, u = [], u0
                    while u <= u1 + 1e-6:
                        # at full width where the third lane has swung out, and until it swings back
                        share = (u - u0) / (20 + OFF_TAPER) if e1 > e0 else 1 - (u1 - u) / (20 + ON_TAPER)
                        e = e0 + (e1 - e0) * easing(share)
                        (x, z), _, y = net.pose(name, way, u, e - 0.02 - 3.5)
                        line.append((x, y, z))
                        u += STEP
                    add("widening", line, 3.5, 3.5, road=name)
    for joint in joints:
        for key in ("right_in", "right_out", "loop", "over"):
            ramp = joint[key][0]
            pts = [(p[0], p[2], p[1]) for p in ramp["full"]]
            left, n = [RAMP["left"]] * len(pts), len(pts)
            branch = joint["branch"]
            inner = net.offset(branch, 1) - 0.35  # as wide as the road's own left shoulder where it meets the barrier
            if key in ("loop", "over"):
                for i in range(n):
                    away = (i if key == "over" else n - 1 - i) * STEP
                    left[i] = inner + (RAMP["left"] - inner) * easing(away / 40)
            add("ramp", pts, left, RAMP["right"], ramp=ramp["name"], road=branch)
            joint[key][0]["strip"] = strips[-1]["id"]
    return strips, add


def start_lot(net, add, report):
    """A paved lot beside the bay straight with its own way in and out."""
    road, way, n = LOT["road"], LOT["way"], SECTION[LOT["road"]]["lanes"]
    u1, u2 = LOT["u"] - LOT["length"] / 2, LOT["u"] + LOT["length"] / 2
    edge = net.offset(road, n + 1)
    near = edge + RAMP["right"] + LOT["gap"]
    inside = near + LOT["lane"]
    off = dict(u0=u1 - LOT["swing"] - OFF, u1=u1 - LOT["swing"], kind="off", lane=n)
    on = dict(u0=u2 + LOT["swing"], u1=u2 + LOT["swing"] + ON, kind="on", lane=n)
    net.aux.setdefault((road, way), []).extend([off, on])

    def line(a, b, offset):
        out, u = [], a
        while u < b + 1e-6:
            (x, z), _, y = net.pose(road, way, u, offset(u))
            out.append((x, y, z))
            u += STEP
        return out

    dec = line(off["u0"], off["u1"], lambda u: aux_offset(net, road, n, "off", u, off["u0"], off["u1"]))
    way_in = line(off["u1"], u1 + 14, lambda u: edge + (inside - edge) * easing((u - off["u1"]) / LOT["swing"]))
    through = line(u1 + 14, u2 - 14, lambda u: inside)
    way_out = line(u2 - 14, on["u0"], lambda u: inside + (edge - inside) * easing((u - u2) / LOT["swing"]))
    acc = line(on["u0"], on["u1"], lambda u: aux_offset(net, road, n, "on", u, on["u0"], on["u1"]))
    add("ramp", dec + way_in[1:], RAMP["left"], RAMP["right"], ramp="lot_in", road=road)
    add("ramp", way_out + acc[1:], RAMP["left"], RAMP["right"], ramp="lot_out", road=road)
    lot = add("lot", line(u1, u2, lambda u: near), 0.0, LOT["depth"], road=road)
    p, t, y = net.pose(road, way, LOT["u"], near)
    r = right_of(t)
    report.append(f"lot: at {LOT['u']:.0f} m of {road}, {LOT['length']:.0f} x {LOT['depth']:.0f} m, height {y:.1f} m")
    return dict(lanes=[("lot_in", way_in), ("lot", through), ("lot_out", way_out)], off=off, on=on, strip=lot["id"],
                centre=(p[0] + r[0] * LOT["depth"] / 2, y, p[1] + r[1] * LOT["depth"] / 2), forward=t, right=r)


def speeds(path, limit):
    """(from, to, mph) along a road: slower through tight bends."""
    n = len(path.p)
    k = 8
    value = []
    for i in range(n):
        a, b, c = path.p[path.index(i - k)], path.p[i], path.p[path.index(i + k)]
        area = abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2
        r = dist(b, c) * dist(a, c) * dist(a, b) / (4 * area) if area > 1e-6 else 1e9
        value.append(min(limit, 5 * int(math.sqrt(4.2 * r) * 2.23694 / 5)))
    window = 25
    low = [min(value[path.index(i + j)] for j in range(-window, window + 1)) for i in range(n)]
    runs = []
    for i, v in enumerate(low):
        if runs and runs[-1][2] == v:
            runs[-1][1] = path.s[i + 1] if i + 1 < len(path.s) else path.length
        else:
            runs.append([path.s[i], path.s[min(i + 1, len(path.s) - 1)], v])
    changed = True
    while changed:  # stretches shorter than 160 m take the slower neighbour's speed
        changed = False
        for i, run in enumerate(runs):
            if run[1] - run[0] < 160 and len(runs) > 1:
                near = [j for j in (i - 1, i + 1) if 0 <= j < len(runs)]
                j = min(near, key=lambda j: abs(runs[j][2] - run[2]))
                runs[j] = [min(runs[j][0], run[0]), max(runs[j][1], run[1]), min(runs[j][2], run[2])]
                del runs[i]
                changed = True
                break
    merged = []
    for run in runs:
        if merged and merged[-1][2] == run[2]:
            merged[-1][1] = run[1]
        else:
            merged.append(run)
    merged[-1][1] = path.length
    return merged


def ranges(path, test):
    """Stretches (from, to) of a road where test(i) holds."""
    out = []
    for i in range(len(path.p)):
        if test(i):
            if out and out[-1][2] == i - 1:
                out[-1][1], out[-1][2] = path.s[i], i
            else:
                out.append([path.s[i], path.s[i], i])
    return [(a, b) for a, b, _ in out if b - a > 60]


def ledges(strips, report):
    """Height difference where strips overlap: a car crossing over must not hit a step."""
    grid = {}
    for strip in strips:
        for i, (p, q) in enumerate(zip(strip["points"], strip["points"][1:])):
            reach = max(strip["left"][i], strip["right"][i]) + 2
            for cx in range(int((min(p[0], q[0]) - reach) // 25), int((max(p[0], q[0]) + reach) // 25) + 1):
                for cz in range(int((min(p[2], q[2]) - reach) // 25), int((max(p[2], q[2]) + reach) // 25) + 1):
                    grid.setdefault((cx, cz), []).append((strip, i))
    worst = []
    for strip in strips:
        if strip["kind"] == "road":
            continue
        top = (0, None, None)
        pts = strip["points"]
        for i in range(0, len(pts), 2):
            a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
            d = math.hypot(b[0] - a[0], b[2] - a[2]) or 1
            r = (-(b[2] - a[2]) / d, (b[0] - a[0]) / d)
            for off in (-strip["left"][i] + 0.2, 0, strip["right"][i] - 0.2):
                x, y, z = pts[i][0] + r[0] * off, pts[i][1], pts[i][2] + r[1] * off
                for other, j in grid.get((int(x // 25), int(z // 25)), ()):
                    if other is strip:
                        continue
                    p, q = other["points"][j], other["points"][j + 1]
                    dx, dz = q[0] - p[0], q[2] - p[2]
                    size = dx * dx + dz * dz
                    if size < 1e-9:
                        continue
                    t = ((x - p[0]) * dx + (z - p[2]) * dz) / size
                    side = ((x - p[0]) * -dz + (z - p[2]) * dx) / math.sqrt(size)
                    step = abs(p[1] + (q[1] - p[1]) * t - y)
                    if 0 <= t <= 1 and -other["left"][j] < side < other["right"][j] and step < 3 and step > top[0]:
                        top = (step, other.get("ramp", other["kind"]), i * STEP)
        if top[0] > 0.02:
            worst.append(f"  {strip['road']}/{strip.get('ramp', strip['kind'])}: {top[0] * 100:.0f} cm against {top[1]} at {top[2]:.0f} m")
    report.append("steps where strips overlap (over 2 cm):" + ("" if worst else " none"))
    report.extend(worst)


def number(v, places):
    text = f"{v:.{places}f}"
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def flat(points):
    """x, y, z in studs, one after the other."""
    return "{" + ",".join(f"{number(x / STUD, 1)},{number(y / STUD, 2)},{number(z / STUD, 1)}" for x, y, z in points) + "}"


def main():
    source = json.load(open(sys.argv[1]))
    roads = corridors(source)
    report = []
    # junction places, then the branches are cut back
    BACK = 230.0
    order = (("outer", False), ("outer", True), ("bridge", False), ("bridge", True))
    places = {}
    for name, at_end in order:
        on = "inner" if name == "outer" else "outer"
        i, j = crossing(roads[on], roads[name], at_end)
        places[(name, at_end)] = (on, roads[on].p[j], roads[name].p[i])
    for name in ("outer", "bridge"):
        path = roads[name]
        i0 = min(range(len(path.p)), key=lambda k: dist(path.p[k], places[(name, False)][2]))
        i1 = min(range(len(path.p)), key=lambda k: dist(path.p[k], places[(name, True)][2]))
        skip = int(BACK / STEP)
        roads[name] = Path(path.p[i0 + skip : i1 - skip + 1])
    for name, path in roads.items():
        rad, i = radius(path.p)
        report.append(f"{name}: {path.length:.0f} m, smallest radius {rad:.0f} m at {path.s[i]:.0f} m")
    station = {}
    for key, (on, p, _) in places.items():
        path = roads[on]
        i = min(range(len(path.p)), key=lambda k: dist(path.p[k], p))
        station[key] = path.s[i]
        report.append(f"junction {key}: {on} at {path.s[i]:.0f} m")
    heights(roads, station, report)
    net = Net(roads)
    joints = [trumpet(net, places[key][0], station[key], key[0], key[1], BACK, report) for key in order]
    for way in (1, -1):  # the outer route's third lane begins and ends near its ends
        length = roads["outer"].length
        net.aux.setdefault(("outer", way), []).append(dict(u0=DROP[0], u1=ZONE, kind="off", lane=2, drop=True))
        net.aux[("outer", way)].append(dict(u0=length - ZONE, u1=length - DROP[0], kind="on", lane=2, drop=True))
    strips, add = build_strips(net, joints)
    lot = start_lot(net, add, report)
    outline = walls(strips) + caps(strips[lot["strip"]], strips)
    ledges(strips, report)
    write(net, joints, strips, lot, outline, station, report)
    print("\n".join(report))


def write(net, joints, strips, lot, outline, station, report):
    out = [HEAD]
    say = out.append
    count = dict(road=0, ramp=0, wall=0)
    say("return {")
    say("\troads = {")
    for name, path in net.roads.items():
        c = SECTION[name]
        pts = [(p[0], y, p[1]) for p, y in zip(path.p, path.y)]
        line = simplify(pts + [pts[0]] if path.closed else pts)
        if path.closed:
            line = line[:-1]
        count["road"] += len(line)
        say(f'\t\t{{ name = "{name}", title = "{c["title"]}", closed = {str(path.closed).lower()}, lanes = {c["lanes"]}, laneWidth = {number(c["lane"] / STUD, 3)}, '
            f'median = {number(c["median"] / STUD, 3)}, shoulder = {number(c["shoulder"] / STUD, 3)}, mph = {c["mph"]}, length = {number(path.length / STUD, 1)},')
        zone = ZONE / STUD if name == "outer" else 0
        say(f"\t\t\tzone = {number(zone, 1)},")
        say("\t\t\tspeeds = {" + ", ".join(f"{{{number(a / STUD, 0)}, {number(b / STUD, 0)}, {v}}}" for a, b, v in speeds(path, c["mph"])) + "},")
        tunnels = ranges(path, lambda i: path.y[i] < 2.35)
        say("\t\t\ttunnels = {" + ", ".join(f"{{{number(a / STUD, 0)}, {number(b / STUD, 0)}}}" for a, b in tunnels) + "},")
        report.append(f"{name}: tunnels " + ", ".join(f"{a:.0f}-{b:.0f} m" for a, b in tunnels))
        aux = []
        for way in (1, -1):
            for e in sorted(net.aux.get((name, way), []), key=lambda e: e["u0"]):
                e["id"] = f"{name}{'+' if way > 0 else '-'}{e['u0']:.0f}"
                taper = OFF_TAPER if e["kind"] == "off" else ON_TAPER
                aux.append(f'\t\t\t\t{{ id = "{e["id"]}", way = {way}, u0 = {number(e["u0"] / STUD, 1)}, u1 = {number(e["u1"] / STUD, 1)}, kind = "{e["kind"]}", lane = {e["lane"]}, taper = {number(taper / STUD, 1)}{", drop = true" if e.get("drop") else ""} }},')
        say("\t\t\taux = {\n" + "\n".join(aux) + "\n\t\t\t},")
        say(f"\t\t\tpoints = {flat(line)},")
        say("\t\t},")
    say("\t},")
    say("\tramps = {")
    title = {"right_in": "in", "right_out": "out", "loop": "out", "over": "in"}

    def lane(name, label, mph, points, start, stop):
        line = simplify(points)
        count["ramp"] += len(line)
        say(f'\t\t{{ name = "{name}", title = "{label}", mph = {mph}, from = {start}, to = {stop},\n\t\t\tpoints = {flat(line)} }},')

    for j in joints:
        branch = f'"{j["branch"]}:{"end" if j["way_in"] > 0 else "start"}"'
        for key in ("right_in", "right_out", "loop", "over"):
            r, e = j[key]
            pts = [(p[0], y, p[1]) for p, y in zip(r["points"], r["ys"])]
            number_of = 2 if key.startswith("right") else 1
            end = f'{{ road = {branch}, lane = {number_of} }}'
            side = f'{{ aux = "{e["id"]}" }}'
            a, b = (end, side) if title[key] == "in" else (side, end)
            target = SECTION[j["main"] if title[key] == "in" else j["branch"]]["title"]
            lane(f'{j["branch"]}{"End" if j["way_in"] > 0 else "Start"}_{key}', target, r["mph"], pts, a, b)
    names = [n for n, _ in lot["lanes"]]
    ends = [f'{{ aux = "{lot["off"]["id"]}" }}'] + [f'{{ ramp = "{n}" }}' for n in names]
    goes = [f'{{ ramp = "{n}" }}' for n in names[1:]] + [f'{{ aux = "{lot["on"]["id"]}" }}']
    for (name, pts), a, b in zip(lot["lanes"], ends, goes):
        lane(name, "Patrol Yard", 25, pts, a, b)
    say("\t},")
    say("\t-- paved strips beside the roads: kind, metres left / right of the line (in studs), line")
    say("\tstrips = {")
    for strip in strips:
        if strip["kind"] in ("road", "lot"):
            continue
        line = simplify(strip["points"], flat=0.08)
        count["ramp"] += len(line)
        say(f'\t\t{{ kind = "{strip["kind"]}", name = "{strip["road"]}/{strip.get("ramp", "edge")}", left = {number(max(strip["left"]) / STUD, 2)}, right = {number(max(strip["right"]) / STUD, 2)},\n\t\t\tpoints = {flat(line)} }},')
    say("\t},")
    say("\t-- outer walls: side 1 = the road lies to the left of the line, -1 = to its right, 0 = the start lot's ends")
    say("\twalls = {")
    total = 0
    for wall in outline:
        line = simplify(wall["points"], flat=0.05)
        count["wall"] += len(line)
        total += sum(math.hypot(b[0] - a[0], b[2] - a[2]) for a, b in zip(wall["points"], wall["points"][1:]))
        say(f'\t\t{{ kind = "{wall["kind"]}", side = {wall["side"]}, points = {flat(line)} }},')
    say("\t},")
    c, t, r = lot["centre"], lot["forward"], lot["right"]
    say(f'\tlot = {{ centre = {flat([c])}, forward = {{{number(t[0], 5)}, {number(t[1], 5)}}}, right = {{{number(r[0], 5)}, {number(r[1], 5)}}}, length = {number(LOT["length"] / STUD, 1)}, depth = {number(LOT["depth"] / STUD, 1)}, lane = {number(LOT["lane"] / STUD, 1)} }},')
    say("\tjunctions = {")
    for (name, at_end), s in station.items():
        say(f'\t\t{{ road = "{"inner" if name == "outer" else "outer"}", s = {number(s / STUD, 0)}, branch = "{name}", at = "{"end" if at_end else "start"}" }},')
    say("\t},")
    say("}")
    text = "\n".join(out) + "\n"
    open(sys.argv[2], "w").write(text)
    report.append(f"walls: {len(outline)} lines, {total / 1000:.1f} km; points: {count}; file {len(text) / 1024:.0f} KB")
    if len(sys.argv) > 3:
        json.dump(dict(strips=[dict(kind=s["kind"], points=s["points"], left=s["left"], right=s["right"]) for s in strips], walls=[w["points"] for w in outline],
                       station={f"{k[0]}:{'end' if k[1] else 'start'}": v for k, v in station.items()}, lot=lot["centre"],
                       roads={k: dict(p=v.p, closed=v.closed) for k, v in net.roads.items()}), open(sys.argv[3], "w"))


HEAD = """--!strict
-- Generated by tools/map/build_map.py. Do not edit by hand.
--
-- The expressway network in studs (x east, y up, z south; 1 stud = 0.28 m).
-- Laid out after the Tokyo expressways: made from OpenStreetMap data,
-- (c) OpenStreetMap contributors, https://www.openstreetmap.org/copyright
-- This file is available under the Open Database License (ODbL) 1.0:
-- https://opendatacommons.org/licenses/odbl/1-0/
-- luacheck: ignore
"""


if __name__ == "__main__":
    main()
