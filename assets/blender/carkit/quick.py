"""Fast preview without Blender: painter's algorithm through a photo camera or a free camera (a few seconds)."""
import numpy as np
from PIL import Image, ImageDraw
from surf import join, norm

TINT = {'Body': (.80, .81, .83), 'Glass': (.10, .12, .15), 'Trim': None, 'Metal': None, 'HeadL': (1, 1, 1), 'HeadR': (1, 1, 1), 'ReverseR': (.9, .9, .9), 'IndicatorFR': (1, .6, .15), 'IndicatorRR': (1, .6, .15), 'Interior': None,
        'BrakeR': (1, .12, .1), 'TailR': (.9, .08, .06)}


class Free:
    """Camera with the interface of kit.Photo."""

    def __init__(self, eye, at, fov=28, size=(1100, 620)):
        self.e = np.array(eye, float); f = norm(np.array(at, float) - self.e); r = norm(np.cross(f, (0, 1, 0))); self.M = np.stack([r, np.cross(r, f), f]); self.size = size; self.f = size[0] / 2 / np.tan(np.radians(fov / 2))

    def eye(self): return self.e

    def __call__(self, X):
        Y = (np.atleast_2d(X) - self.e) @ self.M.T; return np.stack([self.size[0] / 2 + self.f * Y[:, 0] / Y[:, 2], self.size[1] / 2 - self.f * Y[:, 1] / Y[:, 2]], 1)


def draw(parts, cam, size, back=None, edges=False, k=1.0, mirror=True):
    """parts {name: half mesh}; photo cameras see the modelled half where the photo shows it (their world is the half model's)."""
    im = Image.new('RGB', (round(size[0] * k), round(size[1] * k)), (92, 98, 106)) if back is None else back.resize((round(size[0] * k), round(size[1] * k))).convert('RGB'); d = ImageDraw.Draw(im); P, D, C = [], [], []
    e = cam.eye()
    for n, m in parts.items():
        for g in ((m, m.mirrored()) if mirror else (m,)):
            v = e - g.V; fn = np.cross(g.V[g.F[:, 1]] - g.V[g.F[:, 0]], g.V[g.F[:, 2]] - g.V[g.F[:, 0]]); c = g.V[g.F].mean(1); see = ((e - c) * fn).sum(1) > 0; F = g.F[see]
            if not len(F): continue
            N = norm(g.N[F].sum(1)); w = norm(e - c[see]); r = 2 * (N * w).sum(1)[:, None] * N - w
            sky = np.clip(r[:, 1] * 1.6 + .25, 0, 1) ** 1.5; bar = np.exp(-((r[:, 1] - .62) / .10) ** 2) + .6 * np.exp(-((r[:, 1] - .22) / .035) ** 2); dif = np.clip(N @ norm(np.array([.35, .8, -.3])), 0, 1) * .55 + .35 + .12 * N[:, 1]
            t = TINT.get(n, TINT.get(n.split('_')[0])); base = np.tile(t, (len(F), 1)) if t is not None else (g.C[F].mean(1) if g.C is not None else np.tile((.1, .1, .1), (len(F), 1)))
            gl = 1 if n[:4] in ('Head', 'Brak', 'Tail', 'Indi', 'Reve') else 0; col = base * (dif[:, None] if not gl else 1) + (.22 * sky + .28 * bar)[:, None] * (0 if gl else 1); P.append(cam(g.V)[F] * k); D.append(np.linalg.norm(e - c[see], axis=1)); C.append(col)
    P, D, C = np.concatenate(P), np.concatenate(D), (np.clip(np.concatenate(C), 0, 1) * 255).astype(int)
    for i in np.argsort(-D): d.polygon([tuple(p) for p in P[i]], fill=tuple(C[i]) if not edges else None, outline=tuple(C[i]) if not edges else (0, 90, 255))
    return im


def lines(im, cam, curves, k=1.0, color=(255, 0, 255), width=2):
    d = ImageDraw.Draw(im)
    for c in curves: d.line([tuple(p) for p in cam(np.asarray(c, float)) * k], fill=color, width=width)
    return im


def silhouette(meshes, cam, angle=32):
    """Outline, open borders and sharp edges of meshes as segments facing the camera (for drawing over a photo)."""
    out = []; e = cam.eye()
    for m in meshes:
        F = m.F; key = np.round(m.V, 2); _, w = np.unique(key, axis=0, return_inverse=True); w = w.reshape(-1); G = w[F]; fn = norm(np.cross(m.V[F[:, 1]] - m.V[F[:, 0]], m.V[F[:, 2]] - m.V[F[:, 0]])); vis = ((e - m.V[F].mean(1)) * fn).sum(1) > 0; E = {}
        for t, (tri, g) in enumerate(zip(F, G)):
            for i in range(3): E.setdefault(tuple(sorted((g[i], g[(i + 1) % 3]))), []).append((t, tri[i], tri[(i + 1) % 3]))
        for v in E.values():
            t = [x[0] for x in v]
            if (len(t) == 1 and vis[t[0]]) or (len(t) == 2 and (vis[t[0]] != vis[t[1]] or (vis[t[0]] and fn[t[0]] @ fn[t[1]] < np.cos(np.radians(angle))))): out.append(m.V[[v[0][1], v[0][2]]])
    return out
