"""Three skies for PATROLRIDER, painted by code: no photo, no downloaded texture.

    blender -b --factory-startup -P assets/blender/sky/build_sky.py [-- name ...]
    SKY_SIZE=256 for a quick look (default 1024).

Writes assets/export/sky/<name>/{ft,bk,lf,rt,up,dn}.png (the six faces of a Roblox Sky) and pano.png,
a flat strip of the whole sky to judge it by eye.

    sunset  tall cumulus lit from a low western sun, peach horizon. The default.
    noon    broken cloud on a strong blue, the daytime look of the reference recordings.
    night   near black with a faint glow at the horizon and a few thin streaks. No stars: the engine draws them.

How a sky is made. Every pixel is a direction. The clear sky is a gradient from zenith to horizon that
turns warm toward the sun. Clouds are a slab of 3D noise between two heights; each direction is marched
through the slab, and at every step the cloud's own shadow is sampled toward the sun, so tops and
sun-facing edges come out bright and bases dark. Far cloud fades into the horizon colour.

Directions are in Roblox space (Y up). Lighting:GetSunDirection() of the game (latitude 38):
ClockTime 17.6 -> (-0.963, 0.101, 0.250), ClockTime 13 -> (-0.251, 0.935, 0.250).
"""
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "export", "sky")
SIZE = int(os.environ.get("SKY_SIZE", "1024"))
F = np.float32


