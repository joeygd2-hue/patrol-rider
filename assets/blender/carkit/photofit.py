"""Turns three photos and the published dimensions of a car into solved cameras and measured points.

A `cars/<id>_fit.json` holds, in pixels of the reference photos (the photos themselves are never committed):
  dims    {"wb": .., "track_f": .., "track_r": .., "tyre_f": radius, "tyre_r": .., "width": .., "height": .., "length": .., "front": overhang}
  photos  {"S": {"file": "side.jpg", "size": [w, h], "side": -1, "focal": px or null, "eye": [x, y, z], "at": [x, y, z], "pp": [u, v] optional, "bend": lens distortion at the image edge, optional}, ...}
          side: -1 when the photo shows the car's left side, +1 for the right side. eye / at: rough guess in mm, x > 0 = car right.
          centre: how firmly the optical centre is held at half height (default 2.5); use about 1 for photos cropped to a wide strip.
          drop: mm by which this car sits lower than standard (tyres fill the arches); wheel points are not moved by it.
          focal: from the EXIF data = f_mm / sensor_width_mm * full_width_px * (photo width / original width); null when unknown.
  points  {"name": {"guess": [x, y, z], "fix": [x|null, y|null, z|null] optional, "S": [u, v], "F": [u, v], "F2": [u, v]}}
          x is given for the right half (x >= 0). "F" sees the point on the photo's own side, "F2" its twin on the far side.
          "weight": 4 on wheel points keeps them from being thrown out as outliers when there are many free points.
          Leave wheel points out of a photo whose wheels are steered or whose body rolls (cornering): body points place it.
          A steered front wheel does not match "hubF" etc.: give it its own points with a turned "fix".
          Wheel points are added for you when you give them: hubF, hubR, gndF, gndR, topF, topR.
  circles optional {"name": {"at": [x, y, z], "r": radius, "F": [[u, v], ...]}}: pixels along the edge of a wheel rim (not of a steered wheel). The
          centre x and the radius are solved with a weak hold; this settles the viewing direction when most points lie on one side of the car.
Usage: python photofit.py cars/<id>_fit.json   -> prints residuals and measured points, writes cars/<id>_cams.json
"""
import json, os, sys
import numpy as np
from scipy.spatial.transform import Rotation as Ro

FLIP = np.array([-1., 1, 1])


def start(eye, at, f):
    eye, at = np.array(eye, float) * FLIP, np.array(at, float) * FLIP; z = at - eye; z /= np.linalg.norm(z); r = np.cross((0, 1, 0), z); r /= np.linalg.norm(r); u = np.cross(z, r); M = np.stack([r, u, z])
    return np.r_[f / 1000, Ro.from_matrix(M).as_rotvec(), -M @ eye / 1000, 0]


def project(c, X, pp):
    Y = Ro.from_rotvec(c[1:4]).apply(X * FLIP) + c[4:7] * 1000; f = c[0] * 1000
    return np.stack([pp[0] + f * Y[:, 0] / Y[:, 2], pp[1] + c[7] * 100 - f * Y[:, 1] / Y[:, 2]], 1)


