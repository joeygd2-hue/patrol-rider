"""The driver's arms for the cockpit view: gloved hands that hold the rim, uniform sleeves.

    python3 driver.py [--cache out.pkl] [--no-pack]      writes src/shared/CarMeshes/kit_driver

Origins and axes, as src/client/Cockpit/Arms.luau places them (lengths in mm):
  GloveL, GloveR  origin on the centre line of the steering wheel's rim; +x away from the hub, +y along the rim toward
                  the thumb, +z toward the driver (GloveR; GloveL is its mirror image: +x is toward the driver's right)
  Forearm         origin at the wrist, +y toward the elbow, FOREARM long
  UpperArm        origin at the elbow, +y toward the shoulder, UPPER long
WRIST is the wrist's place in the glove's axes. The cuff ends in a ball around the wrist, so every angle of the hand closes.
"""
import argparse, os, pickle, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..', '..'); sys.path[:0] = [HERE, os.path.join(ROOT, 'tools', 'vehicle')]
from kit import rgb  # noqa: E402
from surf import Mesh, join, norm, pchip, spline  # noqa: E402

FOREARM, UPPER, WRIST, RIM = 255, 285, (34, -16, 92), 16.5
GLOVE, PAD, SEAM, SLEEVE, CUFF = (36, 36, 40), (21, 21, 24), (62, 63, 70), (41, 51, 78), (30, 38, 60)


def tube(path, half, seg=12, up=(0, 1, 0), power=2.0, per=4, ends=(True, True)):
    """Soft limb along `path`: half = (across, along `up`) at every path point, superellipse of `power`, rounded ends."""
    P = np.asarray(path, float); H = np.asarray(half, float); H = np.stack([H, H], 1) if H.ndim == 1 else H
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; Q = spline(P, per); q = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]; q *= s[-1] / q[-1]
    W = np.stack([pchip(s, H[:, i], q) for i in (0, 1)], 1); T = norm(np.gradient(Q, axis=0)); rows = []
    for end, sign in ((0, -1), (-1, 1)):                            # hemispherical caps
        if ends[end]:
            r = W[end].min(); t = np.array([.35, .7, .93]); t = t if sign > 0 else t[::-1]
            c = Q[end] + sign * T[end] * (r * t)[:, None]; w = W[end] * np.sqrt(1 - t * t)[:, None]; tt = np.repeat(T[end][None], 3, 0)
            Q, W, T = (np.concatenate([c, Q]), np.concatenate([w, W]), np.concatenate([tt, T])) if sign < 0 else (np.concatenate([Q, c]), np.concatenate([W, w]), np.concatenate([T, tt]))
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False); ca, sa = (np.sign(f) * np.abs(f) ** (2 / power) for f in (np.cos(a), np.sin(a)))
    for p, t, w in zip(Q, T, W): r = norm(np.cross(np.asarray(up, float), t)); u = np.cross(t, r); rows.append(p + np.outer(ca * w[0], r) + np.outer(sa * w[1], u))
    V = np.concatenate(rows + [Q[:1] - 0, Q[-1:]]); n = len(rows); F = []
    for i in range(n - 1):
        for j in range(seg): k = (j + 1) % seg; F += [(i * seg + j, i * seg + k, (i + 1) * seg + k), (i * seg + j, (i + 1) * seg + k, (i + 1) * seg + j)]
    F += [(n * seg, (j + 1) % seg, j) for j in range(seg)] + [(n * seg + 1, (n - 1) * seg + j, (n - 1) * seg + (j + 1) % seg) for j in range(seg)]
    m = Mesh(V, F); c = m.V.mean(0); vol = np.einsum('ij,ij->i', m.V[m.F[:, 0]] - c, np.cross(m.V[m.F[:, 1]] - c, m.V[m.F[:, 2]] - c)).sum()
    return m if vol > 0 else m.flipped()


def around(deg, r):
    """Point beside the rim: 0 = outside, 90 = toward the driver, -90 = the far side, 180 = inside."""
    return np.array([np.cos(np.radians(deg)) * r, 0, np.sin(np.radians(deg)) * r])