def lin(r, g, b):
    """0..255 sRGB as linear."""
    c = np.array([r, g, b], dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(F)


def to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def hash3(ix, iy, iz, seed):
    n = (ix * np.uint32(374761393)) ^ (iy * np.uint32(668265263)) ^ (iz * np.uint32(2246822519)) ^ np.uint32(seed)
    n = (n ^ (n >> np.uint32(13))) * np.uint32(1274126177)
    n = n ^ (n >> np.uint32(16))
    return (n & np.uint32(0xFFFFFF)).astype(F) * F(1.0 / 0xFFFFFF)


def noise3(x, y, z, seed):
    xi, yi, zi = np.floor(x), np.floor(y), np.floor(z)
    fx, fy, fz = (x - xi).astype(F), (y - yi).astype(F), (z - zi).astype(F)
    ux, uy, uz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    ix, iy, iz = (v.astype(np.int64).astype(np.uint32) for v in (xi, yi, zi))
    one = np.uint32(1)

    def edge(jy, jz):
        a = hash3(ix, jy, jz, seed)
        return a + (hash3(ix + one, jy, jz, seed) - a) * ux

    def face(jz):
        a = edge(iy, jz)
        return a + (edge(iy + one, jz) - a) * uy

    a = face(iz)
    return a + (face(iz + one) - a) * uz


def fbm(x, y, z, octaves, seed, lac=2.03, gain=0.5):
    total, norm, amp, f = 0.0, 0.0, 1.0, 1.0
    for o in range(octaves):
        total = total + amp * noise3(x * f, y * f, z * f, seed + o * 7919)
        norm += amp
        amp *= gain
        f *= lac
    return total / norm


def unit(v):
    v = np.array(v, dtype=np.float64)
    return (v / np.linalg.norm(v)).astype(F)


SKIES = {
    "sunset": dict(
        sun=unit((-0.9628, 0.1012, 0.2504)),
        zenith=lin(36, 58, 132), horizon=lin(214, 150, 156), horizon_sun=lin(255, 170, 96), curve=2.6,
        sun_col=np.array([1.0, 0.50, 0.24], F) * 2.6, glow=(0.5, 24.0, 0.07, 4.0),
        amb_top=lin(118, 110, 172), amb_bot=lin(50, 44, 78),
        base=1.0, top=2.5, freq=0.70, cover=0.40, taper=0.16, sigma=6.0, fog=0.028, seed=11,
        ground=lin(60, 52, 62), tmax=46.0,
    ),
    "noon": dict(
        sun=unit((-0.2506, 0.9352, 0.2504)),
        zenith=lin(18, 74, 178), horizon=lin(150, 192, 230), horizon_sun=lin(176, 208, 236), curve=3.0,
        sun_col=np.array([1.0, 0.97, 0.90], F) * 2.2, glow=(0.25, 60.0, 0.05, 6.0),
        amb_top=lin(150, 172, 210), amb_bot=lin(62, 72, 94),
        base=1.0, top=1.9, freq=1.0, cover=0.53, taper=0.28, sigma=8.0, fog=0.04, seed=29,
        ground=lin(112, 124, 136), tmax=46.0,
    ),
    "night": dict(
        sun=unit((0.6846, 0.6846, 0.2504)),  # the moon at ClockTime 21
        zenith=lin(5, 7, 13), horizon=lin(17, 19, 28), horizon_sun=lin(20, 23, 34), curve=2.4,
        sun_col=np.array([0.55, 0.62, 0.80], F) * 0.035, glow=(0.0, 1.0, 0.0, 1.0),
        amb_top=lin(15, 17, 26), amb_bot=lin(7, 8, 13),
        base=1.0, top=1.25, freq=0.55, cover=0.30, taper=0.25, sigma=1.3, fog=0.06, seed=47,
        ground=lin(12, 12, 16), tmax=40.0, city_glow=lin(52, 42, 34),
    ),
}


def clear_sky(S, d):
    """The gradient with no cloud. d: (N, 3)."""
    e = np.clip(d[:, 1], 0.0, 1.0)
    t = np.power(1.0 - e, S["curve"])[:, None]
    flat = d[:, [0, 2]] / np.maximum(np.linalg.norm(d[:, [0, 2]], axis=1, keepdims=True), 1e-5)
    sun_flat = S["sun"][[0, 2]] / max(float(np.linalg.norm(S["sun"][[0, 2]])), 1e-5)
    side = np.power(0.5 + 0.5 * (flat @ sun_flat), 2.0)[:, None]
    horizon = S["horizon"] * (1 - side) + S["horizon_sun"] * side
    col = S["zenith"] * (1 - t) + horizon * t
    cs = np.clip(d @ S["sun"], 0.0, 1.0)
    a, pa, b, pb = S["glow"]
    col = col + S["sun_col"] * (a * np.power(cs, pa) + b * np.power(cs, pb))[:, None] * 0.35
    if "city_glow" in S:
        col = col + S["city_glow"] * np.power(1.0 - e, 14.0)[:, None]
    return col.astype(F), horizon.astype(F)


def density(S, px, py, pz, octaves):
    """Cloud density at points of the slab, and the height fraction."""
    h = (py - S["base"]) / (S["top"] - S["base"])
    f = S["freq"]
    cov = fbm(px * 0.21, np.zeros_like(px) + 3.7, pz * 0.21, 3, S["seed"] + 500)
    shape = fbm(px * f, py * f * 1.25, pz * f, octaves, S["seed"])
    d = shape + (cov - 0.5) * 0.9 - (1.0 - S["cover"]) - h * S["taper"]
    if octaves >= 5:
        d = d - (1.0 - fbm(px * f * 4.3, py * f * 4.3, pz * f * 4.3, 2, S["seed"] + 900)) * 0.07
    d = np.clip(d * 5.0, 0.0, 1.0) * smooth(0.0, 0.10, h) * (1.0 - smooth(0.82, 1.0, h))
    return d.astype(F), h


def shade(S, d):
    """Colour (linear) for unit directions d: (N, 3) float32."""
    n = d.shape[0]
    sky, horizon = clear_sky(S, d)
    out = sky.copy()
    up = d[:, 1] > 0.012
    if up.any():
        dd = d[up]
        dy = dd[:, 1]
        t0 = S["base"] / dy
        t1 = S["top"] / dy
        live = t0 < S["tmax"]
        if live.any():
            dd, dy, t0, t1 = dd[live], dy[live], t0[live], t1[live]
            steps = 30
            # each direction starts its march at its own offset: without it the far cloud shows stripes
            jitter = np.random.default_rng(977 + dd.shape[0]).random(dd.shape[0], dtype=F)
            dt = (t1 - t0) / steps
            trans = np.ones(dd.shape[0], F)
            acc = np.zeros((dd.shape[0], 3), F)
            sun = S["sun"]
            thick = S["top"] - S["base"]
            cs = np.clip(dd @ sun, -1.0, 1.0)
            phase = (0.75 + 1.9 * np.power(np.clip(cs, 0.0, 1.0), 10.0) + 0.25 * np.power(np.clip(cs, 0.0, 1.0), 2.0)).astype(F)
            hz = horizon[up][live]
            for k in range(steps):
                go = np.flatnonzero(trans > 0.02)
                if go.size == 0:
                    break
                t = t0[go] + dt[go] * (k + jitter[go])
                px, py, pz = dd[go, 0] * t, dd[go, 1] * t, dd[go, 2] * t
                dens, h = density(S, px, py, pz, 5)
                hit = dens > 0.002
                if not hit.any():
                    continue
                go, t, px, py, pz, dens, h = go[hit], t[hit], px[hit], py[hit], pz[hit], dens[hit], h[hit]
                # the cloud's own shadow: three samples toward the sun
                tau = np.zeros_like(dens)
                for reach, weight in ((0.07, 0.07), (0.22, 0.16), (0.55, 0.34)):
                    s = reach * thick
                    ld, _ = density(S, px + sun[0] * s, py + sun[1] * s, pz + sun[2] * s, 3)
                    tau += ld * weight * thick
                tau *= S["sigma"] * 2.4
                lit = np.maximum(np.exp(-tau), 0.32 * np.exp(-0.16 * tau)).astype(F)
                hh = np.clip(h, 0.0, 1.0)[:, None]
                amb = S["amb_bot"] * (1 - hh) + S["amb_top"] * hh
                col = S["sun_col"] * (lit * phase[go])[:, None] + amb * (0.4 + 0.6 * hh)
                far = np.exp(-t * S["fog"])[:, None]
                col = col * far + hz[go] * (1 - far)
                alpha = (1.0 - np.exp(-dens * S["sigma"] * np.minimum(dt[go], 0.6))).astype(F)
                acc[go] += col * (trans[go] * alpha)[:, None]
                trans[go] *= 1.0 - alpha
            res = sky[up][live] * trans[:, None] + acc
            idx = np.flatnonzero(up)[live]
            out[idx] = res
    below = d[:, 1] < 0.0
    if below.any():
        g = smooth(0.0, 0.3, -d[below, 1])[:, None]
        out[below] = out[below] * (1 - g) + S["ground"] * g
    # a soft shoulder so bright cloud tops keep their colour
    peak = out.max(axis=1, keepdims=True)
    knee = 0.72
    squeeze = np.where(peak > knee, (knee + (1 - knee) * np.tanh((peak - knee) / (1 - knee))) / np.maximum(peak, 1e-6), 1.0)
    return (out * squeeze).astype(F)


# Face -> direction for image coordinates u (right) and v (up), both -1..1, seen from inside the box.
# The up face follows what the engine showed in Studio (docs/studio/2026-12-23-skies): its right edge
# meets the front face (-Z) and its top edge the right face (+X). A "natural" cross layout, with the
# bottom edge on the front face, shows a seam overhead.
FACES = {
    "ft": lambda u, v: (u, v, -np.ones_like(u)),
    "bk": lambda u, v: (-u, v, np.ones_like(u)),
    "lf": lambda u, v: (np.ones_like(u), v, u),  # the engine shows SkyboxLf toward +X
    "rt": lambda u, v: (-np.ones_like(u), v, -u),  # and SkyboxRt toward -X
    "up": lambda u, v: (v, np.ones_like(u), -u),
    "dn": lambda u, v: (u, -np.ones_like(u), -v),
}


def save(path, rgb):
    """rgb: (H, W, 3) linear, row 0 at the top."""
    h, w, _ = rgb.shape
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
    px = np.ones((h, w, 4), F)
    px[:, :, :3] = to_srgb(rgb)[::-1]
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render_dirs(S, x, y, z, chunk=262144):
    d = np.stack([x.ravel(), y.ravel(), z.ravel()], axis=1).astype(np.float64)
    d = (d / np.linalg.norm(d, axis=1, keepdims=True)).astype(F)
    out = np.empty_like(d)
    for a in range(0, d.shape[0], chunk):
        out[a:a + chunk] = shade(S, d[a:a + chunk])
    return out.reshape(x.shape + (3,))


def build(name):
    S = SKIES[name]
    folder = os.path.join(OUT, name)
    os.makedirs(folder, exist_ok=True)
    c = (np.arange(SIZE, dtype=np.float64) + 0.5) / SIZE * 2 - 1
    u, v = np.meshgrid(c, -c)  # row 0 at the top
    for face, fn in FACES.items():
        save(os.path.join(folder, face + ".png"), render_dirs(S, *fn(u, v)))
        print("SKY", name, face, flush=True)
    # the strip: all the way round, from 12 degrees below the horizon to 78 above
    w, h = SIZE * 2, SIZE // 2
    az = (np.arange(w) + 0.5) / w * 2 * math.pi
    el = np.radians(78.0 - (np.arange(h) + 0.5) / h * 90.0)
    A, E = np.meshgrid(az, el)
    save(os.path.join(folder, "pano.png"), render_dirs(S, np.sin(A) * np.cos(E), np.sin(E), -np.cos(A) * np.cos(E)))
    print("SKY", name, "done", flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    with np.errstate(over="ignore"):
        for name in args or list(SKIES):
            build(name)


main()