def solve(path):
    from kit import bent
    d = json.load(open(path)); D, PH, PT = d['dims'], d['photos'], d['points']; hub = lambda t, w: t / 2 + w * .32
    wf, wr = D.get('tyre_w', 245), D.get('tyre_w_r', D.get('tyre_w', 245)); auto = {'hubF': (hub(D['track_f'], wf), D['tyre_f'], 0), 'hubR': (hub(D['track_r'], wr), D['tyre_r'], D['wb']), 'gndF': (hub(D['track_f'], wf), 3, 0), 'gndR': (hub(D['track_r'], wr), 3, D['wb']), 'topF': (hub(D['track_f'], wf) + 8, 2 * D['tyre_f'] - 4, 0), 'topR': (hub(D['track_r'], wr) + 8, 2 * D['tyre_r'] - 4, D['wb'])}
    for n, g in auto.items():
        if n in PT: PT[n].setdefault('guess', g); PT[n].setdefault('fix', g)
    names = list(PT); P0 = np.array([PT[n]['guess'] for n in names], float); phs = list(PH); pp = {p: PH[p].get('pp', [PH[p]['size'][0] / 2, PH[p]['size'][1] / 2]) for p in phs}; obs = {p: ([], [], []) for p in phs}
    bend = {p: PH[p]['bend'] for p in phs if PH[p].get('bend')}; flat = lambda p, v: bent(np.array(v, float), np.array(pp[p], float), bend[p], True) if p in bend else np.array(v, float)   # pixels of a photo with the lens distortion taken out
    for i, n in enumerate(names):
        for k, v in PT[n].items():
            if k[0] in PH and k not in ('guess', 'fix'): o = obs[k[0]]; o[0].append(i); o[1].append(flat(k[0], v[:2])); o[2].append(PH[k[0]]['side'] * (-1 if k.endswith('2') else 1))
    obs = {p: (np.array(a, int), np.array(b, float).reshape(-1, 2), np.array(s, float)) for p, (a, b, s) in obs.items()}; nc = len(phs)
    x0 = np.r_[np.concatenate([start(PH[p]['eye'], PH[p]['at'], PH[p].get('focal') or 2.6 * PH[p]['size'][0]) for p in phs]), P0.ravel() / 1000]
    CI = [(np.array(c['at'], float), float(c['r']), {k: flat(k, v) for k, v in c.items() if k in PH}) for c in d.get('circles', {}).values()]; m = len(CI); end = len(x0); x0 = np.r_[x0, np.zeros(2 * m)]
    split = lambda x: ({p: x[8 * k:8 * k + 8] for k, p in enumerate(phs)}, x[8 * nc:end].reshape(-1, 3) * 1000)
    wt = np.array([PT[n].get('weight', 1) for n in names], float)
    wheel = np.array([n in auto or PT[n].get('weight', 1) > 1 for n in names]); low = {p: np.outer(~wheel[obs[p][0]], (0, PH[p].get('drop', 0), 0)) for p in phs}
    err = lambda C, P, p: project(C[p], (P[obs[p][0]] - low[p]) * np.stack([obs[p][2], np.ones(len(obs[p][2])), np.ones(len(obs[p][2]))], 1), pp[p]) - obs[p][1]

    def rings(x):
        """Residuals of the wheel circles: hold of centre x and radius, then the distance of every edge pixel."""
        r = []; a = np.linspace(0, 2 * np.pi, 91)
        for i, (at, rad, see) in enumerate(CI):
            dx, dr = x[end + 2 * i:end + 2 * i + 2] * 100; r.append([dx / 15, dr / 15])
            for p, uv in see.items():
                q = project(x[8 * phs.index(p):][:8], np.stack([np.full(91, at[0] + dx), at[1] + (rad + dr) * np.cos(a), at[2] + (rad + dr) * np.sin(a)], 1) * (PH[p]['side'], 1, 1), pp[p]); e = q[1:] - q[:-1]; w = uv[:, None] - q[None, :-1]; t = np.clip((w * e).sum(2) / (e * e).sum(1), 0, 1); v = w - t[..., None] * e; j = np.linalg.norm(v, axis=2).argmin(1); k = np.arange(len(uv)); n = np.stack([e[j, 1], -e[j, 0]], 1); r.append((v[k, j] * n).sum(1) / np.linalg.norm(n, axis=1) * .6)
        return r

    # one row per observation: camera, point, side; all rows are projected at once, so the derivatives cost 11 projections
    cam = np.concatenate([np.full(len(obs[p][0]), k) for k, p in enumerate(phs)]); idx = np.concatenate([obs[p][0] for p in phs]); uv = np.concatenate([obs[p][1] for p in phs]); mir = np.stack([np.concatenate([obs[p][2] for p in phs]), np.ones(len(cam)), np.ones(len(cam))], 1); sink = np.concatenate([low[p] for p in phs]); PP = np.array([pp[p] for p in phs], float)[cam]; W = wt[idx]

    tol = lambda n, q: 3 if PT[n].get('weight', 1) > 1 else 8 if q else 14   # mm a known point may move

    def rows(K, X):
        Y = Ro.from_rotvec(K[:, 1:4]).apply((X * 1000 - sink) * mir * FLIP) + K[:, 4:7] * 1000; f = K[:, 0] * 1000; z = np.maximum(Y[:, 2], 50)
        return (np.stack([PP[:, 0] + f * Y[:, 0] / z, PP[:, 1] + K[:, 7] * 100 - f * Y[:, 1] / z], 1) - uv) * W[:, None]

    def priors(x):
        r = []; K = x[:8 * nc].reshape(nc, 8); P = x[8 * nc:end].reshape(-1, 3) * 1000
        for k, p in enumerate(phs):
            r.append(K[k, 7] * PH[p].get('centre', 2.5)); r.append((K[k, 0] * 1000 / PH[p]['focal'] - 1) * 140 if PH[p].get('focal') else 0.); eye = -Ro.from_rotvec(K[k, 1:4]).as_matrix().T @ K[k, 4:7] * 1000; r.append((eye[1] - PH[p]['eye'][1]) / 500)
        for i, n in enumerate(names):
            for q, v in enumerate(PT[n].get('fix') or ()):
                if v is not None: r.append((P[i, q] - v) / tol(n, q))
        return np.r_[r, (P - P0).ravel() / 500]

    def res(x): return np.r_[rows(x[:8 * nc].reshape(nc, 8)[cam], x[8 * nc:end].reshape(-1, 3)[idx]).ravel(), priors(x), *rings(x)]

    def jac(x):
        K, X = x[:8 * nc].reshape(nc, 8)[cam], x[8 * nc:end].reshape(-1, 3)[idx]; n = len(cam); J = np.zeros((2 * n, len(x))); h = 1e-6; R = np.arange(n)
        for j in range(8): D = np.zeros(8); D[j] = h; g = (rows(K + D, X) - rows(K - D, X)) / (2 * h); J[2 * R, 8 * cam + j] = g[:, 0]; J[2 * R + 1, 8 * cam + j] = g[:, 1]
        for j in range(3): D = np.zeros(3); D[j] = h; g = (rows(K, X + D) - rows(K, X - D)) / (2 * h); J[2 * R, 8 * nc + 3 * idx + j] = g[:, 0]; J[2 * R + 1, 8 * nc + 3 * idx + j] = g[:, 1]
        base = priors(x); Q = np.zeros((len(base), len(x)))
        for j in range(8 * nc): y = x.copy(); y[j] += h; Q[:, j] = (priors(y) - base) / h
        i = 3 * nc; M = P0.size
        for t, name in enumerate(names):
            for q, v in enumerate(PT[name].get('fix') or ()):
                if v is not None: Q[i, 8 * nc + 3 * t + q] = 1000 / tol(name, q); i += 1
        Q[np.arange(i, i + M), 8 * nc + np.arange(M)] = 1000 / 500
        if not m: return np.r_[J, Q]
        c0 = np.concatenate(rings(x)); G = np.zeros((len(c0), len(x)))
        for j in [*range(8 * nc), *range(end, len(x))]: y = x.copy(); y[j] += h; G[:, j] = (np.concatenate(rings(y)) - c0) / h
        return np.r_[J, Q, G]
    hard = np.r_[np.repeat(W > 1, 2), np.ones(len(priors(x0)), bool), np.zeros(sum(map(len, rings(x0))), bool)]   # wheels and known dimensions count in full, other points only as far as they agree

    def fit(x, free, steps, scale=3.):
        """Damped Gauss-Newton; `free` = the parameters that may move."""
        def cost(r): z = (r / scale) ** 2; return np.where(hard, z, 2 * (np.sqrt(1 + z) - 1)).sum() * scale ** 2 / 2
        r = res(x); c = cost(r); lam = 1e-2
        for k in range(steps):
            J = jac(x)[:, free]; w = np.where(hard, 1, 1 / np.sqrt(1 + (r / scale) ** 2)); H = (J.T * w) @ J; g = (J.T * w) @ r; old = c
            while lam < 1e8:
                y = x.copy(); y[free] -= np.linalg.solve(H + lam * np.diag(np.diag(H) + 1e-9), g); q = res(y); e = cost(q)
                if np.isfinite(e) and e < c: x, r, c = y, q, e; lam = max(lam / 4, 1e-9); break
                lam *= 5
            if lam >= 1e8 or old - c < 1e-6 * old: break
        return x, c, k + 1
    n8 = 8 * nc; every = np.arange(len(x0)); one, _, _ = fit(x0, every[:n8], 60); x, c, k = fit(one, every, 400)
    C, P = split(x); print('cost', round(c, 1), 'steps', k)
    for p in phs:
        eye = -Ro.from_rotvec(C[p][1:4]).as_matrix().T @ C[p][4:7] * 1000 * FLIP; e = np.linalg.norm(err(C, P, p), axis=1); print(p, 'focal px', round(C[p][0] * 1000), 'eye', eye.round().tolist(), 'median error px', np.median(e).round(1), 'worst', [(names[obs[p][0][j]], round(float(e[j]), 1)) for j in np.argsort(-e)[:4]])
    if m: q = rings(x); print('circles: dx, dr, rms px per photo', [np.round(v if len(v) == 2 else np.sqrt((np.asarray(v) ** 2).mean()) / .6, 2).tolist() if len(v) != 2 else np.round(np.multiply(v, 15), 1).tolist() for v in q])
    for i, n in enumerate(names): print(f'  {n:14s}', P[i].round().astype(int).tolist())
    for p in phs: C[p] = np.array(C[p]); C[p][4:7] -= Ro.from_rotvec(C[p][1:4]).apply((0, PH[p].get('drop', 0) / 1000, 0))   # saved for the car at standard height
    out = path.replace('_fit.json', '_cams.json'); json.dump({'C': {p: [round(float(v), 6) for v in C[p]] for p in phs}, 'pp': pp, **({'bend': bend} if bend else {}), 'side': {p: PH[p]['side'] for p in phs}, 'points': {n: P[i].round(1).tolist() for i, n in enumerate(names)}, 'note': d.get('note', '')}, open(out, 'w'), indent=1); print('wrote', os.path.basename(out)); return out