def glove():
    """Right hand at a quarter past: palm on the outer face of the rim, fingers round the far side, thumb up along the rim."""
    s = []; col = lambda m, c: m.color(rgb(c))
    # back of the hand and palm: wrist to knuckles, 44 thick at the heel, 26 at the knuckles
    s.append(col(tube([WRIST, (40, -10, 66), (42, -5, 38), (37, -1, 10), (30, 1, -8)], [(24, 28), (22, 36), (17, 41), (14, 42), (11, 39)], 16, power=2.5, per=3), GLOVE))
    # fingers: y at the knuckle, y at the tip, radius, reach round the rim
    for y0, y1, r, reach in ((30, 24, 10.6, 1.0), (10.5, 8, 11.2, 1.06), (-9.5, -9, 10.8, 1.02), (-28.5, -25, 9.6, .9)):
        g = RIM + r; path = [around(5, g + 9), around(-42, g + 6), around(-88, g + 3), around(-88 - 50 * reach, g + 1), around(-88 - 92 * reach, g)]
        for p, y in zip(path, np.linspace(y0, y1, 5)): p[1] += y
        s.append(col(tube(path, [r * 1.08, r * 1.06, r, r * .95, r * .84], 10, per=3), GLOVE))
        k = around(-16, g + 9 + r * .42); k[1] += y0; e = around(-52, g + 6 + r * .42); e[1] += (y0 * 3 + y1) / 4
        s.append(col(tube([k, e], [(r * .62, r * .74), (r * .5, r * .6)], 8, per=1), PAD))          # knuckle guard
    # thumb: heel of the hand, over the near side of the rim, tip up along it
    s.append(col(tube([(33, -8, 62), (20, 15, 50), (5, 33, 36), (-2, 50, 29.5), (-4, 63, 27.5)], [(18, 18), (17, 17), (13.6, 14), (12.6, 12), (11, 10)], 10, up=(1, 0, 0), per=3), GLOVE))
    s.append(col(tube([(-2.6, 51, 36.5), (-4.4, 64, 33)], [(7, 5.4), (6, 4.6)], 8, up=(1, 0, 0), per=1), PAD))
    # wrist strap over the ball of the wrist
    w = np.asarray(WRIST, float); d = norm(np.array([-6., -8, 34])); s.append(col(tube([w - d * 24, w - d * 8, w + d * 14], [(26, 30), (28.5, 32), (29, 31)], 16, per=2, up=(0, 1, 0), power=2.3), GLOVE))
    s.append(col(tube([w - d * 7, w - d * 1, w + d * 5], [(28.5, 32), (30.4, 34), (28.8, 32.4)], 16, per=2, up=(0, 1, 0), power=2.3, ends=(False, False)), SEAM)); return join(*s)


def cloth(path_y, radii, folds, seg=16, flat=.92):
    """Sleeve along +y with soft folds: folds = (y, depth, tilt, phase) rings that fade round the arm."""
    y = np.linspace(path_y[0], path_y[-1], int((path_y[-1] - path_y[0]) / 9) + 2); r = pchip(path_y, radii, y); a = np.linspace(0, 2 * np.pi, seg, endpoint=False); Y, A = np.meshgrid(y, a, indexing='ij'); R = np.repeat(r[:, None], seg, 1)
    for y0, depth, tilt, ph in folds: R += depth * np.exp(-((Y - y0 - tilt * np.sin(A + ph)) / 9.) ** 2) * (.55 + .45 * np.cos(A - ph))
    V = np.stack([R * np.cos(A), Y, R * np.sin(A) * flat], 2).reshape(-1, 3); n = len(y); F = []
    for i in range(n - 1):
        for j in range(seg): k = (j + 1) % seg; F += [(i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k), (i * seg + j, (i + 1) * seg + k, i * seg + k)]
    V = np.concatenate([V, [(0, y[0] + 4, 0), (0, y[-1], 0)]]); F += [(n * seg, j, (j + 1) % seg) for j in range(seg)] + [(n * seg + 1, (n - 1) * seg + (j + 1) % seg, (n - 1) * seg + j) for j in range(seg)]
    return Mesh(V, F)


def forearm():
    body = cloth([14, 60, 130, 200, FOREARM, FOREARM + 26], [33, 36, 43, 47, 46, 34], [(74, 2.2, 7, .4), (112, 1.8, 9, 2.2), (168, 2.6, 10, 4.0), (206, 3.2, 8, 1.2), (234, 3.4, 6, 5.1)]).color(rgb(SLEEVE))
    cuff = cloth([-6, -2, 20, 24], [33.5, 36.5, 37.5, 35], [], 16).color(rgb(CUFF)); return join(body, cuff)


def upperarm():
    return cloth([-24, 0, 60, 150, 230, UPPER], [34, 46, 50, 54, 58, 52], [(18, 3.4, 8, 2.0), (44, 3, 9, .5), (96, 2.2, 12, 3.4), (170, 2.4, 14, 5.2)]).color(rgb(SLEEVE))


def items():
    g = glove(); return {'GloveR': g, 'GloveL': g.mirrored(), 'Forearm': forearm(), 'UpperArm': upperarm()}


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('--cache'); p.add_argument('--no-pack', action='store_true'); a = p.parse_args(); I = items()
    print({k: len(m) for k, m in I.items()}, 'triangles', sum(len(m) for m in I.values()), 'size', {k: np.ptp(m.V, 0).round().tolist() for k, m in I.items()})
    if a.cache: pickle.dump(I, open(a.cache, 'wb'))
    if not a.no_pack:
        import meshpack
        r = meshpack.write_pack(os.path.join(ROOT, 'src', 'shared', 'CarMeshes', 'kit_driver'), [meshpack.part(k, m.V / 280, m.F, m.N, m.C) for k, m in I.items()], {'Origin': (0, 0, 0)}); print({k: r[k] for k in ('triangles', 'bytes')})
