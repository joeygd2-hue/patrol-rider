"""Road and yard asphalt, second set, painted by code: no photo, no downloaded texture.

    blender -b --factory-startup -P assets/blender/ground/build_ground.py

Writes assets/textures/road2/asphalt2_{color,normal,rough}.png and asphalt2_wet_{color,normal,rough}.png
(1024, tile in both directions) and preview.png (the dry colour tiled 2 x 2 beside its normal map).

Why a second set. The first one was a dense speckle: on screen it read as TV noise, and under the lamps
every speck sparkled. A real road seen from a car is fine grain at low contrast, with slow changes of
tone on top: lighter where it is worn, darker where it was patched or stays damp. This set is built
that way, for 48 studs per tile (one pixel = 1.3 cm):

    grain    stones of 1 to 3 pixels, a tenth of the tonal range
    mottle   blotches of a hand's width to a metre, even quieter
    macro    two or three slow light and dark areas per tile
    stones   a few light chips and dark pits, single pixels

The colour map is light (mean about 200): the engine multiplies it by the part's colour. Normal maps are
OpenGL (green up). Roughness is lower where the surface is worn, so the lamps leave a soft sheen there.
"""
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures", "road2")
N = 1024
F = np.float32


def hash2(ix, iy, seed):
    n = (ix * np.uint32(374761393)) ^ (iy * np.uint32(668265263)) ^ np.uint32(seed)
    n = (n ^ (n >> np.uint32(13))) * np.uint32(1274126177)
    n = n ^ (n >> np.uint32(16))
    return (n & np.uint32(0xFFFFFF)).astype(F) * F(1.0 / 0xFFFFFF)


def noise(cells, seed):
    """Value noise that repeats exactly: `cells` lattice cells across the tile."""
    c = (np.arange(N, dtype=np.float64) + 0.5) / N * cells
    x, y = np.meshgrid(c, c)
    xi, yi = np.floor(x), np.floor(y)
    fx, fy = (x - xi).astype(F), (y - yi).astype(F)
    ux, uy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    ix = (xi.astype(np.int64) % cells).astype(np.uint32)
    iy = (yi.astype(np.int64) % cells).astype(np.uint32)
    ix1 = ((xi.astype(np.int64) + 1) % cells).astype(np.uint32)
    iy1 = ((yi.astype(np.int64) + 1) % cells).astype(np.uint32)
    a = hash2(ix, iy, seed) + (hash2(ix1, iy, seed) - hash2(ix, iy, seed)) * ux
    b = hash2(ix, iy1, seed) + (hash2(ix1, iy1, seed) - hash2(ix, iy1, seed)) * ux
    return a + (b - a) * uy


def fbm(cells, octaves, seed, gain=0.5):
    total, norm, amp = 0.0, 0.0, 1.0
    for o in range(octaves):
        total = total + amp * noise(cells * 2 ** o, seed + 131 * o)
        norm += amp
        amp *= gain
    return total / norm


def stretch(a):
    lo, hi = np.percentile(a, 1), np.percentile(a, 99)
    return np.clip((a - lo) / (hi - lo), 0.0, 1.0).astype(F)


def save(name, rgb):
    """rgb: (N, N, 3) values 0..1 as they go into the file, row 0 at the top."""
    path = os.path.join(OUT, name + ".png")
    img = bpy.data.images.new(name, rgb.shape[1], rgb.shape[0], alpha=False)
    px = np.ones(rgb.shape[:2] + (4,), F)
    px[:, :, :3] = np.clip(rgb, 0.0, 1.0)[::-1]
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("GROUND", name, flush=True)


def normal_from(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, 1, axis=0) - np.roll(height, -1, axis=0)) * strength  # up the image
    nz = np.ones_like(height)
    length = np.sqrt(dx * dx + dy * dy + nz * nz)
    return np.stack([-dx / length, -dy / length, nz / length], axis=2) * 0.5 + 0.5


def main():
    os.makedirs(OUT, exist_ok=True)
    with np.errstate(over="ignore"):
        grain = stretch(fbm(340, 2, 11, 0.6))  # stones of 1 to 3 pixels
        mid = stretch(fbm(96, 2, 23))  # gravel-sized clumps
        mottle = stretch(fbm(22, 3, 37))
        macro = stretch(fbm(3, 3, 53))
        worn = stretch(fbm(5, 2, 71))  # where traffic has polished it
        rng = np.random.default_rng(5)
        chip = rng.random((N, N), dtype=F)
    light = (chip > 0.988).astype(F)
    pit = (chip < 0.012).astype(F)

    tone = (0.775
            + (grain - 0.5) * 0.085
            + (mid - 0.5) * 0.05
            + (mottle - 0.5) * 0.06
            + (macro - 0.5) * 0.085
            + (worn - 0.5) * 0.03
            + light * 0.07 * (0.4 + grain)
            - pit * 0.11)
    color = np.stack([tone * 1.0, tone * 1.0, tone * 1.012], axis=2)
    color[:, :, 0] += (macro - 0.5) * 0.012  # worn areas a touch warmer
    save("asphalt2_color", color)

    # Mostly the fine grain. The middle-sized lumps made the road look like leather under headlights
    # (first run of the new map, 2026-12-23), so they are nearly out and the whole map is gentler.
    height = grain * 0.78 + mid * 0.10 + mottle * 0.04 + light * 0.2 - pit * 0.4
    save("asphalt2_normal", normal_from(height, 0.7))

    rough = 0.83 + (grain - 0.5) * 0.08 - (worn - 0.5) * 0.22 + (mottle - 0.5) * 0.06 - light * 0.1
    rough = np.clip(rough, 0.58, 0.95)
    save("asphalt2_rough", np.repeat(rough[:, :, None], 3, axis=2))

    # wet: darker, water lying where the surface is low and worn, glossy everywhere
    puddle = np.clip((worn * 0.6 + macro * 0.4 - 0.56) / 0.10, 0.0, 1.0)
    puddle = puddle * puddle * (3 - 2 * puddle)
    wet = color * (0.62 - 0.10 * puddle[:, :, None])
    save("asphalt2_wet_color", wet)
    wet_normal = normal_from(height, 0.45)
    flat = np.array([0.5, 0.5, 1.0], F)
    save("asphalt2_wet_normal", wet_normal * (1 - puddle[:, :, None]) + flat * puddle[:, :, None])
    wet_rough = (0.36 + (grain - 0.5) * 0.10) * (1 - puddle) + 0.07 * puddle
    save("asphalt2_wet_rough", np.repeat(np.clip(wet_rough, 0.05, 0.5)[:, :, None], 3, axis=2))

    half = color[::2, ::2]
    tiled = np.tile(half, (2, 2, 1))
    save("preview", np.concatenate([tiled, normal_from(height, 0.7)], axis=1))


main()