def cameras(path):
    """{name: kit.Photo} from a *_cams.json."""
    from kit import Photo
    d = json.load(open(path)); return {p: Photo(d, p, d['side'][p]) for p in d['C']}


def meet(a, pa, b, pb):
    """3D point seen at pixel pa in camera a and pb in camera b, and how far the two rays miss each other (mm)."""
    A, d = a.ray(*pa); B, e = b.ray(*pb); t = np.linalg.lstsq(np.stack([d, -e], 1), B - A, rcond=None)[0]; p, q = A + d * t[0], B + e * t[1]; return ((p + q) / 2).round(), round(float(np.linalg.norm(p - q)))


def match(a, pa, b, line, step=.5):
    """A point seen at pixel pa in camera a that lies somewhere on a traced line in camera b: (x, y, z) and the ray gap."""
    L = np.asarray(line, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; t = np.arange(0, s[-1], step)
    best = min((meet(a, pa, b, (np.interp(k, s, L[:, 0]), np.interp(k, s, L[:, 1]))) for k in t), key=lambda r: r[1]); return best[0].astype(int).tolist(), best[1]


def level(cam, pts, lo=0, hi=1500):
    """A line that runs level across the car (bumper groove, lamp edge, chrome strip): finds the height at which it is
    symmetric about the middle. Returns (y, mismatch in mm, points (x, z) in car space)."""
    P = np.asarray(pts, float); best = None
    for y in np.arange(lo, hi, 4.0):
        Q = np.array([cam.at(u, v, 1, y) for u, v in P]); Q = Q[np.argsort(Q[:, 0])]; a = min(-Q[0, 0], Q[-1, 0])
        if a < 150 or a > 1300: continue
        t = np.linspace(a * .15, a * .97, 12); d = np.abs(np.interp(t, Q[:, 0], Q[:, 2]) - np.interp(-t, Q[:, 0], Q[:, 2])).mean()
        if best is None or d < best[1]: best = (float(y), round(float(d), 1), Q[:, [0, 2]].round().astype(int).tolist())
    return best


def hit(mesh, cam, pts):
    """Where the pixels of a traced line lie on the model: (x, y, z) per point, nan when the ray misses."""
    A, B, C = (mesh.V[mesh.F[:, i]] for i in range(3)); e1, e2 = B - A, C - A; out = []
    for u, v in pts:
        o, d = cam.ray(u, v); p = np.cross(d, e2); det = (e1 * p).sum(1); ok = np.abs(det) > 1e-9; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
        t0 = o - A; a = (t0 * p).sum(1) * inv; q = np.cross(t0, e1); b = (d * q).sum(1) * inv; t = (e2 * q).sum(1) * inv; g = ok & (a > -1e-3) & (b > -1e-3) & (a + b < 1.002) & (t > 0)
        out.append(o + d * t[g].min() if g.any() else np.full(3, np.nan))
    return np.array(out)


def crop(src, box, k, step, out):
    """Enlarged part of a photo with a pixel grid, for reading coordinates."""
    from PIL import Image, ImageDraw
    im = Image.open(src).convert('RGB').crop(box).resize((round((box[2] - box[0]) * k), round((box[3] - box[1]) * k)), Image.LANCZOS); d = ImageDraw.Draw(im)
    for x in range((box[0] // step + 1) * step, box[2], step): d.line([((x - box[0]) * k, 0), ((x - box[0]) * k, im.size[1])], fill=(0, 170, 200)); d.text(((x - box[0]) * k + 2, 2), str(x), fill=(255, 0, 255))
    for y in range((box[1] // step + 1) * step, box[3], step): d.line([(0, (y - box[1]) * k), (im.size[0], (y - box[1]) * k)], fill=(0, 170, 200)); d.text((2, (y - box[1]) * k + 2), str(y), fill=(255, 0, 255))
    im.save(out, quality=88)


if __name__ == '__main__':
    if sys.argv[1] == 'crop': crop(sys.argv[2], tuple(map(int, sys.argv[3].split(','))), float(sys.argv[4]), int(sys.argv[5]), sys.argv[6])
    else: solve(sys.argv[1])
